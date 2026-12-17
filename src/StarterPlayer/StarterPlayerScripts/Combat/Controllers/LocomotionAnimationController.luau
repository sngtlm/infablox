--!strict

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type LocomotionState = "Idle" | "Walk" | "WalkBack" | "Run" | "Jump" | "WallJump" | "Fall"

type CharacterRigSession = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator,
	Tracks: { [LocomotionState]: AnimationTrack },
	AnimInstances: { Animation },
	Connections: { RBXScriptConnection },
	CurrentState: LocomotionState,
	JumpHoldUntil: number,
}

local LocomotionAnimationController = {}

-- Optional published rbxassetid:// overrides. Leave empty ("") to automatically
-- register the Blender-authored KeyframeSequences under ReplicatedStorage.Combat.Animations.Locomotion.
local PUBLISHED_ASSET_IDS: { [LocomotionState]: string } = table.freeze({
	Idle = "",
	Walk = "",
	WalkBack = "",
	WallJump = "",
	Run = "",
	Jump = "",
	Fall = "",
})

local LOCOMOTION_STATES: { LocomotionState } = table.freeze({
	"Idle",
	"Walk",
	"WalkBack",
	"WallJump",
	"Run",
	"Jump",
	"Fall",
})

local CONFIG = require(ReplicatedStorage.Combat.Config.CombatConfig).Movement

local _cachedAssetIds: { [LocomotionState]: string } = {}
local _activeSession: CharacterRigSession? = nil
local _globalConnections: { RBXScriptConnection } = {}
local _started = false

local function getLocomotionFolder(): Folder?
	local combatFolder = ReplicatedStorage:FindFirstChild("Combat")
	if not combatFolder then
		return nil
	end
	local animationsFolder = combatFolder:FindFirstChild("Animations")
	if not animationsFolder then
		return nil
	end
	local locoFolder = animationsFolder:FindFirstChild("Locomotion")
	if locoFolder and locoFolder:IsA("Folder") then
		return locoFolder
	end
	return nil
end

local function resolveAssetId(state: LocomotionState): string?
	local cached = _cachedAssetIds[state]
	if cached then
		return cached
	end

	local published = PUBLISHED_ASSET_IDS[state]
	if published ~= "" then
		_cachedAssetIds[state] = published
		return published
	end

	local locoFolder = getLocomotionFolder()
	if not locoFolder then
		return nil
	end

	local kfs = locoFolder:FindFirstChild(state)
	if not kfs or not kfs:IsA("KeyframeSequence") then
		return nil
	end

	local ok, registeredId = pcall(function()
		return KeyframeSequenceProvider:RegisterKeyframeSequence(kfs)
	end)
	if ok and typeof(registeredId) == "string" and registeredId ~= "" then
		_cachedAssetIds[state] = registeredId
		return registeredId
	end

	return nil
end

local function isOwnedTrack(session: CharacterRigSession, track: AnimationTrack): boolean
	for _, owned in session.Tracks do
		if owned == track then
			return true
		end
	end
	return false
end

local function suppressDefaultAnimate(character: Model)
	local animate = character:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = false
	end
end

local function stopForeignLocomotionTracks(session: CharacterRigSession)
	for _, track in session.Animator:GetPlayingAnimationTracks() do
		if not isOwnedTrack(session, track) then
			local prio = track.Priority
			if
				prio == Enum.AnimationPriority.Core
				or prio == Enum.AnimationPriority.Idle
				or prio == Enum.AnimationPriority.Movement
			then
				track:Stop(0)
			end
		end
	end
end

local function cleanupSession(session: CharacterRigSession?)
	if not session then
		return
	end

	for _, conn in session.Connections do
		conn:Disconnect()
	end
	table.clear(session.Connections)

	for _, track in session.Tracks do
		pcall(function()
			track:Stop(0)
			track:Destroy()
		end)
	end
	table.clear(session.Tracks)

	for _, anim in session.AnimInstances do
		anim:Destroy()
	end
	table.clear(session.AnimInstances)

	if _activeSession == session then
		_activeSession = nil
	end
end

