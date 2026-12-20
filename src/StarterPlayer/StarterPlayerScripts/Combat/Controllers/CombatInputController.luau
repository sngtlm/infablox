--!strict

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)
local CombatSfxController = require(script.Parent.CombatSfxController)
local CombatVfxController = require(script.Parent.CombatVfxController)

export type CombatActionId = CombatTypes.CombatActionId
export type ActionRequestPayload = CombatTypes.ActionRequestPayload

local CombatInputController = {}

local _actionRemote: RemoteEvent? = nil
local _onLocalLightningBolt: ((origin: Vector3, aimTarget: Vector3) -> ())? = nil
local _connections: { RBXScriptConnection } = {}
local _lastBoltRequestTime: number = 0
local _lastShockwaveRequestTime: number = 0
local _lastGrenadeRequestTime: number = 0
local _lastVortexRequestTime: number = 0
local _lastKineticRequestTime: number = 0
local _lastRadarPulseTime: number = 0
local _lastTetherTime: number = 0
local _lastThunderDropTime: number = 0
local _lastKarmaToggleTime: number = 0
local _lastEquipRequestTime = -math.huge
local _lastMeleeRequestTime: number = 0
local _lastMeleeCooldown: number = 0
local _isThrustering: boolean = false
local _thrusterElapsed: number = 0
local _thrusterExhausted: boolean = false
local _isThunderDropping: boolean = false
local _isGrinding: boolean = false
local _grindRail: BasePart? = nil
local _grindT: number = 0
local _grindSign: number = 1
local _grindCurrentSpeed: number = 0
local _isGrindBoosting: boolean = false
local _grindBoostAlpha: number = 0
local _grindRegrabReadyAt: number = 0
local _grindJumpTriggerCount: number = 0
local _isLedgeHanging: boolean = false
local _isLedgeWindingUp: boolean = false
local _ledgeWindupElapsed: number = 0
local _ledgeWindupAction: "Hop" | "Mantle" | "SideHop" = "Hop"
local _ledgeSideHopDir: number = 0
local _ledgeSettleUntil: number = 0
local _thrusterBlockedUntilSpaceRelease: boolean = false
local _isMantling: boolean = false
local _ledgeWallNormal: Vector3 = Vector3.zAxis
local _ledgeTopPos: Vector3 = Vector3.zero
local _ledgeHangPos: Vector3 = Vector3.zero
local _currentLedgePart: BasePart? = nil
local _ignoreLedgePart: BasePart? = nil
local _ignoreLedgeUntil: number = 0
local _sideHopFlightUntil: number = 0
local _ledgeWidthAxis: Vector3 = Vector3.xAxis
local _ledgeHalfWidth: number = 2.0
local _ledgeLateralT: number = 0
local _ledgeDepthHalf: number = 1.0
local _grabSnapStartPos: Vector3 = Vector3.zero
local _grabSnapElapsed: number = 1
local _shimmyVel: number = 0
local _shimmyPhase: number = 0
local _ledgeJumpTriggerCount: number = 0
local _ledgeGrabTriggerCount: number = 0
local _ledgeJumpingUntil: number = 0
local _isNarrowLedge: boolean = false
local _debugShimmyOverride: number = 0
local _parkourCooldownUntil: number = 0
local _minLedgeGrabY: number? = nil
local _minLedgeGrabUntil: number = 0
local _hasUsedWallJump = false
local _lastWallJumpTime = -math.huge
local _windowFocused = true
local _speedHumanoid: Humanoid? = nil
local _originalSpeed: number? = nil
local _mantleStartPos: Vector3 = Vector3.zero
local _mantleEndPos: Vector3 = Vector3.zero
local _mantleElapsed: number = 0
local _isTethering: boolean = false
local _tetherTarget: Vector3 = Vector3.zero
local _tetherElapsed: number = 0
local _isPoleRiding: boolean = false
local _activeRidePole: BasePart? = nil
local _poleBotPos: Vector3 = Vector3.zero
local _poleTopPos: Vector3 = Vector3.zero
local _poleLaunchPos: Vector3 = Vector3.zero
local _poleOutwardNormal: Vector3 = Vector3.zAxis
local _poleRideY: number = 0
local _poleRideSpeed: number = 0
local _poleRegrabReadyAt: number = 0
local _poleLaunchingUntil: number = 0
local _poleLaunchTriggerCount: number = 0

local function getAimDirection(): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end

	return camera.CFrame.LookVector
end

local function computeAimTarget(maxRange: number): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end

	local viewportCenter = camera.ViewportSize * 0.5
	local unitRay = camera:ViewportPointToRay(viewportCenter.X, viewportCenter.Y)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local localPlayer = Players.LocalPlayer
	if localPlayer and localPlayer.Character then
		rayParams.FilterDescendantsInstances = { localPlayer.Character }
	end

	local rayVector = unitRay.Direction * maxRange
	local result = workspace:Raycast(unitRay.Origin, rayVector, rayParams)
	if result then
		return result.Position
	end

	return unitRay.Origin + rayVector
end

local function canRequestLightningBolt(now: number): boolean
	if (now - _lastBoltRequestTime) < CombatConfig.LightningBolt.Cooldown then
		return false
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot then
		return false
	end

	if snapshot.ActionState ~= "Idle" then
		return false
	end

	if snapshot.Energy < CombatConfig.LightningBolt.EnergyCost then
		return false
	end

	return true
end

local function sendActionRequest(actionId: CombatActionId, includeAimDirection: boolean)
	local remote = _actionRemote
	if not remote then
		return
	end

	local payload: ActionRequestPayload = {
		ActionId = actionId,
		AimDirection = if includeAimDirection then getAimDirection() else nil,
	}

	remote:FireServer(payload)
end

local function trySendAmpMelee()
	local remote = _actionRemote
	if not remote then
		return
	end

	local now = os.clock()
	if (now - _lastMeleeRequestTime) < _lastMeleeCooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or not snapshot.AmpEquipped or snapshot.ActionState ~= "Idle" then
		return
	end

	local nextStep = if (now - _lastMeleeRequestTime) <= CombatConfig.ComboWindowSeconds
			and snapshot.ComboStep > 0
			and snapshot.ComboStep < CombatConfig.MaxComboStep
		then snapshot.ComboStep + 1
		else 1

	local stepConfig = CombatConfig.AmpMelee[nextStep]
	local cooldown = if stepConfig
		then (if nextStep >= CombatConfig.MaxComboStep
			then math.max(stepConfig.Cooldown, CombatConfig.ComboResetCooldown)
			else stepConfig.Cooldown)
		else CombatConfig.AmpMelee[1].Cooldown

	_lastMeleeRequestTime = now
	_lastMeleeCooldown = cooldown

	sendActionRequest("AmpMelee", true)
end

local function getLocalMuzzleOrigin(): Vector3?
	local localPlayer = Players.LocalPlayer
	local character = if localPlayer then localPlayer.Character else nil
	if not character then
		return nil
	end

	local useLeftHand = localPlayer ~= nil and localPlayer:GetAttribute("ClimbAimSide") == -1
	local handName = if useLeftHand then "LeftHand" else "RightHand"
	local armName = if useLeftHand then "Left Arm" else "Right Arm"
	local hand = character:FindFirstChild(handName)
	if hand and hand:IsA("BasePart") then
		return hand.Position
	end

	local arm = character:FindFirstChild(armName)
	if arm and arm:IsA("BasePart") then
		return (arm.CFrame * CFrame.new(0, -0.8, 0)).Position
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local sideSign = if useLeftHand then -1 else 1
		return (root.CFrame * CFrame.new(1.2 * sideSign, 0.4, -0.8)).Position
	end

	return nil
end

local function trySendLightningBolt()
	local remote = _actionRemote
	if not remote then
		return
	end

	local now = os.clock()
	if not canRequestLightningBolt(now) then
		return
	end

	local aimTarget = computeAimTarget(CombatConfig.LightningBolt.Range)
	if not aimTarget then
		return
	end

	_lastBoltRequestTime = now
	local payload: ActionRequestPayload = {
		ActionId = "LightningBolt",
		AimTarget = aimTarget,
	}

	remote:FireServer(payload)

	if _onLocalLightningBolt then
		local origin = getLocalMuzzleOrigin()
		if origin then
			_onLocalLightningBolt(origin, aimTarget)
		end
	end
end

local function trySendShockwave()
	local remote = _actionRemote
	if not remote then
		return
	end

	local now = os.clock()
	if (now - _lastShockwaveRequestTime) < CombatConfig.Shockwave.Cooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or snapshot.ActionState ~= "Idle" then
		return
	end

	if snapshot.Energy < CombatConfig.Shockwave.EnergyCost then
		return
	end

	local aimTarget = computeAimTarget(CombatConfig.Shockwave.Range)
	if not aimTarget then
		return
	end

	_lastShockwaveRequestTime = now
	local payload: ActionRequestPayload = {
		ActionId = "Shockwave",
		AimTarget = aimTarget,
	}
	remote:FireServer(payload)
end

local function trySendShockGrenade()
	local remote = _actionRemote
	if not remote then
		return
	end

	local now = os.clock()
	if (now - _lastGrenadeRequestTime) < CombatConfig.ShockGrenade.Cooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or snapshot.ActionState ~= "Idle" then
		return
	end

	if snapshot.Energy < CombatConfig.ShockGrenade.EnergyCost then
		return
	end

	local aimTarget = computeAimTarget(CombatConfig.LightningBolt.Range)
	if not aimTarget then
		return
	end

	_lastGrenadeRequestTime = now
	local payload: ActionRequestPayload = {
		ActionId = "ShockGrenade",
		AimTarget = aimTarget,
	}
	remote:FireServer(payload)
