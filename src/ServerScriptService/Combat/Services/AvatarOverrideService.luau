--!strict

local Players = game:GetService("Players")

type PlayerAvatarSession = {
	CharacterAddedConn: RBXScriptConnection?,
	DiedConn: RBXScriptConnection?,
	RespawnThread: thread?,
	SpawnGeneration: number,
	IsSpawning: boolean,
}

local AvatarOverrideService = {}

local AVATAR_CONFIG = table.freeze({
	BodyColor = Color3.fromRGB(163, 162, 165), -- Medium Stone Grey
	BodyTypeScale = 0,
	ProportionScale = 0,
	HeightScale = 1,
	WidthScale = 1,
	DepthScale = 1,
	HeadScale = 1,
	HumanoidWaitTimeout = 5,
})

local _blockyGreyDescription: HumanoidDescription? = nil
local _sessions: { [Player]: PlayerAvatarSession } = {}

local function buildBlockyGreyDescription(): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	desc.Name = "InfaBloxBlockyGreyR15"

	-- Default blocky R15 body parts (no bundles/packages)
	desc.Head = 0
	desc.Torso = 0
	desc.LeftArm = 0
	desc.RightArm = 0
	desc.LeftLeg = 0
	desc.RightLeg = 0

	-- No clothing, face overrides, or accessories
	desc.Shirt = 0
	desc.Pants = 0
	desc.GraphicTShirt = 0
	desc.Face = 0
	desc:SetAccessories({}, true)

	-- Clear player-owned animation packs so custom R15 animations play cleanly
	desc.IdleAnimation = 0
	desc.WalkAnimation = 0
	desc.RunAnimation = 0
	desc.JumpAnimation = 0
	desc.FallAnimation = 0
	desc.ClimbAnimation = 0
	desc.SwimAnimation = 0
	desc.MoodAnimation = 0

	-- Standard neutral R15 proportions (1:1 with custom locomotion & combat rigs)
	desc.BodyTypeScale = AVATAR_CONFIG.BodyTypeScale
	desc.ProportionScale = AVATAR_CONFIG.ProportionScale
	desc.HeightScale = AVATAR_CONFIG.HeightScale
	desc.WidthScale = AVATAR_CONFIG.WidthScale
	desc.DepthScale = AVATAR_CONFIG.DepthScale
	desc.HeadScale = AVATAR_CONFIG.HeadScale

	-- Uniform clean Medium Stone Grey color
	local grey = AVATAR_CONFIG.BodyColor
	desc.HeadColor = grey
	desc.TorsoColor = grey
	desc.LeftArmColor = grey
	desc.RightArmColor = grey
	desc.LeftLegColor = grey
	desc.RightLegColor = grey

	return desc
end

local function getBlockyGreyDescription(): HumanoidDescription
	if not _blockyGreyDescription then
		_blockyGreyDescription = buildBlockyGreyDescription()
	end
	return _blockyGreyDescription :: HumanoidDescription
end

local function cancelPendingRespawn(session: PlayerAvatarSession)
	if session.RespawnThread then
		task.cancel(session.RespawnThread)
		session.RespawnThread = nil
	end
end

local function disconnectDied(session: PlayerAvatarSession)
	if session.DiedConn then
		session.DiedConn:Disconnect()
		session.DiedConn = nil
	end
end

local function spawnPlayerWithOverride(player: Player, session: PlayerAvatarSession)
	if _sessions[player] ~= session or player.Parent ~= Players or session.IsSpawning then
		return
	end

	session.IsSpawning = true
	local ok, err = pcall(function()
		player:LoadCharacterWithHumanoidDescription(getBlockyGreyDescription())
	end)
	session.IsSpawning = false

	if not ok and player.Parent == Players then
		warn(string.format("[AvatarOverrideService] Failed to load blocky grey R15 for %s: %s", player.Name, tostring(err)))
	end
end

local function onCharacterAdded(player: Player, session: PlayerAvatarSession, character: Model)
	if _sessions[player] ~= session then
		return
	end

	disconnectDied(session)
	cancelPendingRespawn(session)
	session.SpawnGeneration += 1
	local currentGeneration = session.SpawnGeneration

	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", AVATAR_CONFIG.HumanoidWaitTimeout)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	if _sessions[player] ~= session or session.SpawnGeneration ~= currentGeneration then
		return
	end

	session.DiedConn = humanoid.Died:Connect(function()
		if _sessions[player] ~= session or session.SpawnGeneration ~= currentGeneration then
			return
		end

		cancelPendingRespawn(session)
		local respawnDelay = math.max(Players.RespawnTime, 0)
		session.RespawnThread = task.delay(respawnDelay, function()
			session.RespawnThread = nil
			if _sessions[player] ~= session or player.Parent ~= Players or session.SpawnGeneration ~= currentGeneration then
				return
			end
			spawnPlayerWithOverride(player, session)
		end)
	end)
end

function AvatarOverrideService.Start()
	Players.CharacterAutoLoads = false
	getBlockyGreyDescription()
end

function AvatarOverrideService.InitPlayer(player: Player)
	AvatarOverrideService.CleanupPlayer(player)

	local session: PlayerAvatarSession = {
		CharacterAddedConn = nil,
		DiedConn = nil,
		RespawnThread = nil,
		SpawnGeneration = 0,
		IsSpawning = false,
	}

	session.CharacterAddedConn = player.CharacterAdded:Connect(function(character: Model)
		task.spawn(onCharacterAdded, player, session, character)
	end)

	_sessions[player] = session

	task.spawn(spawnPlayerWithOverride, player, session)
end

function AvatarOverrideService.CleanupPlayer(player: Player)
	local session = _sessions[player]
	if not session then
		return
	end

	_sessions[player] = nil
	cancelPendingRespawn(session)
	disconnectDied(session)
	if session.CharacterAddedConn then
		session.CharacterAddedConn:Disconnect()
	end
end

return AvatarOverrideService