local function transitionToState(session: CharacterRigSession, nextState: LocomotionState)
	local prevState = session.CurrentState
	if prevState == nextState then
		return
	end

	local fadeTime = CONFIG.FadeTimes[nextState]

	-- Stop previous non-Idle movement track; Idle stays running at Core priority
	-- underneath as a seamless fallback layer so joints never snap to bind pose.
	if prevState ~= "Idle" then
		local prevTrack = session.Tracks[prevState]
		if prevTrack and prevTrack.IsPlaying then
			prevTrack:Stop(fadeTime)
		end
	end

	if nextState ~= "Idle" then
		local nextTrack = session.Tracks[nextState]
		if nextTrack then
			if nextState == "Jump" or nextState == "WallJump" then
				nextTrack:Play(fadeTime, 1, 1)
				nextTrack.TimePosition = 0
			else
				nextTrack:Play(fadeTime, 1, 1)
			end
		end
	end

	session.CurrentState = nextState
end

local function computeDesiredState(session: CharacterRigSession, now: number): (LocomotionState, number)
	local humanoid = session.Humanoid
	local rootPart = session.RootPart
	local humState = humanoid:GetState()
	local vel = rootPart.AssemblyLinearVelocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

	if session.CurrentState == "WallJump" and humanoid.FloorMaterial == Enum.Material.Air then
		local kick = Players.LocalPlayer:GetAttribute("LastWallJumpTime")
		if typeof(kick) == "number" and now - kick < CONFIG.WallJumpHoldDuration
			and not Players.LocalPlayer:GetAttribute("IsGrinding")
			and not Players.LocalPlayer:GetAttribute("IsLedgeHanging") then
			return "WallJump", 1
		end
	end

	if humState == Enum.HumanoidStateType.Jumping then
		if now > session.JumpHoldUntil then
			session.JumpHoldUntil = now + CONFIG.JumpMinHoldDuration
		end
		return "Jump", 1
	end

	if humState == Enum.HumanoidStateType.Freefall or humState == Enum.HumanoidStateType.Flying then
		if session.CurrentState == "Jump" and (vel.Y > CONFIG.JumpToFallVelY or now < session.JumpHoldUntil) then
			return "Jump", 1
		end
		return "Fall", 1
	end

	-- Grounded locomotion (with speed hysteresis between Walk and Run)
	local hasMoveIntent = humanoid.MoveDirection.Magnitude > CONFIG.MoveIntentThreshold
	if horizSpeed < CONFIG.IdleSpeedThreshold and not hasMoveIntent then
		return "Idle", 1
	end

	local effectiveSpeed = if horizSpeed > 0.1 then horizSpeed else humanoid.WalkSpeed * humanoid.MoveDirection.Magnitude
	if humanoid.MoveDirection:Dot(rootPart.CFrame.LookVector) < CONFIG.BackwardDotThreshold then
		return "WalkBack", math.clamp(effectiveSpeed / CONFIG.BackpedalRefSpeed, CONFIG.MinWalkRate, CONFIG.MaxWalkRate)
	end
	local currentlyRunning = session.CurrentState == "Run"
	local runThreshold = if currentlyRunning then CONFIG.RunExitSpeed else CONFIG.RunEnterSpeed

	if Players.LocalPlayer:GetAttribute("IsSprinting") and effectiveSpeed >= runThreshold then
		local rate = math.clamp(effectiveSpeed / CONFIG.RunRefSpeed, CONFIG.MinRunRate, CONFIG.MaxRunRate)
		return "Run", rate
	else
		local rate = math.clamp(effectiveSpeed / CONFIG.WalkRefSpeed, CONFIG.MinWalkRate, CONFIG.MaxWalkRate)
		return "Walk", rate
	end
end

local function stepSession(session: CharacterRigSession)
	if not session.Character.Parent or session.Humanoid.Health <= 0 then
		cleanupSession(session)
		return
	end

	-- Keep base Idle track alive at Core priority as the foundation layer
	local idleTrack = session.Tracks.Idle
	if idleTrack and not idleTrack.IsPlaying then
		idleTrack:Play(0.12, 1, 1)
	end

	local now = os.clock()
	local desiredState, playbackRate = computeDesiredState(session, now)
	transitionToState(session, desiredState)

	if desiredState == "Walk" or desiredState == "WalkBack" or desiredState == "Run" then
		local track = session.Tracks[desiredState]
		if track and track.IsPlaying then
			track:AdjustSpeed(playbackRate)
		end
	end
