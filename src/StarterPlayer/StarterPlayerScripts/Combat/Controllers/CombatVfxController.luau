--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot
export type KarmaAlignment = CombatTypes.KarmaAlignment
export type KarmaPalette = CombatTypes.KarmaPalette
export type VfxBroadcastPayload = CombatTypes.VfxBroadcastPayload

type ActiveDrainVfx = {
	Folder: Folder,
	Connections: { RBXScriptConnection },
	ExtraInstances: { Instance },
}

type HandOrbVisual = {
	Core: Part,
	Outer: Part,
	Att: Attachment,
	Light: PointLight,
}

type ActiveBoltProjectile = {
	Folder: Folder,
	Conn: RBXScriptConnection,
	Cleanup: () -> (),
}

type ActiveGrenadeVfx = {
	Folder: Folder,
	Core: Part,
	Outer: Part,
	Light: PointLight,
	Position: Vector3,
	Velocity: Vector3,
	StartTime: number,
	Conn: RBXScriptConnection,
	Cleanup: () -> (),
}

local CombatVfxController = {}

local _latestSnapshot: CombatStateSnapshot? = nil
local _connections: { RBXScriptConnection } = {}
local _activeDrainVfx: { [number]: ActiveDrainVfx } = {}
local _activeThrusterVfx: { [number]: { Instance } } = {}
local _activeGrindVfx: { [number]: { Instance } } = {}
local _activeBoltProjectiles: { [number]: ActiveBoltProjectile } = {}
local _activeGrenadeVfx: { [number]: ActiveGrenadeVfx } = {}
local _activeVortexVfx: { [number]: { Cleanup: () -> () } } = {}
local _activeKineticVfx: { [number]: { Cleanup: () -> () } } = {}
local _shardBaseY: { [BasePart]: number } = {}
local _localPredictedProjectiles: { ActiveBoltProjectile } = {}
local _rng = Random.new()

local BOLT_LIFETIME = 0.11
local BOLT_COLOR_OUTER = Color3.fromRGB(70, 200, 255)
local BOLT_COLOR_CORE = Color3.fromRGB(235, 250, 255)
local AMP_FINISHER_COLOR = Color3.fromRGB(150, 235, 255)

local function getPalette(alignment: KarmaAlignment?): KarmaPalette
	if alignment == "Evil" then
		return CombatConfig.Karma.Palettes.Evil
	end
	return CombatConfig.Karma.Palettes.Good
end

local function getLocalKarmaAlignment(): KarmaAlignment
	if _latestSnapshot and _latestSnapshot.KarmaAlignment then
		return _latestSnapshot.KarmaAlignment
	end
	return "Good"
end

function CombatVfxController.GetLatestSnapshot(): CombatStateSnapshot?
	return _latestSnapshot
end

local function createVfxPart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function renderLightningBoltVfx(origin: Vector3, hitPosition: Vector3, didHit: boolean)
	local delta = hitPosition - origin
	local distance = delta.Magnitude
	if distance < 0.1 then
		return
	end

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "LightningBoltVfx"
	vfxFolder.Parent = parentContainer

	local direction = delta.Unit
	local upRef = if math.abs(direction.Y) > 0.95 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local rightAxis = direction:Cross(upRef).Unit
	local upAxis = rightAxis:Cross(direction).Unit

	local segmentCount = math.clamp(math.floor(distance / 4.5), 4, 12)
	local maxJitter = math.clamp(distance * 0.04, 0.35, 1.35)

	local points: { Vector3 } = table.create(segmentCount + 1)
	points[1] = origin
	for i = 1, segmentCount - 1 do
		local alpha = i / segmentCount
		local basePoint = origin:Lerp(hitPosition, alpha)
		local envelope = math.sin(alpha * math.pi)
		local jitterX = _rng:NextNumber(-maxJitter, maxJitter) * envelope
		local jitterY = _rng:NextNumber(-maxJitter, maxJitter) * envelope
		points[i + 1] = basePoint + (rightAxis * jitterX) + (upAxis * jitterY)
	end
	points[segmentCount + 1] = hitPosition

	local fadeTweenInfo = TweenInfo.new(BOLT_LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for i = 1, segmentCount do
		local p0 = points[i]
		local p1 = points[i + 1]
		local segLen = (p1 - p0).Magnitude
		if segLen > 1e-3 then
			local mid = (p0 + p1) * 0.5
			local segCFrame = CFrame.lookAt(mid, p1)

			local outerSeg = createVfxPart(
				"BoltOuter",
				Vector3.new(0.28, 0.28, segLen + 0.08),
				segCFrame,
				BOLT_COLOR_OUTER,
				vfxFolder
			)
			outerSeg.Transparency = 0.25

			local coreSeg = createVfxPart(
				"BoltCore",
				Vector3.new(0.11, 0.11, segLen + 0.04),
				segCFrame,
				BOLT_COLOR_CORE,
				vfxFolder
			)
			coreSeg.Transparency = 0

			TweenService:Create(outerSeg, fadeTweenInfo, {
				Transparency = 1,
				Size = Vector3.new(0.05, 0.05, segLen),
			}):Play()

			TweenService:Create(coreSeg, fadeTweenInfo, {
				Transparency = 1,
				Size = Vector3.new(0.02, 0.02, segLen),
			}):Play()
		end
	end

	-- Crisp cyan-white hand flash
	local muzzlePart = createVfxPart("MuzzleFlash", Vector3.new(0.85, 0.85, 0.85), CFrame.new(origin), BOLT_COLOR_CORE, vfxFolder)
	muzzlePart.Shape = Enum.PartType.Ball
	local muzzleLight = Instance.new("PointLight")
	muzzleLight.Color = BOLT_COLOR_OUTER
	muzzleLight.Brightness = 4.5
	muzzleLight.Range = 12
	muzzleLight.Parent = muzzlePart

	TweenService:Create(muzzlePart, fadeTweenInfo, {
		Transparency = 1,
		Size = Vector3.new(0.1, 0.1, 0.1),
	}):Play()
	TweenService:Create(muzzleLight, fadeTweenInfo, { Brightness = 0 }):Play()

	if didHit then
		local impactPart = createVfxPart(
			"ImpactFlash",
			Vector3.new(1.4, 1.4, 1.4),
			CFrame.new(hitPosition),
			BOLT_COLOR_CORE,
			vfxFolder
		)
		impactPart.Shape = Enum.PartType.Ball

		local impactLight = Instance.new("PointLight")
		impactLight.Color = BOLT_COLOR_OUTER
		impactLight.Brightness = 5
		impactLight.Range = 16
		impactLight.Parent = impactPart

		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Lifetime = NumberRange.new(0.12, 0.22)
		sparks.Speed = NumberRange.new(12, 26)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Drag = 4
		sparks.Rate = 0
		sparks.Parent = impactPart
		sparks:Emit(14)

		TweenService:Create(impactPart, fadeTweenInfo, {
			Transparency = 1,
			Size = Vector3.new(2.6, 2.6, 2.6),
		}):Play()
		TweenService:Create(impactLight, fadeTweenInfo, { Brightness = 0 }):Play()
	end

	task.delay(BOLT_LIFETIME + 0.05, function()
		if vfxFolder.Parent then
			vfxFolder:Destroy()
		end
	end)
end

local function spawnImpactSparks(position: Vector3, parent: Instance, lifetime: number, isFinisher: boolean)
	local flashSize = if isFinisher then 2.0 else 1.2
	local impactPart = createVfxPart(
		"AmpImpactFlash",
		Vector3.new(flashSize, flashSize, flashSize),
		CFrame.new(position),
		BOLT_COLOR_CORE,
		parent
	)
	impactPart.Shape = Enum.PartType.Ball

	local impactLight = Instance.new("PointLight")
	impactLight.Color = if isFinisher then AMP_FINISHER_COLOR else BOLT_COLOR_OUTER
	impactLight.Brightness = if isFinisher then 6 else 3.5
	impactLight.Range = if isFinisher then 18 else 12
	impactLight.Parent = impactPart

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isFinisher then 0.45 else 0.30),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.10, 0.22)
	sparks.Speed = NumberRange.new(10, if isFinisher then 28 else 20)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Rate = 0
	sparks.Parent = impactPart
	sparks:Emit(if isFinisher then 20 else 12)

	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(impactPart, tweenInfo, {
		Transparency = 1,
		Size = Vector3.new(flashSize * 1.8, flashSize * 1.8, flashSize * 1.8),
	}):Play()
	TweenService:Create(impactLight, tweenInfo, { Brightness = 0 }):Play()
end

