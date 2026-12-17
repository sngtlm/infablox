--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type KarmaAlignment = CombatTypes.KarmaAlignment

type AmpRecord = {
	Model: Model,
	Handle: BasePart,
	Weld: Motor6D,
	TipLight: PointLight,
	EnergyTrail: Trail,
	NeonParts: { BasePart },
	ArcBeams: { Beam },
	TipSparks: { ParticleEmitter },
	KarmaAlignment: KarmaAlignment,
	HolsterPart: BasePart,
	HandPart: BasePart,
	IsR15: boolean,
	IsAssetModel: boolean,
	Generation: number,
	TrailDisableAt: number,
}

local AmpPropService = {}

local _playerAmps: { [Player]: AmpRecord } = {}

local COLOR_METAL_DARK = Color3.fromRGB(40, 44, 52)
local COLOR_METAL_PRONG = Color3.fromRGB(72, 80, 92)
local COLOR_GRIP = Color3.fromRGB(24, 26, 32)
local COLOR_NEON_CYAN = Color3.fromRGB(70, 220, 255)

-- Procedural fallback offsets (+Y prong axis)
local HOLSTER_C0_PROC = CFrame.new(0, 0.25, 0.68) * CFrame.Angles(0, 0, math.rad(32))
local HAND_C0_R15_PROC = CFrame.new(0, -0.15, -0.40) * CFrame.Angles(math.rad(-80), 0, 0)
local HAND_C0_R6_PROC = CFrame.new(0, -1.00, -0.45) * CFrame.Angles(math.rad(-80), 0, 0)

-- Imported AmpModel offsets (-Z prong axis, +Z handle axis, +-X crossbar flat in XY plane)
local HOLSTER_Z_AXIS = Vector3.new(1, 1.15, 0).Unit -- Handle (+Z) points up-right over right shoulder; Prongs (-Z) point down-left toward left hip
local HOLSTER_Y_AXIS = Vector3.new(0, 0, 1) -- Flat normal points straight back so crossbar lies flush/parallel to the back
local HOLSTER_X_AXIS = HOLSTER_Y_AXIS:Cross(HOLSTER_Z_AXIS).Unit
local HOLSTER_C0_ASSET = CFrame.fromMatrix(Vector3.new(0.25, 0.45, 0.70), HOLSTER_X_AXIS, HOLSTER_Y_AXIS, HOLSTER_Z_AXIS)
local HAND_C0_R15_ASSET = CFrame.new(0, -0.15, -0.25) * CFrame.Angles(math.rad(12), 0, 0)
local HAND_C0_R6_ASSET = CFrame.new(0, -1.00, -0.25) * CFrame.Angles(math.rad(12), 0, 0)

local function makePropPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	if shape then
		part.Shape = shape
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = parent
	return part
end

local function weldToHandle(handle: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

local function createArcBeam(name: string, att0: Attachment, att1: Attachment, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(Color3.fromRGB(235, 252, 255), COLOR_NEON_CYAN)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 8
	beam.Width0 = 0.08
	beam.Width1 = 0.08
	beam.CurveSize0 = 0.14
	beam.CurveSize1 = -0.14
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.5, 0.05),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	beam.Parent = parent
	return beam
end

local function createTipSparks(name: string, parent: Attachment): ParticleEmitter
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = name
	sparks.Color = ColorSequence.new(Color3.fromRGB(235, 252, 255), COLOR_NEON_CYAN)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.10, 0.22)
	sparks.Speed = NumberRange.new(1.2, 3.2)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 6
	sparks.Parent = parent
	return sparks
end

