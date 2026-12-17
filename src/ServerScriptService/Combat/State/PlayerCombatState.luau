--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type ActionState = CombatTypes.ActionState
export type CombatActionId = CombatTypes.CombatActionId
export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot
export type KarmaAlignment = CombatTypes.KarmaAlignment

export type PlayerCombatRecord = {
	AmpEquipped: boolean,
	Energy: number,
	MaxEnergy: number,
	Health: number,
	MaxHealth: number,
	ActionState: ActionState,
	ComboStep: number,
	Karma: number,
	BlastShards: number,
	LastAttackTime: number,
	StaggerUntil: number,
	Cooldowns: { [string]: number },
}

local VALID_ACTION_STATES: { [string]: boolean } = table.freeze({
	Idle = true,
	Attacking = true,
	Staggered = true,
	Draining = true,
})

local PlayerCombatState = {}

local _states: { [Player]: PlayerCombatRecord } = {}
local _syncRemote: RemoteEvent? = nil
local _onDrainInterrupt: ((Player) -> ())? = nil

function PlayerCombatState.BindSyncRemote(remote: RemoteEvent)
	_syncRemote = remote
end

function PlayerCombatState.BindDrainInterrupt(callback: (Player) -> ())
	_onDrainInterrupt = callback
end

function PlayerCombatState.InitPlayer(player: Player): PlayerCombatRecord
	local record: PlayerCombatRecord = {
		AmpEquipped = false,
		Energy = CombatConfig.DefaultMaxEnergy,
		MaxEnergy = CombatConfig.DefaultMaxEnergy,
		Health = CombatConfig.DefaultMaxHealth,
		MaxHealth = CombatConfig.DefaultMaxHealth,
		ActionState = "Idle",
		ComboStep = 0,
		Karma = CombatConfig.Karma.DefaultKarma,
		BlastShards = 0,
		LastAttackTime = 0,
		StaggerUntil = 0,
		Cooldowns = {},
	}

	_states[player] = record
	PlayerCombatState.SyncToClient(player)
	return record
end

function PlayerCombatState.RemovePlayer(player: Player)
	_states[player] = nil
end

function PlayerCombatState.GetState(player: Player): PlayerCombatRecord?
	return _states[player]
end

function PlayerCombatState.GetKarmaAlignment(player: Player): KarmaAlignment
	local record = _states[player]
	if not record then
		return "Good"
	end
	return if record.Karma >= 0 then "Good" else "Evil"
end

function PlayerCombatState.SetKarma(player: Player, value: number): KarmaAlignment
	local record = _states[player]
	if not record then
		return "Good"
	end
	if value == value then
		record.Karma = math.clamp(value, CombatConfig.Karma.MinKarma, CombatConfig.Karma.MaxKarma)
	end
	PlayerCombatState.SyncToClient(player)
	return PlayerCombatState.GetKarmaAlignment(player)
end

function PlayerCombatState.AddKarma(player: Player, delta: number): KarmaAlignment
	local record = _states[player]
	if not record then
		return "Good"
	end
	if delta == delta then
		record.Karma = math.clamp(record.Karma + delta, CombatConfig.Karma.MinKarma, CombatConfig.Karma.MaxKarma)
	end
	PlayerCombatState.SyncToClient(player)
	return PlayerCombatState.GetKarmaAlignment(player)
end

function PlayerCombatState.AddBlastShard(player: Player): number
	local record = _states[player]
	if not record then
		return 0
	end
	local cfg = CombatConfig.BlastShard
	record.BlastShards += 1
	local bonusCores = math.min(math.floor(record.BlastShards / cfg.ShardsPerCore), cfg.MaxBonusCores)
	local newMaxEnergy = CombatConfig.DefaultMaxEnergy + bonusCores * cfg.EnergyPerCore
	if newMaxEnergy > record.MaxEnergy then
		record.MaxEnergy = newMaxEnergy
		record.Energy = record.MaxEnergy
	end
	PlayerCombatState.SyncToClient(player)
	return record.BlastShards
end

function PlayerCombatState.GetSnapshot(player: Player): CombatStateSnapshot?
	local record = _states[player]
	if not record then
		return nil
	end

	return {
		AmpEquipped = record.AmpEquipped,
		Energy = record.Energy,
		MaxEnergy = record.MaxEnergy,
		Health = record.Health,
		MaxHealth = record.MaxHealth,
		ActionState = record.ActionState,
		ComboStep = record.ComboStep,
		Karma = record.Karma,
		KarmaAlignment = if record.Karma >= 0 then "Good" else "Evil",
		BlastShards = record.BlastShards,
	}
end

function PlayerCombatState.SyncToClient(player: Player)
	local remote = _syncRemote
	if not remote then
		return
	end

	local snapshot = PlayerCombatState.GetSnapshot(player)
	if snapshot then
		remote:FireClient(player, snapshot)
	end
end

function PlayerCombatState.IsAmpEquipped(player: Player): boolean
	local record = _states[player]
	return record ~= nil and record.AmpEquipped
end