local function applyHitFlash(targetModel: Model, lifetime: number, isFinisher: boolean)
	if not targetModel.Parent then
		return
	end

	local existing = targetModel:FindFirstChild("AmpHitFlashHighlight")
	if existing and existing:IsA("Highlight") then
		existing:Destroy()
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "AmpHitFlashHighlight"
	highlight.Adornee = targetModel
	highlight.FillColor = if isFinisher then AMP_FINISHER_COLOR else BOLT_COLOR_OUTER
	highlight.OutlineColor = BOLT_COLOR_CORE
	highlight.FillTransparency = if isFinisher then 0.15 else 0.30
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = targetModel

	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(highlight, tweenInfo, {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()

	task.delay(lifetime + 0.04, function()
		if highlight.Parent then
			highlight:Destroy()
		end
	end)
end

local function renderAmpMeleeVfx(
	origin: Vector3,
	forward: Vector3,
	comboStep: number,
	hitPositions: { Vector3 }?,
	hitTargets: { Model }?,
	alignment: KarmaAlignment?
)
	local palette = getPalette(alignment)
	local isFinisher = comboStep >= 3
	local lifetime = if isFinisher then 0.24 else 0.18
	local arcRadius = if isFinisher then 4.8 else 3.6
	local arcSpanDeg = if isFinisher then 145 else 110
	local rollDeg = if comboStep == 1 then 24 elseif comboStep == 2 then -24 else 0
	local thickness = if isFinisher then 0.38 else 0.22
	local outerColor = if isFinisher then palette.Secondary else palette.Primary

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "AmpSlashVfx"
	vfxFolder.Parent = parentContainer

	local flatForward = Vector3.new(forward.X, 0, forward.Z)
	local dir = if flatForward.Magnitude > 1e-3 then flatForward.Unit else Vector3.new(0, 0, -1)
	local baseCFrame = CFrame.lookAt(origin + Vector3.new(0, 0.3, 0), origin + Vector3.new(0, 0.3, 0) + dir)
		* CFrame.Angles(0, 0, math.rad(rollDeg))

	local segments = if isFinisher then 9 else 7
	local halfSpan = math.rad(arcSpanDeg * 0.5)
	local points: { Vector3 } = table.create(segments + 1)

	for i = 0, segments do
		local alpha = i / segments
		local angle = -halfSpan + (alpha * halfSpan * 2)
		local localPos = Vector3.new(math.sin(angle) * arcRadius, 0, -math.cos(angle) * arcRadius)
		points[i + 1] = baseCFrame:PointToWorldSpace(localPos)
	end

	local fadeTweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- Step 3 Finisher: Grounded expanding electric shockwave ring + radial sparks
	if isFinisher then
		local slamPoint = if hitPositions and #hitPositions > 0
			then hitPositions[1]
			else (origin + dir * 4.5)
		local groundPos = Vector3.new(slamPoint.X, origin.Y - 2.6, slamPoint.Z)

		local ringFolder = Instance.new("Folder")
		ringFolder.Name = "FinisherShockwaveVfx"
		ringFolder.Parent = parentContainer

		local ring = createVfxPart(
			"FinisherShockwaveRing",
			Vector3.new(0.18, 2.4, 2.4),
			CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90)),
			AMP_FINISHER_COLOR,
			ringFolder
		)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.12

		local coreDisc = createVfxPart(
			"FinisherShockwaveCore",
			Vector3.new(0.24, 1.4, 1.4),
			CFrame.new(groundPos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			BOLT_COLOR_CORE,
			ringFolder
		)
		coreDisc.Shape = Enum.PartType.Cylinder
		coreDisc.Transparency = 0.05

		local slamLight = Instance.new("PointLight")
		slamLight.Color = AMP_FINISHER_COLOR
		slamLight.Brightness = 7
		slamLight.Range = 22
		slamLight.Parent = coreDisc

		local radialSparks = Instance.new("ParticleEmitter")
		radialSparks.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
		radialSparks.LightEmission = 1
		radialSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.48),
			NumberSequenceKeypoint.new(1, 0),
		})
		radialSparks.Lifetime = NumberRange.new(0.14, 0.26)
		radialSparks.Speed = NumberRange.new(18, 36)
		radialSparks.SpreadAngle = Vector2.new(85, 85)
		radialSparks.Drag = 4
		radialSparks.Rate = 0
		radialSparks.Parent = coreDisc
		radialSparks:Emit(24)

		local ringTween = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, ringTween, {
			Size = Vector3.new(0.08, 14, 14),
			Transparency = 1,
		}):Play()
		TweenService:Create(coreDisc, ringTween, {
			Size = Vector3.new(0.10, 9.5, 9.5),
			Transparency = 1,
		}):Play()
		TweenService:Create(slamLight, ringTween, { Brightness = 0 }):Play()

		task.delay(0.32, function()
			if ringFolder.Parent then
				ringFolder:Destroy()
			end
		end)
	end

	for i = 1, segments do
		local p0 = points[i]
		local p1 = points[i + 1]
		local segLen = (p1 - p0).Magnitude
		if segLen > 1e-3 then
			local mid = (p0 + p1) * 0.5
			local segCFrame = CFrame.lookAt(mid, p1)

			local outerSeg = createVfxPart(
				"SlashOuter",
				Vector3.new(thickness, thickness * 0.45, segLen + 0.12),
				segCFrame,
				outerColor,
				vfxFolder
			)
			outerSeg.Transparency = 0.2

			local coreSeg = createVfxPart(
				"SlashCore",
				Vector3.new(thickness * 0.42, thickness * 0.25, segLen + 0.06),
				segCFrame,
				BOLT_COLOR_CORE,
				vfxFolder
			)
			coreSeg.Transparency = 0

			TweenService:Create(outerSeg, fadeTweenInfo, {
				Transparency = 1,
				Size = Vector3.new(0.05, 0.05, segLen),
			}):Play()

			TweenService:Create(coreSeg, fadeTweenInfo, {
				Transparency = 1,
				Size = Vector3.new(0.02, 0.02, segLen),
			}):Play()
		end
	end

	if isFinisher then
		local centerLightPart = createVfxPart(
			"FinisherFlash",
			Vector3.new(0.8, 0.8, 0.8),
			CFrame.new(origin + dir * 2.5),
			BOLT_COLOR_CORE,
			vfxFolder
		)
		centerLightPart.Shape = Enum.PartType.Ball
		centerLightPart.Transparency = 0.4

		local light = Instance.new("PointLight")
		light.Color = AMP_FINISHER_COLOR
		light.Brightness = 5
		light.Range = 16
		light.Parent = centerLightPart

		TweenService:Create(centerLightPart, fadeTweenInfo, {
			Transparency = 1,
			Size = Vector3.new(3.2, 3.2, 3.2),
		}):Play()
		TweenService:Create(light, fadeTweenInfo, { Brightness = 0 }):Play()
	end

	if hitPositions then
		for _, hitPos in hitPositions do
			spawnImpactSparks(hitPos, vfxFolder, lifetime, isFinisher)
		end
	end

	if hitTargets then
		for _, targetModel in hitTargets do
			if typeof(targetModel) == "Instance" and targetModel:IsA("Model") then
				applyHitFlash(targetModel, lifetime, isFinisher)
			end
		end
	end

	task.delay(lifetime + 0.06, function()
		if vfxFolder.Parent then
			vfxFolder:Destroy()
		end
	end)
end

local function getCasterHandPosition(player: Player, isRight: boolean): Vector3?
	local character = player.Character
	if not character then
		return nil
	end

	local handName = if isRight then "RightHand" else "LeftHand"
	local hand = character:FindFirstChild(handName)
	if hand and hand:IsA("BasePart") then
		return hand.Position
	end

	local armName = if isRight then "Right Arm" else "Left Arm"
	local arm = character:FindFirstChild(armName)
	if arm and arm:IsA("BasePart") then
		return arm.CFrame:PointToWorldSpace(Vector3.new(0, -1, 0))
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end

	return nil
end

local function getCasterTorsoPosition(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end

	local upperTorso = character:FindFirstChild("UpperTorso")
	if upperTorso and upperTorso:IsA("BasePart") then
		return upperTorso.Position
	end

	local torso = character:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end

	return nil
end

local function createHandEnergyOrb(prefix: string, pos: Vector3, parent: Instance): HandOrbVisual
	local core = createVfxPart(prefix .. "Core", Vector3.new(0.55, 0.55, 0.55), CFrame.new(pos), BOLT_COLOR_CORE, parent)
	core.Shape = Enum.PartType.Ball
	core.Transparency = 0.05

	local outer = createVfxPart(prefix .. "Outer", Vector3.new(0.95, 0.95, 0.95), CFrame.new(pos), BOLT_COLOR_OUTER, parent)
	outer.Shape = Enum.PartType.Ball
	outer.Transparency = 0.58

	local att = Instance.new("Attachment")
	att.Name = prefix .. "Attachment"
	att.Parent = core

	local light = Instance.new("PointLight")
	light.Color = BOLT_COLOR_OUTER
	light.Brightness = 3.2
	light.Range = 11
	light.Parent = core

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.12, 0.24)
	sparks.Speed = NumberRange.new(3, 9)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 24
	sparks.Parent = core

	return {
		Core = core,
		Outer = outer,
		Att = att,
		Light = light,
	}
end

local function cleanupDrainVfx(casterUserId: number)
	local active = _activeDrainVfx[casterUserId]
	if not active then
		return
	end

	_activeDrainVfx[casterUserId] = nil
	for _, conn in active.Connections do
		conn:Disconnect()
	end
	table.clear(active.Connections)

	for _, inst in active.ExtraInstances do
		if inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(active.ExtraInstances)

	if active.Folder.Parent then
		active.Folder:Destroy()
	end
end