local function createEnergyTrail(trailTop: Attachment, trailBottom: Attachment, parent: Instance): Trail
	local energyTrail = Instance.new("Trail")
	energyTrail.Name = "AmpEnergyTrail"
	energyTrail.Attachment0 = trailTop
	energyTrail.Attachment1 = trailBottom
	energyTrail.Enabled = false
	energyTrail.Lifetime = 0.16
	energyTrail.LightEmission = 1
	energyTrail.LightInfluence = 0
	energyTrail.FaceCamera = true
	energyTrail.MinLength = 0.08
	energyTrail.Color = ColorSequence.new(Color3.fromRGB(235, 250, 255), COLOR_NEON_CYAN)
	energyTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.55, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	energyTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	energyTrail.Parent = parent
	return energyTrail
end

local function buildFromAsset(template: Model): (Model?, BasePart?, PointLight?, Trail?, { BasePart }?, { Beam }?, { ParticleEmitter }?)
	local model = template:Clone()
	model.Name = "AmpProp"

	local handle = model.PrimaryPart or model:FindFirstChild("Handle", true)
	if not handle or not handle:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = handle

	local neonParts: { BasePart } = {}
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
			if desc ~= handle then
				local hasWeld = false
				for _, child in desc:GetChildren() do
					if child:IsA("WeldConstraint") and (child.Part0 == handle or child.Part1 == handle) then
						hasWeld = true
						break
					end
				end
				if not hasWeld then
					weldToHandle(handle, desc)
				end
			end
			if CollectionService:HasTag(desc, "AmpKarmaGlow") or desc.Name == "CenterEmitterCore" or string.sub(desc.Name, 1, 9) == "CoilGlow_" then
				desc.Material = Enum.Material.Neon
				desc.CastShadow = false
				table.insert(neonParts, desc)
			end
		end
	end

	local prongLeftAtt = model:FindFirstChild("ProngTipLeft", true)
	local prongRightAtt = model:FindFirstChild("ProngTipRight", true)
	local centerAtt = model:FindFirstChild("CenterEmitterAtt", true)
	local trailTop = model:FindFirstChild("TrailTop", true)
	local trailBottom = model:FindFirstChild("TrailBottom", true)

	if not (trailTop and trailTop:IsA("Attachment")) then
		local a = Instance.new("Attachment")
		a.Name = "TrailTop"
		a.Position = Vector3.new(-0.47, 0, -3.42)
		a.Parent = handle
		trailTop = a
	end
	if not (trailBottom and trailBottom:IsA("Attachment")) then
		local a = Instance.new("Attachment")
		a.Name = "TrailBottom"
		a.Position = Vector3.new(0.47, 0, -3.42)
		a.Parent = handle
		trailBottom = a
	end

	local lightParent: Instance = if centerAtt and centerAtt:IsA("Attachment") then centerAtt else handle
	local tipLight = Instance.new("PointLight")
	tipLight.Name = "AmpTipLight"
	tipLight.Color = COLOR_NEON_CYAN
	tipLight.Brightness = 1.6
	tipLight.Range = 9
	tipLight.Parent = lightParent

	local arcBeams: { Beam } = {}
	local tipSparks: { ParticleEmitter } = {}
	if prongLeftAtt and prongLeftAtt:IsA("Attachment") and prongRightAtt and prongRightAtt:IsA("Attachment") then
		table.insert(arcBeams, createArcBeam("AmpArc_LeftToRight", prongLeftAtt, prongRightAtt, handle))
		table.insert(tipSparks, createTipSparks("AmpSparks_Left", prongLeftAtt))
		table.insert(tipSparks, createTipSparks("AmpSparks_Right", prongRightAtt))
		if centerAtt and centerAtt:IsA("Attachment") then
			table.insert(arcBeams, createArcBeam("AmpArc_CenterToLeft", centerAtt, prongLeftAtt, handle))
			table.insert(arcBeams, createArcBeam("AmpArc_CenterToRight", centerAtt, prongRightAtt, handle))
			table.insert(tipSparks, createTipSparks("AmpSparks_Center", centerAtt))
		end
	end

	local energyTrail = createEnergyTrail(trailTop :: Attachment, trailBottom :: Attachment, handle)
	return model, handle, tipLight, energyTrail, neonParts, arcBeams, tipSparks
end

