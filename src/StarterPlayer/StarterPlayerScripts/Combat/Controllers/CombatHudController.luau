--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot

type CoreVisual = {
	Socket: Frame,
	Glow: Frame,
	Center: Frame,
	Stroke: UIStroke,
}

type ArcLinkVisual = {
	Bar: Frame,
	BaseRotation: number,
}

local CombatHudController = {}

local CORE_COUNT = 8
local RADAR_SIZE = 120
local RADAR_RADIUS = 50
local RADAR_RANGE = 90
local UPDATE_INTERVAL = 0.05

local COLOR_SOCKET = Color3.fromRGB(16, 22, 32)
local COLOR_SOCKET_STROKE = Color3.fromRGB(68, 92, 114)
local COLOR_ENERGY = Color3.fromRGB(70, 215, 255)
local COLOR_ENERGY_BRIGHT = Color3.fromRGB(190, 248, 255)
local COLOR_ENERGY_LOW = Color3.fromRGB(255, 110, 60)
local COLOR_KARMA_HERO = Color3.fromRGB(65, 198, 255)
local COLOR_KARMA_INFAMOUS = Color3.fromRGB(235, 90, 42)
local COLOR_VIGNETTE = Color3.fromRGB(155, 12, 18)
local COLOR_RETICLE_DEFAULT = Color3.fromRGB(215, 248, 255)
local COLOR_RETICLE_ENEMY = Color3.fromRGB(255, 70, 55)
local COLOR_RETICLE_ELECTRIC = Color3.fromRGB(255, 235, 80)
local COLOR_BLIP_ENEMY = Color3.fromRGB(255, 65, 55)
local COLOR_BLIP_POWER = Color3.fromRGB(70, 225, 255)

local _screenGui: ScreenGui? = nil
local _coreVisuals: { CoreVisual } = {}
local _arcLinks: { ArcLinkVisual } = {}
local _statusLabel: TextLabel? = nil
local _coreEmblem: Frame? = nil
local _coreEmblemStroke: UIStroke? = nil
local _karmaUpperSegs: { Frame } = {}
local _karmaLowerSegs: { Frame } = {}
local _shardsLabel: TextLabel? = nil
local _lastKnownMaxEnergy: number = 100
local _coreUpgradeFlashUntil: number = 0
local _vignetteFrame: Frame? = nil
local _vignetteEdges: { Frame } = {}
local _crosshairFrame: Frame? = nil
local _crosshairStroke: UIStroke? = nil
local _drainPromptLabel: TextLabel? = nil
local _blipLayer: Frame? = nil
local _enemyBlipPool: { Frame } = {}
local _powerBlipPool: { Frame } = {}

local _latestSnapshot: CombatStateSnapshot? = nil
local _connections: { RBXScriptConnection } = {}
local _accumulator = 0
local _reticleTransparency = 1
local _rng = Random.new()

local function getRootPart(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return character.PrimaryPart
end

local function isTaggedOrAncestorTagged(inst: Instance, tag: string): boolean
	local current: Instance? = inst
	while current and current ~= workspace do
		if CollectionService:HasTag(current, tag) then
			return true
		end
		current = current.Parent
	end
	return false
end

local function hasLivingHumanoidAncestor(inst: Instance): boolean
	local current: Instance? = inst
	while current and current ~= workspace do
		if current:IsA("Model") then
			local humanoid = current:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				return true
			end
		end
		current = current.Parent
	end
	return false
end

local function getInstanceWorldPosition(inst: Instance): Vector3?
	if not inst:IsDescendantOf(workspace) then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local root = getRootPart(inst) or inst:FindFirstChildWhichIsA("BasePart")
		if root then
			return root.Position
		end
		return inst:GetPivot().Position
	end
	return nil
end

local function isNearPowerSource(origin: Vector3, maxRange: number): boolean
	for _, tagged in CollectionService:GetTagged(CombatConfig.Drain.SourceTag) do
		local pos = getInstanceWorldPosition(tagged)
		if pos and (pos - origin).Magnitude <= maxRange then
			return true
		end
	end
	return false
end

local function ensureBlip(pool: { Frame }, index: number, namePrefix: string, color: Color3, parent: Frame): Frame
	local existing = pool[index]
	if existing then
		existing.Visible = true
		return existing
	end

	local dot = Instance.new("Frame")
	dot.Name = namePrefix .. tostring(index)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(7, 7)
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.ZIndex = 4
	dot.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot

	pool[index] = dot
	return dot
end

local function buildDamageVignette(gui: ScreenGui)
	local vignette = Instance.new("Frame")
	vignette.Name = "DamageVignette"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundTransparency = 1
	vignette.Active = false
	vignette.ZIndex = 1
	vignette.Parent = gui
	vignette:SetAttribute("VignetteOpacity", 0)
	_vignetteFrame = vignette

	local edgeSpecs = {
		{ Name = "TopEdge", Anchor = Vector2.new(0, 0), Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.28), Rot = 90 },
		{ Name = "BottomEdge", Anchor = Vector2.new(0, 1), Pos = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.28), Rot = -90 },
		{ Name = "LeftEdge", Anchor = Vector2.new(0, 0), Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.22, 1), Rot = 0 },
		{ Name = "RightEdge", Anchor = Vector2.new(1, 0), Pos = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.22, 1), Rot = 180 },
	}

	for _, spec in edgeSpecs do
		local edge = Instance.new("Frame")
		edge.Name = spec.Name
		edge.AnchorPoint = spec.Anchor
		edge.Position = spec.Pos
		edge.Size = spec.Size
		edge.BackgroundColor3 = COLOR_VIGNETTE
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		edge.Active = false
		edge.ZIndex = 1
		edge.Parent = vignette

		local gradient = Instance.new("UIGradient")
		gradient.Rotation = spec.Rot
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = edge

		table.insert(_vignetteEdges, edge)
	end
