--!strict

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot
export type VfxBroadcastPayload = CombatTypes.VfxBroadcastPayload

type JointEntry = {
	Joint: Instance, -- AnimationConstraint or Motor6D
	IsAnimationConstraint: boolean,
	BaseC0: CFrame?,
}

type JointRig = {
	Character: Model,
	Animator: Animator?,
	IsR15: boolean,
	RightShoulder: JointEntry?,
	RightElbow: JointEntry?,
	LeftShoulder: JointEntry?,
	LeftElbow: JointEntry?,
	TorsoJoint: JointEntry?, -- Waist (R15) or RootJoint (R6)
	Neck: JointEntry?,
	RightHip: JointEntry?,
	LeftHip: JointEntry?,
	RightKnee: JointEntry?,
	LeftKnee: JointEntry?,
}

type JointOffsets = {
	RightShoulder: CFrame,
	RightElbow: CFrame,
	LeftShoulder: CFrame,
	LeftElbow: CFrame,
	TorsoJoint: CFrame,
	Neck: CFrame,
}

type AnimAction = "None" | "LightningBolt" | "Shockwave" | "ShockGrenade" | "IonicVortex" | "KineticThrow" | "Thrusters" | "ThunderDrop" | "Grinding" | "AmpMelee1" | "AmpMelee2" | "AmpMelee3" | "Drain"

type PlayerAnimState = {
	AimWeight: number,
	DrainWeight: number,
	ThrustersWeight: number,
	StaggerWeight: number,
	Action: AnimAction,
	ActionStart: number,
	ActionDuration: number,
	DrainSourcePos: Vector3?,
	DrainTargetPart: BasePart?,
	IsStaggered: boolean,
	UsingCustomAnim: boolean?,
}

local CombatAnimationController = {}
local _resolvedAnimIds: { [string]: string } = {}
local _parkourTracks: { [Model]: { [string]: AnimationTrack } } = {}
local _activeParkourKey: { [Model]: string } = {}
local _lastJumpTrigger: { [Model]: number } = {}
local _lastGrindJumpTrigger: { [Model]: number } = {}
local _grindEnterEndAt: { [Model]: number } = {}
local _smoothClimbPitch: number = 0
local _smoothClimbYaw: number = 0
local _smoothGroundPitch: number = 0
local _smoothGroundYaw: number = 0
local _smoothHeadPitch: number = 0
local _smoothHeadYaw: number = 0

local PARKOUR_KEYS = {
	"LedgeHangIdle",
	"LedgeJumpCoil",
	"LedgeJumpUp",
	"LedgeShimmyLeft",
	"LedgeShimmyRight",
	"LedgeReachLeft",
	"LedgeReachRight",
	"LedgeAimLeft",
	"LedgeAimRight",
	"LedgeMantle",
	"RailSlideEnter",
	"RailSlideLoop",
	"RailSlideBoost",
	"RailSlideLeanLeft",
	"RailSlideLeanRight",
	"RailSlideJump",
}

local PARKOUR_LOOPED: { [string]: boolean } = {
	LedgeHangIdle = true,
	LedgeShimmyLeft = true,
	LedgeShimmyRight = true,
	LedgeReachLeft = true,
	LedgeReachRight = true,
	LedgeAimLeft = true,
	LedgeAimRight = true,
	LedgeJumpCoil = false,
	LedgeJumpUp = false,
	LedgeMantle = false,
	RailSlideEnter = false,
	RailSlideLoop = true,
	RailSlideBoost = true,
	RailSlideLeanLeft = true,
	RailSlideLeanRight = true,
	RailSlideJump = false,
}

local PARKOUR_FADE: { [string]: number } = {
	LedgeHangIdle = 0.11,
	LedgeShimmyLeft = 0.11,
	LedgeShimmyRight = 0.11,
	LedgeReachLeft = 0.12,
	LedgeReachRight = 0.12,
	LedgeAimLeft = 0.10,
	LedgeAimRight = 0.10,
	LedgeJumpCoil = 0.07,
	LedgeJumpUp = 0.06,
	LedgeMantle = 0.06,
	RailSlideEnter = 0.05,
	RailSlideLoop = 0.09,
	RailSlideBoost = 0.11,
	RailSlideLeanLeft = 0.13,
	RailSlideLeanRight = 0.13,
	RailSlideJump = 0.06,
}

local function registerCustomAnimations()
	local animConfig = CombatConfig.Animations
	local animsRoot = ReplicatedStorage.Combat:FindFirstChild("Animations")
	local ampFolder = if animsRoot then animsRoot:FindFirstChild("Amp") else nil
	local parkourFolder = if animsRoot then animsRoot:FindFirstChild("Parkour") else nil
	local railSlideFolder = if animsRoot then animsRoot:FindFirstChild("RailSlide") else nil

	local keys = {
		"AmpEquip",
		"AmpUnequip",
		"AmpDraw",
		"AmpSwing1",
		"AmpSwing2",
		"AmpSwing3",
		"LedgeHangIdle",
		"LedgeJumpCoil",
		"LedgeJumpUp",
		"LedgeShimmyLeft",
		"LedgeShimmyRight",
		"LedgeReachLeft",
		"LedgeReachRight",
		"LedgeAimLeft",
		"LedgeAimRight",
		"LedgeMantle",
		"RailSlideEnter",
		"RailSlideLoop",
		"RailSlideBoost",
		"RailSlideLeanLeft",
		"RailSlideLeanRight",
		"RailSlideJump",
	}
	for _, key in keys do
		local configuredId = (animConfig :: any)[key]
		if type(configuredId) == "string" and configuredId ~= "" then
			_resolvedAnimIds[key] = configuredId
		else
			local folder: Instance?
			if key == "AmpEquip" or key == "AmpUnequip" then
				folder = animsRoot
			elseif string.sub(key, 1, 5) == "Ledge" then
				folder = parkourFolder
			elseif string.sub(key, 1, 9) == "RailSlide" then
				folder = railSlideFolder
			else
				folder = ampFolder
			end
			local seq = if folder then folder:FindFirstChild(key) else nil
			if seq and seq:IsA("KeyframeSequence") then
				local ok, assetId = pcall(function()
					return KeyframeSequenceProvider:RegisterKeyframeSequence(seq)
				end)
				if ok and type(assetId) == "string" and assetId ~= "" then
					_resolvedAnimIds[key] = assetId
				end
			end
		end
	end
end

local function getOrLoadParkourTrack(character: Model, animator: Animator, key: string): AnimationTrack?
	local tracks = _parkourTracks[character]
	if not tracks then
		tracks = {}
		_parkourTracks[character] = tracks
		character.AncestryChanged:Connect(function(_, parent)
			if not parent then
				local map = _parkourTracks[character]
				if map then
					for _, t in map do
						t:Stop(0)
						t:Destroy()
					end
				end
				_parkourTracks[character] = nil
				_activeParkourKey[character] = nil
				_lastJumpTrigger[character] = nil
				_lastGrindJumpTrigger[character] = nil
				_grindEnterEndAt[character] = nil
			end
		end)
	end

	local existing = tracks[key]
	if existing then
		return existing
	end

	local animId = _resolvedAnimIds[key]
	if not animId or animId == "" then
		return nil
	end

	local anim = Instance.new("Animation")
	anim.Name = key
	anim.AnimationId = animId
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	anim:Destroy()
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = PARKOUR_LOOPED[key] == true
		tracks[key] = track
		return track
	end
	return nil
end

local function stopParkourTracks(character: Model, exceptKey: string?, fadeTime: number)
	local tracks = _parkourTracks[character]
	if not tracks then
		return
	end
	for key, track in tracks do
		if key ~= exceptKey and track.IsPlaying then
			track:Stop(fadeTime)
		end
	end
	if not exceptKey then
		_activeParkourKey[character] = nil
	end
end

local function playParkourTrack(character: Model, animator: Animator?, key: string): boolean
	if not animator then
		return false
	end
	local track = getOrLoadParkourTrack(character, animator, key)
	if not track then
		return false
	end
	local fade = PARKOUR_FADE[key] or 0.12
	if _activeParkourKey[character] ~= key or not track.IsPlaying then
		stopParkourTracks(character, key, fade)
		track:Play(fade)
		_activeParkourKey[character] = key
	end
	return true
end