local function startDrainVfx(casterUserId: number, fallbackOrigin: Vector3?, sourcePosition: Vector3?, targetPart: BasePart?)
	cleanupDrainVfx(casterUserId)

	local initialSourcePos = if targetPart and targetPart.Parent then targetPart.Position else sourcePosition
	if not initialSourcePos then
		return
	end

	local casterPlayer = Players:GetPlayerByUserId(casterUserId)
	local initialRightPos = (if casterPlayer then getCasterHandPosition(casterPlayer, true) else nil) or fallbackOrigin
	if not initialRightPos then
		return
	end
	local initialLeftPos = (if casterPlayer then getCasterHandPosition(casterPlayer, false) else nil) or initialRightPos
	local initialTorsoPos = (if casterPlayer then getCasterTorsoPosition(casterPlayer) else nil) or initialRightPos

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "DrainArcVfx_" .. tostring(casterUserId)
	folder.Parent = parentContainer

	local extraInstances: { Instance } = {}

	local sourceAnchor = createVfxPart("SourceAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(initialSourcePos), BOLT_COLOR_OUTER, folder)
	sourceAnchor.Transparency = 1
	local sourceAtt = Instance.new("Attachment")
	sourceAtt.Name = "SourceAttachment"
	sourceAtt.Parent = sourceAnchor

	-- Dual Hand Energy Orbs
	local rightOrb = createHandEnergyOrb("RightHandOrb", initialRightPos, folder)
	local leftOrb = createHandEnergyOrb("LeftHandOrb", initialLeftPos, folder)

	-- Torso anchor for secondary pull arc
	local torsoAnchor = createVfxPart("TorsoAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(initialTorsoPos), BOLT_COLOR_OUTER, folder)
	torsoAnchor.Transparency = 1
	local torsoAtt = Instance.new("Attachment")
	torsoAtt.Name = "TorsoAttachment"
	torsoAtt.Parent = torsoAnchor

	-- Source-to-Player Arcs (Right Hand + Torso)
	local outerBeam = Instance.new("Beam")
	outerBeam.Name = "DrainOuterBeam"
	outerBeam.Attachment0 = sourceAtt
	outerBeam.Attachment1 = rightOrb.Att
	outerBeam.Color = ColorSequence.new(BOLT_COLOR_OUTER, AMP_FINISHER_COLOR)
	outerBeam.LightEmission = 1
	outerBeam.LightInfluence = 0
	outerBeam.FaceCamera = true
	outerBeam.Segments = 12
	outerBeam.Width0 = 0.58
	outerBeam.Width1 = 0.30
	outerBeam.Transparency = NumberSequence.new(0.12)
	outerBeam.Parent = folder

	local coreBeam = Instance.new("Beam")
	coreBeam.Name = "DrainCoreBeam"
	coreBeam.Attachment0 = sourceAtt
	coreBeam.Attachment1 = rightOrb.Att
	coreBeam.Color = ColorSequence.new(BOLT_COLOR_CORE)
	coreBeam.LightEmission = 1
	coreBeam.LightInfluence = 0
	coreBeam.FaceCamera = true
	coreBeam.Segments = 12
	coreBeam.Width0 = 0.22
	coreBeam.Width1 = 0.12
	coreBeam.Transparency = NumberSequence.new(0)
	coreBeam.Parent = folder

	local torsoBeam = Instance.new("Beam")
	torsoBeam.Name = "DrainTorsoBeam"
	torsoBeam.Attachment0 = sourceAtt
	torsoBeam.Attachment1 = torsoAtt
	torsoBeam.Color = ColorSequence.new(BOLT_COLOR_OUTER)
	torsoBeam.LightEmission = 1
	torsoBeam.LightInfluence = 0
	torsoBeam.FaceCamera = true
	torsoBeam.Segments = 10
	torsoBeam.Width0 = 0.28
	torsoBeam.Width1 = 0.14
	torsoBeam.Transparency = NumberSequence.new(0.35)
	torsoBeam.Parent = folder

	-- Full-Body Coursing Lightning & Highlight
	local bodyAttachments: { Attachment } = {}
	local bodyBeams: { Beam } = {}

	local character = if casterPlayer then casterPlayer.Character else nil
	if character and character.Parent then
		local existingHighlight = character:FindFirstChild("DrainBodyHighlight")
		if existingHighlight then
			existingHighlight:Destroy()
		end

		local bodyHighlight = Instance.new("Highlight")
		bodyHighlight.Name = "DrainBodyHighlight"
		bodyHighlight.Adornee = character
		bodyHighlight.FillColor = BOLT_COLOR_OUTER
		bodyHighlight.OutlineColor = AMP_FINISHER_COLOR
		bodyHighlight.FillTransparency = 0.88
		bodyHighlight.OutlineTransparency = 0.25
		bodyHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
		bodyHighlight.Parent = character
		table.insert(extraInstances, bodyHighlight)

		local bodyPartNames = {
			"Head",
			"UpperTorso",
			"Torso",
			"LeftUpperArm",
			"Left Arm",
			"RightUpperArm",
			"Right Arm",
			"LeftLowerLeg",
			"Left Leg",
			"RightLowerLeg",
			"Right Leg",
			"LeftHand",
			"RightHand",
		}

		for _, partName in bodyPartNames do
			local part = character:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				local bodyAtt = Instance.new("Attachment")
				bodyAtt.Name = "DrainBodyAtt"
				bodyAtt.Parent = part
				table.insert(extraInstances, bodyAtt)
				table.insert(bodyAttachments, bodyAtt)
			end
		end

		if #bodyAttachments >= 2 then
			for i = 1, 5 do
				local a0 = bodyAttachments[_rng:NextInteger(1, #bodyAttachments)]
				local a1 = bodyAttachments[_rng:NextInteger(1, #bodyAttachments)]
				local bodyBeam = Instance.new("Beam")
				bodyBeam.Name = "BodyArc_" .. tostring(i)
				bodyBeam.Attachment0 = a0
				bodyBeam.Attachment1 = a1
				bodyBeam.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
				bodyBeam.LightEmission = 1
				bodyBeam.LightInfluence = 0
				bodyBeam.FaceCamera = true
				bodyBeam.Segments = 6
				bodyBeam.Width0 = 0.14
				bodyBeam.Width1 = 0.08
				bodyBeam.Transparency = NumberSequence.new(0.08)
				bodyBeam.Parent = folder
				table.insert(bodyBeams, bodyBeam)
			end
		end
	end

	local connections: { RBXScriptConnection } = {}

	if casterPlayer then
		table.insert(
			connections,
			casterPlayer.CharacterRemoving:Connect(function()
				cleanupDrainVfx(casterUserId)
			end)
		)

		if character then
			table.insert(
				connections,
				character.AncestryChanged:Connect(function(_, parent)
					if not parent then
						cleanupDrainVfx(casterUserId)
					end
				end)
			)
		end
	end

	local bodyArcAccumulator = 0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if not folder.Parent then
				cleanupDrainVfx(casterUserId)
				return
			end

			if targetPart and targetPart.Parent then
				sourceAnchor.CFrame = CFrame.new(targetPart.Position)
			end

			if casterPlayer then
				local rPos = getCasterHandPosition(casterPlayer, true)
				if not rPos then
					cleanupDrainVfx(casterUserId)
					return
				end
				local lPos = getCasterHandPosition(casterPlayer, false) or rPos
				local tPos = getCasterTorsoPosition(casterPlayer) or rPos

				rightOrb.Core.CFrame = CFrame.new(rPos)
				rightOrb.Outer.CFrame = CFrame.new(rPos)
				leftOrb.Core.CFrame = CFrame.new(lPos)
				leftOrb.Outer.CFrame = CFrame.new(lPos)
				torsoAnchor.CFrame = CFrame.new(tPos)
			end

			local now = os.clock()
			local pulse = 0.5 + 0.5 * math.sin(now * 24)
			local coreScale = 0.48 + pulse * 0.18
			local outerScale = 0.85 + pulse * 0.28

			rightOrb.Core.Size = Vector3.new(coreScale, coreScale, coreScale)
			rightOrb.Outer.Size = Vector3.new(outerScale, outerScale, outerScale)
			rightOrb.Light.Brightness = _rng:NextNumber(2.8, 4.4)

			leftOrb.Core.Size = Vector3.new(coreScale * 0.9, coreScale * 0.9, coreScale * 0.9)
			leftOrb.Outer.Size = Vector3.new(outerScale * 0.9, outerScale * 0.9, outerScale * 0.9)
			leftOrb.Light.Brightness = _rng:NextNumber(2.4, 3.8)

			local jitter0 = _rng:NextNumber(-2.4, 2.4)
			local jitter1 = _rng:NextNumber(-2.4, 2.4)
			outerBeam.CurveSize0 = jitter0
			outerBeam.CurveSize1 = jitter1
			coreBeam.CurveSize0 = jitter0 * 0.75
			coreBeam.CurveSize1 = jitter1 * 0.75
			torsoBeam.CurveSize0 = _rng:NextNumber(-2.0, 2.0)
			torsoBeam.CurveSize1 = _rng:NextNumber(-2.0, 2.0)

			bodyArcAccumulator += dt
			if bodyArcAccumulator >= 0.06 and #bodyAttachments >= 2 then
				bodyArcAccumulator = 0
				for _, bBeam in bodyBeams do
					local idx0 = _rng:NextInteger(1, #bodyAttachments)
					local idx1 = _rng:NextInteger(1, #bodyAttachments)
					if idx1 == idx0 then
						idx1 = (idx0 % #bodyAttachments) + 1
					end
					bBeam.Attachment0 = bodyAttachments[idx0]
					bBeam.Attachment1 = bodyAttachments[idx1]
					bBeam.CurveSize0 = _rng:NextNumber(-1.1, 1.1)
					bBeam.CurveSize1 = _rng:NextNumber(-1.1, 1.1)
				end
			end
		end)
	)

	_activeDrainVfx[casterUserId] = {
		Folder = folder,
		Connections = connections,
		ExtraInstances = extraInstances,
	}
end

local function renderEnemyWindupVfx(targetModel: Model, duration: number)
	if not targetModel.Parent then
		return
	end

	local existing = targetModel:FindFirstChild("EnemyWindupHighlight")
	if existing and existing:IsA("Highlight") then
		existing:Destroy()
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "EnemyWindupHighlight"
	highlight.Adornee = targetModel
	highlight.FillColor = Color3.fromRGB(255, 85, 35)
	highlight.OutlineColor = Color3.fromRGB(255, 210, 95)
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = targetModel

	local cleaned = false
	local staggerConn: RBXScriptConnection? = nil
	local ancestryConn: RBXScriptConnection? = nil

	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if staggerConn then
			staggerConn:Disconnect()
			staggerConn = nil
		end
		if ancestryConn then
			ancestryConn:Disconnect()
			ancestryConn = nil
		end
		if highlight.Parent then
			highlight:Destroy()
		end
	end

	staggerConn = targetModel:GetAttributeChangedSignal("IsStaggered"):Connect(function()
		if targetModel:GetAttribute("IsStaggered") == true then
			cleanup()
		end
	end)

	ancestryConn = targetModel.AncestryChanged:Connect(function(_, parent)
		if not parent then
			cleanup()
		end
	end)

	task.delay(duration, cleanup)
end

local function renderElectricExplosionVfx(origin: Vector3, radius: number)
	local lifetime = 0.38
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ElectricExplosionVfx"
	folder.Parent = parentContainer

	local shockwave = createVfxPart("ShockwaveSphere", Vector3.new(2, 2, 2), CFrame.new(origin), BOLT_COLOR_OUTER, folder)
	shockwave.Shape = Enum.PartType.Ball
	shockwave.Transparency = 0.2

	local coreFlash = createVfxPart("ExplosionCore", Vector3.new(3, 3, 3), CFrame.new(origin), BOLT_COLOR_CORE, folder)
	coreFlash.Shape = Enum.PartType.Ball
	coreFlash.Transparency = 0

	local light = Instance.new("PointLight")
	light.Color = BOLT_COLOR_OUTER
	light.Brightness = 8
	light.Range = math.max(radius * 2, 24)
	light.Parent = coreFlash

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(BOLT_COLOR_CORE, BOLT_COLOR_OUTER)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.18, 0.34)
	sparks.Speed = NumberRange.new(22, 48)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 3
	sparks.Rate = 0
	sparks.Parent = coreFlash
	sparks:Emit(30)

	local shockwaveSize = radius * 1.4
	local tweenInfo = TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	TweenService:Create(shockwave, tweenInfo, {
		Size = Vector3.new(shockwaveSize, shockwaveSize, shockwaveSize),
		Transparency = 1,
	}):Play()

	TweenService:Create(coreFlash, TweenInfo.new(lifetime * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 0.7, radius * 0.7, radius * 0.7),
		Transparency = 1,
	}):Play()

	TweenService:Create(light, tweenInfo, { Brightness = 0 }):Play()

	task.delay(lifetime + 0.08, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function renderLightningImpactVfx(hitPosition: Vector3, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "LightningImpactVfx"
	vfxFolder.Parent = parentContainer

	local fadeTweenInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local impactPart = createVfxPart(
		"ImpactFlash",
		Vector3.new(1.4, 1.4, 1.4),
		CFrame.new(hitPosition),
		palette.Core,
		vfxFolder
	)
	impactPart.Shape = Enum.PartType.Ball

	local impactLight = Instance.new("PointLight")
	impactLight.Color = palette.Light
	impactLight.Brightness = 5
	impactLight.Range = 16
	impactLight.Parent = impactPart

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.10, 0.18)
	sparks.Speed = NumberRange.new(12, 26)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Rate = 0
	sparks.Parent = impactPart
	sparks:Emit(14)

	TweenService:Create(impactPart, fadeTweenInfo, {
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
	}):Play()
	TweenService:Create(impactLight, fadeTweenInfo, { Brightness = 0 }):Play()

	task.delay(0.24, function()
		if vfxFolder.Parent then
			vfxFolder:Destroy()
		end
	end)
end

local function spawnBoltProjectile(
	origin: Vector3,
	direction: Vector3,
	speed: number,
	maxRange: number,
	projectileId: number?,
	isLocalPredicted: boolean,
	alignment: KarmaAlignment?
)
	if direction.Magnitude < 1e-3 then
		return
	end
	local palette = getPalette(alignment)
	local unitDir = direction.Unit
	local parentContainer: Instance = workspace.CurrentCamera or workspace

	-- Brief crisp hand muzzle flash
	local muzzleFolder = Instance.new("Folder")
	muzzleFolder.Name = "BoltMuzzleFlashVfx"
	muzzleFolder.Parent = parentContainer
	local muzzlePart = createVfxPart("MuzzleFlash", Vector3.new(0.85, 0.85, 0.85), CFrame.new(origin), palette.Core, muzzleFolder)
	muzzlePart.Shape = Enum.PartType.Ball
	local muzzleLight = Instance.new("PointLight")
	muzzleLight.Color = palette.Light
	muzzleLight.Brightness = 4.5
	muzzleLight.Range = 12
	muzzleLight.Parent = muzzlePart
	local muzzleTween = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(muzzlePart, muzzleTween, { Transparency = 1, Size = Vector3.new(0.1, 0.1, 0.1) }):Play()
	TweenService:Create(muzzleLight, muzzleTween, { Brightness = 0 }):Play()
	task.delay(0.12, function()
		if muzzleFolder.Parent then
			muzzleFolder:Destroy()
		end
	end)

	-- Flying electric bolt projectile
	local folder = Instance.new("Folder")
	folder.Name = "LightningBoltProjectileVfx"
	folder.Parent = parentContainer

	local startCf = CFrame.lookAt(origin, origin + unitDir)
	local core = createVfxPart("BoltCore", Vector3.new(0.22, 0.22, 2.4), startCf, palette.Core, folder)
	core.Transparency = 0
	local outer = createVfxPart("BoltOuter", Vector3.new(0.42, 0.42, 2.6), startCf, palette.Primary, folder)
	outer.Transparency = 0.45

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 4
	light.Range = 12
	light.Parent = core

	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, 0.14, 0)
	att0.Parent = core
	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -0.14, 0)
	att1.Parent = core

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Color = ColorSequence.new(palette.Core, palette.Primary)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Lifetime = 0.08
	trail.MinLength = 0.1
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = core

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	local localPlayer = Players.LocalPlayer
	if localPlayer and localPlayer.Character then
		rayParams.FilterDescendantsInstances = { localPlayer.Character }
	end

	local pos = origin
	local traveled = 0
	local cleaned = false
	local entry: ActiveBoltProjectile

	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if entry and entry.Conn then
			entry.Conn:Disconnect()
		end
		if projectileId and _activeBoltProjectiles[projectileId] == entry then
			_activeBoltProjectiles[projectileId] = nil
		end
		if isLocalPredicted then
			local idx = table.find(_localPredictedProjectiles, entry)
			if idx then
				table.remove(_localPredictedProjectiles, idx)
			end
		end
		if folder.Parent then
			folder:Destroy()
		end
	end

	local conn = RunService.RenderStepped:Connect(function(dt: number)
		if cleaned or not folder.Parent then
			cleanup()
			return
		end
		local stepDist = math.min(speed * dt, maxRange - traveled)
		if stepDist <= 1e-3 then
			cleanup()
			return
		end

		local stepVec = unitDir * stepDist
		local hit = workspace:Raycast(pos, stepVec, rayParams)
		if hit then
			local hitCf = CFrame.lookAt(hit.Position, hit.Position + unitDir)
			core.CFrame = hitCf
			outer.CFrame = hitCf
			cleanup()
			return
		end

		pos += stepVec
		traveled += stepDist
		local cf = CFrame.lookAt(pos, pos + unitDir)
		core.CFrame = cf
		outer.CFrame = cf

		if traveled >= (maxRange - 1e-3) then
			cleanup()
		end
	end)

	entry = {
		Folder = folder,
		Conn = conn,
		Cleanup = cleanup,
	}

	if projectileId then
		_activeBoltProjectiles[projectileId] = entry
	elseif isLocalPredicted then
		table.insert(_localPredictedProjectiles, entry)
	end
end

local function renderSkeletonFlashVfx(targetModel: Model)
	if not targetModel.Parent then
		return
	end

	local existing = targetModel:FindFirstChild("SkeletonXrayHighlight")
	if existing then
		existing:Destroy()
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "SkeletonXrayHighlight"
	highlight.Adornee = targetModel
	highlight.FillColor = Color3.fromRGB(8, 10, 16)
	highlight.FillTransparency = 0.15
	highlight.OutlineColor = Color3.fromRGB(200, 240, 255)
	highlight.OutlineTransparency = 0.05
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = targetModel

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local boneFolder = Instance.new("Folder")
	boneFolder.Name = "SkeletonXrayBones"
	boneFolder.Parent = parentContainer

	local boneColor = Color3.fromRGB(235, 250, 255)
	local function addBone(part: BasePart, size: Vector3, offset: CFrame?)
		local box = Instance.new("BoxHandleAdornment")
		box.Name = "Bone_" .. part.Name
		box.Adornee = part
		box.Size = size
		if offset then
			box.CFrame = offset
		end
		box.Color3 = boneColor
		box.Transparency = 0.05
		box.AlwaysOnTop = true
		box.ZIndex = 5
		box.Parent = boneFolder
	end

	local head = targetModel:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		addBone(head, Vector3.new(0.68, 0.72, 0.68), nil)
	end

	local torso = targetModel:FindFirstChild("UpperTorso") or targetModel:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		local h = torso.Size.Y
		local w = torso.Size.X
		-- Vertical spine rod
		addBone(torso, Vector3.new(0.22, h * 0.88, 0.22), nil)
		-- 3 horizontal rib bars
		for i = -1, 1 do
			addBone(torso, Vector3.new(w * 0.74, 0.14, 0.26), CFrame.new(0, i * (h * 0.24), 0))
		end
	end

	local limbNames = {
		"LeftUpperArm",
		"LeftLowerArm",
		"RightUpperArm",
		"RightLowerArm",
		"LeftUpperLeg",
		"LeftLowerLeg",
		"RightUpperLeg",
		"RightLowerLeg",
		"Left Arm",
		"Right Arm",
		"Left Leg",
		"Right Leg",
	}
	for _, limbName in limbNames do
		local limb = targetModel:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			addBone(limb, Vector3.new(0.18, limb.Size.Y * 0.84, 0.18), nil)
		end
	end

	-- Hold for 1 full rendered frame, then immediately destroy
	task.spawn(function()
		RunService.RenderStepped:Wait()
		RunService.RenderStepped:Wait()
		if highlight.Parent then
			highlight:Destroy()
		end
		if boneFolder.Parent then
			boneFolder:Destroy()
		end
	end)
end

function CombatVfxController.PlayLocalLightningBolt(origin: Vector3, hitPosition: Vector3)
	local delta = hitPosition - origin
	if delta.Magnitude < 1e-3 then
		return
	end
	local boltCfg = CombatConfig.LightningBolt
	spawnBoltProjectile(origin, delta.Unit, boltCfg.ProjectileSpeed, boltCfg.Range, nil, true, getLocalKarmaAlignment())
end

local function renderShockwaveVfx(origin: Vector3, direction: Vector3, maxRange: number, alignment: KarmaAlignment?)
	if direction.Magnitude < 1e-3 then
		return
	end
	local palette = getPalette(alignment)
	local unitDir = direction.Unit
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ShockwaveBlastVfx"
	folder.Parent = parentContainer

	local lookCf = CFrame.lookAt(origin, origin + unitDir)

	-- Bright palm flash + forward-streaming sparks
	local flash = createVfxPart("ShockwavePalmFlash", Vector3.new(1.6, 1.6, 1.6), lookCf, palette.Core, folder)
	flash.Shape = Enum.PartType.Ball
	flash.Transparency = 0.05

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 7
	light.Range = 20
	light.Parent = flash

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.14, 0.26)
	sparks.Speed = NumberRange.new(38, 68)
	sparks.SpreadAngle = Vector2.new(32, 32)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Drag = 3
	sparks.Rate = 0
	sparks.Parent = flash
	sparks:Emit(28)

	local flashTween = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(flash, flashTween, { Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }):Play()
	TweenService:Create(light, flashTween, { Brightness = 0 }):Play()

	-- 3 staggered expanding concussive energy rings rushing forward
	local travelDist = math.min(maxRange, 28)
	for i = 1, 3 do
		local delaySec = (i - 1) * 0.04
		local ringDuration = 0.24
		local startDiam = 2.0 + (i - 1) * 0.6
		local endDiam = 11.5 + (i - 1) * 2.2
		local ringColor = if i == 1 then palette.Core else palette.Primary

		task.delay(delaySec, function()
			if not folder.Parent then
				return
			end
			local startPos = origin + unitDir * 1.5
			local endPos = origin + unitDir * travelDist
			local ringStartCf = CFrame.lookAt(startPos, startPos + unitDir) * CFrame.Angles(0, math.rad(90), 0)
			local ringEndCf = CFrame.lookAt(endPos, endPos + unitDir) * CFrame.Angles(0, math.rad(90), 0)

			local ring = createVfxPart(
				"ShockwaveRing_" .. tostring(i),
				Vector3.new(0.22, startDiam, startDiam),
				ringStartCf,
				ringColor,
				folder
			)
			ring.Shape = Enum.PartType.Cylinder
			ring.Transparency = 0.15

			local tweenInfo = TweenInfo.new(ringDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(ring, tweenInfo, {
				CFrame = ringEndCf,
				Size = Vector3.new(0.08, endDiam, endDiam),
				Transparency = 1,
			}):Play()
		end)
	end

	task.delay(0.40, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function cleanupThrusterVfx(casterUserId: number)
	local list = _activeThrusterVfx[casterUserId]
	if not list then
		return
	end
	_activeThrusterVfx[casterUserId] = nil
	for _, inst in list do
		if inst.Parent then
			inst:Destroy()
		end
	end
end

local function startThrusterVfx(casterUserId: number, alignment: KarmaAlignment?)
	cleanupThrusterVfx(casterUserId)
	local palette = getPalette(alignment)
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	if not character then
		return
	end

	local created: { Instance } = {}
	local rightHand = character:FindFirstChild("RightHand")
	local leftHand = character:FindFirstChild("LeftHand")
	local isR15 = rightHand ~= nil and leftHand ~= nil

	local handTargets: { { Part: BasePart, Offset: Vector3 } } = {}
	if isR15 then
		if rightHand and rightHand:IsA("BasePart") then
			table.insert(handTargets, { Part = rightHand, Offset = Vector3.new(0, -rightHand.Size.Y * 0.5, 0) })
		end
		if leftHand and leftHand:IsA("BasePart") then
			table.insert(handTargets, { Part = leftHand, Offset = Vector3.new(0, -leftHand.Size.Y * 0.5, 0) })
		end
	else
		local rightArm = character:FindFirstChild("Right Arm")
		local leftArm = character:FindFirstChild("Left Arm")
		if rightArm and rightArm:IsA("BasePart") then
			table.insert(handTargets, { Part = rightArm, Offset = Vector3.new(0, -1, 0) })
		end
		if leftArm and leftArm:IsA("BasePart") then
			table.insert(handTargets, { Part = leftArm, Offset = Vector3.new(0, -1, 0) })
		end
	end

	for _, target in handTargets do
		local handPart = target.Part
		local att = Instance.new("Attachment")
		att.Name = "ThrusterJetAtt"
		att.Position = target.Offset
		att.Parent = handPart
		table.insert(created, att)

		local flare = Instance.new("Part")
		flare.Name = "ThrusterPalmFlare"
		flare.Shape = Enum.PartType.Ball
		flare.Size = Vector3.new(0.42, 0.42, 0.42)
		flare.Color = palette.Core
		flare.Material = Enum.Material.Neon
		flare.Transparency = 0.1
		flare.Anchored = false
		flare.CanCollide = false
		flare.CanQuery = false
		flare.CanTouch = false
		flare.Massless = true
		flare.CastShadow = false
		flare.CFrame = handPart.CFrame * CFrame.new(target.Offset)
		flare.Parent = handPart
		table.insert(created, flare)

		local weld = Instance.new("Weld")
		weld.Part0 = handPart
		weld.Part1 = flare
		weld.C0 = CFrame.new(target.Offset)
		weld.Parent = flare
		table.insert(created, weld)

		local light = Instance.new("PointLight")
		light.Name = "ThrusterJetLight"
		light.Color = palette.Light
		light.Brightness = 3.5
		light.Range = 10
		light.Parent = att
		table.insert(created, light)

		local jet = Instance.new("ParticleEmitter")
		jet.Name = "ThrusterJetParticles"
		jet.Color = ColorSequence.new(palette.Core, palette.Primary)
		jet.LightEmission = 1
		jet.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.48),
			NumberSequenceKeypoint.new(1, 0),
		})
		jet.Lifetime = NumberRange.new(0.10, 0.20)
		jet.Speed = NumberRange.new(16, 26)
		jet.EmissionDirection = Enum.NormalId.Bottom
		jet.SpreadAngle = Vector2.new(16, 16)
		jet.Rate = 50
		jet.Parent = att
		table.insert(created, jet)
	end

	_activeThrusterVfx[casterUserId] = created
end

local function renderThunderDropImpactVfx(origin: Vector3, radius: number, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ThunderDropImpactVfx"
	folder.Parent = parentContainer

	local groundPos = origin - Vector3.new(0, 2.4, 0)
	local ring = createVfxPart(
		"ThunderDropRing",
		Vector3.new(0.28, 3.0, 3.0),
		CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90)),
		palette.Primary,
		folder
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.08

	local dome = createVfxPart("ThunderDropDome", Vector3.new(3, 3, 3), CFrame.new(origin), palette.Core, folder)
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.15

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 9
	light.Range = math.max(radius * 2, 32)
	light.Parent = dome

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.18, 0.34)
	sparks.Speed = NumberRange.new(26, 56)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 3
	sparks.Rate = 0
	sparks.Parent = dome
	sparks:Emit(38)

	local tweenInfo = TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, tweenInfo, {
		Size = Vector3.new(0.10, radius * 2.0, radius * 2.0),
		Transparency = 1,
	}):Play()
	TweenService:Create(dome, tweenInfo, {
		Size = Vector3.new(radius * 1.1, radius * 1.1, radius * 1.1),
		Transparency = 1,
	}):Play()
	TweenService:Create(light, tweenInfo, { Brightness = 0 }):Play()

	task.delay(0.42, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function spawnGrenadeOrbVfx(projectileId: number, origin: Vector3, initialVel: Vector3, alignment: KarmaAlignment?)
	if _activeGrenadeVfx[projectileId] then
		_activeGrenadeVfx[projectileId].Cleanup()
	end
	local palette = getPalette(alignment)

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ShockGrenadeOrbVfx"
	folder.Parent = parentContainer

	local core = createVfxPart("GrenadeCore", Vector3.new(0.85, 0.85, 0.85), CFrame.new(origin), palette.Core, folder)
	core.Shape = Enum.PartType.Ball
	core.Transparency = 0.05

	local outer = createVfxPart("GrenadeOuter", Vector3.new(1.35, 1.35, 1.35), CFrame.new(origin), palette.Primary, folder)
	outer.Shape = Enum.PartType.Ball
	outer.Transparency = 0.55

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 4.5
	light.Range = 14
	light.Parent = core

	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, 0.25, 0)
	att0.Parent = core
	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -0.25, 0)
	att1.Parent = core

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Color = ColorSequence.new(palette.Core, palette.Primary)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Lifetime = 0.16
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = core

	local gravity = CombatConfig.ShockGrenade.Gravity
	local fuseDuration = CombatConfig.ShockGrenade.FuseDuration
	local startTime = os.clock()
	local cleaned = false
	local entry: ActiveGrenadeVfx

	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if entry and entry.Conn then
			entry.Conn:Disconnect()
		end
		if _activeGrenadeVfx[projectileId] == entry then
			_activeGrenadeVfx[projectileId] = nil
		end
		if folder.Parent then
			folder:Destroy()
		end
	end

	local conn = RunService.RenderStepped:Connect(function(dt: number)
		if cleaned or not folder.Parent then
			cleanup()
			return
		end
		if entry.Velocity.Magnitude > 1e-3 then
			entry.Velocity -= Vector3.new(0, gravity * dt, 0)
			entry.Position += entry.Velocity * dt
		end

		local elapsed = os.clock() - startTime
		local urgency = math.clamp(elapsed / math.max(0.2, fuseDuration), 0, 1)
		local freq = 14 + urgency * 28
		local pulse = 0.5 + 0.5 * math.sin(elapsed * freq)
		local cSize = 0.78 + pulse * (0.25 + urgency * 0.25)
		local oSize = 1.25 + pulse * (0.35 + urgency * 0.35)

		core.Size = Vector3.new(cSize, cSize, cSize)
		outer.Size = Vector3.new(oSize, oSize, oSize)
		core.CFrame = CFrame.new(entry.Position)
		outer.CFrame = CFrame.new(entry.Position)
		light.Brightness = 4 + pulse * 3.5

		if elapsed > (fuseDuration + 1.0) then
			cleanup()
		end
	end)

	entry = {
		Folder = folder,
		Core = core,
		Outer = outer,
		Light = light,
		Position = origin,
		Velocity = initialVel,
		StartTime = startTime,
		Conn = conn,
		Cleanup = cleanup,
	}
	_activeGrenadeVfx[projectileId] = entry