end

local function buildTopLeftKarmaAndBattery(gui: ScreenGui)
	local cluster = Instance.new("Frame")
	cluster.Name = "TopLeftCluster"
	cluster.Position = UDim2.new(0, 22, 0, 124)
	cluster.Size = UDim2.fromOffset(340, 100)
	cluster.BackgroundTransparency = 1
	cluster.ZIndex = 3
	cluster.Parent = gui

	-- 1. Karma Ring (56x56 circular badge, upper blue / lower burnt orange-red segments)
	local karmaRing = Instance.new("Frame")
	karmaRing.Name = "KarmaRing"
	karmaRing.Position = UDim2.fromOffset(4, 4)
	karmaRing.Size = UDim2.fromOffset(56, 56)
	karmaRing.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
	karmaRing.BackgroundTransparency = 0.22
	karmaRing.BorderSizePixel = 0
	karmaRing.ZIndex = 4
	karmaRing.Parent = cluster

	local karmaCorner = Instance.new("UICorner")
	karmaCorner.CornerRadius = UDim.new(0.5, 0)
	karmaCorner.Parent = karmaRing

	local karmaInnerStroke = Instance.new("UIStroke")
	karmaInnerStroke.Color = COLOR_SOCKET_STROKE
	karmaInnerStroke.Thickness = 1.5
	karmaInnerStroke.Transparency = 0.35
	karmaInnerStroke.Parent = karmaRing

	local emblem = Instance.new("Frame")
	emblem.Name = "CoreEmblem"
	emblem.AnchorPoint = Vector2.new(0.5, 0.5)
	emblem.Position = UDim2.fromScale(0.5, 0.5)
	emblem.Size = UDim2.fromOffset(18, 18)
	emblem.BackgroundColor3 = COLOR_KARMA_HERO
	emblem.BackgroundTransparency = 0.15
	emblem.BorderSizePixel = 0
	emblem.ZIndex = 5
	emblem.Parent = karmaRing

	local emblemCorner = Instance.new("UICorner")
	emblemCorner.CornerRadius = UDim.new(0.5, 0)
	emblemCorner.Parent = emblem

	local emblemStroke = Instance.new("UIStroke")
	emblemStroke.Color = COLOR_ENERGY_BRIGHT
	emblemStroke.Thickness = 1.5
	emblemStroke.Parent = emblem
	_coreEmblem = emblem
	_coreEmblemStroke = emblemStroke

	table.clear(_karmaUpperSegs)
	table.clear(_karmaLowerSegs)
	-- Segmented Karma outer arcs (4 upper blue, 4 lower orange/red)
	local ringAngles = { -150, -110, -70, -30, 30, 70, 110, 150 }
	for idx, deg in ringAngles do
		local rad = math.rad(deg)
		local seg = Instance.new("Frame")
		seg.Name = "KarmaSeg_" .. tostring(idx)
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Size = UDim2.fromOffset(14, 4)
		seg.Position = UDim2.fromOffset(28 + math.cos(rad) * 27, 28 + math.sin(rad) * 27)
		seg.Rotation = deg + 90
		seg.BackgroundColor3 = if deg < 0 then COLOR_KARMA_HERO else COLOR_KARMA_INFAMOUS
		seg.BorderSizePixel = 0
		seg.ZIndex = 5
		seg.Parent = karmaRing

		local segCorner = Instance.new("UICorner")
		segCorner.CornerRadius = UDim.new(0.5, 0)
		segCorner.Parent = seg
		if deg < 0 then
			table.insert(_karmaUpperSegs, seg)
		else
			table.insert(_karmaLowerSegs, seg)
		end
	end

	-- 2. Curved Battery Core Arc (8 glowing nodes curving gently downward to the right)
	local arcContainer = Instance.new("Frame")
	arcContainer.Name = "BatteryArc"
	arcContainer.Size = UDim2.fromScale(1, 1)
	arcContainer.BackgroundTransparency = 1
	arcContainer.ZIndex = 3
	arcContainer.Parent = cluster

	local coreCenters: { Vector2 } = {
		Vector2.new(80, 20),
		Vector2.new(108, 36),
		Vector2.new(142, 29),
		Vector2.new(169, 14),
		Vector2.new(204, 24),
		Vector2.new(230, 43),
		Vector2.new(263, 33),
		Vector2.new(294, 21),
	}

	-- Electric arc lines connecting adjacent nodes (behind sockets)
	for i = 1, CORE_COUNT - 1 do
		local p0 = coreCenters[i]
		local p1 = coreCenters[i + 1]
		local delta = p1 - p0
		local mid = (p0 + p1) * 0.5
		local length = delta.Magnitude
		local baseRot = math.deg(math.atan2(delta.Y, delta.X))

		local link = Instance.new("Frame")
		link.Name = "ArcLink_" .. tostring(i)
		link.AnchorPoint = Vector2.new(0.5, 0.5)
		link.Position = UDim2.fromOffset(mid.X, mid.Y)
		link.Size = UDim2.fromOffset(length, 2)
		link.Rotation = baseRot
		link.BackgroundColor3 = COLOR_ENERGY_BRIGHT
		link.BackgroundTransparency = 0.2
		link.BorderSizePixel = 0
		link.ZIndex = 3
		link.Parent = arcContainer

		table.insert(_arcLinks, {
			Bar = link,
			BaseRotation = baseRot,
		})
	end

	-- 8 Battery Core sockets + glowing cores
	for i = 1, CORE_COUNT do
		local center = coreCenters[i]
		local socket = Instance.new("Frame")
		socket.Name = "BatteryCore_" .. tostring(i)
		socket.AnchorPoint = Vector2.new(0.5, 0.5)
		socket.Position = UDim2.fromOffset(center.X, center.Y)
		socket.Size = UDim2.fromOffset(22, 22)
		socket.BackgroundColor3 = COLOR_SOCKET
		socket.BackgroundTransparency = 0.15
		socket.BorderSizePixel = 0
		socket.ZIndex = 4
		socket.Parent = arcContainer
		socket:SetAttribute("FillAlpha", 1)

		local socketCorner = Instance.new("UICorner")
		socketCorner.CornerRadius = UDim.new(0.5, 0)
		socketCorner.Parent = socket

		local socketStroke = Instance.new("UIStroke")
		socketStroke.Color = COLOR_SOCKET_STROKE
		socketStroke.Thickness = 1.5
		socketStroke.Transparency = 0.3
		socketStroke.Parent = socket

		local glow = Instance.new("Frame")
		glow.Name = "CoreGlow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.fromOffset(14, 14)
		glow.BackgroundColor3 = COLOR_ENERGY
		glow.BackgroundTransparency = 0.05
		glow.BorderSizePixel = 0
		glow.ZIndex = 5
		glow.Parent = socket

		local glowCorner = Instance.new("UICorner")
		glowCorner.CornerRadius = UDim.new(0.5, 0)
		glowCorner.Parent = glow

		local glowStroke = Instance.new("UIStroke")
		glowStroke.Color = COLOR_ENERGY_BRIGHT
		glowStroke.Thickness = 1.5
		glowStroke.Transparency = 0.2
		glowStroke.Parent = glow

		local coreCenter = Instance.new("Frame")
		coreCenter.Name = "CoreCenter"
		coreCenter.AnchorPoint = Vector2.new(0.5, 0.5)
		coreCenter.Position = UDim2.fromScale(0.5, 0.5)
		coreCenter.Size = UDim2.fromOffset(7, 7)
		coreCenter.BackgroundColor3 = COLOR_ENERGY_BRIGHT
		coreCenter.BorderSizePixel = 0
		coreCenter.ZIndex = 6
		coreCenter.Parent = glow

		local centerCorner = Instance.new("UICorner")
		centerCorner.CornerRadius = UDim.new(0.5, 0)
		centerCorner.Parent = coreCenter

		table.insert(_coreVisuals, {
			Socket = socket,
			Glow = glow,
			Center = coreCenter,
			Stroke = glowStroke,
		})
	end

	-- Subtle floating status text (only shown for STAGGERED or AMP x1..x3)
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusText"
	statusLabel.Position = UDim2.fromOffset(72, 64)
	statusLabel.Size = UDim2.fromOffset(140, 20)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.Text = ""
	statusLabel.TextSize = 13
	statusLabel.TextColor3 = COLOR_ENERGY_BRIGHT
	statusLabel.TextStrokeColor3 = Color3.fromRGB(6, 10, 16)
	statusLabel.TextStrokeTransparency = 0.35
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.ZIndex = 5
	statusLabel.Parent = cluster
	_statusLabel = statusLabel

	local shardsLabel = Instance.new("TextLabel")
	shardsLabel.Name = "ShardsText"
	shardsLabel.Position = UDim2.fromOffset(4, 66)
	shardsLabel.Size = UDim2.fromOffset(120, 16)
	shardsLabel.BackgroundTransparency = 1
	shardsLabel.Font = Enum.Font.GothamMedium
	shardsLabel.TextSize = 11
	shardsLabel.TextColor3 = COLOR_ENERGY_BRIGHT
	shardsLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	shardsLabel.TextStrokeTransparency = 0.3
	shardsLabel.TextXAlignment = Enum.TextXAlignment.Left
	shardsLabel.Text = "Shards: 0/3"
	shardsLabel.ZIndex = 5
	shardsLabel.Parent = cluster
	_shardsLabel = shardsLabel
