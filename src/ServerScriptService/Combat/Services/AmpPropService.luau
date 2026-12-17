--!strict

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
	KarmaAlignment: KarmaAlignment,
	HolsterPart: BasePart,
	HandPart: BasePart,
	IsR15: boolean,
	HolsterAt: number,
	TrailDisableAt: number,
}

local AmpPropService = {}

local _playerAmps: { [Player]: AmpRecord } = {}

local COLOR_METAL_DARK = Color3.fromRGB(40, 44, 52)
local COLOR_METAL_PRONG = Color3.fromRGB(72, 80, 92)
local COLOR_GRIP = Color3.fromRGB(24, 26, 32)
local COLOR_NEON_CYAN = Color3.fromRGB(70, 220, 255)

local HOLSTER_C0 = CFrame.new(0, 0.25, 0.68) * CFrame.Angles(0, 0, math.rad(32))
local HAND_C0_R15 = CFrame.new(0, -0.15, -0.40) * CFrame.Angles(math.rad(-80), 0, 0)
local HAND_C0_R6 = CFrame.new(0, -1.00, -0.45) * CFrame.Angles(math.rad(-80), 0, 0)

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

local function buildAmpModel(): (Model, Part, PointLight, Trail, { BasePart })
	local model = Instance.new("Model")
	model.Name = "AmpProp"

	local origin = CFrame.new(0, 0, 0)

	-- Main shaft (Handle)
	local handle = makePropPart(
		"Handle",
		Vector3.new(0.24, 3.0, 0.24),
		origin,
		COLOR_METAL_DARK,
		Enum.Material.Metal,
		model
	)

	-- Lower grip wrap
	local grip = makePropPart(
		"Grip",
		Vector3.new(0.30, 0.95, 0.30),
		origin * CFrame.new(0, -0.95, 0),
		COLOR_GRIP,
		Enum.Material.Fabric,
		model
	)
	weldToHandle(handle, grip)

	-- Upper tuning-fork collar
	local collar = makePropPart(
		"Collar",
		Vector3.new(0.32, 0.26, 0.88),
		origin * CFrame.new(0, 1.45, 0),
		COLOR_METAL_DARK,
		Enum.Material.Metal,
		model
	)
	weldToHandle(handle, collar)

	-- Twin curved conductive prongs
	local leftProng = makePropPart(
		"LeftProng",
		Vector3.new(0.16, 1.25, 0.16),
		origin * CFrame.new(0, 2.10, -0.44) * CFrame.Angles(math.rad(8), 0, 0),
		COLOR_METAL_PRONG,
		Enum.Material.Metal,
		model
	)
	weldToHandle(handle, leftProng)

	local rightProng = makePropPart(
		"RightProng",
		Vector3.new(0.16, 1.25, 0.16),
		origin * CFrame.new(0, 2.10, 0.44) * CFrame.Angles(math.rad(-8), 0, 0),
		COLOR_METAL_PRONG,
		Enum.Material.Metal,
		model
	)
	weldToHandle(handle, rightProng)

	-- Glowing cyan neon coils on the prongs
	local leftCoil = makePropPart(
		"LeftCoil",
		Vector3.new(0.22, 0.42, 0.22),
		origin * CFrame.new(0, 2.25, -0.47) * CFrame.Angles(math.rad(8), 0, 0),
		COLOR_NEON_CYAN,
		Enum.Material.Neon,
		model
	)
	leftCoil.CastShadow = false
	weldToHandle(handle, leftCoil)

	local rightCoil = makePropPart(
		"RightCoil",
		Vector3.new(0.22, 0.42, 0.22),
		origin * CFrame.new(0, 2.25, 0.47) * CFrame.Angles(math.rad(-8), 0, 0),
		COLOR_NEON_CYAN,
		Enum.Material.Neon,
		model
	)
	rightCoil.CastShadow = false
	weldToHandle(handle, rightCoil)

	-- Subtle conductive energy bridge at tip
	local tipCore = makePropPart(
		"TipCore",
		Vector3.new(0.10, 0.10, 0.84),
		origin * CFrame.new(0, 2.48, 0),
		COLOR_NEON_CYAN,
		Enum.Material.Neon,
		model
	)
	tipCore.Transparency = 0.25
	tipCore.CastShadow = false
	weldToHandle(handle, tipCore)

	local tipLight = Instance.new("PointLight")
	tipLight.Name = "AmpTipLight"
	tipLight.Color = COLOR_NEON_CYAN
	tipLight.Brightness = 1.6
	tipLight.Range = 8
	tipLight.Parent = tipCore

	-- Glowing cyan-white energy ribbon along the conductive prongs
	local trailTop = Instance.new("Attachment")
	trailTop.Name = "TrailTop"
	trailTop.Position = Vector3.new(0, 2.72, 0)
	trailTop.Parent = handle

	local trailBottom = Instance.new("Attachment")
	trailBottom.Name = "TrailBottom"
	trailBottom.Position = Vector3.new(0, 1.45, 0)
	trailBottom.Parent = handle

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
	energyTrail.Parent = handle

	model.PrimaryPart = handle
	return model, handle, tipLight, energyTrail, { leftCoil, rightCoil, tipCore }
end

local function setHolstered(record: AmpRecord)
	if not record.Model.Parent or not record.HolsterPart.Parent then
		return
	end
	record.Weld.Part0 = record.HolsterPart
	record.Weld.C0 = HOLSTER_C0
	record.TipLight.Brightness = 1.6
	record.EnergyTrail.Enabled = false
	record.Model:SetAttribute("AmpState", "Holstered")
end

local function setActive(record: AmpRecord)
	if not record.Model.Parent or not record.HandPart.Parent then
		return
	end
	record.Weld.Part0 = record.HandPart
	record.Weld.C0 = if record.IsR15 then HAND_C0_R15 else HAND_C0_R6
	record.TipLight.Brightness = 3.2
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

	local model, handle, tipLight, energyTrail, neonParts = buildAmpModel()
	model.Parent = character

	local attachWeld = Instance.new("Motor6D")
	attachWeld.Name = "AmpAttachWeld"
	attachWeld.Part0 = holsterPart
	attachWeld.Part1 = handle
	attachWeld.C0 = HOLSTER_C0
	attachWeld.Parent = handle

	local record: AmpRecord = {
		Model = model,
		Handle = handle,
		Weld = attachWeld,
		TipLight = tipLight,
		EnergyTrail = energyTrail,
		NeonParts = neonParts,
		KarmaAlignment = "Good",
		HolsterPart = holsterPart,
		HandPart = handPart,
		IsR15 = isR15,
		HolsterAt = 0,
		TrailDisableAt = 0,
	}

	_playerAmps[player] = record
	setHolstered(record)
end

function AmpPropService.EquipForSwing(player: Player)
	local record = _playerAmps[player]
	if not record or not record.Model.Parent then
		return
	end

	local activeDuration = CombatConfig.ComboWindowSeconds + 0.4
	local holsterAt = os.clock() + activeDuration
	record.HolsterAt = holsterAt
	setActive(record)

	task.delay(activeDuration, function()
		local current = _playerAmps[player]
		if not current or current ~= record or not current.Model.Parent then
			return
		end
		if os.clock() >= (current.HolsterAt - 1e-3) then
			setHolstered(current)
		end
	end)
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
