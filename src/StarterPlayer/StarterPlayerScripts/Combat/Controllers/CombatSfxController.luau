--!strict

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatStateSnapshot = CombatTypes.CombatStateSnapshot
export type SoundEqSpec = CombatTypes.SoundEqSpec
export type SoundLayerSpec = CombatTypes.SoundLayerSpec
export type SoundSpec = CombatTypes.SoundSpec
export type VfxBroadcastPayload = CombatTypes.VfxBroadcastPayload

type ActiveDrainSound = {
	PrimarySound: Sound,
	SecondarySound: Sound?,
	SecondaryBaseVolume: number,
	Host: Part?,
	StartTime: number,
	Connections: { RBXScriptConnection },
}

local CombatSfxController = {}

local _connections: { RBXScriptConnection } = {}
local _activeDrainSounds: { [number]: ActiveDrainSound } = {}
local _activeThrusterSounds: { [number]: Sound } = {}
local _activeGrindSounds: { [number]: { Primary: Sound, Secondary: Sound? } } = {}
local _activeVortexSounds: { [number]: { Host: Part, Primary: Sound, Secondary: Sound?, Conn: RBXScriptConnection } } = {}
local _activeKineticSounds: { [number]: Sound } = {}
local _activeKeyedSounds: { [string]: () -> () } = {}
local _localEnergyRatio: number = 1
local _rng = Random.new()

local DRAIN_FADE_TIME = 0.16
local MAX_DURATION_FADE_TIME = 0.06
local DRAIN_PITCH_MIN_LOCAL = 0.75
local DRAIN_PITCH_MAX_LOCAL = 1.65
local DRAIN_PITCH_MIN_OTHER = 0.85
local DRAIN_PITCH_MAX_OTHER = 1.45
local DRAIN_ARC_PITCH_MIN = 0.90
local DRAIN_ARC_PITCH_MAX = 1.35
local DRAIN_PITCH_LERP_SPEED = 10
local FALLBACK_CLEANUP_SECONDS = 4.0

local function getCasterRoot(casterUserId: number): BasePart?
	if casterUserId <= 0 then
		return nil
	end
	local player = Players:GetPlayerByUserId(casterUserId)
	local character = if player then player.Character else nil
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return character.PrimaryPart
end

local function createTempSoundHost(name: string, position: Vector3): Part
	local host = Instance.new("Part")
	host.Name = "SfxHost_" .. name
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.CFrame = CFrame.new(position)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Parent = workspace.CurrentCamera or workspace
	return host
end

local function applySoundEffects(sound: Sound, distortion: number?, eq: SoundEqSpec?)
	if distortion and distortion > 0 then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Name = "VoltageDistortion"
		dist.Level = math.clamp(distortion, 0, 1)
		dist.Parent = sound
	end

	if eq then
		local eqEffect = Instance.new("EqualizerSoundEffect")
		eqEffect.Name = "VoltageEQ"
		eqEffect.LowGain = eq.LowGain
		eqEffect.MidGain = eq.MidGain
		eqEffect.HighGain = eq.HighGain
		eqEffect.Parent = sound
	end
end

local function configureLayerSound(
	sound: Sound,
	soundId: string,
	volume: number,
	basePitch: number,
	pitchJitter: number,
	rollOffMax: number,
	looped: boolean,
	distortion: number?,
	eq: SoundEqSpec?
)
	sound.SoundId = soundId
	sound.Volume = volume
	sound.RollOffMaxDistance = rollOffMax
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Looped = looped
	local pitch = basePitch + _rng:NextNumber(-pitchJitter, pitchJitter)
	sound.PlaybackSpeed = math.max(0.1, pitch)
	applySoundEffects(sound, distortion, eq)
end

