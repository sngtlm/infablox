--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot
export type VfxBroadcastPayload = CombatTypes.VfxBroadcastPayload

local CombatCameraController = {}

local RENDER_STEP_NAME = "CombatCameraUpdate"
local CAMERA = require(ReplicatedStorage.Combat.Config.CombatConfig).Camera

local _isAiming = false
local _isDraining = false
local _isAttacking = false
local _climbAimSide: number = 0
local _windowFocused = true
local _turnInPlaceActive: boolean = false
local _turnInPlaceElapsed: number = 0
local _turnInPlaceStartLook: Vector3 = Vector3.zAxis
local _turnInPlaceTargetLook: Vector3 = Vector3.zAxis
local _turnInPlaceDir: number = 0
local TURN_IN_PLACE_THRESHOLD_RAD = math.rad(60)
local TURN_IN_PLACE_DURATION = 0.22
local _connections: { RBXScriptConnection } = {}
local _isBound = false
local _shakeIntensity = 0
local _shakeDuration = 0
local _shakeElapsed = 0
local _lastParkourRootY: number? = nil
local _parkourVertLag: number = 0
local _lastPoleLaunchTrigger: number = 0
local _lastLedgeGrabTrigger: number = 0
local _slingshotActive: boolean = false
local _slingshotElapsed: number = 0
local _slingshotWhipped: boolean = false
local _slingshotPosOffset: Vector3 = Vector3.zero
local _slingshotFovOffset: number = 0
local _rng = Random.new()

local function getCharacterParts(): (Humanoid?, BasePart?)
	local localPlayer = Players.LocalPlayer
	local character = if localPlayer then localPlayer.Character else nil
	if not character then
		return nil, nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return humanoid, root
	end

	return humanoid, character.PrimaryPart
end

local function setDraining(draining: boolean)
	_isDraining = draining
	local localPlayer = Players.LocalPlayer
	if localPlayer then
		localPlayer:SetAttribute("IsDraining", draining)
	end
end

function CombatCameraController.IsAiming(): boolean
	return _isAiming
end

function CombatCameraController.AddShake(intensity: number, duration: number)
	if intensity <= 0 or duration <= 0 then
		return
	end
	_shakeIntensity = math.max(_shakeIntensity, intensity)
	_shakeDuration = math.max(_shakeDuration - _shakeElapsed, duration)
	_shakeElapsed = 0

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		localPlayer:SetAttribute("LastCameraShake", intensity)
	end
end

local function setClimbAimSide(side: number)
	if _climbAimSide == side then
		return
	end
	_climbAimSide = side
	local localPlayer = Players.LocalPlayer
	if localPlayer then
		localPlayer:SetAttribute("ClimbAimSide", side)
	end
end

function CombatCameraController.SetAiming(aiming: boolean)
	if _isAiming == aiming then
		return
	end

	_isAiming = aiming
	if not aiming then
		setClimbAimSide(0)
	end

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		localPlayer:SetAttribute("IsAiming", aiming)
	end
end