local function playCustomAnimation(casterUserId: number, animKey: string, duration: number?): boolean
	local animId = _resolvedAnimIds[animKey]
	if not animId or animId == "" then
		return false
	end
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator then
		return false
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		anim.Name = animKey
		if duration then
			track.Looped = false
			track.Ended:Once(function()
				track:Destroy()
				anim:Destroy()
			end)
		else
			anim:Destroy()
		end
		track.Priority = Enum.AnimationPriority.Action
		local speed = if duration and duration > 0 and track.Length > 0 then track.Length / duration else 1
		track:Play(if string.sub(animKey, 1, 8) == "AmpSwing" then CombatConfig.ElectricVfx.ComboFade else 0.06, 1, speed)
		return true
	end
	anim:Destroy()
	return false
end

local MAX_PITCH_RAD = math.rad(45)
local AIM_BLEND_SPEED = 20
local DRAIN_BLEND_SPEED = 13
local THRUSTERS_BLEND_SPEED = 14
local STAGGER_BLEND_SPEED = 16
local BOLT_ANIM_DURATION = 0.16
local SHOCKWAVE_ANIM_DURATION = 0.26
local GRENADE_ANIM_DURATION = 0.24
local VORTEX_ANIM_DURATION = 0.50
local KINETIC_THROW_DURATION = 0.22
local MELEE_DURATIONS: { [number]: number } = {
	[1] = 0.26,
	[2] = 0.28,
	[3] = 0.38,
}

local _jointCache: { [Model]: JointRig } = {}
local _animStates: { [number]: PlayerAnimState } = {}
local _connections: { RBXScriptConnection } = {}

local function getOrCreateState(userId: number): PlayerAnimState
	local existing = _animStates[userId]
	if existing then
		return existing
	end

	local created: PlayerAnimState = {
		AimWeight = 0,
		DrainWeight = 0,
		ThrustersWeight = 0,
		StaggerWeight = 0,
		Action = "None",
		ActionStart = 0,
		ActionDuration = 0,
		DrainSourcePos = nil,
		DrainTargetPart = nil,
		IsStaggered = false,
	}
	_animStates[userId] = created
	return created
end

local function makeJointEntry(parent: Instance?, name: string): JointEntry?
	if not parent then
		return nil
	end
	local inst = parent:FindFirstChild(name)
	if not inst then
		return nil
	end

	if inst:IsA("AnimationConstraint") then
		return {
			Joint = inst,
			IsAnimationConstraint = true,
			BaseC0 = nil,
		}
	elseif inst:IsA("Motor6D") then
		return {
			Joint = inst,
			IsAnimationConstraint = false,
			BaseC0 = inst.C0,
		}
	end

	return nil
end

local function restoreEntry(entry: JointEntry?)
	if not entry or not entry.Joint.Parent then
		return
	end
	if not entry.IsAnimationConstraint and entry.BaseC0 then
		(entry.Joint :: Motor6D).C0 = entry.BaseC0
	end
end

local function restoreRig(rig: JointRig)
	restoreEntry(rig.RightShoulder)
	restoreEntry(rig.RightElbow)
	restoreEntry(rig.LeftShoulder)
	restoreEntry(rig.LeftElbow)
	restoreEntry(rig.TorsoJoint)
	restoreEntry(rig.Neck)
	restoreEntry(rig.RightHip)
	restoreEntry(rig.LeftHip)
	restoreEntry(rig.RightKnee)
	restoreEntry(rig.LeftKnee)
end

local function getJointRig(character: Model): JointRig?
	local cached = _jointCache[character]
	if cached then
		return cached
	end

	local upperTorso = character:FindFirstChild("UpperTorso")
	local torso = character:FindFirstChild("Torso")
	local isR15 = upperTorso ~= nil
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil

	local rig: JointRig
	if isR15 then
		local rightUpperArm = character:FindFirstChild("RightUpperArm")
		local rightLowerArm = character:FindFirstChild("RightLowerArm")
		local leftUpperArm = character:FindFirstChild("LeftUpperArm")
		local leftLowerArm = character:FindFirstChild("LeftLowerArm")
		local rightUpperLeg = character:FindFirstChild("RightUpperLeg")
		local leftUpperLeg = character:FindFirstChild("LeftUpperLeg")
		local rightLowerLeg = character:FindFirstChild("RightLowerLeg")
		local leftLowerLeg = character:FindFirstChild("LeftLowerLeg")
		local head = character:FindFirstChild("Head")

		rig = {
			Character = character,
			Animator = animator,
			IsR15 = true,
			RightShoulder = makeJointEntry(rightUpperArm, "RightShoulder"),
			RightElbow = makeJointEntry(rightLowerArm, "RightElbow"),
			LeftShoulder = makeJointEntry(leftUpperArm, "LeftShoulder"),
			LeftElbow = makeJointEntry(leftLowerArm, "LeftElbow"),
			TorsoJoint = makeJointEntry(upperTorso, "Waist"),
			Neck = makeJointEntry(head, "Neck"),
			RightHip = makeJointEntry(rightUpperLeg, "RightHip"),
			LeftHip = makeJointEntry(leftUpperLeg, "LeftHip"),
			RightKnee = makeJointEntry(rightLowerLeg, "RightKnee"),
			LeftKnee = makeJointEntry(leftLowerLeg, "LeftKnee"),
		}
	elseif torso then
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		rig = {
			Character = character,
			Animator = animator,
			IsR15 = false,
			RightShoulder = makeJointEntry(torso, "Right Shoulder"),
			RightElbow = nil,
			LeftShoulder = makeJointEntry(torso, "Left Shoulder"),
			LeftElbow = nil,
			TorsoJoint = makeJointEntry(rootPart, "RootJoint"),
			Neck = makeJointEntry(torso, "Neck"),
			RightHip = makeJointEntry(torso, "Right Hip"),
			LeftHip = makeJointEntry(torso, "Left Hip"),
			RightKnee = nil,
			LeftKnee = nil,
		}
	else
		return nil
	end

	_jointCache[character] = rig

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			restoreRig(rig)
			_jointCache[character] = nil
		end
	end)

	return rig
end

local function newIdentityOffsets(): JointOffsets
	return {
		RightShoulder = CFrame.identity,
		RightElbow = CFrame.identity,
		LeftShoulder = CFrame.identity,
		LeftElbow = CFrame.identity,
		TorsoJoint = CFrame.identity,
		Neck = CFrame.identity,
	}
end

local function blendInto(current: CFrame, offset: CFrame, weight: number): CFrame
	if weight <= 1e-3 then
		return current
	end
	return current * CFrame.identity:Lerp(offset, math.clamp(weight, 0, 1))
end

local function applyEntryOffset(entry: JointEntry?, offset: CFrame, isThrottled: boolean)
	if not entry or not entry.Joint.Parent then
		return
	end

	if entry.IsAnimationConstraint then
		if isThrottled then
			return
		end
		if offset ~= CFrame.identity then
			local constraint = entry.Joint :: AnimationConstraint
			constraint.Transform = offset * constraint.Transform
		end
	elseif entry.BaseC0 then
		(entry.Joint :: Motor6D).C0 = entry.BaseC0 * offset
	end
end

local function applyEntryAbsolute(entry: JointEntry?, targetTransform: CFrame, weight: number, isThrottled: boolean)
	if not entry or not entry.Joint.Parent or weight <= 1e-3 then
		return
	end

	local w = math.clamp(weight, 0, 1)
	if entry.IsAnimationConstraint then
		if isThrottled then
			return
		end
		local constraint = entry.Joint :: AnimationConstraint
		constraint.Transform = constraint.Transform:Lerp(targetTransform, w)
	elseif entry.BaseC0 then
		local motor = entry.Joint :: Motor6D
		motor.Transform = motor.Transform:Lerp(CFrame.identity, w)
		motor.C0 = entry.BaseC0 * CFrame.identity:Lerp(targetTransform, w)
	end
end

local function applyAbsoluteThrustersToRig(rig: JointRig, weight: number)
	local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled
	if rig.IsR15 then
		applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(-12), 0, math.rad(14)), weight, isThrottled)
		applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(-12), 0, math.rad(-14)), weight, isThrottled)
		applyEntryAbsolute(rig.RightElbow, CFrame.identity, weight, isThrottled)
		applyEntryAbsolute(rig.LeftElbow, CFrame.identity, weight, isThrottled)
		applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(-8), 0, 0), weight, isThrottled)
		applyEntryAbsolute(rig.Neck, CFrame.Angles(math.rad(8), 0, 0), weight, isThrottled)
	else
		applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(-25), 0, math.rad(-18)), weight, isThrottled)
		applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(25), 0, math.rad(18)), weight, isThrottled)
		applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(-10), 0, 0), weight, isThrottled)
		applyEntryAbsolute(rig.Neck, CFrame.Angles(math.rad(10), 0, 0), weight, isThrottled)
	end
end