function PlayerCombatState.SetAmpEquipped(player: Player, equipped: boolean)
	local record = _states[player]
	if record then
		record.AmpEquipped = equipped
		PlayerCombatState.SyncToClient(player)
	end
end

function PlayerCombatState.SetActionState(player: Player, newState: ActionState): boolean
	if not VALID_ACTION_STATES[newState] then
		return false
	end

	local record = _states[player]
	if not record then
		return false
	end

	if record.ActionState == newState then
		return true
	end

	record.ActionState = newState
	PlayerCombatState.SyncToClient(player)
	return true
end

function PlayerCombatState.HasEnergy(player: Player, amount: number): boolean
	local record = _states[player]
	if not record or amount < 0 then
		return false
	end

	return record.Energy >= amount
end

function PlayerCombatState.ConsumeEnergy(player: Player, amount: number): boolean
	if amount < 0 or amount ~= amount then
		return false
	end

	local record = _states[player]
	if not record or record.Energy < amount then
		return false
	end

	record.Energy = math.clamp(record.Energy - amount, 0, record.MaxEnergy)
	PlayerCombatState.SyncToClient(player)
	return true
end

function PlayerCombatState.RestoreEnergy(player: Player, amount: number): number
	local record = _states[player]
	if not record then
		return 0
	end

	if amount <= 0 or amount ~= amount then
		return record.Energy
	end

	record.Energy = math.clamp(record.Energy + amount, 0, record.MaxEnergy)
	PlayerCombatState.SyncToClient(player)
	return record.Energy
end

function PlayerCombatState.SetHealth(player: Player, newHealth: number): number
	local record = _states[player]
	if not record then
		return 0
	end

	if newHealth ~= newHealth then
		return record.Health
	end

	record.Health = math.clamp(newHealth, 0, record.MaxHealth)

	local character = player.Character
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.clamp(record.Health, 0, humanoid.MaxHealth)
		end
	end

	PlayerCombatState.SyncToClient(player)
	return record.Health
end

function PlayerCombatState.ApplyDamage(player: Player, amount: number): number
	local record = _states[player]
	if not record then
		return 0
	end

	if amount <= 0 or amount ~= amount then
		return record.Health
	end

	if record.ActionState == "Draining" and _onDrainInterrupt then
		_onDrainInterrupt(player)
	end

	return PlayerCombatState.SetHealth(player, record.Health - amount)
end

function PlayerCombatState.IsOnCooldown(player: Player, actionKey: string, now: number?): boolean
	local record = _states[player]
	if not record then
		return true
	end

	local expiresAt = record.Cooldowns[actionKey]
	if not expiresAt then
		return false
	end

	local currentTime = now or os.clock()
	return currentTime < expiresAt
end

function PlayerCombatState.SetCooldown(player: Player, actionKey: string, duration: number, now: number?)
	local record = _states[player]
	if not record or duration <= 0 then
		return
	end

	local currentTime = now or os.clock()
	record.Cooldowns[actionKey] = currentTime + duration
end

function PlayerCombatState.AdvanceCombo(player: Player, now: number?): number
	local record = _states[player]
	if not record then
		return 0
	end

	local currentTime = now or os.clock()
	local withinWindow = record.LastAttackTime > 0
		and (currentTime - record.LastAttackTime) <= CombatConfig.ComboWindowSeconds

	if withinWindow and record.ComboStep > 0 and record.ComboStep < CombatConfig.MaxComboStep then
		record.ComboStep += 1
	else
		record.ComboStep = 1
	end

	record.LastAttackTime = currentTime
	return record.ComboStep
end

function PlayerCombatState.ResetCombo(player: Player)
	local record = _states[player]
	if not record then
		return
	end

	record.ComboStep = 0
	record.LastAttackTime = 0
end

function PlayerCombatState.ApplyStagger(player: Player, duration: number, now: number?)
	local record = _states[player]
	if not record or duration <= 0 or duration ~= duration then
		return
	end

	if record.ActionState == "Draining" and _onDrainInterrupt then
		_onDrainInterrupt(player)
	end

	local currentTime = now or os.clock()
	local targetUntil = currentTime + duration
	if targetUntil > record.StaggerUntil then
		record.StaggerUntil = targetUntil
	end

	PlayerCombatState.SetActionState(player, "Staggered")

	task.delay(duration, function()
		local current = _states[player]
		if not current then
			return
		end
		if current.ActionState == "Staggered" and os.clock() >= (current.StaggerUntil - 1e-3) then
			current.StaggerUntil = 0
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

function PlayerCombatState.CanStartAction(player: Player, actionId: CombatActionId, now: number?): (boolean, string?)
	local record = _states[player]
	if not record then
		return false, "NoState"
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 or record.Health <= 0 then
		return false, "Dead"
	end

	if record.ActionState == "Staggered" then
		return false, "Staggered"
	end

	if actionId == "DrainStop" then
		return record.ActionState == "Draining", if record.ActionState == "Draining" then nil else "NotDraining"
	end

	if record.ActionState ~= "Idle" then
		return false, "Busy"
	end

	if PlayerCombatState.IsOnCooldown(player, actionId, now) then
		return false, "OnCooldown"
	end

	return true, nil
end

return PlayerCombatState