local function buildProceduralAmpModel(): (Model, BasePart, PointLight, Trail, { BasePart }, { Beam }, { ParticleEmitter })
	local model = Instance.new("Model")
	model.Name = "AmpProp"

	local origin = CFrame.new(0, 0, 0)
	local handle = makePropPart("Handle", Vector3.new(0.24, 3.0, 0.24), origin, COLOR_METAL_DARK, Enum.Material.Metal, model)
	local grip = makePropPart("Grip", Vector3.new(0.30, 0.95, 0.30), origin * CFrame.new(0, -0.95, 0), COLOR_GRIP, Enum.Material.Fabric, model)
	weldToHandle(handle, grip)
	local collar = makePropPart("Collar", Vector3.new(0.32, 0.26, 0.88), origin * CFrame.new(0, 1.45, 0), COLOR_METAL_DARK, Enum.Material.Metal, model)
	weldToHandle(handle, collar)
	local leftProng = makePropPart("LeftProng", Vector3.new(0.16, 1.25, 0.16), origin * CFrame.new(0, 2.10, -0.44) * CFrame.Angles(math.rad(8), 0, 0), COLOR_METAL_PRONG, Enum.Material.Metal, model)
	weldToHandle(handle, leftProng)
	local rightProng = makePropPart("RightProng", Vector3.new(0.16, 1.25, 0.16), origin * CFrame.new(0, 2.10, 0.44) * CFrame.Angles(math.rad(-8), 0, 0), COLOR_METAL_PRONG, Enum.Material.Metal, model)
	weldToHandle(handle, rightProng)
	local leftCoil = makePropPart("LeftCoil", Vector3.new(0.22, 0.42, 0.22), origin * CFrame.new(0, 2.25, -0.47) * CFrame.Angles(math.rad(8), 0, 0), COLOR_NEON_CYAN, Enum.Material.Neon, model)
	leftCoil.CastShadow = false
	weldToHandle(handle, leftCoil)
	local rightCoil = makePropPart("RightCoil", Vector3.new(0.22, 0.42, 0.22), origin * CFrame.new(0, 2.25, 0.47) * CFrame.Angles(math.rad(-8), 0, 0), COLOR_NEON_CYAN, Enum.Material.Neon, model)
	rightCoil.CastShadow = false
	weldToHandle(handle, rightCoil)
	local tipCore = makePropPart("TipCore", Vector3.new(0.10, 0.10, 0.84), origin * CFrame.new(0, 2.48, 0), COLOR_NEON_CYAN, Enum.Material.Neon, model)
	tipCore.Transparency = 0.25
	tipCore.CastShadow = false
	weldToHandle(handle, tipCore)

	local tipLight = Instance.new("PointLight")
	tipLight.Name = "AmpTipLight"
	tipLight.Color = COLOR_NEON_CYAN
	tipLight.Brightness = 1.6
	tipLight.Range = 8
	tipLight.Parent = tipCore

	local trailTop = Instance.new("Attachment")
	trailTop.Name = "TrailTop"
	trailTop.Position = Vector3.new(0, 2.72, 0)
	trailTop.Parent = handle

	local trailBottom = Instance.new("Attachment")
	trailBottom.Name = "TrailBottom"
	trailBottom.Position = Vector3.new(0, 1.45, 0)
	trailBottom.Parent = handle

	local energyTrail = createEnergyTrail(trailTop, trailBottom, handle)
	model.PrimaryPart = handle
	return model, handle, tipLight, energyTrail, { leftCoil, rightCoil, tipCore }, {}, {}
end

local function setHolstered(record: AmpRecord)
	if not record.Model.Parent or not record.HolsterPart.Parent then
		return
	end
	record.Weld.Part0 = record.HolsterPart
	record.Weld.C0 = if record.IsAssetModel then HOLSTER_C0_ASSET else HOLSTER_C0_PROC
	for _, part in record.NeonParts do
		part.Material = Enum.Material.Metal
	end
	record.TipLight.Enabled = false
	record.EnergyTrail.Enabled = false
	for _, beam in record.ArcBeams do
		if beam.Parent then
			beam.Enabled = false
		end
	end
	for _, sparks in record.TipSparks do
		if sparks.Parent then
			sparks.Enabled = false
		end
	end
	record.Model:SetAttribute("AmpState", "Holstered")