end

local function trySendIonicVortex()
	local remote = _actionRemote
	if not remote then
		return
	end

	local now = os.clock()
	if (now - _lastVortexRequestTime) < CombatConfig.IonicVortex.Cooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or snapshot.ActionState ~= "Idle" then
		return
	end

	if snapshot.Energy < CombatConfig.IonicVortex.EnergyCost then
		return
	end

	local aimTarget = computeAimTarget(CombatConfig.LightningBolt.Range)
	if not aimTarget then
		return
	end

	_lastVortexRequestTime = now
	local payload: ActionRequestPayload = {
		ActionId = "IonicVortex",
		AimTarget = aimTarget,
	}
	remote:FireServer(payload)
end

local function trySendKineticPulse()
	local remote = _actionRemote
	if not remote then
		return
	end

	local lp = Players.LocalPlayer
	local isHolding = lp ~= nil and lp:GetAttribute("IsKineticHolding") == true
	local aimTarget = computeAimTarget(CombatConfig.LightningBolt.Range)
	if not aimTarget then
		return
	end

	if isHolding then
		remote:FireServer({
			ActionId = "KineticThrow",
			AimTarget = aimTarget,
		})
		return
	end

	local now = os.clock()
	if (now - _lastKineticRequestTime) < CombatConfig.KineticPulse.Cooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or snapshot.ActionState ~= "Idle" then
		return
	end

	if snapshot.Energy < CombatConfig.KineticPulse.EnergyCost then
		return
	end

	_lastKineticRequestTime = now
	remote:FireServer({
		ActionId = "KineticGrab",
		AimTarget = aimTarget,
	})
end

local function getGroundDistance(character: Model, root: BasePart): (number, Vector3?)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true

	local result = workspace:Raycast(root.Position, Vector3.new(0, -120, 0), rayParams)
	if result then
		return (root.Position - result.Position).Magnitude, result.Position
	end
	return 120, nil
end

local function stopThrusters(sendRemote: boolean)
	if not _isThrustering then
		return
	end
	_isThrustering = false
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsThrustering", false)
	end
	if sendRemote then
		sendActionRequest("ThrustersStop", false)
	end
end

local function tryStartThunderDrop(): boolean
	local remote = _actionRemote
	if not remote or _isThunderDropping then
		return false
	end

	local lp = Players.LocalPlayer
	local character = if lp then lp.Character else nil
	if not character then
		return false
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end

	if humanoid.FloorMaterial ~= Enum.Material.Air then
		return false
	end

	local now = os.clock()
	local cfg = CombatConfig.ThunderDrop
	if (now - _lastThunderDropTime) < cfg.Cooldown then
		return false
	end

	local groundDist = getGroundDistance(character, root)
	if groundDist < cfg.MinHeight then
		return false
	end

	stopThrusters(true)
	_isThunderDropping = true
	_lastThunderDropTime = now
	if lp then
		lp:SetAttribute("IsThunderDropping", true)
	end

	local payload: ActionRequestPayload = {
		ActionId = "ThunderDropStart",
		AimTarget = root.Position,
	}
	remote:FireServer(payload)
	return true
end

local function getRailAxisAndHalfLen(rail: BasePart): (Vector3, number)
	local size = rail.Size
	if size.Z >= size.X and size.Z >= size.Y then
		return rail.CFrame.LookVector, size.Z * 0.5
	elseif size.X >= size.Y then
		return rail.CFrame.RightVector, size.X * 0.5
	else
		return rail.CFrame.UpVector, size.Y * 0.5
	end
end

local function stopGrinding(exitVelocity: Vector3?, sendRemote: boolean)
	if not _isGrinding then
		return
	end
	_isGrinding = false
	_grindRail = nil
	_grindCurrentSpeed = 0
	_isGrindBoosting = false
	_grindBoostAlpha = 0
	_grindRegrabReadyAt = os.clock() + CombatConfig.Grind.RegrabCooldown

	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsGrinding", false)
		lp:SetAttribute("GrindLeanDir", 0)
		lp:SetAttribute("IsGrindBoosting", false)
		lp:SetAttribute("GrindBoostAlpha", 0)
		local char = lp.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if exitVelocity and root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = exitVelocity
		end
	end
	if sendRemote then
		sendActionRequest("GrindStop", false)
	end
	if lp then
		CombatVfxController.StopGrindVfx(lp.UserId)
	end
end

local function releaseLedge(cooldownSec: number)
	if not _isLedgeHanging then
		return
	end
	local now = os.clock()
	_ignoreLedgePart = _currentLedgePart
	_ignoreLedgeUntil = now + math.max(cooldownSec, 0.35)
	_isLedgeHanging = false
	_isLedgeWindingUp = false
	_currentLedgePart = nil
	_shimmyVel = 0
	_ledgeWindupElapsed = 0
	_parkourCooldownUntil = now + cooldownSec
	local lp = Players.LocalPlayer
	if lp then
		if lp:GetAttribute("IsDraining") == true then
			sendActionRequest("DrainStop", false)
		end
		lp:SetAttribute("IsLedgeHanging", false)
		lp:SetAttribute("IsLedgeWindingUp", false)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
		lp:SetAttribute("ClimbAimSide", 0)
		lp:SetAttribute("LedgeWallNormal", nil)
	end
end

local function makeParkourRayParams(character: Model): RaycastParams
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true
	return rayParams
end

local function canMantleAt(character: Model, topPos: Vector3, wallNormal: Vector3): boolean
	if _currentLedgePart and _currentLedgePart.Name == "Ledge_Parapet" then
		return true
	end
	local rayParams = makeParkourRayParams(character)
	-- Check forward clearance just above the ledge lip into the standing area
	local forwardStart = topPos + wallNormal * 0.75 + Vector3.new(0, 1.8, 0)
	local forwardHit = workspace:Raycast(forwardStart, -wallNormal * 2.35, rayParams)
	if forwardHit then
		return false
	end
	-- Check upward headroom above the landing spot
	local standSpot = topPos - wallNormal * 1.4 + Vector3.new(0, 0.5, 0)
	local headHit = workspace:Raycast(standSpot, Vector3.new(0, 4.6, 0), rayParams)
	if headHit then
		return false
	end
	return true
end

local function performLedgeHopUp(root: BasePart)
	local cfg = CombatConfig.Parkour
	local now = os.clock()
	local prevTopY = _ledgeTopPos.Y
	local wallNormal = _ledgeWallNormal

	_ignoreLedgePart = _currentLedgePart
	_ignoreLedgeUntil = now + 0.16
	_isLedgeHanging = false
	_isLedgeWindingUp = false
	_currentLedgePart = nil
	_shimmyVel = 0
	_ledgeWindupElapsed = 0
	_parkourCooldownUntil = now + cfg.LedgeHopCooldown
	_minLedgeGrabY = prevTopY + 2.0
	_minLedgeGrabUntil = now + 0.85
	_ledgeJumpTriggerCount += 1
	_ledgeJumpingUntil = now + 0.65

	local lp = Players.LocalPlayer
	if lp then
		if lp:GetAttribute("IsDraining") == true then
			sendActionRequest("DrainStop", false)
		end
		lp:SetAttribute("IsLedgeHanging", false)
		lp:SetAttribute("IsLedgeWindingUp", false)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
		lp:SetAttribute("ClimbAimSide", 0)
		lp:SetAttribute("LedgeWallNormal", nil)
		lp:SetAttribute("IsLedgeJumping", true)
		lp:SetAttribute("LedgeJumpTrigger", _ledgeJumpTriggerCount)
	end

	-- Clear the sill lip outward and fire exact tier-locked upward jump velocity
	local upVel = cfg.LedgeJumpUpVelocity or cfg.LedgeHopUpVelocity
	local launchPos = _ledgeHangPos + wallNormal * 0.55 + Vector3.new(0, 0.20, 0)
	root.CFrame = CFrame.lookAt(launchPos, launchPos - wallNormal)
	root.AssemblyLinearVelocity = Vector3.new(0, upVel, 0) + (wallNormal * 0.8)
end

local function performLedgeSideHop(root: BasePart, sideDir: number)
	local cfg = CombatConfig.Parkour
	local now = os.clock()
	local wallNormal = _ledgeWallNormal
	local rightVec = (-wallNormal):Cross(Vector3.yAxis)
	local lateralDir = if rightVec.Magnitude > 1e-3 then (rightVec.Unit * sideDir) else Vector3.xAxis

	_ignoreLedgePart = _currentLedgePart
	_ignoreLedgeUntil = now + 0.30
	_sideHopFlightUntil = now + 0.45
	_isLedgeHanging = false
	_isLedgeWindingUp = false
	_currentLedgePart = nil
	_shimmyVel = 0
	_ledgeWindupElapsed = 0
	_minLedgeGrabY = nil
	_parkourCooldownUntil = now + 0.08
	_ledgeJumpTriggerCount += 1
	_ledgeJumpingUntil = now + 0.45

	local lp = Players.LocalPlayer
	if lp then
		if lp:GetAttribute("IsDraining") == true then
			sendActionRequest("DrainStop", false)
		end
		lp:SetAttribute("IsLedgeHanging", false)
		lp:SetAttribute("IsLedgeWindingUp", false)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
		lp:SetAttribute("ClimbAimSide", 0)
		lp:SetAttribute("LedgeWallNormal", nil)
		lp:SetAttribute("IsLedgeJumping", true)
		lp:SetAttribute("LedgeJumpTrigger", _ledgeJumpTriggerCount)
	end

	-- Purely horizontal lateral hop along the wall tangent with minimal gravity-compensation bump
	local launchPos = _ledgeHangPos + wallNormal * 0.20 + lateralDir * 0.35
	root.CFrame = CFrame.lookAt(launchPos, launchPos - wallNormal)
	root.AssemblyLinearVelocity = lateralDir * cfg.LedgeSideHopVelocity
		+ Vector3.new(0, cfg.LedgeSideHopUpVelocity, 0)
		+ (-wallNormal * 1.5)