local function applyAbsolutePoleRidePose(rig: JointRig, now: number)
	local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled
	local tremor = math.sin(now * 46) * math.rad(3.5)
	if rig.IsR15 then
		-- Matches reference pole2.png: right arm reaching high up the conduit, left arm braced out wide, left knee tucked up
		applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(148) + tremor, 0, math.rad(14)), 1, isThrottled)
		applyEntryAbsolute(rig.RightElbow, CFrame.Angles(math.rad(22), 0, 0), 1, isThrottled)
		applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(96) - tremor, 0, math.rad(-32)), 1, isThrottled)
		applyEntryAbsolute(rig.LeftElbow, CFrame.Angles(math.rad(38), 0, 0), 1, isThrottled)
		applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(10), math.rad(-10), 0), 1, isThrottled)
		applyEntryAbsolute(rig.Neck, CFrame.Angles(math.rad(-14), 0, 0), 1, isThrottled)
		applyEntryAbsolute(rig.LeftHip, CFrame.Angles(math.rad(54), 0, math.rad(-8)), 1, isThrottled)
		applyEntryAbsolute(rig.LeftKnee, CFrame.Angles(math.rad(-76), 0, 0), 1, isThrottled)
		applyEntryAbsolute(rig.RightHip, CFrame.Angles(math.rad(-14), 0, math.rad(6)), 1, isThrottled)
		applyEntryAbsolute(rig.RightKnee, CFrame.Angles(math.rad(-12), 0, 0), 1, isThrottled)
	else
		applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(0, 0, math.rad(148)), 1, isThrottled)
		applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(0, 0, math.rad(-96)), 1, isThrottled)
		applyEntryAbsolute(rig.LeftHip, CFrame.Angles(0, 0, math.rad(42)), 1, isThrottled)
		applyEntryAbsolute(rig.RightHip, CFrame.Angles(0, 0, math.rad(-14)), 1, isThrottled)
	end
end

local function applyAbsoluteLedgePose(rig: JointRig, isMantling: boolean, isWindingUp: boolean)
	local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled
	if rig.IsR15 then
		if isMantling then
			applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(65), 0, math.rad(16)), 1, isThrottled)
			applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(65), 0, math.rad(-16)), 1, isThrottled)
			applyEntryAbsolute(rig.RightElbow, CFrame.Angles(math.rad(45), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.LeftElbow, CFrame.Angles(math.rad(45), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(-22), 0, 0), 1, isThrottled)
			restoreEntry(rig.RightHip)
			restoreEntry(rig.LeftHip)
			restoreEntry(rig.RightKnee)
			restoreEntry(rig.LeftKnee)
		elseif isWindingUp then
			-- Weighty crouch-pull coil: arms pull tight down, torso crunches, knees tuck up
			applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(124), 0, math.rad(20)), 1, isThrottled)
			applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(124), 0, math.rad(-20)), 1, isThrottled)
			applyEntryAbsolute(rig.RightElbow, CFrame.Angles(math.rad(76), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.LeftElbow, CFrame.Angles(math.rad(76), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(-24), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.RightHip, CFrame.Angles(math.rad(52), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.LeftHip, CFrame.Angles(math.rad(52), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.RightKnee, CFrame.Angles(math.rad(-74), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.LeftKnee, CFrame.Angles(math.rad(-74), 0, 0), 1, isThrottled)
		else
			applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(165), 0, math.rad(12)), 1, isThrottled)
			applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(math.rad(165), 0, math.rad(-12)), 1, isThrottled)
			applyEntryAbsolute(rig.RightElbow, CFrame.Angles(math.rad(16), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.LeftElbow, CFrame.Angles(math.rad(16), 0, 0), 1, isThrottled)
			applyEntryAbsolute(rig.TorsoJoint, CFrame.Angles(math.rad(-6), 0, 0), 1, isThrottled)
			restoreEntry(rig.RightHip)
			restoreEntry(rig.LeftHip)
			restoreEntry(rig.RightKnee)
			restoreEntry(rig.LeftKnee)
		end
	else
		local armAngle = if isMantling then 65 elseif isWindingUp then 120 else 165
		applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(0, 0, math.rad(armAngle)), 1, isThrottled)
		applyEntryAbsolute(rig.LeftShoulder, CFrame.Angles(0, 0, math.rad(-armAngle)), 1, isThrottled)
		if isWindingUp then
			applyEntryAbsolute(rig.RightHip, CFrame.Angles(0, 0, math.rad(-38)), 1, isThrottled)
			applyEntryAbsolute(rig.LeftHip, CFrame.Angles(0, 0, math.rad(38)), 1, isThrottled)
		else
			restoreEntry(rig.RightHip)
			restoreEntry(rig.LeftHip)
		end
	end
end

local function applyOffsetsToRig(rig: JointRig, offsets: JointOffsets)
	local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled
	applyEntryOffset(rig.RightShoulder, offsets.RightShoulder, isThrottled)
	applyEntryOffset(rig.RightElbow, offsets.RightElbow, isThrottled)
	applyEntryOffset(rig.LeftShoulder, offsets.LeftShoulder, isThrottled)
	applyEntryOffset(rig.LeftElbow, offsets.LeftElbow, isThrottled)
	applyEntryOffset(rig.TorsoJoint, offsets.TorsoJoint, isThrottled)
	applyEntryOffset(rig.Neck, offsets.Neck, isThrottled)
end

local function getCameraPitch(): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local y = math.clamp(camera.CFrame.LookVector.Y, -1, 1)
	return math.clamp(math.asin(y), -math.rad(70), math.rad(70))
end

local function computeReticleAimPoint(character: Model): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local center = camera.ViewportSize * 0.5
	local unitRay = camera:ViewportPointToRay(center.X, center.Y)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { character }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local hit = workspace:Raycast(unitRay.Origin, unitRay.Direction * 180, rp)
	if hit and hit.Distance >= 6 then
		return hit.Position
	end
	return unitRay.Origin + unitRay.Direction * 120
end

local function predictUpperTorsoWorldCFrame(rig: JointRig): CFrame?
	local entry = rig.TorsoJoint
	if entry and entry.Joint.Parent then
		if entry.IsAnimationConstraint then
			local c = entry.Joint :: AnimationConstraint
			if c.Attachment0 and c.Attachment1 then
				return c.Attachment0.WorldCFrame * c.Transform * c.Attachment1.CFrame:Inverse()
			end
		else
			local m = entry.Joint :: Motor6D
			if m.Part0 then
				return m.Part0.CFrame * m.C0 * m.Transform * m.C1:Inverse()
			end
		end
	end
	local ut = rig.Character:FindFirstChild("UpperTorso")
	return if ut and ut:IsA("BasePart") then ut.CFrame else nil
end

local function solveArmToAimPoint(
	rig: JointRig,
	useLeftArm: boolean,
	aimPoint: Vector3,
	weight: number,
	recoilPitch: number,
	recoilElbow: number,
	isThrottled: boolean
)
	if not rig.IsR15 or weight <= 1e-3 then
		return
	end
	local shoulder = if useLeftArm then rig.LeftShoulder else rig.RightShoulder
	local elbow = if useLeftArm then rig.LeftElbow else rig.RightElbow
	if not shoulder or not shoulder.Joint.Parent then
		return
	end

	local upperTorsoCf = predictUpperTorsoWorldCFrame(rig)
	local att0WorldCf: CFrame? = nil
	if shoulder.IsAnimationConstraint then
		local c = shoulder.Joint :: AnimationConstraint
		if c.Attachment0 then
			att0WorldCf = if upperTorsoCf then (upperTorsoCf * c.Attachment0.CFrame) else c.Attachment0.WorldCFrame
		end
	else
		local m = shoulder.Joint :: Motor6D
		if shoulder.BaseC0 then
			att0WorldCf = if upperTorsoCf
				then (upperTorsoCf * shoulder.BaseC0)
				elseif m.Part0 then (m.Part0.CFrame * shoulder.BaseC0)
				else nil
		end
	end

	if not att0WorldCf then
		return
	end

	local toAim = aimPoint - att0WorldCf.Position
	if toAim.Magnitude < 0.5 then
		return
	end

	-- R15 upper arm bone runs along -Y in Attachment1 local space; elbow bends around +X
	local dirLocal = att0WorldCf:VectorToObjectSpace(toAim.Unit).Unit
	local yAxis = -dirLocal
	local refUp = att0WorldCf:VectorToObjectSpace(Vector3.yAxis)
	local xAxisRaw = refUp:Cross(yAxis)
	local xAxis = if xAxisRaw.Magnitude > 1e-3 then xAxisRaw.Unit else Vector3.xAxis
	local zAxis = xAxis:Cross(yAxis).Unit

	local targetShoulder = CFrame.fromMatrix(Vector3.zero, xAxis, yAxis, zAxis)
		* CFrame.Angles(recoilPitch, 0, 0)
	applyEntryAbsolute(shoulder, targetShoulder, weight, isThrottled)
	applyEntryAbsolute(elbow, CFrame.Angles(math.rad(6) + recoilElbow, 0, 0), weight, isThrottled)
end

local function solveHeadToAimPoint(
	rig: JointRig,
	aimPoint: Vector3,
	weight: number,
	isThrottled: boolean
)
	if not rig.IsR15 or weight <= 1e-3 then
		return
	end
	local neck = rig.Neck
	if not neck or not neck.Joint.Parent then
		return
	end

	local upperTorsoCf = predictUpperTorsoWorldCFrame(rig)
	local att0WorldCf: CFrame? = nil
	if neck.IsAnimationConstraint then
		local c = neck.Joint :: AnimationConstraint
		if c.Attachment0 then
			att0WorldCf = if upperTorsoCf then (upperTorsoCf * c.Attachment0.CFrame) else c.Attachment0.WorldCFrame
		end
	else
		local m = neck.Joint :: Motor6D
		if neck.BaseC0 then
			att0WorldCf = if upperTorsoCf
				then (upperTorsoCf * neck.BaseC0)
				elseif m.Part0 then (m.Part0.CFrame * neck.BaseC0)
				else nil
		end
	end

	if not att0WorldCf then
		return
	end

	local toAim = aimPoint - att0WorldCf.Position
	if toAim.Magnitude < 0.5 then
		return
	end

	local dirLocal = att0WorldCf:VectorToObjectSpace(toAim.Unit).Unit
	local yaw = math.clamp(math.atan2(-dirLocal.X, -dirLocal.Z), -math.rad(65), math.rad(65))
	local pitch = math.clamp(math.asin(math.clamp(dirLocal.Y, -0.95, 0.95)), -math.rad(45), math.rad(45))
	local targetNeck = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	applyEntryAbsolute(neck, targetNeck, weight, isThrottled)
end

local function accumulateAimStance(rig: JointRig, offsets: JointOffsets, weight: number, pitch: number)
	if weight <= 1e-3 then
		return
	end

	if rig.IsR15 then
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(88) + pitch, math.rad(-10), math.rad(8)), weight)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(14), 0, 0), weight)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-32), 0, math.rad(-22)), weight)
		offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(28), 0, 0), weight)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(5), math.rad(22), 0), weight)
		offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(pitch * 0.35, math.rad(-20), 0), weight)
	else
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(88) + pitch), weight)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(0, 0, math.rad(28)), weight)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(0, 0, math.rad(-22)), weight)
		offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(0, 0, math.rad(20)), weight)
	end