local function onRenderStep(dt: number)
	local menuOpen = GuiService.MenuIsOpen
	if menuOpen or not _windowFocused then
		if _isAiming then
			CombatCameraController.SetAiming(false)
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false

		-- Sync live RMB hold directly so CameraModule's gameProcessed never drops RMB aiming (grounded or hanging)
		local rmbHeld = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		if rmbHeld ~= _isAiming then
			CombatCameraController.SetAiming(rmbHeld)
		end
	end

	local alpha = 1 - math.exp(-CAMERA.BlendSpeed * dt)
	local camera = workspace.CurrentCamera
	local humanoid, rootPart = getCharacterParts()

	local player = Players.LocalPlayer
	local locked = _windowFocused and not menuOpen
	local poleRiding = player:GetAttribute("IsPoleRiding") == true
	local poleLaunching = player:GetAttribute("IsPoleLaunching") == true
	local poleTrigger = player:GetAttribute("PoleLaunchTrigger")
	if type(poleTrigger) == "number" and poleTrigger ~= _lastPoleLaunchTrigger then
		_lastPoleLaunchTrigger = poleTrigger
		_slingshotActive = true
		_slingshotElapsed = 0
		_slingshotWhipped = false
	end

	local ledgeGrabTrigger = player:GetAttribute("LedgeGrabTrigger")
	if type(ledgeGrabTrigger) == "number" and ledgeGrabTrigger ~= _lastLedgeGrabTrigger then
		_lastLedgeGrabTrigger = ledgeGrabTrigger
		CombatCameraController.AddShake(0.18, 0.12)
		_parkourVertLag = math.clamp(_parkourVertLag - 0.65, -1.8, 1.8)
	end

	-- Two-phase weighted "Slingshot" launch camera effect
	local targetSlingshotPos = Vector3.zero
	local targetSlingshotFov = 0
	if _slingshotActive then
		local landedEarly = _slingshotElapsed > 0.14 and humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
		local chainedThrusters = player:GetAttribute("IsThrustering") == true
		if landedEarly or chainedThrusters or poleRiding then
			_slingshotActive = false
		else
			_slingshotElapsed += dt
			if _slingshotElapsed < 0.12 then
				-- Phase 1: Elastic lag / tension (0.12s) — hold camera slightly back & below with subtle FOV compression
				local p1 = math.clamp(_slingshotElapsed / 0.12, 0, 1)
				local tension = math.sin(p1 * math.pi * 0.5)
				targetSlingshotPos = Vector3.new(0, -2.6 * tension, 1.8 * tension)
				targetSlingshotFov = -2.5 * p1
			elseif _slingshotElapsed < 0.52 then
				-- Phase 2: Whip & spring catch-up (0.40s) — punchy FOV expansion + launch shake, damping cleanly to apex
				if not _slingshotWhipped then
					_slingshotWhipped = true
					CombatCameraController.AddShake(0.28, 0.16)
				end
				local p2 = math.clamp((_slingshotElapsed - 0.12) / 0.40, 0, 1)
				local whip = math.sin(p2 * math.pi)
				targetSlingshotPos = Vector3.new(0, 0.45 * whip, -0.5 * whip)
				targetSlingshotFov = 11.0 * whip
			else
				_slingshotActive = false
			end
		end
	end

	local slingPosRate = if _slingshotActive then 18 else 10
	local slingFovRate = if _slingshotActive then 16 else 9
	_slingshotPosOffset = _slingshotPosOffset:Lerp(targetSlingshotPos, 1 - math.exp(-slingPosRate * dt))
	_slingshotFovOffset += (targetSlingshotFov - _slingshotFovOffset) * (1 - math.exp(-slingFovRate * dt))

	local isGrinding = player:GetAttribute("IsGrinding") == true
	local isLedgeHanging = player:GetAttribute("IsLedgeHanging") == true
	local isMantling = player:GetAttribute("IsMantling") == true
	local traversal = isGrinding or isLedgeHanging or isMantling or poleRiding
	local draining = _isDraining or player:GetAttribute("IsDraining") == true
	local sprint = locked and player:GetAttribute("IsSprinting") == true
	local targetFov, targetOffset = CAMERA.DefaultFov, CAMERA.DefaultOffset
	local climbWallPushWorld = Vector3.zero
	if draining then
		setClimbAimSide(0)
		targetFov, targetOffset = CAMERA.DrainFov, CAMERA.DrainOffset
	elseif _isAiming then
		targetFov = CAMERA.AimFov
		if isLedgeHanging and not isMantling and not isGrinding and camera then
			local wallNormalAttr = player:GetAttribute("LedgeWallNormal")
			local wallNormal: Vector3
			if typeof(wallNormalAttr) == "Vector3" and wallNormalAttr.Magnitude > 1e-3 then
				wallNormal = Vector3.new(wallNormalAttr.X, 0, wallNormalAttr.Z).Unit
			elseif rootPart then
				local back = Vector3.new(-rootPart.CFrame.LookVector.X, 0, -rootPart.CFrame.LookVector.Z)
				wallNormal = if back.Magnitude > 1e-3 then back.Unit else Vector3.zAxis
			else
				wallNormal = Vector3.zAxis
			end

			local wallRightRaw = (-wallNormal):Cross(Vector3.yAxis)
			local wallRight = if wallRightRaw.Magnitude > 1e-3 then wallRightRaw.Unit else Vector3.xAxis
			local camFlatRaw = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			local sideDot = if camFlatRaw.Magnitude > 1e-3 then camFlatRaw.Unit:Dot(wallRight) else 0
			local deadzone = 0.1736 -- sin(10 deg) hysteresis deadzone

			if _climbAimSide == 0 then
				setClimbAimSide(if sideDot < -deadzone then -1 else 1)
			elseif _climbAimSide == 1 and sideDot < -deadzone then
				setClimbAimSide(-1)
			elseif _climbAimSide == -1 and sideDot > deadzone then
				setClimbAimSide(1)
			end

			targetOffset = Vector3.new(
				CAMERA.AimOffset.X * _climbAimSide,
				CAMERA.AimOffset.Y,
				CAMERA.AimOffset.Z
			)
			-- Strictly outward world-space push away from the climbed facade
			climbWallPushWorld = wallNormal * 2.2
		else
			-- Grounded, airborne, or tram grinding: always standard right-shoulder offset (no swap)
			setClimbAimSide(0)
			targetOffset = CAMERA.AimOffset
		end
	elseif sprint then
		setClimbAimSide(0)
		targetFov, targetOffset = CAMERA.SprintFov, CAMERA.SprintOffset
	else
		setClimbAimSide(0)
	end
	if poleRiding then
		targetFov = CAMERA.DefaultFov + 6
	end
	if isGrinding and not _isAiming and not draining then
		local boostAlphaAttr = player:GetAttribute("GrindBoostAlpha")
		if type(boostAlphaAttr) == "number" and boostAlphaAttr > 0.005 then
			targetFov += 5.5 * math.clamp(boostAlphaAttr, 0, 1)
		end
	end
	targetFov += _slingshotFovOffset
	local kick = player:GetAttribute("LastWallJumpTime")
	if typeof(kick) == "number" and locked and not (draining or _isAiming or traversal) then
		local progress = math.clamp((os.clock() - kick) / CAMERA.WallJumpPulseDuration, 0, 1)
		targetFov += CAMERA.WallJumpFovBoost * math.sin(progress * math.pi)
	end
	local look = if camera then camera.CFrame.LookVector else nil
	if camera then
		camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * alpha

		if _shakeElapsed < _shakeDuration and _shakeDuration > 0 then
			_shakeElapsed += dt
			local remain = math.clamp(1 - (_shakeElapsed / _shakeDuration), 0, 1)
			local mag = _shakeIntensity * (remain * remain)
			local ox = _rng:NextNumber(-mag, mag) * 0.65
			local oy = _rng:NextNumber(-mag, mag) * 0.65
			local rx = math.rad(_rng:NextNumber(-mag, mag) * 1.4)
			local ry = math.rad(_rng:NextNumber(-mag, mag) * 1.4)
			local rz = math.rad(_rng:NextNumber(-mag, mag) * 1.8)
			camera.CFrame = camera.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(rx, ry, rz)
			if _shakeElapsed >= _shakeDuration then
				_shakeIntensity = 0
				_shakeDuration = 0
				_shakeElapsed = 0
			end
		end
	end

	if humanoid then
		local isParkourClimbing = player:GetAttribute("IsLedgeHanging") == true
			or player:GetAttribute("IsMantling") == true
			or player:GetAttribute("IsLedgeJumping") == true
			or poleRiding
			or poleLaunching
		if isParkourClimbing and rootPart then
			local curY = rootPart.Position.Y
			if _lastParkourRootY then
				local dy = curY - _lastParkourRootY
				_parkourVertLag = math.clamp(_parkourVertLag - dy * 0.45, -1.8, 1.8)
			end
			_lastParkourRootY = curY
			_parkourVertLag += (0 - _parkourVertLag) * (1 - math.exp(-7.5 * dt))
		else
			_lastParkourRootY = nil
			_parkourVertLag += (0 - _parkourVertLag) * (1 - math.exp(-12 * dt))
		end

		local dampedOffset = targetOffset + Vector3.new(0, _parkourVertLag, 0) + _slingshotPosOffset
		local safeCamOffset = dampedOffset
		local character = player.Character
		if camera and character and rootPart then
			local camRayParams = RaycastParams.new()
			camRayParams.FilterType = Enum.RaycastFilterType.Exclude
			camRayParams.FilterDescendantsInstances = { character }
			camRayParams.IgnoreWater = true
			camRayParams.RespectCanCollide = true

			local head = character:FindFirstChild("Head")
			local headPos = if head and head:IsA("BasePart")
				then head.Position
				else rootPart.Position + Vector3.new(0, 1.5, 0)

			local camRightRaw = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z)
			local camBackRaw = Vector3.new(-camera.CFrame.LookVector.X, 0, -camera.CFrame.LookVector.Z)
			local flatRight = if camRightRaw.Magnitude > 1e-3 then camRightRaw.Unit else Vector3.xAxis
			local flatBack = if camBackRaw.Magnitude > 1e-3 then camBackRaw.Unit else Vector3.zAxis

			local worldFocusOffset = flatRight * dampedOffset.X
				+ Vector3.new(0, dampedOffset.Y, 0)
				+ flatBack * dampedOffset.Z
				+ climbWallPushWorld

			-- Sweep 1: Head -> desired offset focus point (prevents shoulder offset from poking into walls)
			if worldFocusOffset.Magnitude > 0.05 then
				local focusHit = workspace:Spherecast(headPos, 0.5, worldFocusOffset, camRayParams)
				if focusHit then
					local safeDist = math.max(0, focusHit.Distance - 0.6)
					worldFocusOffset = worldFocusOffset.Unit * safeDist
				end
			end

			safeCamOffset = Vector3.new(
				worldFocusOffset:Dot(flatRight),
				worldFocusOffset.Y,
				worldFocusOffset:Dot(flatBack)
			)
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(safeCamOffset, alpha)

			-- Sweep 2: Offset focus point -> final camera position (prevents camera clipping inside buildings)
			local curOffset = humanoid.CameraOffset
			local actualFocusPos = headPos
				+ flatRight * curOffset.X
				+ Vector3.new(0, curOffset.Y, 0)
				+ flatBack * curOffset.Z
			local toCam = camera.CFrame.Position - actualFocusPos
			if toCam.Magnitude > 0.2 then
				local camHit = workspace:Spherecast(actualFocusPos, 0.5, toCam, camRayParams)
				if camHit then
					local safeCamDist = math.max(0.4, camHit.Distance - 0.6)
					local safeCamPos = actualFocusPos + toCam.Unit * safeCamDist
					camera.CFrame = CFrame.fromMatrix(safeCamPos, camera.CFrame.RightVector, camera.CFrame.UpVector)
				end
			end
		else
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(safeCamOffset, alpha)
		end

		-- Only force full-body camera-facing alignment while aiming or briefly during active attacks
		local forceCameraFacing = _isAiming or _isAttacking
		humanoid.AutoRotate = not (forceCameraFacing or draining or traversal)
	end

	-- Traversal owns its orientation; normal movement uses Humanoid.AutoRotate so the body turns naturally in WASD direction
	local forceCameraFacing = _isAiming or _isAttacking
	if locked and forceCameraFacing and not traversal and not draining and look and humanoid and humanoid.Health > 0 and rootPart then
		local flatLookRaw = Vector3.new(look.X, 0, look.Z)
		if flatLookRaw.Magnitude > 1e-3 then
			local flatLook = flatLookRaw.Unit
			local isGrounded = humanoid.FloorMaterial ~= Enum.Material.Air
			local vel = rootPart.AssemblyLinearVelocity
			local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local isMoving = horizSpeed >= 1.0 or humanoid.MoveDirection.Magnitude > 0.1

			if _isAiming and not _isAttacking and isGrounded and not isMoving then
				local rootFlatRaw = Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z)
				local rootRightRaw = Vector3.new(rootPart.CFrame.RightVector.X, 0, rootPart.CFrame.RightVector.Z)
				local rootFlat = if rootFlatRaw.Magnitude > 1e-3 then rootFlatRaw.Unit else flatLook
				local rootRight = if rootRightRaw.Magnitude > 1e-3 then rootRightRaw.Unit else Vector3.xAxis
				local aimYawDelta = math.atan2(flatLook:Dot(rootRight), flatLook:Dot(rootFlat))
				player:SetAttribute("GroundAimYawDelta", aimYawDelta)

				if not _turnInPlaceActive and math.abs(aimYawDelta) > TURN_IN_PLACE_THRESHOLD_RAD then
					_turnInPlaceActive = true
					_turnInPlaceElapsed = 0
					_turnInPlaceStartLook = rootFlat
					_turnInPlaceTargetLook = flatLook
					_turnInPlaceDir = if aimYawDelta >= 0 then 1 else -1
				end

				if _turnInPlaceActive then
					_turnInPlaceElapsed += dt
					_turnInPlaceTargetLook = flatLook
					local t = math.clamp(_turnInPlaceElapsed / TURN_IN_PLACE_DURATION, 0, 1)
					local smooth = t * t * (3 - 2 * t)
					local startYaw = math.atan2(_turnInPlaceStartLook.X, _turnInPlaceStartLook.Z)
					local targetYaw = math.atan2(_turnInPlaceTargetLook.X, _turnInPlaceTargetLook.Z)
					local diff = ((targetYaw - startYaw + math.pi) % (math.pi * 2)) - math.pi
					local curYaw = startYaw + diff * smooth
					local curDir = Vector3.new(math.sin(curYaw), 0, math.cos(curYaw))
					rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + curDir)

					player:SetAttribute("TurnInPlaceAlpha", math.sin(t * math.pi))
					player:SetAttribute("TurnInPlaceDir", _turnInPlaceDir)

					if t >= 1 then
						_turnInPlaceActive = false
						player:SetAttribute("TurnInPlaceAlpha", 0)
						player:SetAttribute("TurnInPlaceDir", 0)
					end
				else
					-- Inside 60-degree comfort cone: feet and HumanoidRootPart stay 100% planted
					if player:GetAttribute("TurnInPlaceAlpha") ~= 0 then
						player:SetAttribute("TurnInPlaceAlpha", 0)
						player:SetAttribute("TurnInPlaceDir", 0)
					end
				end
			else
				-- Moving/strafing with WASD, airborne, or actively attacking: smooth full-body alignment
				if _turnInPlaceActive then
					_turnInPlaceActive = false
				end
				if player:GetAttribute("TurnInPlaceAlpha") ~= 0 then
					player:SetAttribute("TurnInPlaceAlpha", 0)
					player:SetAttribute("TurnInPlaceDir", 0)
				end
				player:SetAttribute("GroundAimYawDelta", 0)
				local targetCFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + flatLook)
				local yawAlpha = 1 - math.exp(-CAMERA.YawTurnSpeed * dt)
				rootPart.CFrame = rootPart.CFrame:Lerp(targetCFrame, yawAlpha)
			end
		end
	else
		if _turnInPlaceActive then
			_turnInPlaceActive = false
		end
		if player:GetAttribute("TurnInPlaceAlpha") ~= 0 then
			player:SetAttribute("TurnInPlaceAlpha", 0)
			player:SetAttribute("TurnInPlaceDir", 0)
		end
		if player:GetAttribute("GroundAimYawDelta") ~= 0 then
			player:SetAttribute("GroundAimYawDelta", 0)
		end
	end
