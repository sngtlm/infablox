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
local _grindRegrabReadyAt: number = 0
local _isLedgeHanging: boolean = false
local _isMantling: boolean = false
local _ledgeWallNormal: Vector3 = Vector3.zAxis
local _ledgeTopPos: Vector3 = Vector3.zero
local _ledgeHangPos: Vector3 = Vector3.zero
local _parkourCooldownUntil: number = 0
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

	local rightHand = character:FindFirstChild("RightHand")
	if rightHand and rightHand:IsA("BasePart") then
		return rightHand.Position
	end

	local rightArm = character:FindFirstChild("Right Arm")
	if rightArm and rightArm:IsA("BasePart") then
		return (rightArm.CFrame * CFrame.new(0, -0.8, 0)).Position
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return (root.CFrame * CFrame.new(1.2, 0.4, -0.8)).Position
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
	_grindRegrabReadyAt = os.clock() + CombatConfig.Grind.RegrabCooldown

	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsGrinding", false)
		local char = lp.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if exitVelocity and root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = exitVelocity
		end
	end
	if sendRemote then
		sendActionRequest("GrindStop", false)
	end
end

local function releaseLedge(cooldownSec: number)
	if not _isLedgeHanging then
		return
	end
	_isLedgeHanging = false
	_parkourCooldownUntil = os.clock() + cooldownSec
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsLedgeHanging", false)
	end
end

local function startMantle(humanoid: Humanoid, root: BasePart)
	_isLedgeHanging = false
	_isMantling = true
	_mantleElapsed = 0
	_mantleStartPos = root.Position
	_mantleEndPos = _ledgeTopPos
		+ (-_ledgeWallNormal * 1.4)
		+ Vector3.new(0, humanoid.HipHeight + (root.Size.Y * 0.5) + 0.25, 0)

	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("IsLedgeHanging", false)
		lp:SetAttribute("IsMantling", true)
	end
end