end

local function accumulateLightningRecoil(rig: JointRig, offsets: JointOffsets, progress: number, pitch: number, aimWeight: number)
	local punch: number
	local recoil: number
	if progress < 0.35 then
		punch = math.sin((progress / 0.35) * (math.pi * 0.5))
		recoil = 0
	else
		local t = (progress - 0.35) / 0.65
		punch = 1 - t
		recoil = math.sin(t * math.pi)
	end

	local armBlend = math.clamp(math.max(1 - aimWeight, 0.45) * (1 - progress * 0.35) + punch, 0, 1)
	if rig.IsR15 then
		local raise = (1 - aimWeight) * (math.rad(88) + pitch)
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(raise + math.rad(28) * punch + math.rad(16) * recoil, math.rad(-12) * punch, 0),
			armBlend
		)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(-18) * recoil, 0, 0), recoil)
		offsets.TorsoJoint = blendInto(
			offsets.TorsoJoint,
			CFrame.Angles(math.rad(-14) * recoil, math.rad(24) * punch, 0),
			math.clamp(punch + recoil, 0, 1)
		)
	else
		local raise = (1 - aimWeight) * (math.rad(88) + pitch)
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(0, 0, raise + math.rad(30) * punch + math.rad(18) * recoil),
			1
		)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-12) * recoil, 0, math.rad(-20) * punch), 1)
	end
end

local function accumulateAmpSwing(rig: JointRig, offsets: JointOffsets, step: number, progress: number)
	local swingAlpha: number
	local env: number
	if progress < 0.35 then
		swingAlpha = progress / 0.35
		env = 1
	elseif progress < 0.65 then
		swingAlpha = 1
		env = 1
	else
		swingAlpha = 1
		env = 1 - ((progress - 0.65) / 0.35)
	end

	if step == 1 then
		local armX = math.rad(78)
		local armY = math.rad(-62) + math.rad(140) * swingAlpha
		local torsoY = math.rad(34) - math.rad(68) * swingAlpha
		if rig.IsR15 then
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(armX, armY, math.rad(26)), env)
			offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(32), 0, 0), env)
			offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-28), 0, math.rad(-26)), env)
			offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(24), 0, 0), env)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(10), torsoY, 0), env)
		else
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-42) + math.rad(96) * swingAlpha, 0, math.rad(88)), env)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(0, 0, -torsoY), env)
		end
	elseif step == 2 then
		local armX = math.rad(80)
		local armY = math.rad(74) - math.rad(140) * swingAlpha
		local torsoY = math.rad(-34) + math.rad(72) * swingAlpha
		if rig.IsR15 then
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(armX, armY, math.rad(-24)), env)
			offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(26), 0, 0), env)
			offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-34), 0, math.rad(-30)), env)
			offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(24), 0, 0), env)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(12), torsoY, 0), env)
		else
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(56) - math.rad(102) * swingAlpha, 0, math.rad(88)), env)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(0, 0, -torsoY), env)
		end
	else
		local slamAlpha = if progress < 0.25
			then 0
			elseif progress < 0.50 then (progress - 0.25) / 0.25
			else 1
		local holdEnv = if progress < 0.72 then 1 else 1 - ((progress - 0.72) / 0.28)
		local armX = math.rad(162) - math.rad(140) * slamAlpha
		local torsoX = math.rad(-20) + math.rad(52) * slamAlpha
		if rig.IsR15 then
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(armX, math.rad(10), math.rad(14)), holdEnv)
			offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(20), 0, 0), holdEnv)
			offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(46) - math.rad(82) * slamAlpha, 0, math.rad(-24)), holdEnv)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(torsoX, math.rad(-16) * slamAlpha, 0), holdEnv)
		else
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, armX), holdEnv)
			offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(torsoX, 0, 0), holdEnv)
		end
	end
end

local function accumulateDrainPose(rig: JointRig, offsets: JointOffsets, state: PlayerAnimState, now: number, weight: number)
	if weight <= 1e-3 then
		return
	end

	local tremorA = math.sin(now * 46) * math.rad(4.2)
	local tremorB = math.cos(now * 53) * math.rad(3.6)
	local pitchOffset = 0

	local sourcePos = if state.DrainTargetPart and state.DrainTargetPart.Parent
		then state.DrainTargetPart.Position
		else state.DrainSourcePos
	local root = rig.Character:FindFirstChild("HumanoidRootPart")
	if sourcePos and root and root:IsA("BasePart") then
		local delta = sourcePos - root.Position
		if delta.Magnitude > 1e-2 then
			pitchOffset = math.clamp(math.asin(math.clamp(delta.Unit.Y, -1, 1)), -MAX_PITCH_RAD, MAX_PITCH_RAD)
		end
	end

	if rig.IsR15 then
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(math.rad(86) + pitchOffset + tremorA, math.rad(-16) + tremorB * 0.5, math.rad(34) + tremorB),
			weight
		)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(12), 0, 0), weight)
		offsets.LeftShoulder = blendInto(
			offsets.LeftShoulder,
			CFrame.Angles(math.rad(-22) - tremorA, math.rad(20), math.rad(-72) - tremorB),
			weight
		)
		offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(18), 0, 0), weight)
		offsets.TorsoJoint = blendInto(
			offsets.TorsoJoint,
			CFrame.Angles(math.rad(18) + tremorA * 0.35, math.rad(22), tremorB * 0.35),
			weight
		)
		offsets.Neck = blendInto(
			offsets.Neck,
			CFrame.Angles(math.rad(-10) + pitchOffset * 0.4, math.rad(-18), -tremorB * 0.25),
			weight
		)
	else
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(math.rad(22) + tremorB, 0, math.rad(86) + pitchOffset + tremorA),
			weight
		)
		offsets.LeftShoulder = blendInto(
			offsets.LeftShoulder,
			CFrame.Angles(math.rad(-62) - tremorB, math.rad(24), math.rad(-24) - tremorA),
			weight
		)
		offsets.TorsoJoint = blendInto(
			offsets.TorsoJoint,
			CFrame.Angles(math.rad(16) + tremorA * 0.3, 0, math.rad(-18)),
			weight
		)
		offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(math.rad(-8), 0, math.rad(18)), weight)
	end