end

local function attachToCharacter(character: Model)
	cleanupSession(_activeSession)

	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	-- R15 check: gracefully skip R6 rigs (wait briefly for UpperTorso replication on respawn)
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	if not character:WaitForChild("UpperTorso", 5) then
		return
	end

	local rootPart = character:WaitForChild("HumanoidRootPart", 5)
	if not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = humanoid:WaitForChild("Animator", 5) :: Animator?
	end
	if not animator or not animator:IsA("Animator") then
		return
	end

	suppressDefaultAnimate(character)

	local tracks: { [LocomotionState]: AnimationTrack } = {}
	local animInstances: { Animation } = {}

	for _, state in LOCOMOTION_STATES do
		local assetId = resolveAssetId(state)
		if assetId then
			local anim = Instance.new("Animation")
			anim.Name = "InfaBloxLoco_" .. state
			anim.AnimationId = assetId
			table.insert(animInstances, anim)

			local ok, loadedTrack = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and loadedTrack then
				loadedTrack.Looped = state ~= "Jump" and state ~= "WallJump"
				loadedTrack.Priority = if state == "Idle"
					then Enum.AnimationPriority.Core
					else Enum.AnimationPriority.Movement
				tracks[state] = loadedTrack
			end
		end
	end

	if not tracks.Idle then
		for _, anim in animInstances do
			anim:Destroy()
		end
		return
	end

	local session: CharacterRigSession = {
		Character = character,
		Humanoid = humanoid,
		RootPart = rootPart,
		Animator = animator,
		Tracks = tracks,
		AnimInstances = animInstances,
		Connections = {},
		CurrentState = "Idle",
		JumpHoldUntil = 0,
	}
	_activeSession = session

	stopForeignLocomotionTracks(session)
	tracks.Idle:Play(0.1, 1, 1)

	-- Guard against Animate script being parented slightly after CharacterAdded
	table.insert(
		session.Connections,
		character.ChildAdded:Connect(function(child: Instance)
			if child.Name == "Animate" and child:IsA("LocalScript") then
				child.Enabled = false
				stopForeignLocomotionTracks(session)
			end
		end)
	)

	table.insert(
		session.Connections,
		Players.LocalPlayer:GetAttributeChangedSignal("LastWallJumpTime"):Connect(function()
			if typeof(Players.LocalPlayer:GetAttribute("LastWallJumpTime")) == "number" then
				transitionToState(session, "WallJump")
			end
		end)
	)

	-- Catch jump onset immediately on StateChanged for snappy launch timing
	table.insert(
		session.Connections,
		humanoid.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
			if newState == Enum.HumanoidStateType.Jumping and session.CurrentState ~= "WallJump" then
				session.JumpHoldUntil = os.clock() + CONFIG.JumpMinHoldDuration
				transitionToState(session, "Jump")
			end
		end)
	)

	table.insert(
		session.Connections,
		humanoid.Died:Connect(function()
			cleanupSession(session)
		end)
	)

	table.insert(
		session.Connections,
		character.AncestryChanged:Connect(function(_, parent)
			if not parent then
				cleanupSession(session)
			end
		end)
	)
end

function LocomotionAnimationController.Start()
	if _started then
		return
	end
	_started = true

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end

	if localPlayer.Character then
		task.spawn(attachToCharacter, localPlayer.Character)
	end

	table.insert(
		_globalConnections,
		localPlayer.CharacterAdded:Connect(function(character: Model)
			task.spawn(attachToCharacter, character)
		end)
	)

	table.insert(
		_globalConnections,
		localPlayer.CharacterRemoving:Connect(function()
			cleanupSession(_activeSession)
		end)
	)

	table.insert(
		_globalConnections,
		RunService.Heartbeat:Connect(function()
			if _activeSession then
				stepSession(_activeSession)
			end
		end)
	)
end

function LocomotionAnimationController.Stop()
	_started = false
	cleanupSession(_activeSession)

	for _, conn in _globalConnections do
		conn:Disconnect()
	end
	table.clear(_globalConnections)
end

return LocomotionAnimationController