local function detectLedgeAt(character: Model, origin: Vector3, lookDir: Vector3): (Vector3?, Vector3?, Vector3?)
	local cfg = CombatConfig.Parkour
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local wallHit = workspace:Raycast(origin + Vector3.new(0, 1.8, 0), lookDir * cfg.WallDetectDistance, rayParams)
	if not wallHit then
		wallHit = workspace:Raycast(origin, lookDir * cfg.WallDetectDistance, rayParams)
	end
	if not wallHit or math.abs(wallHit.Normal.Y) >= 0.4 then
		return nil, nil, nil
	end

	local flatNormal = Vector3.new(wallHit.Normal.X, 0, wallHit.Normal.Z)
	if flatNormal.Magnitude < 1e-3 then
		return nil, nil, nil
	end
	flatNormal = flatNormal.Unit

	local topProbeStart = wallHit.Position + (-flatNormal * 1.1) + Vector3.new(0, cfg.LedgeClearanceHeight, 0)
	local topHit = workspace:Raycast(topProbeStart, Vector3.new(0, -(cfg.LedgeClearanceHeight + 1.5), 0), rayParams)
	if not topHit or topHit.Normal.Y < 0.75 then
		return nil, nil, nil
	end

	local dy = topHit.Position.Y - origin.Y
	if dy < cfg.MinLedgeHeight or dy > cfg.MaxLedgeHeight then
		return nil, nil, nil
	end

	local hangPos = Vector3.new(wallHit.Position.X, topHit.Position.Y - 1.35, wallHit.Position.Z) + flatNormal * 1.25
	return flatNormal, topHit.Position, hangPos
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
		and not (_isGrinding or _isLedgeHanging or _isMantling or _isTethering or _isThunderDropping)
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
	player:SetAttribute("LastWallJumpTime", nil)
	local humanoid, speed = _speedHumanoid, _originalSpeed
	if humanoid and humanoid.Parent and speed and humanoid.WalkSpeed > 0 then
		humanoid.WalkSpeed = speed
	end
	_speedHumanoid, _originalSpeed = nil, nil
	_hasUsedWallJump = false
	_lastWallJumpTime = -math.huge
	_parkourCooldownUntil = 0
	_isMantling, _isLedgeHanging, _isThunderDropping = false, false, false
	_thrusterElapsed, _thrusterExhausted = 0, false
	stopThrusters(false)
	stopGrinding(nil, false)
	stopTether(false)
	player:SetAttribute("IsLedgeHanging", false)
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
		or _isTethering or _isGrinding or _isLedgeHanging or _isMantling or _isThunderDropping then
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
	local along = Vector3.yAxis:Cross(normal)
	root.AssemblyLinearVelocity = normal * cfg.WallJumpPushVelocity + Vector3.yAxis * cfg.WallJumpUpVelocity
		+ along * move:Dot(along) * cfg.WallJumpAlongVelocity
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
		local pos = _mantleStartPos:Lerp(_mantleEndPos, smooth) + Vector3.new(0, math.sin(alpha * math.pi) * 0.6, 0)
		root.CFrame = CFrame.lookAt(pos, pos - _ledgeWallNormal)
		root.AssemblyLinearVelocity = Vector3.zero
		if alpha >= 1 then
			_isMantling = false
			_parkourCooldownUntil = os.clock() + 0.15
			if lp then
				lp:SetAttribute("IsMantling", false)
			end
		end
		return
	end

	if _isLedgeHanging then
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.C) then
			releaseLedge(0.35)
			return
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			startMantle(humanoid, root)
			return
		end

		local shimmyInput = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			shimmyInput += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			shimmyInput -= 1
		end
		if shimmyInput ~= 0 then
			local rightVec = (-_ledgeWallNormal):Cross(Vector3.yAxis)
			if rightVec.Magnitude > 1e-3 then
				local stepOffset = rightVec.Unit * (shimmyInput * parkourCfg.ShimmySpeed * dt)
				local probeOrigin = _ledgeHangPos + stepOffset
				local n, topP, hangP = detectLedgeAt(character, probeOrigin, -_ledgeWallNormal)
				if n and topP and hangP then
					_ledgeWallNormal = n
					_ledgeTopPos = topP
					_ledgeHangPos = hangP
				end
			end
		end

		root.CFrame = CFrame.lookAt(_ledgeHangPos, _ledgeHangPos - _ledgeWallNormal)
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
		_grindT += _grindSign * grindCfg.GrindSpeed * dt

		if math.abs(_grindT) >= halfLen then
			local exitVel = travelDir * grindCfg.RailEndExitBoost + Vector3.new(0, 14, 0)
			stopGrinding(exitVel, true)
			return
		end

		local railPoint = rail.Position + axis * _grindT
		local rideHeight = humanoid.HipHeight + (root.Size.Y * 0.5) + 0.35
		local targetPos = railPoint + Vector3.new(0, rideHeight, 0)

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
			_hasUsedWallJump = false
			_isGrinding = true
			_thrusterElapsed = 0
			_thrusterExhausted = false

			if lp then
				lp:SetAttribute("IsGrinding", true)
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

	if os.clock() >= _parkourCooldownUntil then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 1e-3 then
			local n, topP, hangP = detectLedgeAt(character, root.Position, flatLook.Unit)
			if n and topP and hangP then
				stopThrusters(true)
				_hasUsedWallJump = false
				_isLedgeHanging = true
				_ledgeWallNormal = n
				_ledgeTopPos = topP
				_ledgeHangPos = hangP
				_thrusterElapsed = 0
				_thrusterExhausted = false
				if lp then
					lp:SetAttribute("IsLedgeHanging", true)
				end
				root.CFrame = CFrame.lookAt(hangP, hangP - n)
				root.AssemblyLinearVelocity = Vector3.zero
				return
			end
		end
	end

	local spaceHeld = UserInputService:IsKeyDown(Enum.KeyCode.Space)
	local vel = root.AssemblyLinearVelocity
	local thrusterCfg = CombatConfig.Thrusters

	if spaceHeld and not _thrusterExhausted and vel.Y < 0 then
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

local function trySendDrainStart()
	local snapshot = CombatVfxController.GetLatestSnapshot()
	if not snapshot then
		return
	end

	if snapshot.ActionState ~= "Idle" or snapshot.Energy >= snapshot.MaxEnergy then
		return
	end

	sendActionRequest("DrainStart", false)
end

local function trySendDrainStop()
	local snapshot = CombatVfxController.GetLatestSnapshot()
	if snapshot and snapshot.ActionState == "Draining" then
		sendActionRequest("DrainStop", false)
	end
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
			if not gameplayFocused() or (gameProcessed and input.KeyCode ~= Enum.KeyCode.Space) then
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
				if _isTethering then
					stopTether(true)
					return
				end
				if _isLedgeHanging then
					local lp = Players.LocalPlayer
					local char = if lp then lp.Character else nil
					local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
					local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if hum and root and root:IsA("BasePart") then
						startMantle(hum, root)
					end
					return
				end
				if _isGrinding and _grindRail and _grindRail.Parent then
					local axis = getRailAxisAndHalfLen(_grindRail)
					local travelDir = axis * _grindSign
					local cfg = CombatConfig.Grind
					stopGrinding(travelDir * cfg.JumpForwardBoost + Vector3.new(0, cfg.JumpUpBoost, 0), true)
					return
				end
				tryWallJump()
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