end

local function buildMiniRadar(gui: ScreenGui)
	local radar = Instance.new("Frame")
	radar.Name = "MiniRadar"
	radar.AnchorPoint = Vector2.new(1, 1)
	radar.Position = UDim2.new(1, -24, 1, -24)
	radar.Size = UDim2.fromOffset(RADAR_SIZE, RADAR_SIZE)
	radar.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
	radar.BackgroundTransparency = 0.30
	radar.BorderSizePixel = 0
	radar.ClipsDescendants = true
	radar.ZIndex = 3
	radar.Parent = gui

	local radarCorner = Instance.new("UICorner")
	radarCorner.CornerRadius = UDim.new(0.5, 0)
	radarCorner.Parent = radar

	local radarStroke = Instance.new("UIStroke")
	radarStroke.Color = Color3.fromRGB(110, 165, 190)
	radarStroke.Thickness = 2
	radarStroke.Transparency = 0.25
	radarStroke.Parent = radar

	local innerRing = Instance.new("Frame")
	innerRing.Name = "InnerRangeRing"
	innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRing.Size = UDim2.fromOffset(66, 66)
	innerRing.BackgroundTransparency = 1
	innerRing.ZIndex = 3
	innerRing.Parent = radar

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(0.5, 0)
	innerCorner.Parent = innerRing

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = Color3.fromRGB(110, 165, 190)
	innerStroke.Thickness = 1
	innerStroke.Transparency = 0.78
	innerStroke.Parent = innerRing

	local blipLayer = Instance.new("Frame")
	blipLayer.Name = "BlipLayer"
	blipLayer.Size = UDim2.fromScale(1, 1)
	blipLayer.BackgroundTransparency = 1
	blipLayer.ZIndex = 4
	blipLayer.Parent = radar
	_blipLayer = blipLayer

	-- Local player center dot
	local playerMarker = Instance.new("Frame")
	playerMarker.Name = "PlayerMarker"
	playerMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	playerMarker.Position = UDim2.fromScale(0.5, 0.5)
	playerMarker.Size = UDim2.fromOffset(8, 8)
	playerMarker.BackgroundColor3 = Color3.fromRGB(235, 250, 255)
	playerMarker.BorderSizePixel = 0
	playerMarker.ZIndex = 5
	playerMarker.Parent = radar

	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(0.5, 0)
	markerCorner.Parent = playerMarker

	local markerStroke = Instance.new("UIStroke")
	markerStroke.Color = COLOR_ENERGY
	markerStroke.Thickness = 1.5
	markerStroke.Parent = playerMarker