end

local function renderGrenadeDetonateVfx(origin: Vector3, radius: number, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ShockGrenadeDetonateVfx"
	folder.Parent = parentContainer

	local sphere = createVfxPart("GrenadeShockSphere", Vector3.new(2.5, 2.5, 2.5), CFrame.new(origin), palette.Primary, folder)
	sphere.Shape = Enum.PartType.Ball
	sphere.Transparency = 0.18

	local core = createVfxPart("GrenadeFlashCore", Vector3.new(3.2, 3.2, 3.2), CFrame.new(origin), palette.Core, folder)
	core.Shape = Enum.PartType.Ball
	core.Transparency = 0

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 9
	light.Range = math.max(radius * 2, 30)
	light.Parent = core

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.18, 0.32)
	sparks.Speed = NumberRange.new(24, 52)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 3
	sparks.Rate = 0
	sparks.Parent = core
	sparks:Emit(34)

	-- 6 jagged radial electric arcs
	for i = 1, 6 do
		local dir = Vector3.new(_rng:NextNumber(-1, 1), _rng:NextNumber(-0.3, 0.9), _rng:NextNumber(-1, 1)).Unit
		local arcLen = radius * _rng:NextNumber(0.55, 0.9)
		local pEnd = origin + dir * arcLen
		local mid = (origin + pEnd) * 0.5
		local arc = createVfxPart("GrenadeArc_" .. tostring(i), Vector3.new(0.16, 0.16, arcLen), CFrame.lookAt(mid, pEnd), BOLT_COLOR_CORE, folder)
		TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
	end

	local tweenInfo = TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(sphere, tweenInfo, {
		Size = Vector3.new(radius * 1.5, radius * 1.5, radius * 1.5),
		Transparency = 1,
	}):Play()
	TweenService:Create(core, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 0.75, radius * 0.75, radius * 0.75),
		Transparency = 1,
	}):Play()
	TweenService:Create(light, tweenInfo, { Brightness = 0 }):Play()

	task.delay(0.40, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function cleanupGrindVfx(casterUserId: number)
	local list = _activeGrindVfx[casterUserId]
	if not list then
		return
	end
	_activeGrindVfx[casterUserId] = nil
	for _, inst in list do
		if inst.Parent then
			inst:Destroy()
		end
	end
end

local function startGrindVfx(casterUserId: number, alignment: KarmaAlignment?)
	cleanupGrindVfx(casterUserId)
	local palette = getPalette(alignment)
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	if not character then
		return
	end

	local created: { Instance } = {}
	local leftFoot = character:FindFirstChild("LeftFoot")
	local rightFoot = character:FindFirstChild("RightFoot")
	local targets: { { Part: BasePart, Offset: Vector3 } } = {}

	if leftFoot and leftFoot:IsA("BasePart") and rightFoot and rightFoot:IsA("BasePart") then
		table.insert(targets, { Part = leftFoot, Offset = Vector3.new(0, -leftFoot.Size.Y * 0.5, 0) })
		table.insert(targets, { Part = rightFoot, Offset = Vector3.new(0, -rightFoot.Size.Y * 0.5, 0) })
	else
		local leftLeg = character:FindFirstChild("Left Leg")
		local rightLeg = character:FindFirstChild("Right Leg")
		if leftLeg and leftLeg:IsA("BasePart") then
			table.insert(targets, { Part = leftLeg, Offset = Vector3.new(0, -1, 0) })
		end
		if rightLeg and rightLeg:IsA("BasePart") then
			table.insert(targets, { Part = rightLeg, Offset = Vector3.new(0, -1, 0) })
		end
	end

	for _, target in targets do
		local att = Instance.new("Attachment")
		att.Name = "GrindSparkAtt"
		att.Position = target.Offset
		att.Parent = target.Part
		table.insert(created, att)

		local light = Instance.new("PointLight")
		light.Name = "GrindSparkLight"
		light.Color = palette.Light
		light.Brightness = 3.5
		light.Range = 10
		light.Parent = att
		table.insert(created, light)

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "GrindSparkParticles"
		sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Lifetime = NumberRange.new(0.12, 0.24)
		sparks.Speed = NumberRange.new(16, 30)
		sparks.EmissionDirection = Enum.NormalId.Back
		sparks.SpreadAngle = Vector2.new(28, 28)
		sparks.Rate = 55
		sparks.Parent = att
		table.insert(created, sparks)
	end

	_activeGrindVfx[casterUserId] = created
end

local function spawnIonicVortexVfx(
	projectileId: number,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	alignment: KarmaAlignment?
)
	if _activeVortexVfx[projectileId] then
		_activeVortexVfx[projectileId].Cleanup()
	end
	local palette = getPalette(alignment)
	local unitDir = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.new(0, 0, -1)
	local parentContainer: Instance = workspace.CurrentCamera or workspace

	local folder = Instance.new("Folder")
	folder.Name = "IonicVortexFunnelVfx"
	folder.Parent = parentContainer

	local corePart = createVfxPart("VortexCore", Vector3.new(2.2, 28, 2.2), CFrame.new(origin + Vector3.new(0, 14, 0)), palette.Core, folder)
	corePart.Shape = Enum.PartType.Cylinder
	corePart.Transparency = 0.35

	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 8
	light.Range = 36
	light.Parent = corePart

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.35, 0.65)
	sparks.Speed = NumberRange.new(24, 48)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(45, 45)
	sparks.Rate = 65
	sparks.Parent = corePart

	local rings: { { Part: Part, Height: number, Radius: number, Speed: number } } = {}
	for i = 1, 8 do
		local alpha = (i - 1) / 7
		local h = 1.5 + alpha * 26
		local diam = 3.5 + alpha * 13.5
		local ring = createVfxPart(
			"VortexRing_" .. tostring(i),
			Vector3.new(0.45, diam, diam),
			CFrame.new(origin + Vector3.new(0, h, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			if i % 2 == 0 then palette.Primary else palette.Secondary,
			folder
		)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.42 + alpha * 0.25
		table.insert(rings, { Part = ring, Height = h, Radius = diam * 0.5, Speed = 8 + i * 1.4 })
	end

	local pos = origin
	local startTime = os.clock()
	local cleaned = false
	local conn: RBXScriptConnection

	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if conn then
			conn:Disconnect()
		end
		if _activeVortexVfx[projectileId] then
			_activeVortexVfx[projectileId] = nil
		end
		if folder.Parent then
			folder:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function(dt: number)
		if cleaned or not folder.Parent then
			cleanup()
			return
		end
		pos += unitDir * speed * dt
		local t = os.clock() - startTime
		corePart.CFrame = CFrame.new(pos + Vector3.new(0, 14, 0)) * CFrame.Angles(0, t * 10, math.rad(90))
		for idx, r in rings do
			local wobbleX = math.sin(t * r.Speed + idx) * (0.4 + idx * 0.12)
			local wobbleZ = math.cos(t * r.Speed + idx) * (0.4 + idx * 0.12)
			r.Part.CFrame = CFrame.new(pos + Vector3.new(wobbleX, r.Height, wobbleZ))
				* CFrame.Angles(math.sin(t * 6 + idx) * 0.14, t * r.Speed, math.rad(90))
		end
		if t > (CombatConfig.IonicVortex.Duration + 1.5) then
			cleanup()
		end
	end)

	_activeVortexVfx[projectileId] = { Cleanup = cleanup }
end

local function renderIonicVortexEndVfx(origin: Vector3, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "IonicVortexEndVfx"
	folder.Parent = parentContainer

	local burst = createVfxPart("VortexEndBurst", Vector3.new(4, 4, 4), CFrame.new(origin + Vector3.new(0, 6, 0)), palette.Primary, folder)
	burst.Shape = Enum.PartType.Ball
	burst.Transparency = 0.2

	TweenService:Create(burst, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(30, 30, 30),
		Transparency = 1,
	}):Play()

	task.delay(0.34, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function cleanupKineticVfx(casterUserId: number)
	local active = _activeKineticVfx[casterUserId]
	if active then
		active.Cleanup()
	end
end

local function startKineticGrabVfx(casterUserId: number, targetPart: BasePart, alignment: KarmaAlignment?)
	cleanupKineticVfx(casterUserId)
	local palette = getPalette(alignment)
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	if not character or not targetPart.Parent then
		return
	end

	local hand: BasePart? = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local created: { Instance } = {}

	local att0 = Instance.new("Attachment")
	att0.Name = "KineticHandAtt"
	att0.Parent = hand
	table.insert(created, att0)

	local att1 = Instance.new("Attachment")
	att1.Name = "KineticTargetAtt"
	att1.Parent = targetPart
	table.insert(created, att1)

	local beam = Instance.new("Beam")
	beam.Name = "KineticTetherBeam"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(palette.Core, palette.Primary)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 10
	beam.Width0 = 0.25
	beam.Width1 = 0.45
	beam.Parent = hand
	table.insert(created, beam)

	local hl = Instance.new("Highlight")
	hl.Name = "KineticHoldHighlight"
	hl.Adornee = targetPart
	hl.FillColor = palette.Primary
	hl.OutlineColor = palette.Core
	hl.FillTransparency = 0.72
	hl.OutlineTransparency = 0.1
	hl.Parent = targetPart
	table.insert(created, hl)

	local light = Instance.new("PointLight")
	light.Name = "KineticHoldLight"
	light.Color = palette.Light
	light.Brightness = 3.5
	light.Range = 12
	light.Parent = targetPart
	table.insert(created, light)

	local cleaned = false
	local conn: RBXScriptConnection
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if conn then
			conn:Disconnect()
		end
		_activeKineticVfx[casterUserId] = nil
		for _, inst in created do
			if inst.Parent then
				inst:Destroy()
			end
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		if cleaned or not targetPart.Parent or not hand.Parent then
			cleanup()
			return
		end
		beam.CurveSize0 = _rng:NextNumber(-1.4, 1.4)
		beam.CurveSize1 = _rng:NextNumber(-1.4, 1.4)
	end)

	_activeKineticVfx[casterUserId] = { Cleanup = cleanup }
end

local function renderKineticThrowVfx(origin: Vector3, targetPart: BasePart?, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "KineticThrowVfx"
	folder.Parent = parentContainer

	local flash = createVfxPart("KineticReleaseFlash", Vector3.new(2.0, 2.0, 2.0), CFrame.new(origin), palette.Core, folder)
	flash.Shape = Enum.PartType.Ball
	TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
	}):Play()
	task.delay(0.22, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)

	if targetPart and targetPart.Parent then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, targetPart.Size.Y * 0.4, 0)
		a0.Parent = targetPart
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -targetPart.Size.Y * 0.4, 0)
		a1.Parent = targetPart

		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(palette.Core, palette.Primary)
		trail.LightEmission = 1
		trail.Lifetime = 0.20
		trail.Parent = targetPart

		task.delay(0.45, function()
			if trail.Parent then
				trail:Destroy()
			end
			if a0.Parent then
				a0:Destroy()
			end
			if a1.Parent then
				a1:Destroy()
			end
		end)
	end