end

local function getHeldLateralInput(): number
	if _debugShimmyOverride ~= 0 then
		return _debugShimmyOverride
	end
	local dir = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		dir += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		dir -= 1
	end
	return dir
end

local function isAimingDownSights(): boolean
	local lp = Players.LocalPlayer
	return (lp ~= nil and lp:GetAttribute("IsAiming") == true)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
end

local function startLedgeJumpWindup(character: Model, allowSideHop: boolean)
	if not _isLedgeHanging or _isLedgeWindingUp then
		return
	end
	if os.clock() < _ledgeSettleUntil then
		return
	end
	local lateral = if allowSideHop and not isAimingDownSights() then getHeldLateralInput() else 0
	_isLedgeWindingUp = true
	_ledgeWindupElapsed = 0
	_shimmyVel = 0
	if lateral ~= 0 then
		_ledgeWindupAction = "SideHop"
		_ledgeSideHopDir = lateral
	else
		_ledgeWindupAction = if canMantleAt(character, _ledgeTopPos, _ledgeWallNormal) then "Mantle" else "Hop"
		_ledgeSideHopDir = 0
	end
	_thrusterBlockedUntilSpaceRelease = true
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsLedgeWindingUp", true)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
	end
end

local function startMantle(character: Model, humanoid: Humanoid, root: BasePart)
	_isLedgeHanging = false
	_isLedgeWindingUp = false
	_currentLedgePart = nil
	_shimmyVel = 0
	_ledgeWindupElapsed = 0
	_isMantling = true
	_mantleElapsed = 0
	_mantleStartPos = root.Position

	-- Probe actual landing surface inward so rooftop parapets land cleanly onto RoofDeck
	local rayParams = makeParkourRayParams(character)
	local inwardSpot = _ledgeTopPos - _ledgeWallNormal * 2.2
	local floorHit = workspace:Raycast(inwardSpot + Vector3.new(0, 2.5, 0), Vector3.new(0, -6.5, 0), rayParams)
	local landY = if floorHit and floorHit.Normal.Y >= 0.7 then floorHit.Position.Y else _ledgeTopPos.Y

	_mantleEndPos = Vector3.new(inwardSpot.X, landY + humanoid.HipHeight + (root.Size.Y * 0.5) + 0.04, inwardSpot.Z)

	local lp = Players.LocalPlayer
	if lp then
		if lp:GetAttribute("IsDraining") == true then
			sendActionRequest("DrainStop", false)
		end
		lp:SetAttribute("IsLedgeHanging", false)
		lp:SetAttribute("IsLedgeWindingUp", false)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
		lp:SetAttribute("ClimbAimSide", 0)
		lp:SetAttribute("LedgeWallNormal", nil)
		lp:SetAttribute("IsMantling", true)
	end
end

type LedgeCandidate = {
	Part: BasePart,
	WallNormal: Vector3,
	TopPos: Vector3,
	HangPos: Vector3,
	WidthAxis: Vector3,
	HalfWidth: number,
	LateralT: number,
	DepthHalf: number,
}

local WALL_CLEARANCE_RADIUS = 1.30

local function resolveHangWallClearance(
	character: Model,
	desiredHangPos: Vector3,
	wallNormal: Vector3,
	widthAxis: Vector3
): Vector3
	local rayParams = makeParkourRayParams(character)
	local pos = desiredHangPos

	-- 1) Outward-to-inward sweep along wallNormal so protruding corner masonry/pilasters never embed the torso
	local probeStart = pos + wallNormal * 1.8
	local toHang = pos - probeStart
	local wallHit = workspace:Spherecast(probeStart, 0.85, toHang, rayParams)
	if wallHit then
		local hitNormal = Vector3.new(wallHit.Normal.X, 0, wallHit.Normal.Z)
		local pushNormal = if hitNormal.Magnitude > 1e-3 then hitNormal.Unit else wallNormal
		local safePos = probeStart + toHang.Unit * math.max(0, wallHit.Distance - 0.45)
		pos = Vector3.new(safePos.X, pos.Y, safePos.Z) + pushNormal * 0.10
	end

	-- 2) Lateral clearance checks (both directions along ledge width) against perpendicular walls/corners
	for _, sign in { -1, 1 } do
		local latDir = widthAxis * sign
		local latHit = workspace:Spherecast(pos, 0.55, latDir * WALL_CLEARANCE_RADIUS, rayParams)
		if latHit and latHit.Distance < WALL_CLEARANCE_RADIUS then
			local n = Vector3.new(latHit.Normal.X, 0, latHit.Normal.Z)
			if n.Magnitude > 1e-3 then
				pos += n.Unit * (WALL_CLEARANCE_RADIUS - latHit.Distance + 0.05)
			end
		end
	end

	return pos
end

local function computeLedgeFromPart(
	part: BasePart,
	origin: Vector3,
	lookDir: Vector3,
	requireFacing: boolean,
	character: Model?
): LedgeCandidate?
	local widthAxisRaw: Vector3
	local depthAxisRaw: Vector3
	local halfWidth: number
	local halfDepth: number
	if part.Size.X >= part.Size.Z then
		widthAxisRaw = part.CFrame.RightVector
		depthAxisRaw = part.CFrame.LookVector
		halfWidth = part.Size.X * 0.5
		halfDepth = part.Size.Z * 0.5
	else
		widthAxisRaw = part.CFrame.LookVector
		depthAxisRaw = part.CFrame.RightVector
		halfWidth = part.Size.Z * 0.5
		halfDepth = part.Size.X * 0.5
	end

	local widthAxis = Vector3.new(widthAxisRaw.X, 0, widthAxisRaw.Z)
	local depthAxis = Vector3.new(depthAxisRaw.X, 0, depthAxisRaw.Z)
	if widthAxis.Magnitude < 1e-3 or depthAxis.Magnitude < 1e-3 then
		return nil
	end
	widthAxis = widthAxis.Unit
	depthAxis = depthAxis.Unit

	local relXZ = Vector3.new(origin.X - part.Position.X, 0, origin.Z - part.Position.Z)
	local sideSign = if relXZ:Dot(depthAxis) >= 0 then 1 else -1
	local flatNormal = depthAxis * sideSign

	if requireFacing and lookDir:Dot(-flatNormal) <= 0.15 then
		return nil
	end

	local topY = part.Position.Y + (part.Size.Y * 0.5)
	local isNarrow = (halfWidth * 2) <= CombatConfig.Parkour.NarrowLedgeMaxWidth
	local margin = math.min(0.45, math.max(0.05, halfWidth - 0.1))
	local lateralT = if isNarrow then 0 else math.clamp(relXZ:Dot(widthAxis), -halfWidth + margin, halfWidth - margin)
	local edgePos = Vector3.new(part.Position.X, topY, part.Position.Z) + widthAxis * lateralT + flatNormal * halfDepth
	local hangPos = Vector3.new(edgePos.X, topY - 1.35, edgePos.Z) + flatNormal * 1.15
	if character then
		hangPos = resolveHangWallClearance(character, hangPos, flatNormal, widthAxis)
	end

	return {
		Part = part,
		WallNormal = flatNormal,
		TopPos = edgePos,
		HangPos = hangPos,
		WidthAxis = widthAxis,
		HalfWidth = halfWidth,
		LateralT = lateralT,
		DepthHalf = halfDepth,
	}
end

local function detectLedgeAt(
	character: Model,
	origin: Vector3,
	lookDir: Vector3,
	minTopY: number?,
	maxTopY: number?
): LedgeCandidate?
	local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
	if flatLook.Magnitude < 1e-3 then
		return nil
	end
	flatLook = flatLook.Unit

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	-- Forgiving forward overlap box (5.5 wide x 6.0 tall x 4.8 deep) in front of upper torso/head
	local boxCenter = origin + Vector3.new(0, 2.0, 0) + flatLook * 2.2
	local boxCf = CFrame.lookAt(boxCenter, boxCenter + flatLook)
	local parts = workspace:GetPartBoundsInBox(boxCf, Vector3.new(5.5, 6.0, 4.8), overlapParams)

	local refPos = origin + Vector3.new(0, 1.8, 0)
	local torsoPos = origin + Vector3.new(0, 0.5, 0)
	local rayParams = makeParkourRayParams(character)
	local now = os.clock()
	local ignorePart = if _ignoreLedgePart and now <= _ignoreLedgeUntil then _ignoreLedgePart else nil
	local best: LedgeCandidate? = nil
	local bestDist = math.huge

	for _, part in parts do
		if part == ignorePart or not CollectionService:HasTag(part, "ClimbLedge") then
			continue
		end
		local topY = part.Position.Y + (part.Size.Y * 0.5)
		if minTopY and topY < minTopY then
			continue
		end
		if maxTopY and topY > maxTopY then
			continue
		end
		local cand = computeLedgeFromPart(part, origin, flatLook, true, character)
		if cand then
			-- Prevent through-wall corner grabs: reject if solid brick/corner masonry blocks path from torso to HangPos
			local toHang = cand.HangPos - torsoPos
			if toHang.Magnitude > 0.25 then
				local directBlock = workspace:Raycast(torsoPos, toHang, rayParams)
				if directBlock and directBlock.Instance ~= part then
					continue
				end
				local sweepBlock = workspace:Spherecast(torsoPos, 0.50, toHang, rayParams)
				if sweepBlock and sweepBlock.Instance ~= part and sweepBlock.Distance < (toHang.Magnitude - 0.35) then
					continue
				end
			end

			local d = (cand.TopPos - refPos).Magnitude
			if d < bestDist then
				bestDist = d
				best = cand
			end
		end
	end

	return best
