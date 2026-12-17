--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AmpPropService = require(script.Parent.Services.AmpPropService)
local AvatarOverrideService = require(script.Parent.Services.AvatarOverrideService)
local CombatService = require(script.Parent.Services.CombatService)
local PlayerCombatState = require(script.Parent.State.PlayerCombatState)

local remotesFolder = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Remotes")
local actionRemote = remotesFolder:WaitForChild("CombatActionRequest") :: RemoteEvent
local stateSyncRemote = remotesFolder:WaitForChild("CombatStateSync") :: RemoteEvent
local vfxBroadcastRemote = remotesFolder:WaitForChild("CombatVfxBroadcast") :: RemoteEvent

AvatarOverrideService.Start()
CombatService.Start(actionRemote, vfxBroadcastRemote, stateSyncRemote)

local _characterConnections: { [Player]: { RBXScriptConnection } } = {}
local _spawnConnections: { [Player]: RBXScriptConnection } = {}

local function disconnectCharacter(player: Player)
	for _, connection in _characterConnections[player] or {} do
		connection:Disconnect()
	end
	_characterConnections[player] = nil
end

local function bindCharacterHealth(player: Player, character: Model)
	disconnectCharacter(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= character or not player.Parent then
		return
	end
	PlayerCombatState.SetAmpEquipped(player, false)
	AmpPropService.AttachToCharacter(player, character)
	AmpPropService.SetKarmaAlignment(player, PlayerCombatState.GetKarmaAlignment(player))
	local state = PlayerCombatState.GetState(player)
	if state then
		humanoid.MaxHealth = state.MaxHealth
		humanoid.Health = state.MaxHealth
		PlayerCombatState.SetHealth(player, state.MaxHealth)
		PlayerCombatState.SetActionState(player, "Idle")
	end

	local lastHealth = humanoid.Health
	local health = humanoid.HealthChanged:Connect(function(newHealth: number)
		if newHealth < lastHealth then
			CombatService.InterruptDrain(player)
			PlayerCombatState.SetHealth(player, newHealth)
		end
		lastHealth = newHealth
	end)

	local died = humanoid.Died:Connect(function()
		AmpPropService.Sheathe(player)
		PlayerCombatState.SetAmpEquipped(player, false)
		CombatService.InterruptDrain(player)
	end)
	_characterConnections[player] = { health, died }
end

local function onPlayerAdded(player: Player)
	PlayerCombatState.InitPlayer(player)

	_spawnConnections[player] = player.CharacterAdded:Connect(function(character: Model)
		bindCharacterHealth(player, character)
	end)

	AvatarOverrideService.InitPlayer(player)
end

local function onPlayerRemoving(player: Player)
	disconnectCharacter(player)
	local spawnConnection = _spawnConnections[player]
	if spawnConnection then
		spawnConnection:Disconnect()
		_spawnConnections[player] = nil
	end
	AvatarOverrideService.CleanupPlayer(player)
	AmpPropService.CleanupPlayer(player)
	CombatService.CleanupPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