end

local function setActive(record: AmpRecord)
	if not record.Model.Parent or not record.HandPart.Parent then
		return
	end
	record.Weld.Part0 = record.HandPart
	if record.IsAssetModel then
		record.Weld.C0 = if record.IsR15 then HAND_C0_R15_ASSET else HAND_C0_R6_ASSET
	else
		record.Weld.C0 = if record.IsR15 then HAND_C0_R15_PROC else HAND_C0_R6_PROC
	end
	for _, part in record.NeonParts do
		part.Material = Enum.Material.Neon
	end
	record.TipLight.Enabled = true
	record.TipLight.Brightness = 3.2
	for _, beam in record.ArcBeams do
		if beam.Parent then
			beam.Enabled = true
		end
	end
	for _, sparks in record.TipSparks do
		if sparks.Parent then
			sparks.Enabled = true
		end
	end
	record.Model:SetAttribute("AmpState", "Active")
end

function AmpPropService.AttachToCharacter(player: Player, character: Model)
	AmpPropService.CleanupPlayer(player)

	local upperTorso = character:FindFirstChild("UpperTorso")
	local torso = character:FindFirstChild("Torso")
	local rightHand = character:FindFirstChild("RightHand")
	local rightArm = character:FindFirstChild("Right Arm")

	local isR15 = upperTorso ~= nil and rightHand ~= nil
	local holsterPart: Instance? = if isR15 then upperTorso else torso
	local handPart: Instance? = if isR15 then rightHand else rightArm

	if not holsterPart or not holsterPart:IsA("BasePart") or not handPart or not handPart:IsA("BasePart") then
		return
	end

	local existing = character:FindFirstChild("AmpProp")
	if existing then
		existing:Destroy()
	end

	local assets = ReplicatedStorage.Combat:FindFirstChild("Assets")
	local template = if assets then assets:FindFirstChild("AmpModel") else nil

	local model: Model
	local handle: BasePart
	local tipLight: PointLight
	local energyTrail: Trail
	local neonParts: { BasePart }
	local arcBeams: { Beam }
	local tipSparks: { ParticleEmitter }
	local isAssetModel = false

	if template and template:IsA("Model") then
		local builtModel, builtHandle, builtLight, builtTrail, builtNeons, builtBeams, builtSparks = buildFromAsset(template)
		if builtModel and builtHandle and builtLight and builtTrail and builtNeons and builtBeams and builtSparks then
			model = builtModel
			handle = builtHandle
			tipLight = builtLight
			energyTrail = builtTrail
			neonParts = builtNeons
			arcBeams = builtBeams
			tipSparks = builtSparks
			isAssetModel = true
		else
			model, handle, tipLight, energyTrail, neonParts, arcBeams, tipSparks = buildProceduralAmpModel()
		end
	else
		model, handle, tipLight, energyTrail, neonParts, arcBeams, tipSparks = buildProceduralAmpModel()
	end

	model.Parent = character

	local attachWeld = Instance.new("Motor6D")
	attachWeld.Name = "AmpAttachWeld"
	attachWeld.Part0 = holsterPart
	attachWeld.Part1 = handle
	attachWeld.C0 = if isAssetModel then HOLSTER_C0_ASSET else HOLSTER_C0_PROC
	attachWeld.Parent = handle

	local record: AmpRecord = {
		Model = model,
		Handle = handle,
		Weld = attachWeld,
		TipLight = tipLight,
		EnergyTrail = energyTrail,
		NeonParts = neonParts,
		ArcBeams = arcBeams,
		TipSparks = tipSparks,
		KarmaAlignment = "Good",
		HolsterPart = holsterPart,
		HandPart = handPart,
		IsR15 = isR15,
		IsAssetModel = isAssetModel,
		Generation = 0,
		TrailDisableAt = 0,
	}

	_playerAmps[player] = record
	setHolstered(record)