end

local function applyGrabbedCandidate(cand: LedgeCandidate, root: BasePart, now: number)
	_currentLedgePart = cand.Part
	_ledgeWallNormal = cand.WallNormal
	_ledgeTopPos = cand.TopPos
	_ledgeHangPos = cand.HangPos
	_ledgeWidthAxis = cand.WidthAxis
	_ledgeHalfWidth = cand.HalfWidth
	_ledgeLateralT = cand.LateralT
	_ledgeDepthHalf = cand.DepthHalf
	_isNarrowLedge = (cand.HalfWidth * 2) <= CombatConfig.Parkour.NarrowLedgeMaxWidth
	_grabSnapStartPos = root.Position
	_grabSnapElapsed = 0
	_shimmyVel = 0
	_shimmyPhase = 0
	_ledgeSettleUntil = now + CombatConfig.Parkour.LedgeGrabSettleTime
end

local function tryManualLedgeGrab(): boolean
	if _isLedgeHanging or _isMantling or _isGrinding or _isTethering or _isThunderDropping then
		return false
	end
	local now = os.clock()
	if now < _parkourCooldownUntil then
		return false
	end

	local lp = Players.LocalPlayer
	local character = if lp then lp.Character else nil
	if not character or (lp and lp:GetAttribute("IsDraining") == true) then
		return false
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial ~= Enum.Material.Air then
		return false
	end
	if not root or not root:IsA("BasePart") or root.Anchored then
		return false
	end

	local minYFilter = if _minLedgeGrabY and now <= _minLedgeGrabUntil then _minLedgeGrabY else nil
	local cand = detectLedgeAt(character, root.Position, root.CFrame.LookVector, minYFilter, nil)
	if not cand and workspace.CurrentCamera then
		cand = detectLedgeAt(character, root.Position, workspace.CurrentCamera.CFrame.LookVector, minYFilter, nil)
	end
	if not cand then
		return false
	end

	stopThrusters(true)
	_hasUsedWallJump = false
	_minLedgeGrabY = nil
	_isLedgeHanging = true
	_isLedgeWindingUp = false
	_ledgeWindupElapsed = 0
	_thrusterBlockedUntilSpaceRelease = true
	_thrusterElapsed = 0
	_thrusterExhausted = false
	applyGrabbedCandidate(cand, root, now)
	_ledgeGrabTriggerCount += 1

	if lp then
		lp:SetAttribute("IsLedgeHanging", true)
		lp:SetAttribute("IsLedgeWindingUp", false)
		lp:SetAttribute("IsLedgeJumping", false)
		lp:SetAttribute("LedgeShimmyDir", 0)
		lp:SetAttribute("LedgeReachDir", 0)
		lp:SetAttribute("ClimbAimSide", 0)
		lp:SetAttribute("LedgeWallNormal", cand.WallNormal)
		lp:SetAttribute("LedgeGrabTrigger", _ledgeGrabTriggerCount)
		lp:SetAttribute("LastLedgeGrabTime", now)
	end
	CombatSfxController.PlayLedgeGrab(cand.TopPos)
	root.AssemblyLinearVelocity = Vector3.zero
	return true
end

local function stopPoleRide(exitVelocity: Vector3?, launchPos: Vector3?)
	if not _isPoleRiding then
		return
	end
	_isPoleRiding = false
	_activeRidePole = nil
	_poleRideSpeed = 0
	_poleRegrabReadyAt = os.clock() + CombatConfig.PoleRide.RegrabCooldown

	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsPoleRiding", false)
		lp:SetAttribute("PoleRideProgress", 0)
		if launchPos then
			_poleLaunchTriggerCount += 1
			_poleLaunchingUntil = os.clock() + 0.85
			lp:SetAttribute("IsPoleLaunching", true)
			lp:SetAttribute("PoleLaunchTrigger", _poleLaunchTriggerCount)
		end
		local char = lp.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if exitVelocity and root and root:IsA("BasePart") then
			if launchPos then
				local launchOrigin = launchPos + Vector3.new(0, 1.0, 0)
				root.CFrame = CFrame.lookAt(launchOrigin, launchOrigin - _poleOutwardNormal)
			end
			root.AssemblyLinearVelocity = exitVelocity
		end
	end
	CombatVfxController.StopPoleRide(launchPos)
	CombatSfxController.StopPoleRide(launchPos)
end

type PoleCandidate = {
	Shaft: BasePart,
	BottomPos: Vector3,
	TopPos: Vector3,
	LaunchPos: Vector3,
	OutwardNormal: Vector3,
	Dist: number,
}

local function findNearbyRidePole(root: BasePart, maxRadius: number): PoleCandidate?
	local cfg = CombatConfig.PoleRide
	local best: PoleCandidate? = nil
	local bestDist = maxRadius

	for _, inst in CollectionService:GetTagged(cfg.Tag) do
		if not inst:IsA("BasePart") or not inst:IsDescendantOf(workspace) then
			continue
		end
		local botAtt = inst:FindFirstChild("PoleBottom", true)
		local topAtt = inst:FindFirstChild("PoleTop", true)
		local launchAtt = inst:FindFirstChild("LaunchPoint", true)
		if not (botAtt and botAtt:IsA("Attachment") and topAtt and topAtt:IsA("Attachment")) then
			continue
		end

		local botPos = botAtt.WorldPosition
		local topPos = topAtt.WorldPosition
		local launchPos = if launchAtt and launchAtt:IsA("Attachment") then launchAtt.WorldPosition else (topPos + Vector3.new(0, 1.2, 0))
		if root.Position.Y < (botPos.Y - 3.5) or root.Position.Y > (topPos.Y - 1.5) then
			continue
		end

		local horizDist = Vector3.new(root.Position.X - botPos.X, 0, root.Position.Z - botPos.Z).Magnitude
		if horizDist <= bestDist then
			local outward = Vector3.zAxis
			if launchAtt and launchAtt:IsA("Attachment") then
				local lLook = launchAtt.WorldCFrame.LookVector
				local flat = Vector3.new(lLook.X, 0, lLook.Z)
				if flat.Magnitude > 1e-3 then
					outward = flat.Unit
				end
			else
				local rel = Vector3.new(root.Position.X - botPos.X, 0, root.Position.Z - botPos.Z)
				if rel.Magnitude > 1e-3 then
					outward = rel.Unit
				end
			end

			bestDist = horizDist
			best = {
				Shaft = inst,
				BottomPos = botPos,
				TopPos = topPos,
				LaunchPos = launchPos,
				OutwardNormal = outward,
				Dist = horizDist,
			}
		end
	end

	return best
end

local function tryLatchRidePole(maxRadiusOverride: number?): boolean
	if _isPoleRiding or _isLedgeHanging or _isMantling or _isGrinding or _isTethering or _isThunderDropping then
		return false
	end
	local now = os.clock()
	if now < _poleRegrabReadyAt then
		return false
	end

	local lp = Players.LocalPlayer
	local character = if lp then lp.Character else nil
	if not character or (lp and lp:GetAttribute("IsDraining") == true) then
		return false
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial ~= Enum.Material.Air then
		return false
	end
	if not root or not root:IsA("BasePart") or root.Anchored then
		return false
	end

	local cfg = CombatConfig.PoleRide
	local cand = findNearbyRidePole(root, maxRadiusOverride or cfg.DetectRadius)
	if not cand then
		return false
	end

	stopThrusters(true)
	_hasUsedWallJump = false
	_minLedgeGrabY = nil
	_isPoleRiding = true
	_activeRidePole = cand.Shaft
	_poleBotPos = cand.BottomPos
	_poleTopPos = cand.TopPos
	_poleLaunchPos = cand.LaunchPos
	_poleOutwardNormal = cand.OutwardNormal
	_poleRideY = math.clamp(root.Position.Y, cand.BottomPos.Y, cand.TopPos.Y - 1.0)
	_poleRideSpeed = cfg.PoleRideStartSpeed
	_thrusterBlockedUntilSpaceRelease = true
	_thrusterElapsed = 0
	_thrusterExhausted = false

	if lp then
		lp:SetAttribute("IsPoleRiding", true)
		lp:SetAttribute("IsPoleLaunching", false)
		lp:SetAttribute("PoleRideProgress", math.clamp((_poleRideY - cand.BottomPos.Y) / math.max(1, cand.TopPos.Y - cand.BottomPos.Y), 0, 1))
	end

	local ridePos = Vector3.new(cand.BottomPos.X, _poleRideY, cand.BottomPos.Z) + cand.OutwardNormal * cfg.RideOffset
	root.CFrame = CFrame.lookAt(ridePos, ridePos - cand.OutwardNormal)
	root.AssemblyLinearVelocity = Vector3.zero

	CombatVfxController.StartPoleRide(character, cand.Shaft)
	CombatSfxController.StartPoleRide(character)
	return true