end

local function accumulateStaggerFlinch(rig: JointRig, offsets: JointOffsets, weight: number, now: number)
	if weight <= 1e-3 then
		return
	end
	local shake = math.sin(now * 32) * math.rad(4.5)
	if rig.IsR15 then
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-24), shake, 0), weight)
		offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(math.rad(-18), -shake, 0), weight)
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-20), 0, math.rad(32)), weight)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-20), 0, math.rad(-32)), weight)
	else
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-20), 0, shake), weight)
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(-28)), weight)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(0, 0, math.rad(28)), weight)
	end
end

local function accumulateShockwavePose(rig: JointRig, offsets: JointOffsets, progress: number)
	local shoveWeight = if progress < 0.25
		then progress / 0.25
		elseif progress < 0.65 then 1
		else 1 - ((progress - 0.65) / 0.35)
	shoveWeight = math.clamp(shoveWeight, 0, 1)

	local recoilKick = if progress > 0.25 then math.sin(((progress - 0.25) / 0.75) * math.pi) else 0

	if rig.IsR15 then
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(math.rad(92 + recoilKick * 10), math.rad(10), math.rad(-14)),
			shoveWeight
		)
		offsets.LeftShoulder = blendInto(
			offsets.LeftShoulder,
			CFrame.Angles(math.rad(92 + recoilKick * 10), math.rad(-10), math.rad(14)),
			shoveWeight
		)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(8), 0, 0), shoveWeight)
		offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(8), 0, 0), shoveWeight)
		offsets.TorsoJoint = blendInto(
			offsets.TorsoJoint,
			CFrame.Angles(math.rad(-14 + recoilKick * 18), 0, 0),
			shoveWeight
		)
	else
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(0, 0, math.rad(92 + recoilKick * 10)),
			shoveWeight
		)
		offsets.LeftShoulder = blendInto(
			offsets.LeftShoulder,
			CFrame.Angles(0, 0, math.rad(-92 - recoilKick * 10)),
			shoveWeight
		)
		offsets.TorsoJoint = blendInto(
			offsets.TorsoJoint,
			CFrame.Angles(math.rad(12 - recoilKick * 16), 0, 0),
			shoveWeight
		)
	end
end

local function accumulateThrustersPose(rig: JointRig, offsets: JointOffsets)
	if rig.IsR15 then
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-35), 0, math.rad(34)), 1)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-35), 0, math.rad(-34)), 1)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-10), 0, 0), 1)
	else
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-35), 0, math.rad(-24)), 1)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(35), 0, math.rad(24)), 1)
	end
end

local function accumulateThunderDropPose(rig: JointRig, offsets: JointOffsets)
	if rig.IsR15 then
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(135), 0, math.rad(-16)), 1)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(55), 0, math.rad(28)), 1)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-26), 0, 0), 1)
	else
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(135)), 1)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(0, 0, math.rad(-55)), 1)
	end
end

local function accumulateGrenadeThrowPose(rig: JointRig, offsets: JointOffsets, progress: number)
	local swing = math.sin(progress * math.pi)
	local follow = math.clamp((progress - 0.3) / 0.7, 0, 1)
	if rig.IsR15 then
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(math.rad(-25 + follow * 135), math.rad(-18 + follow * 30), math.rad(16)),
			swing
		)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(25 - follow * 20), 0, 0), swing)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-6), math.rad(-18 + follow * 36), 0), swing)
	else
		offsets.RightShoulder = blendInto(
			offsets.RightShoulder,
			CFrame.Angles(0, math.rad(-14 + follow * 28), math.rad(-25 + follow * 135)),
			swing
		)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(0, 0, math.rad(-16 + follow * 32)), swing)
	end
end

local function accumulateGrindingPose(rig: JointRig, offsets: JointOffsets, isAiming: boolean)
	if rig.IsR15 then
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-10), 0, math.rad(-58)), 1)
		offsets.LeftElbow = blendInto(offsets.LeftElbow, CFrame.Angles(math.rad(14), 0, 0), 1)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-14), math.rad(18), 0), 1)
		if not isAiming then
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-10), 0, math.rad(58)), 1)
			offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(14), 0, 0), 1)
		end
	else
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(52), 0, math.rad(10)), 1)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-12), 0, math.rad(16)), 1)
		if not isAiming then
			offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(-52), 0, math.rad(-10)), 1)
		end
	end
end

local function accumulateIonicVortexPose(rig: JointRig, offsets: JointOffsets, progress: number)
	local w = math.sin(progress * math.pi)
	local release = math.clamp((progress - 0.45) / 0.55, 0, 1)
	if rig.IsR15 then
		local pitch = 155 - release * 65
		local flare = 38 - release * 24
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(pitch), 0, math.rad(flare)), w)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(pitch), 0, math.rad(-flare)), w)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(14 - release * 30), 0, 0), w)
	else
		local pitch = 155 - release * 65
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(pitch)), w)
		offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(0, 0, math.rad(-pitch)), w)
	end
end

local function accumulateKineticHoldPose(rig: JointRig, offsets: JointOffsets)
	if rig.IsR15 then
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(88), math.rad(12), math.rad(-8)), 1)
		offsets.RightElbow = blendInto(offsets.RightElbow, CFrame.Angles(math.rad(14), 0, 0), 1)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(0, math.rad(-14), 0), 1)
	else
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(88)), 1)
	end
end

local function accumulateKineticThrowPose(rig: JointRig, offsets: JointOffsets, progress: number)
	local w = math.sin(progress * math.pi)
	if rig.IsR15 then
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(108), math.rad(18), math.rad(-12)), w)
		offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-12), math.rad(22), 0), w)
	else
		offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(108)), w)
	end
end

local function onVfxBroadcast(payload: VfxBroadcastPayload)
	if payload.CasterUserId <= 0 then
		return
	end

	if payload.ActionId == "AmpEquip" or payload.ActionId == "AmpUnequip" then
		playCustomAnimation(payload.CasterUserId, payload.ActionId, payload.Duration)
		return
	end
	local state = getOrCreateState(payload.CasterUserId)
	local now = os.clock()

	if payload.ActionId == "LightningBolt" then
		local localPlayer = Players.LocalPlayer
		if localPlayer and payload.CasterUserId == localPlayer.UserId then
			return
		end
		state.Action = "LightningBolt"
		state.ActionStart = now
		state.ActionDuration = BOLT_ANIM_DURATION
	elseif payload.ActionId == "Shockwave" then
		state.Action = "Shockwave"
		state.ActionStart = now
		state.ActionDuration = SHOCKWAVE_ANIM_DURATION
	elseif payload.ActionId == "ShockGrenadeThrow" then
		state.Action = "ShockGrenade"
		state.ActionStart = now
		state.ActionDuration = GRENADE_ANIM_DURATION
	elseif payload.ActionId == "IonicVortexStart" then
		state.Action = "IonicVortex"
		state.ActionStart = now
		state.ActionDuration = VORTEX_ANIM_DURATION
	elseif payload.ActionId == "KineticThrow" then
		state.Action = "KineticThrow"
		state.ActionStart = now
		state.ActionDuration = KINETIC_THROW_DURATION
	elseif payload.ActionId == "ThrustersStart" then
		state.Action = "Thrusters"
		state.ActionStart = now
		state.ActionDuration = math.huge
	elseif payload.ActionId == "ThrustersStop" then
		if state.Action == "Thrusters" then
			state.Action = "None"
		end
	elseif payload.ActionId == "ThunderDropStart" then
		state.Action = "ThunderDrop"
		state.ActionStart = now
		state.ActionDuration = math.huge
	elseif payload.ActionId == "ThunderDropImpact" then
		if state.Action == "ThunderDrop" then
			state.Action = "None"
		end
	elseif payload.ActionId == "GrindStart" then
		state.Action = "Grinding"
		state.ActionStart = now
		state.ActionDuration = math.huge
	elseif payload.ActionId == "GrindStop" then
		if state.Action == "Grinding" then
			state.Action = "None"
		end
	elseif payload.ActionId == "AmpMelee" then
		local step = math.clamp(payload.ComboStep or 1, 1, 3)
		state.Action = (if step == 1 then "AmpMelee1" elseif step == 2 then "AmpMelee2" else "AmpMelee3") :: AnimAction
		state.ActionStart = now
		state.ActionDuration = MELEE_DURATIONS[step] or 0.28
		local animKey = "AmpSwing" .. tostring(step)
		state.UsingCustomAnim = playCustomAnimation(payload.CasterUserId, animKey, state.ActionDuration)
	elseif payload.ActionId == "DrainStart" then
		state.Action = "Drain"
		state.ActionStart = now
		state.ActionDuration = math.huge
		state.DrainSourcePos = payload.SourcePosition
		state.DrainTargetPart = payload.TargetPart
	elseif payload.ActionId == "DrainStop" then
		if state.Action == "Drain" then
			state.Action = "None"
		end
	end