end

local function scheduleSwap(player: Player, equipped: boolean, swapDelay: number): boolean
	local record = _playerAmps[player]
	local character = player.Character
	if not record or not character or record.Model.Parent ~= character then
		return false
	end
	record.Generation += 1
	local generation = record.Generation
	task.delay(swapDelay, function()
		if _playerAmps[player] ~= record or generation ~= record.Generation
			or player.Character ~= character or record.Model.Parent ~= character then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			if equipped then
				setActive(record)
			else
				setHolstered(record)
			end
		end
	end)
	return true
end

function AmpPropService.EquipPersistent(player: Player, swapDelay: number): boolean
	return scheduleSwap(player, true, swapDelay)
end

function AmpPropService.UnequipPersistent(player: Player, swapDelay: number): boolean
	return scheduleSwap(player, false, swapDelay)
end

function AmpPropService.IsInHand(player: Player): boolean
	local record = _playerAmps[player]
	return record ~= nil and record.Model.Parent == player.Character and record.Weld.Part0 == record.HandPart
end

function AmpPropService.EquipForSwing(player: Player)
	local record = _playerAmps[player]
	if record and AmpPropService.IsInHand(player) then
		setActive(record)
	end
end

function AmpPropService.Sheathe(player: Player)
	local record = _playerAmps[player]
	if record then
		record.Generation += 1
		setHolstered(record)
	end
end

function AmpPropService.SetKarmaAlignment(player: Player, alignment: KarmaAlignment)
	local record = _playerAmps[player]
	if not record or not record.Model.Parent then
		return
	end
	record.KarmaAlignment = alignment
	local palette = CombatConfig.Karma.Palettes[alignment] or CombatConfig.Karma.Palettes.Good
	for _, part in record.NeonParts do
		if part.Parent then
			part.Color = palette.Primary
		end
	end
	for _, beam in record.ArcBeams do
		if beam.Parent then
			beam.Color = ColorSequence.new(palette.Core, palette.Primary)
		end
	end
	for _, sparks in record.TipSparks do
		if sparks.Parent then
			sparks.Color = ColorSequence.new(palette.Core, palette.Primary)
		end
	end
	if record.TipLight.Parent then
		record.TipLight.Color = palette.Light
	end
	if record.EnergyTrail.Parent then
		record.EnergyTrail.Color = ColorSequence.new(palette.Core, palette.Primary)
	end
end

function AmpPropService.ToggleSwingTrail(player: Player, comboStep: number, duration: number)
	local record = _playerAmps[player]
	if not record or not record.Model.Parent then
		return
	end

	local isFinisher = comboStep >= 3
	local palette = CombatConfig.Karma.Palettes[record.KarmaAlignment] or CombatConfig.Karma.Palettes.Good
	local trail = record.EnergyTrail
	trail.Lifetime = if isFinisher then 0.22 else 0.16
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isFinisher then 1.35 else 0.90),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Color = if isFinisher
		then ColorSequence.new(palette.Core, palette.Secondary)
		else ColorSequence.new(palette.Core, palette.Primary)
	trail.Enabled = true

	local disableAt = os.clock() + duration
	record.TrailDisableAt = disableAt

	task.delay(duration, function()
		local current = _playerAmps[player]
		if not current or current ~= record or not current.Model.Parent then
			return
		end
		if os.clock() >= (current.TrailDisableAt - 1e-3) then
			current.EnergyTrail.Enabled = false
		end
	end)
end

function AmpPropService.CleanupPlayer(player: Player)
	local record = _playerAmps[player]
	if record then
		_playerAmps[player] = nil
		if record.Model.Parent then
			record.Model:Destroy()
		end
	end
end

return AmpPropService