end

local function stopTether(applyReleaseBoost: boolean)
	if not _isTethering then
		return
	end
	_isTethering = false
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsTethering", false)
		if applyReleaseBoost then
			local char = lp.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local vel = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(vel.X * 0.55, CombatConfig.LightningTether.ReleaseUpBoost, vel.Z * 0.55)
			end
		end
	end
end

local function trySendLightningTether()
	local remote = _actionRemote
	if not remote or _isTethering then
		return
	end

	local now = os.clock()
	local cfg = CombatConfig.LightningTether
	if (now - _lastTetherTime) < cfg.Cooldown then
		return
	end

	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot or snapshot.ActionState ~= "Idle" or snapshot.Energy < cfg.EnergyCost then
		return
	end

	local camera = workspace.CurrentCamera
	local lp = Players.LocalPlayer
	local character = if lp then lp.Character else nil
	if not camera or not character then
		return
	end

	local center = camera.ViewportSize * 0.5
	local unitRay = camera:ViewportPointToRay(center.X, center.Y)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local hit = workspace:Raycast(unitRay.Origin, unitRay.Direction * cfg.MaxRange, rayParams)
	if not hit then
		hit = workspace:Spherecast(unitRay.Origin, 0.85, unitRay.Direction * cfg.MaxRange, rayParams)
	end
	if not hit then
		return
	end
	local cur: Instance? = hit.Instance
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:FindFirstChildOfClass("Humanoid") then
			return
		end
		cur = cur.Parent
	end

	stopThrusters(true)
	stopGrinding(nil, true)
	stopPoleRide(nil, nil)
	releaseLedge(0.25)

	_lastTetherTime = now
	_isTethering = true
	_tetherTarget = hit.Position
	_tetherElapsed = 0
	if lp then
		lp:SetAttribute("IsTethering", true)
	end

	remote:FireServer({
		ActionId = "LightningTether",
		AimTarget = hit.Position,
	})
end

local function gameplayFocused(): boolean
	return _windowFocused and not GuiService.MenuIsOpen and UserInputService:GetFocusedTextBox() == nil
end

local function isStaggered(character: Model): boolean
	local snapshot = CombatVfxController.GetLatestSnapshot()
	return character:GetAttribute("IsStaggered") == true or (snapshot ~= nil and snapshot.ActionState == "Staggered")
end

local function updateMovement(player: Player, character: Model, humanoid: Humanoid, root: BasePart)
	local cfg = CombatConfig.Movement
	local moving = humanoid.MoveDirection.Magnitude > cfg.MoveIntentThreshold
	local backward = humanoid.MoveDirection:Dot(root.CFrame.LookVector) < cfg.BackwardDotThreshold
	local aiming = player:GetAttribute("IsAiming") == true
	local staggered = isStaggered(character)
	local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
	local sprint = shift and moving and not backward and gameplayFocused() and not aiming and not staggered
		and not player:GetAttribute("IsDraining") and not UserInputService:IsKeyDown(Enum.KeyCode.E)
		and not (_isGrinding or _isLedgeHanging or _isMantling or _isTethering or _isThunderDropping or _isPoleRiding)
	if player:GetAttribute("IsSprinting") ~= sprint then
		player:SetAttribute("IsSprinting", sprint)
	end

	-- Respect server immobilization and do not capture a stagger speed for cleanup.
	if humanoid.WalkSpeed <= 0 or character:GetAttribute("IsStaggered") == true then
		return
	end
	if _speedHumanoid ~= humanoid then
		_speedHumanoid = humanoid
		_originalSpeed = humanoid.WalkSpeed
	end
	local speed = if sprint then cfg.SprintSpeed
		elseif backward then cfg.BackpedalSpeed
		elseif aiming then cfg.AimWalkSpeed
		else cfg.WalkSpeed
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
end

local function resetMovement()
	local player = Players.LocalPlayer
	player:SetAttribute("IsSprinting", false)
	player:SetAttribute("LedgeReachDir", 0)
	player:SetAttribute("ClimbAimSide", 0)
	player:SetAttribute("LedgeWallNormal", nil)
	player:SetAttribute("IsGrindBoosting", false)
	player:SetAttribute("GrindBoostAlpha", 0)
	player:SetAttribute("LastWallJumpTime", nil)
	_grindCurrentSpeed = 0
	_isGrindBoosting = false
	_grindBoostAlpha = 0
	local humanoid, speed = _speedHumanoid, _originalSpeed
	if humanoid and humanoid.Parent and speed and humanoid.WalkSpeed > 0 then
		humanoid.WalkSpeed = speed
	end
	_speedHumanoid, _originalSpeed = nil, nil
	_hasUsedWallJump = false
	_lastWallJumpTime = -math.huge
	_parkourCooldownUntil = 0
	_minLedgeGrabY = nil
	_minLedgeGrabUntil = 0
	_ignoreLedgePart = nil
	_ignoreLedgeUntil = 0
	_sideHopFlightUntil = 0
	_isLedgeWindingUp = false
	_ledgeSideHopDir = 0
	_currentLedgePart = nil
	_shimmyVel = 0
	_debugShimmyOverride = 0
	_ledgeWindupElapsed = 0
	_ledgeSettleUntil = 0
	_ledgeJumpingUntil = 0
	_thrusterBlockedUntilSpaceRelease = false
	_isMantling, _isLedgeHanging, _isThunderDropping = false, false, false
	_thrusterElapsed, _thrusterExhausted = 0, false
	stopThrusters(false)
	stopGrinding(nil, false)
	stopPoleRide(nil, nil)
	stopTether(false)
	_poleRegrabReadyAt = 0
	_poleLaunchingUntil = 0
	player:SetAttribute("IsPoleRiding", false)
	player:SetAttribute("IsPoleLaunching", false)
	player:SetAttribute("PoleRideProgress", 0)
	player:SetAttribute("IsLedgeHanging", false)
	player:SetAttribute("IsLedgeWindingUp", false)
	player:SetAttribute("IsLedgeJumping", false)
	player:SetAttribute("LedgeShimmyDir", 0)
	player:SetAttribute("IsMantling", false)
	player:SetAttribute("IsThunderDropping", false)
end

local function nearestWall(character: Model, root: BasePart, move: Vector3): RaycastResult?
	local cfg = CombatConfig.Parkour
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	local best: RaycastResult? = nil
	local forward = root.CFrame.LookVector
	local heading = math.atan2(forward.Z, forward.X)
	for i = 0, cfg.WallJumpRayCount do
		local angle = heading + i * math.pi * 2 / cfg.WallJumpRayCount
		local dir = if i == cfg.WallJumpRayCount then Vector3.new(move.X, 0, move.Z)
			else Vector3.new(math.cos(angle), 0, math.sin(angle))
		if dir.Magnitude > 0 then
			local hit = workspace:Raycast(root.Position, dir.Unit * cfg.WallJumpDetectDistance, params)
			if hit and math.abs(hit.Normal.Y) < cfg.WallJumpMaxNormalY and (not best or hit.Distance < best.Distance) then
				best = hit
			end
		end
	end
	return best
end

local function tryWallJump()
	local cfg = CombatConfig.Parkour
	local now = os.clock()
	if _hasUsedWallJump or now - _lastWallJumpTime < cfg.WallJumpCooldown
		or (_minLedgeGrabY ~= nil and now <= _minLedgeGrabUntil)
		or now <= _sideHopFlightUntil
		or _isTethering or _isGrinding or _isLedgeHanging or _isMantling or _isThunderDropping or _isPoleRiding then
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	if not character or player:GetAttribute("IsDraining") or isStaggered(character) then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial ~= Enum.Material.Air
		or not root or not root:IsA("BasePart") or root.Anchored then
		return
	end
	local state = humanoid:GetState()
	if state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping then
		return
	end
	local move = humanoid.MoveDirection
	local hit = nearestWall(character, root, move)
	if not hit then
		return
	end
	_hasUsedWallJump = true
	_lastWallJumpTime = now
	_parkourCooldownUntil = math.max(_parkourCooldownUntil, now + cfg.WallJumpCooldown)
	stopThrusters(true)
	local normal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
	-- Grounded push-off + subtle upward pop with zero horizontal momentum carry-over.
	root.AssemblyLinearVelocity = normal * cfg.WallJumpPushVelocity + Vector3.yAxis * cfg.WallJumpUpVelocity
	player:SetAttribute("LastWallJumpTime", now)
	CombatVfxController.PlayWallJump(character, hit.Position, hit.Normal)
	CombatSfxController.PlayWallJump(hit.Position)
end