local function playOneShot(
	spec: SoundSpec,
	name: string,
	casterUserId: number,
	attachParent: Instance?,
	worldPosition: Vector3?
)
	if spec.SoundId == "" then
		return
	end

	local replaceKey: string? = nil
	if spec.ReplacePrevious then
		replaceKey = tostring(casterUserId) .. ":" .. name
		local prevStop = _activeKeyedSounds[replaceKey]
		if prevStop then
			prevStop()
		end
	end

	local parent: Instance? = attachParent
	local tempHost: Part? = nil
	if not parent and worldPosition then
		tempHost = createTempSoundHost(name, worldPosition)
		parent = tempHost
	end
	if not parent then
		return
	end

	local layersToPlay: {
		{
			Suffix: string,
			SoundId: string,
			Volume: number,
			BasePitch: number,
			PitchJitter: number,
			StartTime: number?,
			MaxDuration: number?,
			Distortion: number?,
			Eq: SoundEqSpec?,
		}
	} = {
		{
			Suffix = "",
			SoundId = spec.SoundId,
			Volume = spec.Volume,
			BasePitch = spec.BasePitch,
			PitchJitter = spec.PitchJitter,
			StartTime = spec.StartTime,
			MaxDuration = spec.MaxDuration,
			Distortion = spec.Distortion,
			Eq = spec.Eq,
		},
	}

	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local sec = spec.SecondaryLayer
		table.insert(layersToPlay, {
			Suffix = "_Arc",
			SoundId = sec.SoundId,
			Volume = sec.Volume,
			BasePitch = sec.BasePitch,
			PitchJitter = sec.PitchJitter,
			StartTime = sec.StartTime,
			MaxDuration = sec.MaxDuration or spec.MaxDuration,
			Distortion = sec.Distortion,
			Eq = sec.Eq,
		})
	end

	local remaining = #layersToPlay
	local layerCleanups: { () -> () } = {}
	local groupStopped = false

	local function stopGroup()
		if groupStopped then
			return
		end
		groupStopped = true
		if replaceKey and _activeKeyedSounds[replaceKey] == stopGroup then
			_activeKeyedSounds[replaceKey] = nil
		end
		for _, fn in layerCleanups do
			fn()
		end
		if tempHost and tempHost.Parent then
			tempHost:Destroy()
		end
	end

	if replaceKey then
		_activeKeyedSounds[replaceKey] = stopGroup
	end

	local function releaseHost()
		remaining -= 1
		if remaining <= 0 then
			if replaceKey and _activeKeyedSounds[replaceKey] == stopGroup then
				_activeKeyedSounds[replaceKey] = nil
			end
			if tempHost and tempHost.Parent then
				tempHost:Destroy()
			end
		end
	end

	for _, layer in layersToPlay do
		local sound = Instance.new("Sound")
		sound.Name = "Sfx_" .. name .. layer.Suffix
		configureLayerSound(
			sound,
			layer.SoundId,
			layer.Volume,
			layer.BasePitch,
			layer.PitchJitter,
			spec.RollOffMaxDistance,
			false,
			layer.Distortion,
			layer.Eq
		)
		sound.Parent = parent

		local cleaned = false
		local function cleanup()
			if cleaned then
				return
			end
			cleaned = true
			if sound.Parent then
				sound:Stop()
				sound:Destroy()
			end
			releaseHost()
		end
		table.insert(layerCleanups, cleanup)

		sound.Ended:Connect(cleanup)

		local ok = pcall(function()
			if layer.StartTime and layer.StartTime > 0 then
				sound.TimePosition = layer.StartTime
			end
			sound:Play()
		end)
		if not ok then
			cleanup()
		else
			if layer.MaxDuration and layer.MaxDuration > 0 then
				local fadeDelay = math.max(0.02, layer.MaxDuration - MAX_DURATION_FADE_TIME)
				task.delay(fadeDelay, function()
					if cleaned or not sound.Parent then
						return
					end
					local fadeInfo =
						TweenInfo.new(MAX_DURATION_FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					TweenService:Create(sound, fadeInfo, { Volume = 0 }):Play()
					task.delay(MAX_DURATION_FADE_TIME + 0.02, cleanup)
				end)
			end
			task.delay(FALLBACK_CLEANUP_SECONDS, cleanup)
		end
	end
end

local function stopDrainSound(casterUserId: number, immediate: boolean)
	local active = _activeDrainSounds[casterUserId]
	if not active then
		return
	end

	_activeDrainSounds[casterUserId] = nil
	for _, conn in active.Connections do
		conn:Disconnect()
	end
	table.clear(active.Connections)

	local primary = active.PrimarySound
	local secondary = active.SecondarySound
	local host = active.Host

	local function destroyAll()
		if primary.Parent then
			primary:Stop()
			primary:Destroy()
		end
		if secondary and secondary.Parent then
			secondary:Stop()
			secondary:Destroy()
		end
		if host and host.Parent then
			host:Destroy()
		end
	end

	if immediate or not primary.Parent then
		destroyAll()
		return
	end

	local fadeInfo = TweenInfo.new(DRAIN_FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(primary, fadeInfo, { Volume = 0 }):Play()
	if secondary and secondary.Parent then
		TweenService:Create(secondary, fadeInfo, { Volume = 0 }):Play()
	end
	task.delay(DRAIN_FADE_TIME + 0.04, destroyAll)
end

local function computeDrainEnergyAlpha(casterUserId: number, startTime: number, now: number): number
	local localPlayer = Players.LocalPlayer
	if localPlayer and casterUserId == localPlayer.UserId then
		return _localEnergyRatio
	end
	local elapsed = math.max(0, now - startTime)
	return math.clamp(elapsed / 2.8, 0, 1)
end

local function computeDrainPrimaryPitch(casterUserId: number, alpha: number): number
	local localPlayer = Players.LocalPlayer
	if localPlayer and casterUserId == localPlayer.UserId then
		return DRAIN_PITCH_MIN_LOCAL + (alpha * (DRAIN_PITCH_MAX_LOCAL - DRAIN_PITCH_MIN_LOCAL))
	end
	return DRAIN_PITCH_MIN_OTHER + (alpha * (DRAIN_PITCH_MAX_OTHER - DRAIN_PITCH_MIN_OTHER))
end

local function startDrainSound(casterUserId: number, fallbackOrigin: Vector3?)
	stopDrainSound(casterUserId, true)

	local spec = CombatConfig.Audio.DrainLoop
	if spec.SoundId == "" then
		return
	end

	local root = getCasterRoot(casterUserId)
	local host: Part? = nil
	local parent: Instance? = root
	if not parent and fallbackOrigin then
		host = createTempSoundHost("DrainLoop_" .. tostring(casterUserId), fallbackOrigin)
		parent = host
	end
	if not parent then
		return
	end

	local now = os.clock()
	local alpha = computeDrainEnergyAlpha(casterUserId, now, now)

	local primary = Instance.new("Sound")
	primary.Name = "Sfx_DrainLoop_" .. tostring(casterUserId)
	configureLayerSound(
		primary,
		spec.SoundId,
		0,
		spec.BasePitch,
		0,
		spec.RollOffMaxDistance,
		true,
		spec.Distortion,
		spec.Eq
	)
	primary.PlaybackSpeed = computeDrainPrimaryPitch(casterUserId, alpha)
	primary.Parent = parent

	local okPrimary = pcall(function()
		primary:Play()
	end)
	if not okPrimary then
		primary:Destroy()
		if host then
			host:Destroy()
		end
		return
	end

	local fadeInfo = TweenInfo.new(DRAIN_FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(primary, fadeInfo, { Volume = spec.Volume }):Play()

	local secondary: Sound? = nil
	local secondaryBaseVol = 0
	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local sec = spec.SecondaryLayer
		secondaryBaseVol = sec.Volume

		local arcSound = Instance.new("Sound")
		arcSound.Name = "Sfx_DrainArcLoop_" .. tostring(casterUserId)
		configureLayerSound(
			arcSound,
			sec.SoundId,
			0,
			sec.BasePitch,
			0,
			spec.RollOffMaxDistance,
			true,
			sec.Distortion,
			sec.Eq
		)
		arcSound.PlaybackSpeed = DRAIN_ARC_PITCH_MIN + alpha * (DRAIN_ARC_PITCH_MAX - DRAIN_ARC_PITCH_MIN)
		arcSound.Parent = parent

		local okSec = pcall(function()
			arcSound:Play()
		end)
		if okSec then
			secondary = arcSound
			TweenService:Create(arcSound, fadeInfo, { Volume = sec.Volume }):Play()
		else
			arcSound:Destroy()
		end
	end

	local connections: { RBXScriptConnection } = {}
	local player = Players:GetPlayerByUserId(casterUserId)
	if player then
		table.insert(
			connections,
			player.CharacterRemoving:Connect(function()
				stopDrainSound(casterUserId, true)
			end)
		)
	end

	_activeDrainSounds[casterUserId] = {
		PrimarySound = primary,
		SecondarySound = secondary,
		SecondaryBaseVolume = secondaryBaseVol,
		Host = host,
		StartTime = now,
		Connections = connections,
	}
end

local function onStateSync(snapshot: CombatStateSnapshot)
	local maxEnergy = math.max(snapshot.MaxEnergy, 1)
	_localEnergyRatio = math.clamp(snapshot.Energy / maxEnergy, 0, 1)
end

local _grindBoostPrimary: Sound? = nil
local _grindBoostSecondary: Sound? = nil

local function stopGrindBoostSound(immediate: boolean)
	local p = _grindBoostPrimary
	local s = _grindBoostSecondary
	_grindBoostPrimary = nil
	_grindBoostSecondary = nil
	if not p and not s then
		return
	end
	local function destroyBoth()
		if p and p.Parent then
			p:Stop()
			p:Destroy()
		end
		if s and s.Parent then
			s:Stop()
			s:Destroy()
		end
	end
	if immediate then
		destroyBoth()
		return
	end
	local fadeInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if p and p.Parent then
		TweenService:Create(p, fadeInfo, { Volume = 0 }):Play()
	end
	if s and s.Parent then
		TweenService:Create(s, fadeInfo, { Volume = 0 }):Play()
	end
	task.delay(0.18, destroyBoth)
end

local function startGrindBoostSound(userId: number)
	if _grindBoostPrimary then
		return
	end
	local spec = CombatConfig.Audio.GrindBoostLoop
	if spec.SoundId == "" then
		return
	end
	local root = getCasterRoot(userId)
	if not root then
		return
	end
	local primary = Instance.new("Sound")
	primary.Name = "Sfx_GrindBoostLoop"
	configureLayerSound(primary, spec.SoundId, 0, spec.BasePitch, 0, spec.RollOffMaxDistance, true, spec.Distortion, spec.Eq)
	primary.Parent = root
	local ok = pcall(function()
		primary:Play()
	end)
	if not ok then
		primary:Destroy()
		return
	end
	_grindBoostPrimary = primary
	local fadeInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(primary, fadeInfo, { Volume = spec.Volume }):Play()

	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local sec = spec.SecondaryLayer
		local arc = Instance.new("Sound")
		arc.Name = "Sfx_GrindBoostArc"
		configureLayerSound(arc, sec.SoundId, 0, sec.BasePitch, 0, spec.RollOffMaxDistance, true, sec.Distortion, sec.Eq)
		arc.Parent = root
		local okSec = pcall(function()
			arc:Play()
		end)
		if okSec then
			_grindBoostSecondary = arc
			TweenService:Create(arc, fadeInfo, { Volume = sec.Volume }):Play()
		else
			arc:Destroy()
		end
	end
end

local function onRenderStepped(dt: number)
	local lp = Players.LocalPlayer
	if lp then
		local isGrinding = lp:GetAttribute("IsGrinding") == true
		local isBoosting = isGrinding and lp:GetAttribute("IsGrindBoosting") == true
		local boostAlphaAttr = lp:GetAttribute("GrindBoostAlpha")
		local boostAlpha = if isGrinding and type(boostAlphaAttr) == "number" then math.clamp(boostAlphaAttr, 0, 1) else 0

		local activeGrind = _activeGrindSounds[lp.UserId]
		if activeGrind and activeGrind.Primary.Parent then
			local baseP = CombatConfig.Audio.GrindLoop.BasePitch
			activeGrind.Primary.PlaybackSpeed = baseP * (0.88 + boostAlpha * 0.30)
		end

		if isBoosting then
			if not _grindBoostPrimary then
				startGrindBoostSound(lp.UserId)
			end
			if _grindBoostPrimary and _grindBoostPrimary.Parent then
				_grindBoostPrimary.PlaybackSpeed = CombatConfig.Audio.GrindBoostLoop.BasePitch * (0.95 + boostAlpha * 0.32)
			end
			if _grindBoostSecondary and _grindBoostSecondary.Parent and CombatConfig.Audio.GrindBoostLoop.SecondaryLayer then
				_grindBoostSecondary.PlaybackSpeed = CombatConfig.Audio.GrindBoostLoop.SecondaryLayer.BasePitch * (0.95 + boostAlpha * 0.25)
			end
		elseif _grindBoostPrimary then
			stopGrindBoostSound(false)
		end
	end

	if next(_activeDrainSounds) == nil then
		return
	end

	local now = os.clock()
	local lerpAlpha = 1 - math.exp(-DRAIN_PITCH_LERP_SPEED * dt)

	for casterUserId, active in _activeDrainSounds do
		local energyAlpha = computeDrainEnergyAlpha(casterUserId, active.StartTime, now)

		local primary = active.PrimarySound
		if primary.Parent then
			local targetPitch = computeDrainPrimaryPitch(casterUserId, energyAlpha)
			primary.PlaybackSpeed = primary.PlaybackSpeed + (targetPitch - primary.PlaybackSpeed) * lerpAlpha
		end

		local secondary = active.SecondarySound
		if secondary and secondary.Parent then
			local targetArcPitch = DRAIN_ARC_PITCH_MIN + energyAlpha * (DRAIN_ARC_PITCH_MAX - DRAIN_ARC_PITCH_MIN)
			secondary.PlaybackSpeed = secondary.PlaybackSpeed + (targetArcPitch - secondary.PlaybackSpeed) * lerpAlpha
			if (now - active.StartTime) > DRAIN_FADE_TIME then
				local targetVol = active.SecondaryBaseVolume * (0.80 + energyAlpha * 0.45)
				secondary.Volume = secondary.Volume + (targetVol - secondary.Volume) * lerpAlpha
			end
		end
	end
end

local function stopThrusterSound(casterUserId: number, immediate: boolean)
	local s = _activeThrusterSounds[casterUserId]
	if not s then
		return
	end
	_activeThrusterSounds[casterUserId] = nil
	if immediate or not s.Parent then
		if s.Parent then
			s:Stop()
			s:Destroy()
		end
		return
	end
	TweenService:Create(s, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
	task.delay(0.18, function()
		if s.Parent then
			s:Stop()
			s:Destroy()
		end
	end)
end

local function startThrusterSound(casterUserId: number)
	stopThrusterSound(casterUserId, true)
	local spec = CombatConfig.Audio.ThrustersLoop
	if spec.SoundId == "" then
		return
	end
	local root = getCasterRoot(casterUserId)
	if not root then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Sfx_ThrustersLoop_" .. tostring(casterUserId)
	configureLayerSound(s, spec.SoundId, 0, spec.BasePitch, 0, spec.RollOffMaxDistance, true, spec.Distortion, spec.Eq)
	s.Parent = root
	local ok = pcall(function()
		s:Play()
	end)
	if not ok then
		s:Destroy()
		return
	end
	TweenService:Create(s, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = spec.Volume }):Play()
	_activeThrusterSounds[casterUserId] = s
end

local function stopGrindSound(casterUserId: number, immediate: boolean)
	local active = _activeGrindSounds[casterUserId]
	if not active then
		return
	end
	_activeGrindSounds[casterUserId] = nil

	local function destroyBoth()
		if active.Primary.Parent then
			active.Primary:Stop()
			active.Primary:Destroy()
		end
		if active.Secondary and active.Secondary.Parent then
			active.Secondary:Stop()
			active.Secondary:Destroy()
		end
	end

	if immediate or not active.Primary.Parent then
		destroyBoth()
		return
	end

	local fadeInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(active.Primary, fadeInfo, { Volume = 0 }):Play()
	if active.Secondary and active.Secondary.Parent then
		TweenService:Create(active.Secondary, fadeInfo, { Volume = 0 }):Play()
	end
	task.delay(0.18, destroyBoth)
end

local function startGrindSound(casterUserId: number)
	stopGrindSound(casterUserId, true)
	local spec = CombatConfig.Audio.GrindLoop
	if spec.SoundId == "" then
		return
	end
	local root = getCasterRoot(casterUserId)
	if not root then
		return
	end

	local primary = Instance.new("Sound")
	primary.Name = "Sfx_GrindLoop_" .. tostring(casterUserId)
	configureLayerSound(primary, spec.SoundId, 0, spec.BasePitch, 0, spec.RollOffMaxDistance, true, spec.Distortion, spec.Eq)
	primary.Parent = root

	local ok = pcall(function()
		primary:Play()
	end)
	if not ok then
		primary:Destroy()
		return
	end

	local fadeInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(primary, fadeInfo, { Volume = spec.Volume }):Play()

	local secondary: Sound? = nil
	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local sec = spec.SecondaryLayer
		local arc = Instance.new("Sound")
		arc.Name = "Sfx_GrindArcLoop_" .. tostring(casterUserId)
		configureLayerSound(arc, sec.SoundId, 0, sec.BasePitch, 0, spec.RollOffMaxDistance, true, sec.Distortion, sec.Eq)
		arc.Parent = root
		local okSec = pcall(function()
			arc:Play()
		end)
		if okSec then
			secondary = arc
			TweenService:Create(arc, fadeInfo, { Volume = sec.Volume }):Play()
		else
			arc:Destroy()
		end
	end

	_activeGrindSounds[casterUserId] = { Primary = primary, Secondary = secondary }
end

local function stopVortexSound(projectileId: number, immediate: boolean)
	local active = _activeVortexSounds[projectileId]
	if not active then
		return
	end
	_activeVortexSounds[projectileId] = nil
	active.Conn:Disconnect()

	local function destroyAll()
		if active.Primary.Parent then
			active.Primary:Stop()
			active.Primary:Destroy()
		end
		if active.Secondary and active.Secondary.Parent then
			active.Secondary:Stop()
			active.Secondary:Destroy()
		end
		if active.Host.Parent then
			active.Host:Destroy()
		end
	end

	if immediate or not active.Primary.Parent then
		destroyAll()
		return
	end

	local fadeInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(active.Primary, fadeInfo, { Volume = 0 }):Play()
	if active.Secondary and active.Secondary.Parent then
		TweenService:Create(active.Secondary, fadeInfo, { Volume = 0 }):Play()
	end
	task.delay(0.26, destroyAll)
end

local function startVortexSound(projectileId: number, origin: Vector3, direction: Vector3, speed: number)
	stopVortexSound(projectileId, true)
	local spec = CombatConfig.Audio.IonicVortexLoop
	if spec.SoundId == "" then
		return
	end

	local host = createTempSoundHost("VortexLoop_" .. tostring(projectileId), origin)
	local primary = Instance.new("Sound")
	primary.Name = "Sfx_IonicVortexLoop_" .. tostring(projectileId)
	configureLayerSound(primary, spec.SoundId, 0, spec.BasePitch, 0, spec.RollOffMaxDistance, true, spec.Distortion, spec.Eq)
	primary.Parent = host

	local ok = pcall(function()
		primary:Play()
	end)
	if not ok then
		primary:Destroy()
		host:Destroy()
		return
	end

	local fadeInfo = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(primary, fadeInfo, { Volume = spec.Volume }):Play()

	local secondary: Sound? = nil
	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local sec = spec.SecondaryLayer
		local arc = Instance.new("Sound")
		arc.Name = "Sfx_IonicVortexArc_" .. tostring(projectileId)
		configureLayerSound(arc, sec.SoundId, 0, sec.BasePitch, 0, spec.RollOffMaxDistance, true, sec.Distortion, sec.Eq)
		arc.Parent = host
		local okSec = pcall(function()
			arc:Play()
		end)
		if okSec then
			secondary = arc
			TweenService:Create(arc, fadeInfo, { Volume = sec.Volume }):Play()
		else
			arc:Destroy()
		end
	end

	local pos = origin
	local unitDir = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.new(0, 0, -1)
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		if not host.Parent then
			stopVortexSound(projectileId, true)
			return
		end
		pos += unitDir * speed * dt
		host.CFrame = CFrame.new(pos)
	end)

	_activeVortexSounds[projectileId] = { Host = host, Primary = primary, Secondary = secondary, Conn = conn }
end

local function stopKineticSound(casterUserId: number, immediate: boolean)
	local s = _activeKineticSounds[casterUserId]
	if not s then
		return
	end
	_activeKineticSounds[casterUserId] = nil
	if immediate or not s.Parent then
		if s.Parent then
			s:Stop()
			s:Destroy()
		end
		return
	end
	TweenService:Create(s, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
	task.delay(0.18, function()
		if s.Parent then
			s:Stop()
			s:Destroy()
		end
	end)
end

local function startKineticSound(casterUserId: number)
	stopKineticSound(casterUserId, true)
	local spec = CombatConfig.Audio.KineticGrabLoop
	if spec.SoundId == "" then
		return
	end
	local root = getCasterRoot(casterUserId)
	if not root then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Sfx_KineticGrabLoop_" .. tostring(casterUserId)
	configureLayerSound(s, spec.SoundId, 0, spec.BasePitch, 0, spec.RollOffMaxDistance, true, spec.Distortion, spec.Eq)
	s.Parent = root
	local ok = pcall(function()
		s:Play()
	end)
	if not ok then
		s:Destroy()
		return
	end
	TweenService:Create(s, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = spec.Volume }):Play()
	_activeKineticSounds[casterUserId] = s
end

local function onVfxBroadcast(payload: VfxBroadcastPayload)
	local audio = CombatConfig.Audio
	local casterRoot = getCasterRoot(payload.CasterUserId)

	if payload.ActionId == "LightningBolt" then
		local localPlayer = Players.LocalPlayer
		if not (localPlayer and payload.CasterUserId == localPlayer.UserId) then
			playOneShot(audio.LightningCast, "LightningCast", payload.CasterUserId, casterRoot, payload.Origin)
		end
	elseif payload.ActionId == "LightningBoltImpact" then
		if payload.DidHit and payload.HitPosition then
			playOneShot(audio.LightningImpact, "LightningImpact", payload.CasterUserId, nil, payload.HitPosition)
		end
	elseif payload.ActionId == "AmpMelee" then
		local step = math.clamp(payload.ComboStep or 1, 1, 3)
		local swingSpec = if step == 1 then audio.AmpSwing1 elseif step == 2 then audio.AmpSwing2 else audio.AmpSwing3
		playOneShot(swingSpec, "AmpSwing" .. tostring(step), payload.CasterUserId, casterRoot, payload.Origin)

		if payload.HitPositions and #payload.HitPositions > 0 then
			local maxImpacts = math.min(#payload.HitPositions, 2)
			for i = 1, maxImpacts do
				playOneShot(audio.AmpHit, "AmpHit", payload.CasterUserId, nil, payload.HitPositions[i])
			end
		end
	elseif payload.ActionId == "ElectricExplosion" then
		if payload.Origin then
			playOneShot(audio.ElectricExplosion, "ElectricExplosion", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "Shockwave" then
		playOneShot(audio.Shockwave, "Shockwave", payload.CasterUserId, casterRoot, payload.Origin)
	elseif payload.ActionId == "ThrustersStart" then
		startThrusterSound(payload.CasterUserId)
	elseif payload.ActionId == "ThrustersStop" or payload.ActionId == "ThunderDropStart" then
		stopThrusterSound(payload.CasterUserId, false)
	elseif payload.ActionId == "ThunderDropImpact" then
		stopThrusterSound(payload.CasterUserId, true)
		if payload.Origin then
			playOneShot(audio.ThunderDropImpact, "ThunderDropImpact", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "ShockGrenadeThrow" then
		playOneShot(audio.GrenadeThrow, "GrenadeThrow", payload.CasterUserId, casterRoot, payload.Origin)
	elseif payload.ActionId == "ShockGrenadeBounce" then
		if payload.Origin then
			playOneShot(audio.GrenadeBeep, "GrenadeBeep", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "ShockGrenadeDetonate" then
		if payload.Origin then
			playOneShot(audio.GrenadeDetonate, "GrenadeDetonate", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "GrindStart" then
		startGrindSound(payload.CasterUserId)
	elseif payload.ActionId == "GrindStop" then
		stopGrindSound(payload.CasterUserId, false)
	elseif payload.ActionId == "IonicVortexStart" then
		if payload.Origin then
			playOneShot(audio.IonicVortexCast, "IonicVortexCast", payload.CasterUserId, nil, payload.Origin)
			if payload.ProjectileId and payload.Direction then
				startVortexSound(payload.ProjectileId, payload.Origin, payload.Direction, payload.Speed or CombatConfig.IonicVortex.TravelSpeed)
			end
		end
	elseif payload.ActionId == "IonicVortexEnd" then
		if payload.ProjectileId then
			stopVortexSound(payload.ProjectileId, false)
		end
	elseif payload.ActionId == "KineticGrabStart" then
		startKineticSound(payload.CasterUserId)
	elseif payload.ActionId == "KineticGrabEnd" then
		stopKineticSound(payload.CasterUserId, false)
	elseif payload.ActionId == "KineticThrow" then
		stopKineticSound(payload.CasterUserId, true)
		if payload.Origin then
			playOneShot(audio.KineticThrow, "KineticThrow", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "RadarPulse" then
		playOneShot(audio.RadarPulse, "RadarPulse", payload.CasterUserId, casterRoot, payload.Origin)
	elseif payload.ActionId == "BlastShardCollected" then
		if payload.Origin then
			playOneShot(audio.ShardCollect, "ShardCollect", payload.CasterUserId, nil, payload.Origin)
		end
	elseif payload.ActionId == "LightningTether" then
		playOneShot(audio.TetherFire, "TetherFire", payload.CasterUserId, casterRoot, payload.Origin)
	elseif payload.ActionId == "DrainStart" then
		startDrainSound(payload.CasterUserId, payload.Origin)
	elseif payload.ActionId == "DrainStop" then
		stopDrainSound(payload.CasterUserId, false)
	elseif payload.ActionId == "AcDepleted" then
		stopDrainSound(payload.CasterUserId, true)
		if payload.Origin then
			playOneShot(audio.LightningImpact, "AcDepleted", payload.CasterUserId, nil, payload.Origin)
		end
	end
end

local function preloadAudioAssets()
	local sounds: { Sound } = {}
	local seen: { [string]: boolean } = {}
	local function addSound(soundId: string)
		if soundId ~= "" and not seen[soundId] then
			seen[soundId] = true
			local s = Instance.new("Sound")
			s.SoundId = soundId
			table.insert(sounds, s)
		end
	end
	for _, spec in CombatConfig.Audio :: { [string]: SoundSpec } do
		addSound(spec.SoundId)
		if spec.SecondaryLayer then
			addSound(spec.SecondaryLayer.SoundId)
		end
	end
	if #sounds > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(sounds)
			end)
			for _, s in sounds do
				s:Destroy()
			end
		end)
	end
end

local _poleRidePrimary: Sound? = nil
local _poleRideSecondary: Sound? = nil
local _poleRideConn: RBXScriptConnection? = nil

function CombatSfxController.StopPoleRide(launchPos: Vector3?)
	if _poleRideConn then
		_poleRideConn:Disconnect()
		_poleRideConn = nil
	end
	if _poleRidePrimary then
		_poleRidePrimary:Stop()
		_poleRidePrimary:Destroy()
		_poleRidePrimary = nil
	end
	if _poleRideSecondary then
		_poleRideSecondary:Stop()
		_poleRideSecondary:Destroy()
		_poleRideSecondary = nil
	end
	if launchPos then
		local lp = Players.LocalPlayer
		if lp then
			playOneShot(CombatConfig.Audio.PoleLaunch, "PoleLaunch", lp.UserId, nil, launchPos)
		end
	end
end

function CombatSfxController.StartPoleRide(character: Model)
	CombatSfxController.StopPoleRide(nil)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local spec = CombatConfig.Audio.PoleRideLoop
	local primary = Instance.new("Sound")
	primary.Name = "Sfx_PoleRideLoop"
	configureLayerSound(primary, spec.SoundId, spec.Volume, spec.BasePitch, spec.PitchJitter, spec.RollOffMaxDistance, true, nil, spec.Eq)
	primary.Parent = root
	primary:Play()
	_poleRidePrimary = primary

	if spec.SecondaryLayer and spec.SecondaryLayer.SoundId ~= "" then
		local secSpec = spec.SecondaryLayer
		local sec = Instance.new("Sound")
		sec.Name = "Sfx_PoleRideLoop_Arc"
		configureLayerSound(sec, secSpec.SoundId, secSpec.Volume, secSpec.BasePitch, secSpec.PitchJitter, spec.RollOffMaxDistance, true, nil, secSpec.Eq)
		sec.Parent = root
		sec:Play()
		_poleRideSecondary = sec
	end

	_poleRideConn = RunService.RenderStepped:Connect(function()
		local lp = Players.LocalPlayer
		local progress = if lp and type(lp:GetAttribute("PoleRideProgress")) == "number"
			then (lp:GetAttribute("PoleRideProgress") :: number)
			else 0
		if _poleRidePrimary and _poleRidePrimary.Parent then
			_poleRidePrimary.PlaybackSpeed = 0.85 + progress * 0.70
		end
		if _poleRideSecondary and _poleRideSecondary.Parent then
			_poleRideSecondary.PlaybackSpeed = 1.05 + progress * 0.45
		end
	end)
end

function CombatSfxController.PlayWallJump(position: Vector3)
	playOneShot(CombatConfig.Audio.WallJump, "WallJump", Players.LocalPlayer.UserId, nil, position)
end

function CombatSfxController.PlayLedgeGrab(position: Vector3)
	playOneShot(CombatConfig.Audio.LedgeGrab, "LedgeGrab", Players.LocalPlayer.UserId, nil, position)
end

function CombatSfxController.PlayLocalLightningCast(origin: Vector3?)
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end
	local casterRoot = getCasterRoot(localPlayer.UserId)
	playOneShot(CombatConfig.Audio.LightningCast, "LightningCast", localPlayer.UserId, casterRoot, origin)
end

function CombatSfxController.Start(vfxRemote: RemoteEvent, stateSyncRemote: RemoteEvent?)
	if #_connections > 0 then
		CombatSfxController.Stop()
	end

	preloadAudioAssets()

	table.insert(_connections, vfxRemote.OnClientEvent:Connect(onVfxBroadcast))
	if stateSyncRemote then
		table.insert(_connections, stateSyncRemote.OnClientEvent:Connect(onStateSync))
	end
	table.insert(_connections, RunService.RenderStepped:Connect(onRenderStepped))
	table.insert(
		_connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			stopDrainSound(player.UserId, true)
		end)
	)
end

function CombatSfxController.Stop()
	CombatSfxController.StopPoleRide(nil)
	stopGrindBoostSound(true)
	for _, conn in _connections do
		conn:Disconnect()
	end
	table.clear(_connections)

	local ids: { number } = {}
	for userId in _activeDrainSounds do
		table.insert(ids, userId)
	end
	for _, userId in ids do
		stopDrainSound(userId, true)
	end

	local stopFns: { () -> () } = {}
	for _, fn in _activeKeyedSounds do
		table.insert(stopFns, fn)
	end
	table.clear(_activeKeyedSounds)
	for _, fn in stopFns do
		fn()
	end
end

return CombatSfxController
