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

local function bindCharacterHealth(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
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
	humanoid.HealthChanged:Connect(function(newHealth: number)
		if newHealth < lastHealth then
			CombatService.InterruptDrain(player)
			PlayerCombatState.SetHealth(player, newHealth)
		end
		lastHealth = newHealth
	end)

	humanoid.Died:Connect(function()
		CombatService.InterruptDrain(player)
	end)
end

local function onPlayerAdded(player: Player)
	PlayerCombatState.InitPlayer(player)

	player.CharacterAdded:Connect(function(character: Model)
		bindCharacterHealth(player, character)
	end)

	AvatarOverrideService.InitPlayer(player)
end

local function onPlayerRemoving(player: Player)
	AvatarOverrideService.CleanupPlayer(player)
	AmpPropService.CleanupPlayer(player)
	CombatService.CleanupPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