end

local function buildReticleAndPrompt(gui: ScreenGui)
	-- Clean hollow circular electric aim reticle (zero center dot or inner obstructions)
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(26, 26)
	crosshair.BackgroundTransparency = 1
	crosshair.Visible = false
	crosshair.ZIndex = 5
	crosshair.Parent = gui
	crosshair:SetAttribute("ReticleMode", "Default")
	_crosshairFrame = crosshair

	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = crosshair

	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = COLOR_RETICLE_DEFAULT
	ringStroke.Thickness = 2
	ringStroke.Transparency = 1
	ringStroke.Parent = crosshair
	_crosshairStroke = ringStroke

	-- Minimal borderless bottom-center prompt
	local promptLabel = Instance.new("TextLabel")
	promptLabel.Name = "DrainPrompt"
	promptLabel.AnchorPoint = Vector2.new(0.5, 1)
	promptLabel.Position = UDim2.new(0.5, 0, 1, -98)
	promptLabel.Size = UDim2.fromOffset(260, 28)
	promptLabel.BackgroundTransparency = 1
	promptLabel.Font = Enum.Font.GothamBold
	promptLabel.Text = "Hold [E] Drain Power"
	promptLabel.TextSize = 15
	promptLabel.TextColor3 = Color3.fromRGB(235, 250, 255)
	promptLabel.TextStrokeColor3 = Color3.fromRGB(6, 10, 16)
	promptLabel.TextStrokeTransparency = 0.25
	promptLabel.Visible = false
	promptLabel.ZIndex = 5
	promptLabel.Parent = gui
	_drainPromptLabel = promptLabel