end

function CombatCameraController.Start(vfxRemote: RemoteEvent?, stateSyncRemote: RemoteEvent?)
	if #_connections > 0 or _isBound then
		CombatCameraController.Stop()
	end

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		localPlayer:SetAttribute("IsAiming", false)
		localPlayer:SetAttribute("IsDraining", false)
		localPlayer:SetAttribute("ClimbAimSide", 0)
		localPlayer:SetAttribute("TurnInPlaceAlpha", 0)
		localPlayer:SetAttribute("TurnInPlaceDir", 0)
		localPlayer:SetAttribute("GroundAimYawDelta", 0)
	end

	_windowFocused = true

	if vfxRemote then
		table.insert(
			_connections,
			vfxRemote.OnClientEvent:Connect(function(payload: VfxBroadcastPayload)
				if payload.ActionId == "ElectricExplosion" then
					CombatCameraController.AddShake(0.55, 0.26)
					return
				elseif payload.ActionId == "ThunderDropImpact" then
					CombatCameraController.AddShake(0.65, 0.30)
					return
				elseif payload.ActionId == "ShockGrenadeDetonate" then
					local _, rootPart = getCharacterParts()
					if rootPart and payload.Origin and (rootPart.Position - payload.Origin).Magnitude <= 45 then
						CombatCameraController.AddShake(0.55, 0.25)
					end
					return
				elseif payload.ActionId == "IonicVortexEnd" then
					CombatCameraController.AddShake(0.35, 0.20)
					return
				end

				local lp = Players.LocalPlayer
				if not lp or payload.CasterUserId ~= lp.UserId then
					return
				end
				if payload.ActionId == "DrainStart" then
					setDraining(true)
				elseif payload.ActionId == "DrainStop" then
					setDraining(false)
				elseif payload.ActionId == "IonicVortexStart" then
					CombatCameraController.AddShake(0.65, 0.35)
				elseif payload.ActionId == "KineticThrow" then
					CombatCameraController.AddShake(0.28, 0.14)
				elseif payload.ActionId == "LightningTether" then
					CombatCameraController.AddShake(0.22, 0.12)
				elseif payload.ActionId == "Shockwave" then
					CombatCameraController.AddShake(0.45, 0.22)
				elseif payload.ActionId == "AmpMelee" then
					if payload.HitPositions and #payload.HitPositions > 0 then
						if (payload.ComboStep or 1) >= 3 then
							CombatCameraController.AddShake(0.42, 0.20)
						else
							CombatCameraController.AddShake(0.18, 0.10)
						end
					end
				end
			end)
		)
	end

	if stateSyncRemote then
		table.insert(
			_connections,
			stateSyncRemote.OnClientEvent:Connect(function(snapshot: CombatStateSnapshot)
				_isAttacking = snapshot.ActionState == "Attacking"
				if snapshot.ActionState ~= "Draining" and _isDraining then
					setDraining(false)
				end
			end)
		)
	end

	table.insert(
		_connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
			if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				CombatCameraController.SetAiming(true)
			end
		end)
	)

	table.insert(
		_connections,
		UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				CombatCameraController.SetAiming(false)
			end
		end)
	)

	table.insert(
		_connections,
		UserInputService.WindowFocusReleased:Connect(function()
			_windowFocused = false
			CombatCameraController.SetAiming(false)
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end)
	)

	table.insert(
		_connections,
		UserInputService.WindowFocused:Connect(function()
			_windowFocused = true
		end)
	)

	if not _isBound then
		_isBound = true
		RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, onRenderStep)
	end
end

function CombatCameraController.Stop()
	CombatCameraController.SetAiming(false)
	setDraining(false)
	local humanoid = getCharacterParts()
	if humanoid then
		humanoid.AutoRotate = true
		humanoid.CameraOffset = Vector3.zero
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = CAMERA.DefaultFov
	end
	if _isBound then
		_isBound = false
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	for _, conn in _connections do
		conn:Disconnect()
	end
	table.clear(_connections)
end

return CombatCameraController