local function onTraversalHeartbeat(dt: number)
	local lp = Players.LocalPlayer
	local character = if lp then lp.Character else nil
	if not character then
		stopThrusters(false)
		stopGrinding(nil, false)
		_isThunderDropping = false
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		stopThrusters(true)
		stopGrinding(nil, true)
		if _speedHumanoid then
			resetMovement()
		end
		_isThunderDropping = false
		return
	end

	updateMovement(lp, character, humanoid, root)
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		_hasUsedWallJump = false
	end

	local parkourCfg = CombatConfig.Parkour
	if _isPoleRiding then
		local pole = _activeRidePole
		if not pole or not pole.Parent then
			stopPoleRide(nil, nil)
			return
		end
		local poleCfg = CombatConfig.PoleRide
		_poleRideSpeed = math.min(poleCfg.PoleRideSpeed, _poleRideSpeed + poleCfg.PoleRideAccel * dt)
		_poleRideY += _poleRideSpeed * dt

		local span = math.max(1, _poleTopPos.Y - _poleBotPos.Y)
		local progress = math.clamp((_poleRideY - _poleBotPos.Y) / span, 0, 1)
		if lp then
			lp:SetAttribute("PoleRideProgress", progress)
		end

		if _poleRideY >= _poleTopPos.Y then
			-- Vault cleanly over the 43-stud rooftop parapet onto the roof (or outward if holding S)
			local launchHorizDir = if UserInputService:IsKeyDown(Enum.KeyCode.S) then _poleOutwardNormal else -_poleOutwardNormal
			local launchVel = launchHorizDir * poleCfg.PoleLaunchForwardVelocity
				+ Vector3.new(0, poleCfg.PoleLaunchUpVelocity, 0)
			stopPoleRide(launchVel, _poleLaunchPos)
			return
		end

		local ridePos = Vector3.new(_poleBotPos.X, _poleRideY, _poleBotPos.Z) + _poleOutwardNormal * poleCfg.RideOffset
		root.CFrame = CFrame.lookAt(ridePos, ridePos - _poleOutwardNormal)
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end

	if _isTethering then
		local tetherCfg = CombatConfig.LightningTether
		_tetherElapsed += dt
		local toTarget = _tetherTarget - root.Position
		local dist = toTarget.Magnitude
		if dist <= tetherCfg.StopDistance or _tetherElapsed >= tetherCfg.MaxPullDuration then
			stopTether(true)
			return
		end
		root.AssemblyLinearVelocity = toTarget.Unit * tetherCfg.PullSpeed
		return
	end

	if _isMantling then
		_mantleElapsed += dt
		local alpha = math.clamp(_mantleElapsed / math.max(0.05, parkourCfg.MantleDuration), 0, 1)
		local smooth = alpha * alpha * (3 - 2 * alpha)
		local pos = _mantleStartPos:Lerp(_mantleEndPos, smooth) + Vector3.new(0, math.sin(alpha * math.pi) * 0.45, 0)
		root.CFrame = CFrame.lookAt(pos, pos - _ledgeWallNormal)
		if alpha >= 1 then
			_isMantling = false
			_parkourCooldownUntil = os.clock() + 0.08
			-- Resume locomotion immediately on completion with zero frozen end-frame tail
			local carryVel = if UserInputService:IsKeyDown(Enum.KeyCode.W) then (-_ledgeWallNormal * 6) else Vector3.zero
			root.AssemblyLinearVelocity = carryVel
			if lp then
				lp:SetAttribute("IsMantling", false)
			end
		else
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end

	if _isLedgeHanging then
		if _isLedgeWindingUp then
			_ledgeWindupElapsed += dt
			local windupDur = if _ledgeWindupAction == "SideHop"
				then math.max(0.05, parkourCfg.LedgeSideHopWindup)
				elseif _ledgeWindupAction == "Mantle" then 0.10
				else math.max(0.05, parkourCfg.LedgeJumpWindup)
			local coilAlpha = math.clamp(_ledgeWindupElapsed / windupDur, 0, 1)
			local coilDrop = math.sin(coilAlpha * math.pi * 0.5) * (if _ledgeWindupAction == "SideHop" then 0.28 elseif _ledgeWindupAction == "Mantle" then 0.24 else 0.42)
			local coilPos = _ledgeHangPos - Vector3.new(0, coilDrop, 0)
			root.CFrame = CFrame.lookAt(coilPos, coilPos - _ledgeWallNormal)
			root.AssemblyLinearVelocity = Vector3.zero

			if _ledgeWindupElapsed >= windupDur then
				_isLedgeWindingUp = false
				if lp then
					lp:SetAttribute("IsLedgeWindingUp", false)
				end
				if _ledgeWindupAction == "SideHop" then
					performLedgeSideHop(root, _ledgeSideHopDir)
				elseif _ledgeWindupAction == "Mantle" then
					startMantle(character, humanoid, root)
				else
					performLedgeHopUp(root)
				end
			end
			return
		end

		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.C) then
			releaseLedge(0.35)
			return
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			if os.clock() >= _ledgeSettleUntil and canMantleAt(character, _ledgeTopPos, _ledgeWallNormal) then
				startLedgeJumpWindup(character, false)
				return
			end
		end

		local aimingWhileHanging = isAimingDownSights()
		local drainingWhileHanging = lp ~= nil and lp:GetAttribute("IsDraining") == true
		local heldLateral = getHeldLateralInput()
		local lockShimmy = aimingWhileHanging or drainingWhileHanging or _isNarrowLedge
		local shimmyInput = if lockShimmy then 0 else heldLateral
		if lockShimmy then
			_shimmyVel = 0
		else
			local targetVel = shimmyInput * parkourCfg.ShimmySpeed
			local rate = if shimmyInput ~= 0 then 18 else 22
			_shimmyVel += (targetVel - _shimmyVel) * (1 - math.exp(-rate * dt))
			if math.abs(_shimmyVel) < 0.08 and shimmyInput == 0 then
				_shimmyVel = 0
			end
		end

		local reachDir = 0
		local rightVecReach = (-_ledgeWallNormal):Cross(Vector3.yAxis)
		if not aimingWhileHanging and not drainingWhileHanging and heldLateral ~= 0 and _currentLedgePart and _currentLedgePart.Parent and rightVecReach.Magnitude > 1e-3 then
			local unitRight = rightVecReach.Unit
			local axisSign = if unitRight:Dot(_ledgeWidthAxis) >= 0 then 1 else -1
			local margin = math.min(0.45, math.max(0.05, _ledgeHalfWidth - 0.1))
			local maxT = _ledgeHalfWidth - margin
			local signedEdgeT = _ledgeLateralT * axisSign
			local distToTargetEdge = if _isNarrowLedge
				then 0
				elseif heldLateral > 0 then (maxT - signedEdgeT)
				else (signedEdgeT + maxT)
			if distToTargetEdge <= 0.6 then
				local lateralDir = unitRight * heldLateral
				local overlapParams = OverlapParams.new()
				overlapParams.FilterType = Enum.RaycastFilterType.Exclude
				overlapParams.FilterDescendantsInstances = { character }
				local queryCenter = _ledgeTopPos + lateralDir * 6.0 - _ledgeWallNormal * 0.6
				local queryCf = CFrame.lookAt(queryCenter, queryCenter - _ledgeWallNormal)
				local candidates = workspace:GetPartBoundsInBox(queryCf, Vector3.new(12.0, 5.2, 4.8), overlapParams)
				local poleTag = CombatConfig.PoleRide.Tag
				for _, part in candidates do
					if part == _currentLedgePart then
						continue
					end
					local rel = Vector3.new(part.Position.X - _ledgeTopPos.X, 0, part.Position.Z - _ledgeTopPos.Z)
					if rel:Dot(lateralDir) <= 0.5 then
						continue
					end
					local isClimb = CollectionService:HasTag(part, "ClimbLedge")
					local isPole = CollectionService:HasTag(part, poleTag)
					if not isPole then
						local anc: Instance? = part.Parent
						while anc and anc ~= workspace do
							if CollectionService:HasTag(anc, poleTag) then
								isPole = true
								break
							end
							anc = anc.Parent
						end
					end
					if isClimb then
						local candTopY = part.Position.Y + (part.Size.Y * 0.5)
						if math.abs(candTopY - _ledgeTopPos.Y) <= 3.5 then
							reachDir = heldLateral
							break
						end
					elseif isPole then
						reachDir = heldLateral
						break
					end
				end
			end
		end

		if lp and lp:GetAttribute("LedgeReachDir") ~= reachDir then
			lp:SetAttribute("LedgeReachDir", reachDir)
		end

		local activeShimmyDir = if reachDir ~= 0
			then 0
			elseif shimmyInput ~= 0 then shimmyInput
			elseif math.abs(_shimmyVel) > 1.5 then math.sign(_shimmyVel)
			else 0
		if lp and lp:GetAttribute("LedgeShimmyDir") ~= activeShimmyDir then
			lp:SetAttribute("LedgeShimmyDir", activeShimmyDir)
		end

		if math.abs(_shimmyVel) > 0.05 and _currentLedgePart and _currentLedgePart.Parent then
			_shimmyPhase += dt
			-- Subtle rhythmic speed pulse synced to hand-over-hand reaches
			local pulse = 0.78 + 0.28 * math.abs(math.sin(_shimmyPhase * 7.5))
			local rightVec = (-_ledgeWallNormal):Cross(Vector3.yAxis)
			if rightVec.Magnitude > 1e-3 then
				rightVec = rightVec.Unit
				local axisSign = if rightVec:Dot(_ledgeWidthAxis) >= 0 then 1 else -1
				local deltaAlong = (_shimmyVel * pulse * dt) * axisSign
				local margin = math.min(0.45, math.max(0.05, _ledgeHalfWidth - 0.1))
				local maxT = _ledgeHalfWidth - margin
				local nextT = _ledgeLateralT + deltaAlong

				-- Strictly clamp to the current sill's left/right edges (no automatic gap-hopping)
				if math.abs(nextT) > maxT then
					nextT = math.clamp(nextT, -maxT, maxT)
					_shimmyVel = 0
				end

				local part = _currentLedgePart
				local topY = part.Position.Y + (part.Size.Y * 0.5)
				local candTopPos = Vector3.new(part.Position.X, topY, part.Position.Z)
					+ _ledgeWidthAxis * nextT
					+ _ledgeWallNormal * _ledgeDepthHalf
				local candHangPos = Vector3.new(candTopPos.X, topY - 1.35, candTopPos.Z) + _ledgeWallNormal * 1.15

				-- Lateral wall-clearance check: stop cleanly before torso/shoulders clip into a building corner or pilaster
				local moveVec = candHangPos - _ledgeHangPos
				local blockedCorner = false
				if moveVec.Magnitude > 1e-4 then
					local rayParams = makeParkourRayParams(character)
					local cornerHit = workspace:Spherecast(
						_ledgeHangPos,
						0.85,
						moveVec.Unit * (moveVec.Magnitude + WALL_CLEARANCE_RADIUS - 0.85),
						rayParams
					)
					if cornerHit and cornerHit.Instance ~= part then
						blockedCorner = true
						_shimmyVel = 0
					end
				end

				if not blockedCorner then
					_ledgeLateralT = nextT
					_ledgeTopPos = candTopPos
					_ledgeHangPos = resolveHangWallClearance(character, candHangPos, _ledgeWallNormal, _ledgeWidthAxis)
				end
			end
		end

		-- Smooth 0.08s ease-out grab snap into hang offset (swept against solid walls to avoid corner clipping)
		local displayPos = _ledgeHangPos
		if _grabSnapElapsed < 0.08 then
			_grabSnapElapsed += dt
			local a = math.clamp(_grabSnapElapsed / 0.08, 0, 1)
			local easeOut = 1 - (1 - a) * (1 - a)
			local lerpedPos = _grabSnapStartPos:Lerp(_ledgeHangPos, easeOut)
			displayPos = resolveHangWallClearance(character, lerpedPos, _ledgeWallNormal, _ledgeWidthAxis)
		end

		root.CFrame = CFrame.lookAt(displayPos, displayPos - _ledgeWallNormal)
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end

	local grindCfg = CombatConfig.Grind
	if _isGrinding then
		local rail = _grindRail
		if not rail or not rail.Parent then
			stopGrinding(nil, true)
			return
		end

		local axis, halfLen = getRailAxisAndHalfLen(rail)
		local travelDir = axis * _grindSign

		local coastSpeed = grindCfg.GrindCoastSpeed
		local boostSpeed = grindCfg.GrindBoostSpeed
		local boostHeld = UserInputService:IsKeyDown(Enum.KeyCode.W)
		if boostHeld then
			_grindCurrentSpeed = math.min(boostSpeed, _grindCurrentSpeed + grindCfg.GrindBoostAccel * dt)
		else
			_grindCurrentSpeed = math.max(coastSpeed, _grindCurrentSpeed - grindCfg.GrindBoostDecel * dt)
		end
		local speedSpan = math.max(1, boostSpeed - coastSpeed)
		_grindBoostAlpha = math.clamp((_grindCurrentSpeed - coastSpeed) / speedSpan, 0, 1)
		_isGrindBoosting = boostHeld

		if lp then
			if lp:GetAttribute("IsGrindBoosting") ~= _isGrindBoosting then
				lp:SetAttribute("IsGrindBoosting", _isGrindBoosting)
			end
			lp:SetAttribute("GrindBoostAlpha", _grindBoostAlpha)
		end

		_grindT += _grindSign * _grindCurrentSpeed * dt

		if math.abs(_grindT) >= halfLen then
			local exitSpeed = math.max(grindCfg.RailEndExitBoost, _grindCurrentSpeed * 0.85)
			local exitVel = travelDir * exitSpeed + Vector3.new(0, 14, 0)
			stopGrinding(exitVel, true)
			return
		end

		local railPoint = rail.Position + axis * _grindT
		-- Flush boot soles cleanly onto the top surface of the thin 0.14-stud tramway contact wire
		local wireTopOffset = rail.Size.Y * 0.5
		local rideHeight = humanoid.HipHeight + (root.Size.Y * 0.5) + wireTopOffset + 0.08
		local targetPos = railPoint + Vector3.new(0, rideHeight, 0)

		local leanDir = getHeldLateralInput()
		if lp and lp:GetAttribute("GrindLeanDir") ~= leanDir then
			lp:SetAttribute("GrindLeanDir", leanDir)
		end

		local isAiming = lp ~= nil and lp:GetAttribute("IsAiming") == true
		if isAiming then
			local look = root.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local dir = if flatLook.Magnitude > 1e-3 then flatLook.Unit else travelDir
			root.CFrame = CFrame.lookAt(targetPos, targetPos + dir)
		else
			local flatTravel = Vector3.new(travelDir.X, 0, travelDir.Z)
			local dir = if flatTravel.Magnitude > 1e-3 then flatTravel.Unit else travelDir
			root.CFrame = CFrame.lookAt(targetPos, targetPos + dir)
		end
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end

	if not _isThunderDropping and os.clock() >= _grindRegrabReadyAt then
		local footPos = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y * 0.5, 0)
		local bestRail: BasePart? = nil
		local bestDist = grindCfg.SnapRadius
		local bestT = 0
		local bestAxis = Vector3.zAxis
		local bestPoint = Vector3.zero

		for _, inst in CollectionService:GetTagged(grindCfg.Tag) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
				local axis, halfLen = getRailAxisAndHalfLen(inst)
				local rel = root.Position - inst.Position
				local t = math.clamp(rel:Dot(axis), -halfLen + 0.5, halfLen - 0.5)
				local closest = inst.Position + axis * t
				local d = math.min((closest - footPos).Magnitude, (closest - root.Position).Magnitude)
				if d <= bestDist then
					bestDist = d
					bestRail = inst
					bestT = t
					bestAxis = axis
					bestPoint = closest
				end
			end
		end

		if bestRail then
			stopThrusters(true)
			local vel = root.AssemblyLinearVelocity
			local flatVel = Vector3.new(vel.X, 0, vel.Z)
			local refDir = if flatVel.Magnitude > 2
				then flatVel.Unit
				elseif workspace.CurrentCamera then workspace.CurrentCamera.CFrame.LookVector
				else root.CFrame.LookVector
			_grindSign = if refDir:Dot(bestAxis) >= 0 then 1 else -1
			_grindRail = bestRail
			_grindT = bestT
			_grindCurrentSpeed = grindCfg.GrindCoastSpeed
			_isGrindBoosting = false
			_grindBoostAlpha = 0
			_hasUsedWallJump = false
			_isGrinding = true
			_thrusterElapsed = 0
			_thrusterExhausted = false

			if lp then
				lp:SetAttribute("IsGrinding", true)
				lp:SetAttribute("IsGrindBoosting", false)
				lp:SetAttribute("GrindBoostAlpha", 0)
				CombatVfxController.StartGrindVfx(lp.UserId)
			end
			local remote = _actionRemote
			if remote then
				remote:FireServer({
					ActionId = "GrindStart",
					AimTarget = bestPoint,
				})
			end
			return
		end
	end

	local isAirborne = humanoid.FloorMaterial == Enum.Material.Air

	if not isAirborne then
		_thrusterElapsed = 0
		_thrusterExhausted = false
		if _isThrustering then
			stopThrusters(true)
		end
		if _isThunderDropping then
			_isThunderDropping = false
			if lp then
				lp:SetAttribute("IsThunderDropping", false)
			end
			sendActionRequest("ThunderDropImpact", false)
		end
		return
	end

	if _isThunderDropping then
		local groundDist = getGroundDistance(character, root)
		if groundDist < 3.5 then
			_isThunderDropping = false
			if lp then
				lp:SetAttribute("IsThunderDropping", false)
			end
			root.AssemblyLinearVelocity = Vector3.zero
			sendActionRequest("ThunderDropImpact", false)
			return
		end
		root.AssemblyLinearVelocity = Vector3.new(0, -CombatConfig.ThunderDrop.DiveSpeed, 0)
		return
	end

	-- Gentle inward pull during an upward ledge-hop once above the old ledge lip (no auto-grab)
	local now = os.clock()
	if _poleLaunchingUntil > 0 and now > _poleLaunchingUntil then
		_poleLaunchingUntil = 0
		if lp then
			lp:SetAttribute("IsPoleLaunching", false)
		end
	end
	if _ledgeJumpingUntil > 0 and now > _ledgeJumpingUntil then
		_ledgeJumpingUntil = 0
		if lp then
			lp:SetAttribute("IsLedgeJumping", false)
		end
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.W) and not _minLedgeGrabY and now > _sideHopFlightUntil then
		if tryLatchRidePole(2.6) then
			return
		end
	end
	if _minLedgeGrabY then
		if now > _minLedgeGrabUntil then
			_minLedgeGrabY = nil
		else
			-- Extra downward gravity during ledge-jump arcs for weightier mass & crisp ~7.0-stud peak rise
			local extraGravScale = math.max(0, (parkourCfg.LedgeJumpGravityScale or 1) - 1)
			local curVel = root.AssemblyLinearVelocity
			local nextY = curVel.Y - (extraGravScale * workspace.Gravity * dt)
			if root.Position.Y > (_minLedgeGrabY - 0.5) then
				local towardWall = -_ledgeWallNormal
				local inwardVel = towardWall * 3.5
				root.AssemblyLinearVelocity = Vector3.new(inwardVel.X, nextY, inwardVel.Z)
			elseif extraGravScale > 0 then
				root.AssemblyLinearVelocity = Vector3.new(curVel.X, nextY, curVel.Z)
			end
		end
	end

	-- Single-Space auto-latching: automatically grab any valid ClimbLedge entering the grab box while airborne
	if tryManualLedgeGrab() then
		return
	end

	local spaceHeld = UserInputService:IsKeyDown(Enum.KeyCode.Space)
	local vel = root.AssemblyLinearVelocity
	local thrusterCfg = CombatConfig.Thrusters

	if spaceHeld and not _thrusterBlockedUntilSpaceRelease and not _thrusterExhausted and vel.Y < 0 then
		if not _isThrustering then
			_isThrustering = true
			if lp then
				lp:SetAttribute("IsThrustering", true)
			end
			sendActionRequest("ThrustersStart", false)
		end

		_thrusterElapsed += dt
		if _thrusterElapsed >= thrusterCfg.MaxHoverDuration then
			_thrusterExhausted = true
			stopThrusters(true)
			return
		end

		local clampedY = math.max(vel.Y, thrusterCfg.MaxFallSpeed)
		local moveDir = humanoid.MoveDirection
		local targetXZ = Vector3.new(moveDir.X, 0, moveDir.Z) * thrusterCfg.AirControlSpeed
		local curXZ = Vector3.new(vel.X, 0, vel.Z)
		local steerAlpha = 1 - math.exp(-10 * dt)
		local nextXZ = curXZ:Lerp(targetXZ, steerAlpha)
		root.AssemblyLinearVelocity = Vector3.new(nextXZ.X, clampedY, nextXZ.Z)
	elseif _isThrustering then
		stopThrusters(true)
	end