end

local _refreshAmp: ((CombatStateSnapshot?) -> ())? = nil

local function buildAmpSlot(gui: ScreenGui)
	local slot = Instance.new("Frame")
	slot.Name = "AmpSlot"
	slot.AnchorPoint = Vector2.new(0.5, 1)
	slot.Position = UDim2.new(0.5, 0, 1, -22)
	slot.Size = UDim2.fromOffset(64, 64)
	slot.BackgroundTransparency = 0.1
	slot.BorderSizePixel = 0
	slot.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 11)
	corner.Parent = slot
	local outline = Instance.new("UIStroke")
	outline.Parent = slot

	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.Position = UDim2.fromOffset(5, 5)
	key.Size = UDim2.fromOffset(17, 17)
	key.Font = Enum.Font.GothamBold
	key.TextSize = 12
	key.Text = "1"
	key.TextColor3 = Color3.fromRGB(235, 243, 255)
	key.BackgroundColor3 = Color3.fromRGB(49, 59, 75)
	key.Parent = slot
	local badge = Instance.new("UICorner")
	badge.CornerRadius = UDim.new(0, 4)
	badge.Parent = key

	local label = Instance.new("TextLabel")
	label.Name = "Weapon"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, 24)
	label.Position = UDim2.fromOffset(0, 22)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 17
	label.Text = "AMP"
	label.Parent = slot
	local bar = Instance.new("Frame")
	bar.Name = "Active"
	bar.Position = UDim2.fromOffset(18, 51)
	bar.Size = UDim2.fromOffset(28, 3)
	bar.BorderSizePixel = 0
	bar.Parent = slot
	local function refresh(snapshot: CombatStateSnapshot?)
		local active = snapshot ~= nil and snapshot.AmpEquipped
		local palette = CombatConfig.Karma.Palettes[if snapshot then snapshot.KarmaAlignment else "Good"]
		local slate = Color3.fromRGB(12, 16, 24)
		slot.BackgroundColor3 = if active then slate:Lerp(palette.Primary, 0.24) else slate
		outline.Color = if active then palette.Primary else Color3.fromRGB(83, 96, 115)
		outline.Thickness = if active then 2.5 else 1.5
		label.TextColor3 = if active then palette.Core else Color3.fromRGB(163, 176, 194)
		bar.BackgroundColor3 = palette.Primary
		bar.Visible = active
	end
	_refreshAmp = refresh
	refresh(_latestSnapshot)
end

local CONTROLS_OVERLAY_LINES: { string } = table.freeze({
	"1 — Equip / Unequip Amp",
	"LMB — Amp Melee (3-hit combo on ground) / Thunder Drop (airborne, not aiming)",
	"RMB — Aim",
	"RMB + LMB / Q — Lightning Bolt (also throws held object during Kinetic Pulse)",
	"Hold E — Drain Power",
	"F — Electric Blast (Shockwave)",
	"G — Shock Grenade",
	"C — Kinetic Pulse (Grab / Throw)",
	"V — Lightning Tether",
	"X — Ionic Vortex",
	"Z — Radar Pulse",
	"Hold Shift — Sprint",
	"Hold Space (mid-air) — Static Thrusters",
	"Space — Wall-Jump near a wall / Rail Jump-Off / Mantle",
	"K — Toggle Karma (Good / Evil)",
})

local function buildControlsOverlay(gui: ScreenGui)
	local container = Instance.new("Frame")
	container.Name = "ControlsOverlay"
	container.AnchorPoint = Vector2.new(0, 1)
	container.Position = UDim2.new(0, 22, 1, -22)
	container.Size = UDim2.fromOffset(0, 0)
	container.AutomaticSize = Enum.AutomaticSize.XY
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.Active = false
	container.Interactable = false
	container.ZIndex = 3
	container.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = container

	for index, lineText in CONTROLS_OVERLAY_LINES do
		local label = Instance.new("TextLabel")
		label.Name = "ControlLine_" .. tostring(index)
		label.LayoutOrder = index
		label.Size = UDim2.fromOffset(0, 0)
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Active = false
		label.Interactable = false
		label.ZIndex = 3
		label.Font = Enum.Font.GothamMedium
		label.Text = lineText
		label.TextSize = 12
		label.TextColor3 = Color3.fromRGB(245, 250, 255)
		label.TextTransparency = 0.12
		label.TextStrokeColor3 = Color3.fromRGB(6, 10, 16)
		label.TextStrokeTransparency = 0.35
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextWrapped = false
		label.Parent = container
	end