end

local function onStateSync(snapshot: CombatStateSnapshot)
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end

	local state = getOrCreateState(localPlayer.UserId)
	state.IsStaggered = snapshot.ActionState == "Staggered"
	if snapshot.ActionState ~= "Draining" and state.Action == "Drain" then
		state.Action = "None"
	end
end

local function onPreSimulation(dt: number)
	local now = os.clock()
	local localPlayer = Players.LocalPlayer
	local localPitch = getCameraPitch()

	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end

		local rig = getJointRig(character)
		if not rig then
			continue
		end

		local state = getOrCreateState(player.UserId)
		local isLocal = player == localPlayer

		local targetAim = if isLocal and localPlayer and localPlayer:GetAttribute("IsAiming") == true then 1 else 0
		state.AimWeight = state.AimWeight + (targetAim - state.AimWeight) * (1 - math.exp(-AIM_BLEND_SPEED * dt))
		if state.AimWeight < 0.005 then
			state.AimWeight = 0
		end

		local targetDrain = if state.Action == "Drain" then 1 else 0
		state.DrainWeight = state.DrainWeight
			+ (targetDrain - state.DrainWeight) * (1 - math.exp(-DRAIN_BLEND_SPEED * dt))
		if state.DrainWeight < 0.005 then
			state.DrainWeight = 0
		end

		if state.Action ~= "Drain" and state.DrainWeight == 0 then
			state.DrainSourcePos = nil
			state.DrainTargetPart = nil
		end

		local targetThrusters = if state.Action == "Thrusters" then 1 else 0
		state.ThrustersWeight = state.ThrustersWeight
			+ (targetThrusters - state.ThrustersWeight) * (1 - math.exp(-THRUSTERS_BLEND_SPEED * dt))
		if state.ThrustersWeight < 0.005 then
			state.ThrustersWeight = 0
		end

		local targetStagger = if state.IsStaggered then 1 else 0
		state.StaggerWeight = state.StaggerWeight
			+ (targetStagger - state.StaggerWeight) * (1 - math.exp(-STAGGER_BLEND_SPEED * dt))
		if state.StaggerWeight < 0.005 then
			state.StaggerWeight = 0
		end

		if state.Action ~= "None" and state.Action ~= "Drain" and state.Action ~= "Thrusters" and state.Action ~= "ThunderDrop" and state.Action ~= "Grinding" then
			if (now - state.ActionStart) >= state.ActionDuration then
				state.Action = "None"
			end
		end

		if isLocal and localPlayer and localPlayer:GetAttribute("IsPoleRiding") == true then
			stopParkourTracks(character, nil, 0.08)
			applyAbsolutePoleRidePose(rig, now)
			if character:GetAttribute("CombatAnimPose") ~= "PoleRide" then
				character:SetAttribute("CombatAnimPose", "PoleRide")
			end
			continue
		end

		if isLocal and localPlayer and localPlayer:GetAttribute("IsGrinding") == true then
			if not _grindEnterEndAt[character] then
				-- Begin crossfading out of 0.200s RailSlideEnter right before end so deeper crouch blends cleanly with zero pop
				_grindEnterEndAt[character] = now + 0.165
			end
			local leanDir = localPlayer:GetAttribute("GrindLeanDir")
			local isBoosting = localPlayer:GetAttribute("IsGrindBoosting") == true
			local railKey = if now < _grindEnterEndAt[character]
				then "RailSlideEnter"
				elseif leanDir == -1 then "RailSlideLeanLeft"
				elseif leanDir == 1 then "RailSlideLeanRight"
				elseif isBoosting then "RailSlideBoost"
				else "RailSlideLoop"

			local playedCustom = playParkourTrack(character, rig.Animator, railKey)
			if playedCustom then
				restoreRig(rig)
				local pitch = if isLocal then localPitch else 0
				if state.AimWeight > 0.01 or state.Action == "LightningBolt" then
					local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled
					local recoilPitch, recoilElbow = 0, 0
					if state.Action == "LightningBolt" then
						local p = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
						local kick = math.sin(p * math.pi)
						recoilPitch = math.rad(22) * kick
						recoilElbow = math.rad(14) * kick
					end
					local aimPoint = computeReticleAimPoint(character)
					if aimPoint and rig.IsR15 then
						-- Tramway RailSlide: always right-arm aim (no shoulder swap), keeping lower-body grind intact
						applyEntryOffset(rig.TorsoJoint, CFrame.Angles(pitch * 0.22 * state.AimWeight, 0, 0), isThrottled)
						local armW = math.max(state.AimWeight, if state.Action == "LightningBolt" then 0.9 else 0)
						solveHeadToAimPoint(rig, aimPoint, armW, isThrottled)
						solveArmToAimPoint(rig, false, aimPoint, armW, recoilPitch, recoilElbow, isThrottled)
					else
						local upperOffsets = newIdentityOffsets()
						if state.AimWeight > 0.01 then
							accumulateAimStance(rig, upperOffsets, state.AimWeight, pitch)
						end
						if state.Action == "LightningBolt" then
							local boltProg = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
							accumulateLightningRecoil(rig, upperOffsets, boltProg, pitch, state.AimWeight)
						end
						applyOffsetsToRig(rig, upperOffsets)
					end
				end
				if character:GetAttribute("CombatAnimPose") ~= railKey then
					character:SetAttribute("CombatAnimPose", railKey)
				end
				continue
			end
		elseif isLocal and localPlayer then
			_grindEnterEndAt[character] = nil
			local grindJumpTrigger = localPlayer:GetAttribute("GrindJumpTrigger")
			if type(grindJumpTrigger) == "number" and grindJumpTrigger ~= _lastGrindJumpTrigger[character] then
				_lastGrindJumpTrigger[character] = grindJumpTrigger
				playParkourTrack(character, rig.Animator, "RailSlideJump")
				character:SetAttribute("CombatAnimPose", "RailSlideJump")
			end
		end

		if isLocal and localPlayer and (localPlayer:GetAttribute("IsLedgeHanging") == true or localPlayer:GetAttribute("IsMantling") == true) then
			local mantling = localPlayer:GetAttribute("IsMantling") == true
			local windingUp = localPlayer:GetAttribute("IsLedgeWindingUp") == true
			local shimmyDir = localPlayer:GetAttribute("LedgeShimmyDir")
			local reachDir = localPlayer:GetAttribute("LedgeReachDir")
			local isAimingLedge = localPlayer:GetAttribute("IsAiming") == true
			local climbAimSide = if localPlayer:GetAttribute("ClimbAimSide") == -1 then -1 else 1
			local parkourKey = if mantling
				then "LedgeMantle"
				elseif windingUp then "LedgeJumpCoil"
				elseif isAimingLedge then (if climbAimSide == -1 then "LedgeAimLeft" else "LedgeAimRight")
				elseif reachDir == -1 then "LedgeReachLeft"
				elseif reachDir == 1 then "LedgeReachRight"
				elseif shimmyDir == -1 then "LedgeShimmyLeft"
				elseif shimmyDir == 1 then "LedgeShimmyRight"
				else "LedgeHangIdle"

			local playedCustom = playParkourTrack(character, rig.Animator, parkourKey)
			if playedCustom then
				restoreRig(rig)
				local isDrainingLedge = state.Action == "Drain" or localPlayer:GetAttribute("IsDraining") == true
				local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled

				-- Brief tactile catch dip on ledge latch (tuned subtle so it complements revised LedgeJumpUp without double-dipping)
				local lastGrabTime = localPlayer:GetAttribute("LastLedgeGrabTime")
				if type(lastGrabTime) == "number" and not mantling and not windingUp then
					local grabElapsed = now - lastGrabTime
					if grabElapsed >= 0 and grabElapsed < 0.13 then
						local dip = math.sin((grabElapsed / 0.13) * math.pi)
						applyEntryOffset(rig.TorsoJoint, CFrame.Angles(math.rad(-6) * dip, 0, 0), isThrottled)
						applyEntryOffset(rig.RightElbow, CFrame.Angles(math.rad(8) * dip, 0, 0), isThrottled)
						applyEntryOffset(rig.LeftElbow, CFrame.Angles(math.rad(8) * dip, 0, 0), isThrottled)
					end
				end

				if isDrainingLedge and not mantling and not windingUp then
					-- One-handed climb drain brace: left hand stays firmly anchored on the ledge/AC,
					-- right arm reaches into the AC housing with electric siphon tremor
					local tremorX = math.sin(now * 44) * math.rad(4.5)
					local tremorZ = math.cos(now * 37) * math.rad(4.0)
					if rig.IsR15 then
						applyEntryOffset(rig.TorsoJoint, CFrame.Angles(math.rad(-6), math.rad(-12), 0), isThrottled)
						applyEntryOffset(rig.Neck, CFrame.Angles(math.rad(-12), math.rad(14), 0), isThrottled)
						applyEntryAbsolute(rig.RightShoulder, CFrame.Angles(math.rad(72) + tremorX, math.rad(-18), math.rad(16) + tremorZ), 1, isThrottled)
						applyEntryAbsolute(rig.RightElbow, CFrame.Angles(math.rad(28) + tremorX * 0.5, 0, 0), 1, isThrottled)
					end
					if character:GetAttribute("CombatAnimPose") ~= "LedgeDrain" then
						character:SetAttribute("CombatAnimPose", "LedgeDrain")
					end
					continue
				elseif (isAimingLedge or state.Action == "LightningBolt") and not mantling and not windingUp then
					-- Direct 3D world-space reticle aim solver for Waist, Neck (Head), and ONLY the active aiming arm
					-- Keep Waist follow tight (+-8 deg pitch, +-12 deg yaw) so revised LedgeAimRight/Left's planted gripping hand never drifts
					local targetPitch = localPitch
					local targetYaw = 0
					local cam = workspace.CurrentCamera
					local rootPart = character:FindFirstChild("HumanoidRootPart")
					if cam and rootPart and rootPart:IsA("BasePart") then
						local wallOutRaw = Vector3.new(-rootPart.CFrame.LookVector.X, 0, -rootPart.CFrame.LookVector.Z)
						local charRightRaw = Vector3.new(rootPart.CFrame.RightVector.X, 0, rootPart.CFrame.RightVector.Z)
						local camFlatRaw = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
						if wallOutRaw.Magnitude > 1e-3 and charRightRaw.Magnitude > 1e-3 and camFlatRaw.Magnitude > 1e-3 then
							local rawYaw = math.atan2(-camFlatRaw.Unit:Dot(charRightRaw.Unit), camFlatRaw.Unit:Dot(wallOutRaw.Unit))
							targetYaw = math.clamp(rawYaw, -math.rad(65), math.rad(65))
						end
					end

					local trackAlpha = 1 - math.exp(-20 * dt)
					_smoothClimbPitch += (targetPitch - _smoothClimbPitch) * trackAlpha
					_smoothClimbYaw += (targetYaw - _smoothClimbYaw) * trackAlpha

					local recoilPitch = 0
					local recoilElbow = 0
					if state.Action == "LightningBolt" then
						local p = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
						local kick = math.sin(p * math.pi)
						recoilPitch = math.rad(24) * kick
						recoilElbow = math.rad(16) * kick
					end

					-- Leave Astra's planted UpperTorso + gripping arm 100% untouched (zero gripping-hand drift)
					-- while 3D Neck + active aiming arm solvers track the reticle cleanly
					local aimPoint = computeReticleAimPoint(character)
					if aimPoint and rig.IsR15 then
						solveHeadToAimPoint(rig, aimPoint, 1, isThrottled)
						solveArmToAimPoint(rig, climbAimSide == -1, aimPoint, 1, recoilPitch, recoilElbow, isThrottled)
					else
						applyEntryOffset(rig.Neck, CFrame.Angles(math.clamp(_smoothClimbPitch * 0.40, -math.rad(32), math.rad(32)), math.clamp(_smoothClimbYaw * 0.35, -math.rad(35), math.rad(35)), 0), isThrottled)
					end
				else
					_smoothClimbPitch = 0
					_smoothClimbYaw = 0
				end
			else
				applyAbsoluteLedgePose(rig, mantling, windingUp)
			end
			if character:GetAttribute("CombatAnimPose") ~= parkourKey then
				character:SetAttribute("CombatAnimPose", parkourKey)
			end
			continue
		elseif isLocal and localPlayer then
			local jumpTrigger = localPlayer:GetAttribute("LedgeJumpTrigger")
			if type(jumpTrigger) == "number" and jumpTrigger ~= _lastJumpTrigger[character] then
				_lastJumpTrigger[character] = jumpTrigger
				playParkourTrack(character, rig.Animator, "LedgeJumpUp")
				character:SetAttribute("CombatAnimPose", "LedgeJumpUp")
			elseif _activeParkourKey[character] and _activeParkourKey[character] ~= "LedgeJumpUp" and _activeParkourKey[character] ~= "RailSlideJump" then
				local exitFade = if _activeParkourKey[character] == "LedgeMantle" then 0.05 else 0.10
				stopParkourTracks(character, nil, exitFade)
			end
		end
		restoreEntry(rig.RightHip)
		restoreEntry(rig.LeftHip)
		restoreEntry(rig.RightKnee)
		restoreEntry(rig.LeftKnee)

		local pitch = if isLocal then localPitch else 0
		local offsets = newIdentityOffsets()
		local activePose = "Idle"

		if state.StaggerWeight > 0.01 then
			accumulateStaggerFlinch(rig, offsets, state.StaggerWeight, now)
			activePose = "Staggered"
		elseif state.Action == "Drain" or state.DrainWeight > 0.01 then
			accumulateDrainPose(rig, offsets, state, now, state.DrainWeight)
			activePose = if state.Action == "Drain" then "Draining" else "Idle"
		elseif state.Action == "Grinding" then
			local aimingNow = state.AimWeight > 0.01
			accumulateGrindingPose(rig, offsets, aimingNow)
			if aimingNow then
				accumulateAimStance(rig, offsets, state.AimWeight, pitch)
			end
			activePose = "Grinding"
		elseif state.Action == "ThunderDrop" then
			accumulateThunderDropPose(rig, offsets)
			activePose = "ThunderDrop"
		elseif state.Action == "Thrusters" or state.ThrustersWeight > 0.01 then
			applyAbsoluteThrustersToRig(rig, state.ThrustersWeight)
			activePose = if state.Action == "Thrusters" then "Thrusters" else "Idle"
			if isLocal and character:GetAttribute("CombatAnimPose") ~= activePose then
				character:SetAttribute("CombatAnimPose", activePose)
			end
			continue
		elseif state.Action == "KineticThrow" then
			local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
			accumulateKineticThrowPose(rig, offsets, progress)
			activePose = "KineticThrow"
		elseif isLocal and localPlayer and localPlayer:GetAttribute("IsTethering") == true then
			if rig.IsR15 then
				offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(math.rad(115), 0, math.rad(-10)), 1)
				offsets.LeftShoulder = blendInto(offsets.LeftShoulder, CFrame.Angles(math.rad(-25), 0, math.rad(-28)), 1)
				offsets.TorsoJoint = blendInto(offsets.TorsoJoint, CFrame.Angles(math.rad(-20), 0, 0), 1)
			else
				offsets.RightShoulder = blendInto(offsets.RightShoulder, CFrame.Angles(0, 0, math.rad(115)), 1)
			end
			activePose = "LightningTether"
		elseif isLocal and localPlayer and localPlayer:GetAttribute("IsKineticHolding") == true then
			accumulateKineticHoldPose(rig, offsets)
			activePose = "KineticHold"
		elseif state.Action == "IonicVortex" then
			local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
			accumulateIonicVortexPose(rig, offsets, progress)
			activePose = "IonicVortex"
		elseif state.Action == "ShockGrenade" then
			local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
			accumulateGrenadeThrowPose(rig, offsets, progress)
			activePose = "ShockGrenade"
		elseif state.Action == "Shockwave" then
			local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
			accumulateShockwavePose(rig, offsets, progress)
			activePose = "Shockwave"
		elseif state.Action == "AmpMelee1" or state.Action == "AmpMelee2" or state.Action == "AmpMelee3" then
			if not state.UsingCustomAnim then
				local step = if state.Action == "AmpMelee1" then 1 elseif state.Action == "AmpMelee2" then 2 else 3
				local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
				accumulateAmpSwing(rig, offsets, step, progress)
			end
			activePose = state.Action
		else
			local usedDirectGroundAim = false
			if isLocal and rig.IsR15 and (state.AimWeight > 0.01 or state.Action == "LightningBolt") then
				local aimPoint = computeReticleAimPoint(character)
				if aimPoint then
					usedDirectGroundAim = true
					activePose = if state.Action == "LightningBolt" then "LightningBolt" else "Aiming"
					local isThrottled = rig.Animator ~= nil and rig.Animator.EvaluationThrottled

					-- Compute signed yaw between HumanoidRootPart and camera (for planted-feet comfort cone)
					local targetYaw = 0
					local cam = workspace.CurrentCamera
					local rootPart = character:FindFirstChild("HumanoidRootPart")
					if cam and rootPart and rootPart:IsA("BasePart") then
						local camFlatRaw = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
						local rootFlatRaw = Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z)
						local rootRightRaw = Vector3.new(rootPart.CFrame.RightVector.X, 0, rootPart.CFrame.RightVector.Z)
						if camFlatRaw.Magnitude > 1e-3 and rootFlatRaw.Magnitude > 1e-3 and rootRightRaw.Magnitude > 1e-3 then
							local signedRightYaw = math.atan2(camFlatRaw.Unit:Dot(rootRightRaw.Unit), camFlatRaw.Unit:Dot(rootFlatRaw.Unit))
							targetYaw = math.clamp(-signedRightYaw, -math.rad(68), math.rad(68))
						end
					end

					local aimAlpha = 1 - math.exp(-18 * dt)
					_smoothGroundYaw += (targetYaw - _smoothGroundYaw) * aimAlpha
					_smoothGroundPitch += (pitch - _smoothGroundPitch) * aimAlpha

					local w = math.max(state.AimWeight, if state.Action == "LightningBolt" then 0.9 else 0)
					local recoilPitch, recoilElbow = 0, 0
					if state.Action == "LightningBolt" then
						local p = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
						local kick = math.sin(p * math.pi)
						recoilPitch = math.rad(24) * kick
						recoilElbow = math.rad(16) * kick
					end

					-- Twist Waist smoothly toward reticle; keep off-hand balanced
					local waistRot = CFrame.Angles(
						math.clamp(_smoothGroundPitch * 0.28, -math.rad(22), math.rad(26)) * w,
						(_smoothGroundYaw * 0.58 + math.rad(14)) * w,
						0
					)
					applyEntryOffset(rig.TorsoJoint, waistRot, isThrottled)
					applyEntryOffset(rig.LeftShoulder, CFrame.Angles(math.rad(-28) * w, 0, math.rad(-18) * w), isThrottled)
					applyEntryOffset(rig.LeftElbow, CFrame.Angles(math.rad(24) * w, 0, 0), isThrottled)

					-- Solve Head (Neck) and right arm directly in 3D world space toward the center-screen reticle
					solveHeadToAimPoint(rig, aimPoint, w, isThrottled)
					solveArmToAimPoint(rig, false, aimPoint, w, recoilPitch, recoilElbow, isThrottled)

					-- Subtle procedural foot-step during Ground Turn-in-Place pivot so feet visibly step instead of sliding
					local turnAlphaAttr = if localPlayer then localPlayer:GetAttribute("TurnInPlaceAlpha") else 0
					local turnDirAttr = if localPlayer then localPlayer:GetAttribute("TurnInPlaceDir") else 0
					if type(turnAlphaAttr) == "number" and turnAlphaAttr > 0.01 then
						local dirSign = if turnDirAttr == -1 then -1 else 1
						local leadHip = CFrame.Angles(math.rad(22) * turnAlphaAttr, math.rad(12) * dirSign * turnAlphaAttr, 0)
						local leadKnee = CFrame.Angles(math.rad(-36) * turnAlphaAttr, 0, 0)
						local trailHip = CFrame.Angles(math.rad(-10) * turnAlphaAttr, 0, 0)
						local trailKnee = CFrame.Angles(math.rad(-14) * turnAlphaAttr, 0, 0)
						if dirSign > 0 then
							applyEntryOffset(rig.RightHip, leadHip, isThrottled)
							applyEntryOffset(rig.RightKnee, leadKnee, isThrottled)
							applyEntryOffset(rig.LeftHip, trailHip, isThrottled)
							applyEntryOffset(rig.LeftKnee, trailKnee, isThrottled)
						else
							applyEntryOffset(rig.LeftHip, leadHip, isThrottled)
							applyEntryOffset(rig.LeftKnee, leadKnee, isThrottled)
							applyEntryOffset(rig.RightHip, trailHip, isThrottled)
							applyEntryOffset(rig.RightKnee, trailKnee, isThrottled)
						end
					end

					if character:GetAttribute("CombatAnimPose") ~= activePose then
						character:SetAttribute("CombatAnimPose", activePose)
					end
					continue
				end
			else
				_smoothGroundYaw = 0
				_smoothGroundPitch = 0
			end

			if not usedDirectGroundAim then
				if state.AimWeight > 0.01 then
					accumulateAimStance(rig, offsets, state.AimWeight, pitch)
					activePose = "Aiming"
				end
				if state.Action == "LightningBolt" then
					local progress = math.clamp((now - state.ActionStart) / math.max(state.ActionDuration, 0.01), 0, 1)
					accumulateLightningRecoil(rig, offsets, progress, pitch, state.AimWeight)
					activePose = "LightningBolt"
				end
			end
			if isLocal and activePose == "Idle" then
				-- Procedural head-only camera tracking while moving/idling normally (clamped +-55 deg yaw, +-30 deg pitch)
				local targetHeadYaw = 0
				local targetHeadPitch = 0
				local cam = workspace.CurrentCamera
				local rootPart = character:FindFirstChild("HumanoidRootPart")
				if cam and rootPart and rootPart:IsA("BasePart") then
					local camLocal = rootPart.CFrame:VectorToObjectSpace(cam.CFrame.LookVector)
					local rawYaw = math.atan2(-camLocal.X, -camLocal.Z)
					if math.abs(rawYaw) <= math.rad(110) then
						targetHeadYaw = math.clamp(rawYaw, -math.rad(55), math.rad(55))
						targetHeadPitch = math.clamp(math.asin(math.clamp(camLocal.Y, -0.95, 0.95)), -math.rad(30), math.rad(30))
					end
				end
				local headAlpha = 1 - math.exp(-10 * dt)
				_smoothHeadYaw += (targetHeadYaw - _smoothHeadYaw) * headAlpha
				_smoothHeadPitch += (targetHeadPitch - _smoothHeadPitch) * headAlpha
				if rig.IsR15 then
					offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(_smoothHeadPitch, _smoothHeadYaw, 0), 1)
				else
					offsets.Neck = blendInto(offsets.Neck, CFrame.Angles(0, 0, -_smoothHeadYaw), 1)
				end
			elseif isLocal then
				_smoothHeadYaw = 0
				_smoothHeadPitch = 0
			end
		end

		applyOffsetsToRig(rig, offsets)

		if isLocal and character:GetAttribute("CombatAnimPose") ~= activePose then
			character:SetAttribute("CombatAnimPose", activePose)
		end
	end