end

local function findNearbyDrainableAc(rootPos: Vector3): Instance?
	local acTag = CombatConfig.Drain.DrainableAcTag
	if _currentLedgePart and _currentLedgePart.Parent then
		local cur: Instance? = _currentLedgePart
		while cur and cur ~= workspace do
			if CollectionService:HasTag(cur, acTag) and cur:GetAttribute("IsDepleted") ~= true then
				return cur
			end
			cur = cur.Parent
		end
	end

	local maxDist = CombatConfig.Drain.ClimbDrainRange
	for _, inst in CollectionService:GetTagged(acTag) do
		if inst:IsDescendantOf(workspace) and inst:GetAttribute("IsDepleted") ~= true then
			local pos = if inst:IsA("Model")
				then inst:GetPivot().Position
				elseif inst:IsA("BasePart") then inst.Position
				else nil
			if pos and (pos - rootPos).Magnitude <= maxDist then
				return inst
			end
		end
	end
	return nil
end

local function trySendDrainStart()
	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot then
		return
	end

	if snapshot.ActionState ~= "Idle" or snapshot.Energy >= snapshot.MaxEnergy then
		return
	end

	if _isLedgeHanging then
		local lp = Players.LocalPlayer
		local char = if lp then lp.Character else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not root or not root:IsA("BasePart") or not findNearbyDrainableAc(root.Position) then
			return
		end
	end

	sendActionRequest("DrainStart", false)