end

local function buildHud(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("CombatHud")
	if existing then
		existing:Destroy()
	end

	table.clear(_coreVisuals)
	table.clear(_arcLinks)
	table.clear(_vignetteEdges)
	table.clear(_enemyBlipPool)
	table.clear(_powerBlipPool)

	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	_screenGui = gui

	buildDamageVignette(gui)
	buildTopLeftKarmaAndBattery(gui)
	buildMiniRadar(gui)
	buildReticleAndPrompt(gui)
	buildControlsOverlay(gui)
	buildAmpSlot(gui)
end

local function refreshBatteryAndVignette(now: number)
	local snapshot = _latestSnapshot
	if not snapshot then
		return
	end

	local maxEnergy = math.max(snapshot.MaxEnergy, 1)
	local energyRatio = math.clamp(snapshot.Energy / maxEnergy, 0, 1)
	local scaledCores = energyRatio * CORE_COUNT
	local isDraining = snapshot.ActionState == "Draining"
	local isLowEnergy = snapshot.Energy < CombatConfig.LightningBolt.EnergyCost

	local drainPulse = if isDraining then (0.5 + 0.5 * math.sin(now * 12)) else 0
	local lowPulse = if isLowEnergy then (0.5 + 0.5 * math.sin(now * 8)) else 0

	for i, core in _coreVisuals do
		local alpha = math.clamp(scaledCores - (i - 1), 0, 1)
		core.Socket:SetAttribute("FillAlpha", alpha)

		if isLowEnergy and i == 1 then
			local warnSize = 8 + math.floor(4 * lowPulse)
			core.Glow.Size = UDim2.fromOffset(warnSize, warnSize)
			core.Glow.BackgroundColor3 = COLOR_ENERGY_LOW
			core.Glow.BackgroundTransparency = 0.25 + (1 - lowPulse) * 0.45
			core.Center.BackgroundTransparency = 0.5
			core.Stroke.Color = COLOR_ENERGY_LOW
			core.Stroke.Transparency = 0.2 + (1 - lowPulse) * 0.5
		elseif alpha > 0.01 then
			local sizePx = 5 + alpha * 9 + (if isDraining then drainPulse * 2 else 0)
			core.Glow.Size = UDim2.fromOffset(sizePx, sizePx)
			core.Glow.BackgroundColor3 = if isDraining then COLOR_ENERGY:Lerp(COLOR_ENERGY_BRIGHT, drainPulse) else COLOR_ENERGY
			core.Glow.BackgroundTransparency = 1 - (0.2 + alpha * 0.78)
			core.Center.BackgroundTransparency = 1 - alpha
			core.Stroke.Color = COLOR_ENERGY_BRIGHT
			core.Stroke.Transparency = 1 - alpha * (if isDraining then 1 else 0.75)
		else
			core.Glow.Size = UDim2.fromOffset(4, 4)
			core.Glow.BackgroundTransparency = 1
			core.Center.BackgroundTransparency = 1
			core.Stroke.Transparency = 1
		end
	end

	-- Animate electric arc links between charged nodes
	for i, link in _arcLinks do
		local nextAlpha = math.clamp(scaledCores - i, 0, 1)
		local active = nextAlpha > 0.05 or (isDraining and i <= math.ceil(scaledCores))
		if active then
			local jitter = if isDraining then _rng:NextNumber(-9, 9) else _rng:NextNumber(-4, 4)
			link.Bar.Visible = true
			link.Bar.Rotation = link.BaseRotation + jitter
			link.Bar.BackgroundTransparency = if isDraining
				then _rng:NextNumber(0, 0.25)
				else _rng:NextNumber(0.25, 0.65)
			link.Bar.Size = UDim2.fromOffset(link.Bar.Size.X.Offset, if isDraining then 3 else 2)
		else
			link.Bar.Visible = false
		end
	end

	-- Karma Ring & Battery Core Karma Recoloring
	local isEvil = snapshot.KarmaAlignment == "Evil"
	local karmaPalette = if isEvil then CombatConfig.Karma.Palettes.Evil else CombatConfig.Karma.Palettes.Good
	if _coreEmblem then
		_coreEmblem.BackgroundColor3 = karmaPalette.Primary
	end
	if _coreEmblemStroke then
		_coreEmblemStroke.Color = karmaPalette.Core
	end
	for _, seg in _karmaUpperSegs do
		seg.BackgroundTransparency = if isEvil then 0.72 else 0
	end
	for _, seg in _karmaLowerSegs do
		seg.BackgroundTransparency = if isEvil then 0 else 0.72
	end
	for _, node in _coreVisuals do
		node.Glow.BackgroundColor3 = karmaPalette.Primary
		node.Center.BackgroundColor3 = karmaPalette.Core
		node.Stroke.Color = karmaPalette.Core
	end
	if snapshot.MaxEnergy > _lastKnownMaxEnergy then
		_lastKnownMaxEnergy = snapshot.MaxEnergy
		_coreUpgradeFlashUntil = now + 1.2
	end
	if _shardsLabel then
		local shards = snapshot.BlastShards or 0
		local perCore = CombatConfig.BlastShard.ShardsPerCore
		local maxShards = perCore * CombatConfig.BlastShard.MaxBonusCores
		if now < _coreUpgradeFlashUntil then
			_shardsLabel.Text = "CORE UPGRADE!"
			_shardsLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		elseif shards >= maxShards then
			_shardsLabel.Text = "Shards: MAX"
			_shardsLabel.TextColor3 = karmaPalette.Core
		else
			_shardsLabel.Text = string.format("Shards: %d/%d", shards % perCore, perCore)
			_shardsLabel.TextColor3 = karmaPalette.Core
		end
	end
	for _, link in _arcLinks do
		link.Bar.BackgroundColor3 = karmaPalette.Primary
	end

	-- Full-screen crimson damage vignette
	local maxHealth = math.max(snapshot.MaxHealth, 1)
	local healthRatio = math.clamp(snapshot.Health / maxHealth, 0, 1)
	local opacity = 0

	if healthRatio < 0.999 then
		if healthRatio < 0.35 then
			local severity = 1 - (healthRatio / 0.35)
			local heartbeat = 0.5 + 0.5 * math.sin(now * 5.2)
			opacity = math.clamp(0.55 + severity * 0.30 + heartbeat * 0.14, 0, 0.92)
		elseif healthRatio < 0.75 then
			local t = (0.75 - healthRatio) / 0.40
			opacity = 0.20 + t * 0.35
		else
			local t = (1 - healthRatio) / 0.25
			opacity = t * 0.20
		end
	end

	local transparency = 1 - opacity
	if _vignetteFrame then
		_vignetteFrame:SetAttribute("VignetteOpacity", opacity)
	end
	for _, edge in _vignetteEdges do
		edge.BackgroundTransparency = transparency
	end

	-- Subtle floating status text (only when STAGGERED or chaining AMP x1..x3)
	if _statusLabel then
		if snapshot.ActionState == "Staggered" then
			_statusLabel.Text = "STAGGERED"
			_statusLabel.TextColor3 = COLOR_ENERGY_LOW
		elseif snapshot.ActionState == "Attacking" and snapshot.ComboStep > 0 then
			_statusLabel.Text = "AMP x" .. tostring(snapshot.ComboStep)
			_statusLabel.TextColor3 = COLOR_ENERGY_BRIGHT
		else
			_statusLabel.Text = ""
		end
	end
end

local function updateRadar(playerPos: Vector3, camera: Camera)
	local blipLayer = _blipLayer
	if not blipLayer then
		return
	end

	local look = camera.CFrame.LookVector
	local flatForward = Vector3.new(look.X, 0, look.Z)
	local camForward = if flatForward.Magnitude > 1e-3 then flatForward.Unit else Vector3.new(0, 0, -1)
	local camRight = camForward:Cross(Vector3.new(0, 1, 0)).Unit
	local scale = RADAR_RADIUS / RADAR_RANGE
	local centerOffset = RADAR_SIZE * 0.5

	local function placeBlip(dot: Frame, worldPos: Vector3)
		local delta = worldPos - playerPos
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local rx = flat:Dot(camRight) * scale
		local ry = -flat:Dot(camForward) * scale
		local vec = Vector2.new(rx, ry)
		if vec.Magnitude > RADAR_RADIUS then
			vec = vec.Unit * RADAR_RADIUS
		end
		dot.Position = UDim2.fromOffset(centerOffset + vec.X, centerOffset + vec.Y)
	end

	-- Enemies (red dots)
	local enemyIdx = 0
	for _, tagged in CollectionService:GetTagged("CombatEnemy") do
		if tagged:IsA("Model") then
			local hum = tagged:FindFirstChildOfClass("Humanoid")
			local pos = getInstanceWorldPosition(tagged)
			if hum and hum.Health > 0 and pos and (pos - playerPos).Magnitude <= RADAR_RANGE then
				enemyIdx += 1
				local dot = ensureBlip(_enemyBlipPool, enemyIdx, "EnemyBlip_", COLOR_BLIP_ENEMY, blipLayer)
				placeBlip(dot, pos)
			end
		end
	end
	for i = enemyIdx + 1, #_enemyBlipPool do
		_enemyBlipPool[i].Visible = false
	end

	-- PowerSources (bright cyan dots)
	local powerIdx = 0
	for _, tagged in CollectionService:GetTagged(CombatConfig.Drain.SourceTag) do
		local pos = getInstanceWorldPosition(tagged)
		if pos and (pos - playerPos).Magnitude <= RADAR_RANGE then
			powerIdx += 1
			local dot = ensureBlip(_powerBlipPool, powerIdx, "PowerBlip_", COLOR_BLIP_POWER, blipLayer)
			placeBlip(dot, pos)
		end
	end
	for i = powerIdx + 1, #_powerBlipPool do
		_powerBlipPool[i].Visible = false
	end
end

local function updateReticleRadarAndPrompt()
	local localPlayer = Players.LocalPlayer
	local character = if localPlayer then localPlayer.Character else nil
	local camera = workspace.CurrentCamera

	-- 1. Reticle target tinting
	local isEvilNow = _latestSnapshot ~= nil and _latestSnapshot.KarmaAlignment == "Evil"
	local reticleColor = if isEvilNow then CombatConfig.Karma.Palettes.Evil.Core else COLOR_RETICLE_DEFAULT
	local reticleMode = "Default"
	if camera then
		local center = camera.ViewportSize * 0.5
		local unitRay = camera:ViewportPointToRay(center.X, center.Y)

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.IgnoreWater = true
		if character then
			rayParams.FilterDescendantsInstances = { character }
		end

		local result = workspace:Raycast(unitRay.Origin, unitRay.Direction * CombatConfig.LightningBolt.Range, rayParams)
		if result then
			if isTaggedOrAncestorTagged(result.Instance, CombatConfig.ElectricTarget.Tag) then
				reticleColor = COLOR_RETICLE_ELECTRIC
				reticleMode = "ElectricTarget"
			elseif
				isTaggedOrAncestorTagged(result.Instance, "CombatEnemy")
				or hasLivingHumanoidAncestor(result.Instance)
			then
				reticleColor = COLOR_RETICLE_ENEMY
				reticleMode = "Enemy"
			end
		end
	end

	if _crosshairFrame then
		_crosshairFrame:SetAttribute("ReticleMode", reticleMode)
	end
	if _crosshairStroke then
		_crosshairStroke.Color = reticleColor
	end

	-- 2. Mini-Radar update
	local root = if character then getRootPart(character) else nil
	if root and camera then
		updateRadar(root.Position, camera)
	end

	-- 3. Borderless Contextual Drain Prompt
	local promptLabel = _drainPromptLabel
	local snapshot = _latestSnapshot
	if not promptLabel or not snapshot then
		return
	end

	if snapshot.ActionState == "Draining" then
		promptLabel.Text = "Draining..."
		promptLabel.Visible = true
	elseif snapshot.ActionState == "Idle" and snapshot.Energy < snapshot.MaxEnergy and root then
		if isNearPowerSource(root.Position, CombatConfig.Drain.Range) then
			promptLabel.Text = "Hold [E] Drain Power"
			promptLabel.Visible = true
		else
			promptLabel.Visible = false
		end
	else
		promptLabel.Visible = false
	end
end

function CombatHudController.Start(stateSyncRemote: RemoteEvent)
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end

	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildHud(playerGui)

	table.insert(
		_connections,
		stateSyncRemote.OnClientEvent:Connect(function(snapshot: CombatStateSnapshot)
			_latestSnapshot = snapshot
			if _refreshAmp then
				_refreshAmp(snapshot)
			end
			refreshBatteryAndVignette(os.clock())
		end)
	)

	table.insert(
		_connections,
		RunService.RenderStepped:Connect(function(dt: number)
			local now = os.clock()
			if _latestSnapshot then
				refreshBatteryAndVignette(now)
			end

			-- Smoothly fade hollow reticle in only while aiming (IsAiming == true)
			local localPlayer = Players.LocalPlayer
			local isAiming = if localPlayer then (localPlayer:GetAttribute("IsAiming") == true) else false
			local targetTrans = if isAiming then 0.05 else 1
			local fadeAlpha = 1 - math.exp(-16 * dt)
			_reticleTransparency = _reticleTransparency + (targetTrans - _reticleTransparency) * fadeAlpha
			if not isAiming and _reticleTransparency > 0.98 then
				_reticleTransparency = 1
			end
			if _crosshairStroke then
				_crosshairStroke.Transparency = _reticleTransparency
			end
			if _crosshairFrame then
				_crosshairFrame.Visible = _reticleTransparency < 0.99
			end

			_accumulator += dt
			if _accumulator >= UPDATE_INTERVAL then
				_accumulator = 0
				updateReticleRadarAndPrompt()
			end
		end)
	)
end

function CombatHudController.Stop()
	for _, conn in _connections do
		conn:Disconnect()
	end
	table.clear(_connections)

	if _screenGui and _screenGui.Parent then
		_screenGui:Destroy()
	end
	_screenGui = nil
	_refreshAmp = nil
	_latestSnapshot = nil
end

return CombatHudController