end

function CombatAnimationController.PlayLocalLightningBolt()
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end
	local state = getOrCreateState(localPlayer.UserId)
	state.Action = "LightningBolt"
	state.ActionStart = os.clock()
	state.ActionDuration = BOLT_ANIM_DURATION
end

function CombatAnimationController.Start(vfxRemote: RemoteEvent, stateSyncRemote: RemoteEvent)
	if #_connections > 0 then
		CombatAnimationController.Stop()
	end

	registerCustomAnimations()

	table.insert(_connections, vfxRemote.OnClientEvent:Connect(onVfxBroadcast))
	table.insert(_connections, stateSyncRemote.OnClientEvent:Connect(onStateSync))
	table.insert(_connections, RunService.PreSimulation:Connect(onPreSimulation))
	table.insert(
		_connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			_animStates[player.UserId] = nil
		end)
	)
end

function CombatAnimationController.Stop()
	for _, conn in _connections do
		conn:Disconnect()
	end
	table.clear(_connections)

	for _, rig in _jointCache do
		restoreRig(rig)
	end
	for character, tracks in _parkourTracks do
		for _, t in tracks do
			t:Stop(0)
			t:Destroy()
		end
		_parkourTracks[character] = nil
	end
	table.clear(_activeParkourKey)
	table.clear(_lastJumpTrigger)
	table.clear(_lastGrindJumpTrigger)
	table.clear(_grindEnterEndAt)
	table.clear(_jointCache)
	table.clear(_animStates)
end

return CombatAnimationController
