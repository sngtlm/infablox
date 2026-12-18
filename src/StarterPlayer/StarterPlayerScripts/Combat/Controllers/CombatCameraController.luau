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
local _windowFocused = true
local _connections: { RBXScriptConnection } = {}
local _isBound = false
local _shakeIntensity = 0
local _shakeDuration = 0
local _shakeElapsed = 0
local _lastParkourRootY: number? = nil
local _parkourVertLag: number = 0
local _lastPoleLaunchTrigger: number = 0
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

function CombatCameraController.SetAiming(aiming: boolean)
	if _isAiming == aiming then
		return
	end

	_isAiming = aiming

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

		if _isAiming and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			CombatCameraController.SetAiming(false)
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
		CombatCameraController.AddShake(0.24, 0.14)
	end
	local traversal = player:GetAttribute("IsGrinding") or player:GetAttribute("IsLedgeHanging")
		or player:GetAttribute("IsMantling") or poleRiding
	local draining = _isDraining or player:GetAttribute("IsDraining") == true
	local sprint = locked and player:GetAttribute("IsSprinting") == true
	local targetFov, targetOffset = CAMERA.DefaultFov, CAMERA.DefaultOffset
	if draining then
		targetFov, targetOffset = CAMERA.DrainFov, CAMERA.DrainOffset
	elseif _isAiming then
		targetFov, targetOffset = CAMERA.AimFov, CAMERA.AimOffset
	elseif sprint then
		targetFov, targetOffset = CAMERA.SprintFov, CAMERA.SprintOffset
	end
	if poleRiding then
		targetFov = CAMERA.DefaultFov + 6
	end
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

		local dampedOffset = targetOffset + Vector3.new(0, _parkourVertLag, 0)
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(dampedOffset, alpha)
		humanoid.AutoRotate = not (locked or draining or traversal)
	end

	-- Traversal owns its orientation. Never feed camera shake back into character yaw.
	if locked and not traversal and not draining and look and humanoid and humanoid.Health > 0 and rootPart then
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 1e-3 then
			local targetCFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + flatLook.Unit)
			local yawAlpha = 1 - math.exp(-CAMERA.YawTurnSpeed * dt)
			rootPart.CFrame = rootPart.CFrame:Lerp(targetCFrame, yawAlpha)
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
				if snapshot.ActionState ~= "Draining" and _isDraining then
					setDraining(false)
				end
			end)
		)
	end

	table.insert(
		_connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen then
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