end

local function trySendDrainStop()
	local snapshot = CombatVfxController.GetLatestSnapshot()
	if snapshot and snapshot.ActionState == "Draining" then
		sendActionRequest("DrainStop", false)
	end
end

local function handleSpacePressed()
	if _isTethering then
		stopTether(true)
		return
	end
	if _isPoleRiding then
		local poleCfg = CombatConfig.PoleRide
		local rightVec = (-_poleOutwardNormal):Cross(Vector3.yAxis)
		local lateral = getHeldLateralInput()
		local pushDir = _poleOutwardNormal
		if lateral ~= 0 and rightVec.Magnitude > 1e-3 then
			pushDir = (_poleOutwardNormal * 0.65 + rightVec.Unit * (lateral * 0.85)).Unit
		end
		local exitVel = pushDir * poleCfg.KickoffPushVelocity + Vector3.new(0, poleCfg.KickoffUpVelocity, 0)
		stopPoleRide(exitVel, nil)
		return
	end
	if _isLedgeHanging then
		trySendDrainStop()
		local lp = Players.LocalPlayer
		local char = if lp then lp.Character else nil
		if char then
			startLedgeJumpWindup(char, true)
		end
		return
	end
	if _isGrinding and _grindRail and _grindRail.Parent then
		local axis = getRailAxisAndHalfLen(_grindRail)
		local travelDir = axis * _grindSign
		local cfg = CombatConfig.Grind
		_grindJumpTriggerCount += 1
		local lp = Players.LocalPlayer
		if lp then
			lp:SetAttribute("GrindJumpTrigger", _grindJumpTriggerCount)
		end
		stopGrinding(travelDir * cfg.JumpForwardBoost + Vector3.new(0, cfg.JumpUpBoost, 0), true)
		return
	end
	if tryManualLedgeGrab() then
		return
	end
	if tryLatchRidePole() then
		return
	end
	tryWallJump()
end

function CombatInputController.DebugPressSpace()
	handleSpacePressed()
	_thrusterBlockedUntilSpaceRelease = false
end

function CombatInputController.DebugSetShimmy(dir: number)
	_debugShimmyOverride = math.clamp(math.round(dir), -1, 1)
end

function CombatInputController.DebugDetectLedge(): BasePart?
	local lp = Players.LocalPlayer
	local char = if lp then lp.Character else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not root or not root:IsA("BasePart") then
		return nil
	end
	local cand = detectLedgeAt(char, root.Position, root.CFrame.LookVector, nil, nil)
	return if cand then cand.Part else nil
end

-- Note: For production multi-device support, replace these bindings with Roblox's
-- Input Action System (InputContext / InputAction instances) while keeping the
-- same server-request boundary.
function CombatInputController.Start(
	actionRemote: RemoteEvent,
	onLocalLightningBolt: ((origin: Vector3, aimTarget: Vector3) -> ())?
)
	if #_connections > 0 then
		CombatInputController.Stop()
	end

	_windowFocused = true
	resetMovement()
	table.insert(_connections, Players.LocalPlayer.CharacterRemoving:Connect(resetMovement))
	table.insert(_connections, UserInputService.WindowFocused:Connect(function()
		_windowFocused = true
	end))
	_actionRemote = actionRemote
	_onLocalLightningBolt = onLocalLightningBolt

	table.insert(
		_connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if not gameplayFocused() then
				return
			end
			if gameProcessed and input.KeyCode ~= Enum.KeyCode.Space
				and input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.KeyCode ~= Enum.KeyCode.Q then
				return
			end
			if UserInputService:GetFocusedTextBox() ~= nil then
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				local localPlayer = Players.LocalPlayer
				local isAiming = (localPlayer ~= nil and localPlayer:GetAttribute("IsAiming") == true)
					or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)

				if isAiming then
					if localPlayer and localPlayer:GetAttribute("IsKineticHolding") == true then
						trySendKineticPulse()
						return
					end
					trySendLightningBolt()
					return
				else
					if tryStartThunderDrop() then
						return
					end
					trySendAmpMelee()
					return
				end
			elseif input.KeyCode == Enum.KeyCode.One then
				local now = os.clock()
				if now - _lastEquipRequestTime >= CombatConfig.AmpEquip.Cooldown then
					_lastEquipRequestTime = now
					sendActionRequest("ToggleAmpEquip", false)
				end
			elseif input.KeyCode == Enum.KeyCode.Q then
				trySendLightningBolt()
				return
			elseif input.KeyCode == Enum.KeyCode.F then
				trySendShockwave()
				return
			elseif input.KeyCode == Enum.KeyCode.G then
				trySendShockGrenade()
				return
			elseif input.KeyCode == Enum.KeyCode.X then
				trySendIonicVortex()
				return
			elseif input.KeyCode == Enum.KeyCode.C then
				if not _isLedgeHanging then
					trySendKineticPulse()
				end
				return
			elseif input.KeyCode == Enum.KeyCode.Z then
				local now = os.clock()
				if (now - _lastRadarPulseTime) >= CombatConfig.RadarPulse.Cooldown then
					_lastRadarPulseTime = now
					sendActionRequest("RadarPulse", false)
				end
				return
			elseif input.KeyCode == Enum.KeyCode.V then
				trySendLightningTether()
				return
			elseif input.KeyCode == Enum.KeyCode.K then
				local now = os.clock()
				if (now - _lastKarmaToggleTime) >= 0.3 then
					_lastKarmaToggleTime = now
					sendActionRequest("ToggleKarma", false)
				end
				return
			elseif input.KeyCode == Enum.KeyCode.Space then
				handleSpacePressed()
				return
			elseif input.KeyCode == Enum.KeyCode.E then
				trySendDrainStart()
				return
			end
		end)
	)

	table.insert(
		_connections,
		UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
			if input.KeyCode == Enum.KeyCode.E then
				trySendDrainStop()
			elseif input.KeyCode == Enum.KeyCode.Space then
				_thrusterBlockedUntilSpaceRelease = false
			end
		end)
	)

	table.insert(_connections, RunService.Heartbeat:Connect(onTraversalHeartbeat))

	table.insert(
		_connections,
		UserInputService.WindowFocusReleased:Connect(function()
			_windowFocused = false
			Players.LocalPlayer:SetAttribute("IsSprinting", false)
			local humanoid = _speedHumanoid
			if humanoid and humanoid.WalkSpeed == CombatConfig.Movement.SprintSpeed then
				humanoid.WalkSpeed = CombatConfig.Movement.WalkSpeed
			end
			stopThrusters(true)
			trySendDrainStop()
		end)
	)
end

function CombatInputController.Stop()
	resetMovement()
	Players.LocalPlayer:SetAttribute("IsSprinting", nil)
	for _, connection in _connections do
		connection:Disconnect()
	end
	table.clear(_connections)
end

return CombatInputController