end

local function renderRadarPulseVfx(origin: Vector3, range: number, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "RadarPulseWaveVfx"
	folder.Parent = parentContainer

	local dome = createVfxPart("RadarDome", Vector3.new(4, 4, 4), CFrame.new(origin), palette.Primary, folder)
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.62

	local groundRing = createVfxPart(
		"RadarGroundRing",
		Vector3.new(0.25, 4, 4),
		CFrame.new(origin - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		palette.Core,
		folder
	)
	groundRing.Shape = Enum.PartType.Cylinder
	groundRing.Transparency = 0.15

	TweenService:Create(dome, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(range * 1.4, range * 1.4, range * 1.4),
		Transparency = 1,
	}):Play()
	TweenService:Create(groundRing, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, range * 1.8, range * 1.8),
		Transparency = 1,
	}):Play()
	task.delay(0.92, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)

	-- Highlight nearby BlastShards & PowerSources through walls (AlwaysOnTop)
	local pingDuration = CombatConfig.RadarPulse.PingDuration
	local function pingTag(tag: string, fillColor: Color3, outlineColor: Color3)
		for _, inst in CollectionService:GetTagged(tag) do
			if not inst:IsDescendantOf(workspace) then
				continue
			end
			local pos: Vector3? = if inst:IsA("BasePart")
				then inst.Position
				elseif inst:IsA("Model") then inst:GetPivot().Position
				else nil
			if pos and (pos - origin).Magnitude <= range then
				local existing = inst:FindFirstChild("RadarPingHighlight")
				if existing then
					existing:Destroy()
				end
				local hl = Instance.new("Highlight")
				hl.Name = "RadarPingHighlight"
				hl.Adornee = inst
				hl.FillColor = fillColor
				hl.OutlineColor = outlineColor
				hl.FillTransparency = 0.35
				hl.OutlineTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Parent = inst

				task.delay(pingDuration, function()
					if hl.Parent then
						hl:Destroy()
					end
				end)
			end
		end
	end

	pingTag(CombatConfig.BlastShard.Tag, Color3.fromRGB(160, 245, 255), Color3.fromRGB(255, 255, 255))
	pingTag(CombatConfig.Drain.SourceTag, Color3.fromRGB(255, 215, 70), Color3.fromRGB(140, 230, 255))
end

local function renderShardCollectVfx(origin: Vector3, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "ShardCollectVfx"
	folder.Parent = parentContainer

	local flash = createVfxPart("ShardFlash", Vector3.new(1.8, 1.8, 1.8), CFrame.new(origin), palette.Core, folder)
	flash.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 6
	light.Range = 16
	light.Parent = flash

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.14, 0.24)
	sparks.Speed = NumberRange.new(14, 30)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 0
	sparks.Parent = flash
	sparks:Emit(18)

	TweenService:Create(flash, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
	}):Play()
	TweenService:Create(light, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	task.delay(0.28, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

local function renderLightningTetherVfx(casterUserId: number, hitPosition: Vector3, alignment: KarmaAlignment?)
	local palette = getPalette(alignment)
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	local hand: BasePart? = if character
		then (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
		else nil
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local parentContainer: Instance = workspace.CurrentCamera or workspace
	local folder = Instance.new("Folder")
	folder.Name = "LightningTetherVfx"
	folder.Parent = parentContainer

	local anchor = createVfxPart("TetherAnchor", Vector3.new(0.9, 0.9, 0.9), CFrame.new(hitPosition), palette.Core, folder)
	anchor.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = palette.Light
	light.Brightness = 5
	light.Range = 14
	light.Parent = anchor

	local att0 = Instance.new("Attachment")
	att0.Name = "TetherHandAtt"
	att0.Parent = hand
	local att1 = Instance.new("Attachment")
	att1.Name = "TetherAnchorAtt"
	att1.Parent = anchor

	local beam = Instance.new("Beam")
	beam.Name = "LightningTetherBeam"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(palette.Core, palette.Primary)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 10
	beam.Width0 = 0.28
	beam.Width1 = 0.16
	beam.Parent = folder

	local maxDur = CombatConfig.LightningTether.MaxPullDuration
	local startTime = os.clock()
	local conn: RBXScriptConnection
	local function cleanup()
		if conn then
			conn:Disconnect()
		end
		if att0.Parent then
			att0:Destroy()
		end
		if folder.Parent then
			folder:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		if not hand.Parent or not folder.Parent or (os.clock() - startTime) >= maxDur then
			cleanup()
			return
		end
		beam.CurveSize0 = _rng:NextNumber(-1.2, 1.2)
		beam.CurveSize1 = _rng:NextNumber(-1.2, 1.2)
	end)
end

local function onStateSync(snapshot: CombatStateSnapshot)
	_latestSnapshot = snapshot
	-- TODO: Forward read-only snapshot updates to HUD (Energy bar, Health bar, ActionState indicator).
end

local function onVfxBroadcast(payload: VfxBroadcastPayload)
	-- Client presentation only: spawn electric sparks, Amp trail, or drain arcs here.
	if payload.ActionId == "AmpMelee" then
		if payload.Origin then
			local forward = payload.Forward or payload.Direction or Vector3.new(0, 0, -1)
			renderAmpMeleeVfx(
				payload.Origin,
				forward,
				payload.ComboStep or 1,
				payload.HitPositions,
				payload.HitTargets,
				payload.KarmaAlignment
			)
		end
	elseif payload.ActionId == "LightningBolt" then
		local localPlayer = Players.LocalPlayer
		if not (localPlayer and payload.CasterUserId == localPlayer.UserId) then
			if payload.Origin and payload.Direction then
				local boltCfg = CombatConfig.LightningBolt
				spawnBoltProjectile(
					payload.Origin,
					payload.Direction,
					payload.Speed or boltCfg.ProjectileSpeed,
					payload.MaxRange or boltCfg.Range,
					payload.ProjectileId,
					false,
					payload.KarmaAlignment
				)
			end
		end
	elseif payload.ActionId == "LightningBoltImpact" then
		local localPlayer = Players.LocalPlayer
		if payload.ProjectileId and _activeBoltProjectiles[payload.ProjectileId] then
			_activeBoltProjectiles[payload.ProjectileId].Cleanup()
		elseif localPlayer and payload.CasterUserId == localPlayer.UserId and #_localPredictedProjectiles > 0 then
			_localPredictedProjectiles[1].Cleanup()
		end

		if payload.DidHit == true and payload.HitPosition then
			renderLightningImpactVfx(payload.HitPosition, payload.KarmaAlignment)
		end

		if
			payload.TriggerSkeletonFlash == true
			and payload.TargetModel
			and typeof(payload.TargetModel) == "Instance"
			and payload.TargetModel:IsA("Model")
		then
			renderSkeletonFlashVfx(payload.TargetModel)
		end
	elseif payload.ActionId == "Shockwave" then
		if payload.Origin and payload.Direction then
			renderShockwaveVfx(
				payload.Origin,
				payload.Direction,
				payload.MaxRange or CombatConfig.Shockwave.Range,
				payload.KarmaAlignment
			)
		end
	elseif payload.ActionId == "ThrustersStart" then
		startThrusterVfx(payload.CasterUserId, payload.KarmaAlignment)
	elseif payload.ActionId == "ThrustersStop" then
		cleanupThrusterVfx(payload.CasterUserId)
	elseif payload.ActionId == "ThunderDropStart" then
		cleanupThrusterVfx(payload.CasterUserId)
	elseif payload.ActionId == "ThunderDropImpact" then
		cleanupThrusterVfx(payload.CasterUserId)
		if payload.Origin then
			renderThunderDropImpactVfx(
				payload.Origin,
				payload.Radius or CombatConfig.ThunderDrop.BaseRadius,
				payload.KarmaAlignment
			)
		end
	elseif payload.ActionId == "ShockGrenadeThrow" then
		if payload.ProjectileId and payload.Origin and payload.Direction then
			spawnGrenadeOrbVfx(payload.ProjectileId, payload.Origin, payload.Direction, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "ShockGrenadeBounce" then
		if payload.ProjectileId and _activeGrenadeVfx[payload.ProjectileId] then
			local entry = _activeGrenadeVfx[payload.ProjectileId]
			if payload.Origin then
				entry.Position = payload.Origin
			end
			entry.Velocity = payload.Direction or Vector3.zero
		end
	elseif payload.ActionId == "ShockGrenadeDetonate" then
		if payload.ProjectileId and _activeGrenadeVfx[payload.ProjectileId] then
			_activeGrenadeVfx[payload.ProjectileId].Cleanup()
		end
		if payload.Origin then
			renderGrenadeDetonateVfx(
				payload.Origin,
				payload.MaxRange or CombatConfig.ShockGrenade.Radius,
				payload.KarmaAlignment
			)
		end
	elseif payload.ActionId == "GrindStart" then
		startGrindVfx(payload.CasterUserId, payload.KarmaAlignment)
	elseif payload.ActionId == "GrindStop" then
		cleanupGrindVfx(payload.CasterUserId)
	elseif payload.ActionId == "IonicVortexStart" then
		if payload.ProjectileId and payload.Origin and payload.Direction then
			spawnIonicVortexVfx(
				payload.ProjectileId,
				payload.Origin,
				payload.Direction,
				payload.Speed or CombatConfig.IonicVortex.TravelSpeed,
				payload.KarmaAlignment
			)
		end
	elseif payload.ActionId == "IonicVortexEnd" then
		if payload.ProjectileId and _activeVortexVfx[payload.ProjectileId] then
			_activeVortexVfx[payload.ProjectileId].Cleanup()
		end
		if payload.Origin then
			renderIonicVortexEndVfx(payload.Origin, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "KineticGrabStart" then
		if payload.TargetPart and typeof(payload.TargetPart) == "Instance" and payload.TargetPart:IsA("BasePart") then
			startKineticGrabVfx(payload.CasterUserId, payload.TargetPart, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "KineticGrabEnd" then
		cleanupKineticVfx(payload.CasterUserId)
	elseif payload.ActionId == "KineticThrow" then
		cleanupKineticVfx(payload.CasterUserId)
		if payload.Origin then
			renderKineticThrowVfx(payload.Origin, payload.TargetPart, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "RadarPulse" then
		if payload.Origin then
			renderRadarPulseVfx(payload.Origin, payload.MaxRange or CombatConfig.RadarPulse.Range, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "BlastShardCollected" then
		if payload.Origin then
			renderShardCollectVfx(payload.Origin, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "LightningTether" then
		if payload.HitPosition then
			renderLightningTetherVfx(payload.CasterUserId, payload.HitPosition, payload.KarmaAlignment)
		end
	elseif payload.ActionId == "DrainStart" then
		startDrainVfx(payload.CasterUserId, payload.Origin, payload.SourcePosition, payload.TargetPart)
	elseif payload.ActionId == "DrainStop" then
		cleanupDrainVfx(payload.CasterUserId)
	elseif payload.ActionId == "ElectricExplosion" then
		if payload.Origin then
			renderElectricExplosionVfx(payload.Origin, payload.Radius or 16)
		end
	end
end

function CombatVfxController.Start(stateSyncRemote: RemoteEvent, vfxBroadcastRemote: RemoteEvent)
	table.insert(_connections, stateSyncRemote.OnClientEvent:Connect(onStateSync))
	table.insert(_connections, vfxBroadcastRemote.OnClientEvent:Connect(onVfxBroadcast))
	table.insert(
		_connections,
		RunService.RenderStepped:Connect(function()
			local now = os.clock()
			for _, inst in CollectionService:GetTagged(CombatConfig.BlastShard.Tag) do
				if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
					local light = inst:FindFirstChildOfClass("PointLight")
					if not light then
						local newLight = Instance.new("PointLight")
						newLight.Color = Color3.fromRGB(95, 235, 255)
						newLight.Brightness = 3
						newLight.Range = 14
						newLight.Parent = inst
						light = newLight
					end
					if light then
						light.Brightness = 2.6 + math.sin(now * 3.2 + inst.Position.X) * 1.1
					end
					if not inst:FindFirstChild("ShardMicroSparks") then
						local sparks = Instance.new("ParticleEmitter")
						sparks.Name = "ShardMicroSparks"
						sparks.Color = ColorSequence.new(Color3.fromRGB(230, 252, 255), Color3.fromRGB(65, 200, 255))
						sparks.LightEmission = 1
						sparks.Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.14),
							NumberSequenceKeypoint.new(1, 0),
						})
						sparks.Lifetime = NumberRange.new(0.25, 0.5)
						sparks.Speed = NumberRange.new(1.5, 4.0)
						sparks.SpreadAngle = Vector2.new(180, 180)
						sparks.Rate = 5
						sparks.Parent = inst
					end
				end
			end
		end)
	)
	stateSyncRemote:FireServer()
end

function CombatVfxController.Stop()
	for _, connection in _connections do
		connection:Disconnect()
	end
	table.clear(_connections)

	local casterIds: { number } = {}
	for userId in _activeDrainVfx do
		table.insert(casterIds, userId)
	end
	for _, userId in casterIds do
		cleanupDrainVfx(userId)
	end
end

return CombatVfxController
