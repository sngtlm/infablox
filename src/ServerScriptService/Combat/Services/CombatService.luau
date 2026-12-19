--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AmpPropService = require(script.Parent.AmpPropService)
local CombatConfig = require(ReplicatedStorage.Combat.Config.CombatConfig)
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)
local PlayerCombatState = require(script.Parent.Parent.State.PlayerCombatState)

export type CombatActionId = CombatTypes.CombatActionId
export type VfxBroadcastPayload = CombatTypes.VfxBroadcastPayload

local CombatService = {}

local _actionRemote: RemoteEvent? = nil
local _vfxRemote: RemoteEvent? = nil
local _drainLoops: { [Player]: thread } = {}
local _detonatingTargets: { [Instance]: boolean } = {}

local function isFiniteNumber(value: number): boolean
	return value == value and math.abs(value) ~= math.huge
end

local function isFiniteVector3(raw: unknown): Vector3?
	if typeof(raw) ~= "Vector3" then
		return nil
	end

	if not (isFiniteNumber(raw.X) and isFiniteNumber(raw.Y) and isFiniteNumber(raw.Z)) then
		return nil
	end

	return raw
end

local function sanitizeDirection(raw: unknown): Vector3?
	local vec = isFiniteVector3(raw)
	if not vec or vec.Magnitude < 1e-4 then
		return nil
	end

	return vec.Unit
end

local function getRootPart(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end

	return character.PrimaryPart
end

local function getRootPosition(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end

	local root = getRootPart(character)
	return if root then root.Position else nil
end

local function getBoltOrigin(character: Model): Vector3?
	local rightHand = character:FindFirstChild("RightHand")
	if rightHand and rightHand:IsA("BasePart") then
		local grip = rightHand:FindFirstChild("RightGripAttachment")
		if grip and grip:IsA("Attachment") then
			return grip.WorldPosition
		end
		return rightHand.Position
	end

	local rightArm = character:FindFirstChild("Right Arm")
	if rightArm and rightArm:IsA("BasePart") then
		local grip = rightArm:FindFirstChild("RightGripAttachment")
		if grip and grip:IsA("Attachment") then
			return grip.WorldPosition
		end
		return rightArm.CFrame:PointToWorldSpace(Vector3.new(0, -1, 0))
	end

	local root = getRootPart(character)
	if root then
		return root.CFrame:PointToWorldSpace(Vector3.new(1.2, 0.5, -1.5))
	end

	return nil
end

local function findTargetCharacter(hitInstance: Instance): (Model?, Humanoid?)
	local current: Instance? = hitInstance
	while current and current ~= workspace do
		if current:IsA("Model") then
			local humanoid = current:FindFirstChildOfClass("Humanoid")
			if humanoid then
				return current, humanoid
			end
		end
		current = current.Parent
	end

	return nil, nil
end

local function applyHorizontalKnockback(targetRoot: BasePart, origin: Vector3, fallbackDirection: Vector3, speed: number, duration: number)
	if targetRoot.Anchored then
		return
	end

	local away = Vector3.new(targetRoot.Position.X - origin.X, 0, targetRoot.Position.Z - origin.Z)
	local flatDirection: Vector3
	if away.Magnitude > 1e-3 then
		flatDirection = away.Unit
	else
		local flatFallback = Vector3.new(fallbackDirection.X, 0, fallbackDirection.Z)
		if flatFallback.Magnitude > 1e-3 then
			flatDirection = flatFallback.Unit
		else
			return
		end
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "BoltKnockbackAttachment"
	attachment.Parent = targetRoot

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = "BoltKnockbackVelocity"
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linearVelocity.MaxAxesForce = Vector3.new(80000, 0, 80000)
	linearVelocity.VectorVelocity = flatDirection * speed
	linearVelocity.Parent = targetRoot

	task.delay(duration, function()
		if linearVelocity.Parent then
			linearVelocity:Destroy()
		end
		if attachment.Parent then
			attachment:Destroy()
		end
	end)
end

local function applyNpcStagger(targetModel: Model, targetHumanoid: Humanoid, duration: number, now: number)
	if duration <= 0 or duration ~= duration then
		return
	end

	if targetModel:GetAttribute("IsStaggered") ~= true then
		targetModel:SetAttribute("BaseWalkSpeed", targetHumanoid.WalkSpeed)
	end

	local existingUntil = targetModel:GetAttribute("StaggeredUntil")
	local targetUntil = now + duration
	if typeof(existingUntil) == "number" and existingUntil > targetUntil then
		targetUntil = existingUntil
	end

	targetModel:SetAttribute("StaggeredUntil", targetUntil)
	targetModel:SetAttribute("IsStaggered", true)
	targetHumanoid.WalkSpeed = 0

	task.delay(duration, function()
		if not targetModel.Parent then
			return
		end

		local latestUntil = targetModel:GetAttribute("StaggeredUntil")
		if typeof(latestUntil) == "number" and os.clock() < (latestUntil - 1e-3) then
			return
		end

		targetModel:SetAttribute("IsStaggered", false)
		local baseWalkSpeed = targetModel:GetAttribute("BaseWalkSpeed")
		if targetHumanoid.Parent and typeof(baseWalkSpeed) == "number" then
			targetHumanoid.WalkSpeed = baseWalkSpeed
		end
	end)
end

local function broadcastVfx(payload: VfxBroadcastPayload)
	local remote = _vfxRemote
	if payload.KarmaAlignment == nil and payload.CasterUserId > 0 then
		local caster = Players:GetPlayerByUserId(payload.CasterUserId)
		if caster then
			payload.KarmaAlignment = PlayerCombatState.GetKarmaAlignment(caster)
		end
	end
	if remote then
		remote:FireAllClients(payload)
	end
end

local function getSourcePositionAndPart(source: Instance): (Vector3?, BasePart?)
	if not source:IsDescendantOf(workspace) then
		return nil, nil
	end

	if source:IsA("BasePart") then
		return source.Position, source
	end

	if source:IsA("Model") then
		local primary = source.PrimaryPart or source:FindFirstChildWhichIsA("BasePart")
		if primary then
			return primary.Position, primary
		end
		return source:GetPivot().Position, nil
	end

	return nil, nil
end

type DrainableAcState = {
	Energy: number,
	DepletedUntil: number,
	GlowParts: { { Part: BasePart, Color: Color3, Material: Enum.Material } },
	Lights: { { Light: Light, Enabled: boolean } },
}
local _acStates: { [Instance]: DrainableAcState } = {}

local function findDrainableAcAncestor(inst: Instance?): Instance?
	local acTag = CombatConfig.Drain.DrainableAcTag
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, acTag) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function getOrCreateAcState(acUnit: Instance): DrainableAcState
	local existing = _acStates[acUnit]
	if existing then
		return existing
	end
	local glowParts: { { Part: BasePart, Color: Color3, Material: Enum.Material } } = {}
	local lights: { { Light: Light, Enabled: boolean } } = {}
	for _, desc in acUnit:GetDescendants() do
		if desc:IsA("BasePart") and (desc.Name == "GlowStrip" or desc.Material == Enum.Material.Neon) then
			table.insert(glowParts, { Part = desc, Color = desc.Color, Material = desc.Material })
		elseif desc:IsA("Light") then
			table.insert(lights, { Light = desc, Enabled = desc.Enabled })
		end
	end
	local created: DrainableAcState = {
		Energy = CombatConfig.Drain.AcEnergyCapacity,
		DepletedUntil = 0,
		GlowParts = glowParts,
		Lights = lights,
	}
	_acStates[acUnit] = created
	return created
end

local function isAcDepleted(acUnit: Instance, now: number): boolean
	local st = _acStates[acUnit]
	return st ~= nil and now < st.DepletedUntil
end

local function depleteAcUnit(acUnit: Instance, casterUserId: number, popOrigin: Vector3, sourcePart: BasePart?)
	local st = getOrCreateAcState(acUnit)
	local cooldown = CombatConfig.Drain.AcRechargeCooldown
	st.Energy = 0
	st.DepletedUntil = os.clock() + cooldown
	acUnit:SetAttribute("IsDepleted", true)
	for _, gp in st.GlowParts do
		if gp.Part.Parent then
			gp.Part.Material = Enum.Material.SmoothPlastic
			gp.Part.Color = Color3.fromRGB(28, 38, 44)
		end
	end
	for _, lt in st.Lights do
		if lt.Light.Parent then
			lt.Light.Enabled = false
		end
	end

	broadcastVfx({
		CasterUserId = casterUserId,
		ActionId = "AcDepleted",
		Origin = popOrigin,
		TargetPart = sourcePart,
	})

	task.delay(cooldown, function()
		if not acUnit.Parent then
			_acStates[acUnit] = nil
			return
		end
		local cur = _acStates[acUnit]
		if not cur then
			return
		end
		cur.Energy = CombatConfig.Drain.AcEnergyCapacity
		cur.DepletedUntil = 0
		acUnit:SetAttribute("IsDepleted", false)
		for _, gp in cur.GlowParts do
			if gp.Part.Parent then
				gp.Part.Material = gp.Material
				gp.Part.Color = gp.Color
			end
		end
		for _, lt in cur.Lights do
			if lt.Light.Parent then
				lt.Light.Enabled = lt.Enabled
			end
		end
	end)
end

local function findClosestPowerSource(origin: Vector3, maxRange: number): (Instance?, BasePart?, Vector3?)
	local closestInstance: Instance? = nil
	local closestPart: BasePart? = nil
	local closestPos: Vector3? = nil
	local closestDist = maxRange
	local now = os.clock()

	for _, tagged in CollectionService:GetTagged(CombatConfig.Drain.SourceTag) do
		local acAnc = findDrainableAcAncestor(tagged)
		if acAnc and isAcDepleted(acAnc, now) then
			continue
		end
		local pos, part = getSourcePositionAndPart(tagged)
		if pos then
			local dist = (pos - origin).Magnitude
			if dist <= closestDist then
				closestDist = dist
				closestInstance = tagged
				closestPart = part
				closestPos = pos
			end
		end
	end

	return closestInstance, closestPart, closestPos
end

local function stopDrainLoop(player: Player)
	local existing = _drainLoops[player]
	if existing then
		_drainLoops[player] = nil
		if existing ~= coroutine.running() and coroutine.status(existing) ~= "dead" then
			task.cancel(existing)
		end
	end
end

local function endDrain(player: Player, returnToIdle: boolean)
	stopDrainLoop(player)
	local state = PlayerCombatState.GetState(player)
	if state and state.ActionState == "Draining" then
		if returnToIdle then
			PlayerCombatState.SetActionState(player, "Idle")
		end
		broadcastVfx({
			CasterUserId = player.UserId,
			ActionId = "DrainStop",
			Origin = getRootPosition(player),
		})
	end
end

local function findElectricTarget(hitInstance: Instance): Instance?
	local tag = CombatConfig.ElectricTarget.Tag
	local current: Instance? = hitInstance
	while current and current ~= workspace do
		if CollectionService:HasTag(current, tag) then
			return current
		end
		current = current.Parent
	end

	return nil
end

local function triggerElectricExplosion(target: Instance, now: number)
	if _detonatingTargets[target] then
		return
	end

	local blastOrigin = getSourcePositionAndPart(target)
	if not blastOrigin then
		return
	end

	_detonatingTargets[target] = true

	local cfg = CombatConfig.ElectricTarget
	local overlappingParts = workspace:GetPartBoundsInRadius(blastOrigin, cfg.ExplosionRadius)
	local hitModels: { [Model]: boolean } = {}

	for _, part in overlappingParts do
		local targetModel, targetHumanoid = findTargetCharacter(part)
		if targetModel and targetHumanoid and not hitModels[targetModel] and targetHumanoid.Health > 0 then
			hitModels[targetModel] = true

			local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
			if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
				PlayerCombatState.ApplyDamage(targetPlayer, cfg.ExplosionDamage)
				PlayerCombatState.ApplyStagger(targetPlayer, cfg.ExplosionStaggerDuration, now)
			else
				targetHumanoid:TakeDamage(cfg.ExplosionDamage)
				applyNpcStagger(targetModel, targetHumanoid, cfg.ExplosionStaggerDuration, now)
			end

			local targetRoot = getRootPart(targetModel)
			if targetRoot then
				applyHorizontalKnockback(
					targetRoot,
					blastOrigin,
					Vector3.new(1, 0, 0),
					cfg.ExplosionKnockbackSpeed,
					cfg.ExplosionKnockbackDuration
				)
			end
		end
	end

	broadcastVfx({
		CasterUserId = 0,
		ActionId = "ElectricExplosion",
		Origin = blastOrigin,
		Radius = cfg.ExplosionRadius,
	})

	local savedParts: { { Part: BasePart, Transparency: number, CanCollide: boolean, CanQuery: boolean } } = {}
	local savedLights: { { Light: Light, Enabled: boolean } } = {}

	local function collectVisuals(inst: Instance)
		if inst:IsA("BasePart") then
			table.insert(savedParts, {
				Part = inst,
				Transparency = inst.Transparency,
				CanCollide = inst.CanCollide,
				CanQuery = inst.CanQuery,
			})
			inst.Transparency = 1
			inst.CanCollide = false
			inst.CanQuery = false
		elseif inst:IsA("Light") then
			table.insert(savedLights, {
				Light = inst,
				Enabled = inst.Enabled,
			})
			inst.Enabled = false
		end
	end

	collectVisuals(target)
	for _, desc in target:GetDescendants() do
		collectVisuals(desc)
	end

	task.delay(cfg.RespawnDelay, function()
		if target.Parent then
			for _, entry in savedParts do
				if entry.Part.Parent then
					entry.Part.Transparency = entry.Transparency
					entry.Part.CanCollide = entry.CanCollide
					entry.Part.CanQuery = entry.CanQuery
				end
			end
			for _, entry in savedLights do
				if entry.Light.Parent then
					entry.Light.Enabled = entry.Enabled
				end
			end
		end
		_detonatingTargets[target] = nil
	end)
end

local function handleAmpMelee(player: Player, aimDirection: Vector3?, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local comboStep = PlayerCombatState.AdvanceCombo(player, now)
	local hitConfig = CombatConfig.AmpMelee[comboStep]
	if not hitConfig then
		return
	end

	if hitConfig.EnergyCost > 0 and not PlayerCombatState.ConsumeEnergy(player, hitConfig.EnergyCost) then
		return
	end

	local cooldown = if comboStep >= CombatConfig.MaxComboStep
		then math.max(hitConfig.Cooldown, CombatConfig.ComboResetCooldown)
		else hitConfig.Cooldown

	PlayerCombatState.SetCooldown(player, "AmpMelee", cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")
	AmpPropService.EquipForSwing(player)
	AmpPropService.ToggleSwingTrail(player, comboStep, if comboStep >= 3 then 0.34 else 0.22)

	local look = rootPart.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local forward = if flatLook.Magnitude > 1e-3
		then flatLook.Unit
		elseif aimDirection then Vector3.new(aimDirection.X, 0, aimDirection.Z).Unit
		else Vector3.new(0, 0, -1)

	local origin = rootPart.Position
	local boxCenter = origin + forward * (hitConfig.Range * 0.5)
	local boxCFrame = CFrame.lookAt(boxCenter, boxCenter + forward)

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	local overlappingParts = workspace:GetPartBoundsInBox(boxCFrame, hitConfig.HitboxSize, overlapParams)
	local hitModels: { [Model]: boolean } = {}
	local hitPositions: { Vector3 } = {}
	local hitTargets: { Model } = {}
	local totalEnergyGain = 0

	for _, part in overlappingParts do
		local targetModel, targetHumanoid = findTargetCharacter(part)
		if targetModel and targetHumanoid and targetModel ~= character and not hitModels[targetModel] then
			if targetHumanoid.Health > 0 then
				hitModels[targetModel] = true

				local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
				if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
					PlayerCombatState.ApplyDamage(targetPlayer, hitConfig.Damage)
					PlayerCombatState.ApplyStagger(targetPlayer, hitConfig.StaggerDuration, now)
				else
					targetHumanoid:TakeDamage(hitConfig.Damage)
					applyNpcStagger(targetModel, targetHumanoid, hitConfig.StaggerDuration, now)
				end

				local targetRoot = getRootPart(targetModel)
				if targetRoot then
					applyHorizontalKnockback(
						targetRoot,
						origin,
						forward,
						hitConfig.KnockbackSpeed,
						hitConfig.KnockbackDuration
					)
					table.insert(hitPositions, targetRoot.Position)
				else
					table.insert(hitPositions, part.Position)
				end

				table.insert(hitTargets, targetModel)
				totalEnergyGain += hitConfig.EnergyGainOnHit
			end
		end
	end

	if totalEnergyGain > 0 then
		PlayerCombatState.RestoreEnergy(player, totalEnergyGain)
	end

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "AmpMelee",
		ComboStep = comboStep,
		Origin = origin,
		Direction = forward,
		Forward = forward,
		HitPositions = hitPositions,
		HitTargets = hitTargets,
		DidHit = #hitPositions > 0,
	})

	task.delay(hitConfig.CastRecovery, function()
		local state = PlayerCombatState.GetState(player)
		if state and state.ActionState == "Attacking" then
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

type ActiveProjectile = {
	Id: number,
	CasterUserId: number,
	CasterCharacter: Model,
	Origin: Vector3,
	Position: Vector3,
	Direction: Vector3,
	Speed: number,
	Radius: number,
	MaxRange: number,
	DistanceTraveled: number,
	Damage: number,
	KnockbackSpeed: number,
	KnockbackDuration: number,
	RayParams: RaycastParams,
}

local _activeProjectiles: { ActiveProjectile } = {}
local _nextProjectileId: number = 0
local _boltHitCounts: { [Model]: number } = {}
local _boltHitCleanupConns: { [Model]: { RBXScriptConnection } } = {}
local _projectileHeartbeatConn: RBXScriptConnection? = nil

local function clearBoltHitCount(targetModel: Model)
	_boltHitCounts[targetModel] = nil
	local conns = _boltHitCleanupConns[targetModel]
	if conns then
		_boltHitCleanupConns[targetModel] = nil
		for _, c in conns do
			c:Disconnect()
		end
	end
end

local function incrementBoltHitCount(targetModel: Model, targetHumanoid: Humanoid): number
	local nextCount = (_boltHitCounts[targetModel] or 0) + 1
	_boltHitCounts[targetModel] = nextCount

	if not _boltHitCleanupConns[targetModel] then
		local conns: { RBXScriptConnection } = {}
		table.insert(
			conns,
			targetModel.AncestryChanged:Connect(function(_, parent)
				if not parent then
					clearBoltHitCount(targetModel)
				end
			end)
		)
		table.insert(
			conns,
			targetHumanoid.Died:Connect(function()
				clearBoltHitCount(targetModel)
			end)
		)
		_boltHitCleanupConns[targetModel] = conns
	end

	return nextCount
end

local function stepProjectiles(dt: number)
	if #_activeProjectiles == 0 then
		return
	end

	local now = os.clock()
	local flashEvery = math.max(1, CombatConfig.LightningBolt.SkeletonFlashEveryHits)

	for i = #_activeProjectiles, 1, -1 do
		local proj = _activeProjectiles[i]
		local remaining = proj.MaxRange - proj.DistanceTraveled
		if remaining <= 1e-3 then
			broadcastVfx({
				CasterUserId = proj.CasterUserId,
				ActionId = "LightningBoltImpact",
				ProjectileId = proj.Id,
				HitPosition = proj.Position,
				DidHit = false,
			})
			table.remove(_activeProjectiles, i)
			continue
		end

		local stepDist = math.min(proj.Speed * dt, remaining)
		local stepVec = proj.Direction * stepDist

		local result = workspace:Spherecast(proj.Position, proj.Radius, stepVec, proj.RayParams)
		if not result then
			result = workspace:Raycast(proj.Position, stepVec, proj.RayParams)
		end

		if result then
			local hitPosition = result.Position
			local electricTarget = findElectricTarget(result.Instance)
			if electricTarget then
				triggerElectricExplosion(electricTarget, now)
				broadcastVfx({
					CasterUserId = proj.CasterUserId,
					ActionId = "LightningBoltImpact",
					ProjectileId = proj.Id,
					HitPosition = hitPosition,
					DidHit = true,
				})
			else
				local targetModel, targetHumanoid = findTargetCharacter(result.Instance)
				if targetModel and targetHumanoid and targetModel ~= proj.CasterCharacter and targetHumanoid.Health > 0 then
					local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
					if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
						PlayerCombatState.ApplyDamage(targetPlayer, proj.Damage)
					else
						targetHumanoid:TakeDamage(proj.Damage)
					end

					local targetRoot = getRootPart(targetModel)
					if targetRoot then
						applyHorizontalKnockback(
							targetRoot,
							proj.Origin,
							proj.Direction,
							proj.KnockbackSpeed,
							proj.KnockbackDuration
						)
					end

					local hitCount = incrementBoltHitCount(targetModel, targetHumanoid)
					local triggerSkeletonFlash = (hitCount % flashEvery == 0)

					broadcastVfx({
						CasterUserId = proj.CasterUserId,
						ActionId = "LightningBoltImpact",
						ProjectileId = proj.Id,
						HitPosition = hitPosition,
						DidHit = true,
						TargetModel = targetModel,
						TriggerSkeletonFlash = triggerSkeletonFlash,
					})
				else
					broadcastVfx({
						CasterUserId = proj.CasterUserId,
						ActionId = "LightningBoltImpact",
						ProjectileId = proj.Id,
						HitPosition = hitPosition,
						DidHit = true,
					})
				end
			end

			table.remove(_activeProjectiles, i)
		else
			proj.Position += stepVec
			proj.DistanceTraveled += stepDist

			if proj.DistanceTraveled >= (proj.MaxRange - 1e-3) then
				broadcastVfx({
					CasterUserId = proj.CasterUserId,
					ActionId = "LightningBoltImpact",
					ProjectileId = proj.Id,
					HitPosition = proj.Position,
					DidHit = false,
				})
				table.remove(_activeProjectiles, i)
			end
		end
	end
end

local function handleLightningBolt(player: Player, aimTarget: Vector3, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local origin = getBoltOrigin(character)
	if not origin then
		return
	end

	local boltConfig = CombatConfig.LightningBolt
	if not PlayerCombatState.HasEnergy(player, boltConfig.EnergyCost) then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, boltConfig.EnergyCost) then
		return
	end

	PlayerCombatState.SetCooldown(player, "LightningBolt", boltConfig.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")

	local offset = aimTarget - origin
	local direction = if offset.Magnitude > 1e-3 then offset.Unit else rootPart.CFrame.LookVector

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.IgnoreWater = true
	raycastParams.RespectCanCollide = true

	_nextProjectileId += 1
	local projectileId = _nextProjectileId

	table.insert(_activeProjectiles, {
		Id = projectileId,
		CasterUserId = player.UserId,
		CasterCharacter = character,
		Origin = origin,
		Position = origin,
		Direction = direction,
		Speed = boltConfig.ProjectileSpeed,
		Radius = boltConfig.ProjectileRadius,
		MaxRange = boltConfig.Range,
		DistanceTraveled = 0,
		Damage = boltConfig.Damage,
		KnockbackSpeed = boltConfig.KnockbackSpeed,
		KnockbackDuration = boltConfig.KnockbackDuration,
		RayParams = raycastParams,
	})

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "LightningBolt",
		ProjectileId = projectileId,
		Origin = origin,
		Direction = direction,
		Speed = boltConfig.ProjectileSpeed,
		MaxRange = boltConfig.Range,
	})

	task.delay(boltConfig.CastRecovery, function()
		local state = PlayerCombatState.GetState(player)
		if state and state.ActionState == "Attacking" then
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

local function applyShockwaveLaunch(targetRoot: BasePart, forward: Vector3, speed: number, upwardLift: number, duration: number)
	if targetRoot.Anchored then
		return
	end

	local flatFwd = Vector3.new(forward.X, 0, forward.Z)
	local dir = if flatFwd.Magnitude > 1e-3 then flatFwd.Unit else Vector3.new(0, 0, -1)

	local attachment = Instance.new("Attachment")
	attachment.Name = "ShockwaveLaunchAttachment"
	attachment.Parent = targetRoot

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = "ShockwaveLaunchVelocity"
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linearVelocity.MaxAxesForce = Vector3.new(90000, 90000, 90000)
	linearVelocity.VectorVelocity = dir * speed + Vector3.new(0, upwardLift, 0)
	linearVelocity.Parent = targetRoot

	task.delay(duration, function()
		if linearVelocity.Parent then
			linearVelocity:Destroy()
		end
		if attachment.Parent then
			attachment:Destroy()
		end
	end)
end

local function handleShockwave(player: Player, aimTarget: Vector3, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.Shockwave
	if not PlayerCombatState.HasEnergy(player, cfg.EnergyCost) then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, cfg.EnergyCost) then
		return
	end

	PlayerCombatState.SetCooldown(player, "Shockwave", cfg.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")

	local origin = rootPart.Position + Vector3.new(0, 0.5, 0)
	local offset = aimTarget - origin
	local forward = if offset.Magnitude > 1e-3 then offset.Unit else rootPart.CFrame.LookVector
	local minDot = math.cos(math.rad(cfg.ConeAngleDegrees * 0.5))

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	local overlappingParts = workspace:GetPartBoundsInRadius(origin, cfg.Range, overlapParams)
	local hitModels: { [Model]: boolean } = {}
	local hitElectricTargets: { [Instance]: boolean } = {}
	local pushedAssemblies: { [BasePart]: boolean } = {}

	for _, part in overlappingParts do
		local toPart = part.Position - origin
		local dist = toPart.Magnitude
		if dist > 1e-3 then
			local dot = forward:Dot(toPart / dist)
			if dot < minDot then
				continue
			end
		end

		local electricTarget = findElectricTarget(part)
		if electricTarget and not hitElectricTargets[electricTarget] then
			hitElectricTargets[electricTarget] = true
			triggerElectricExplosion(electricTarget, now)
			continue
		end

		local targetModel, targetHumanoid = findTargetCharacter(part)
		if targetModel and targetHumanoid then
			if targetModel ~= character and not hitModels[targetModel] and targetHumanoid.Health > 0 then
				hitModels[targetModel] = true

				local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
				if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
					PlayerCombatState.ApplyDamage(targetPlayer, cfg.Damage)
					PlayerCombatState.ApplyStagger(targetPlayer, cfg.StaggerDuration, now)
				else
					targetHumanoid:TakeDamage(cfg.Damage)
					applyNpcStagger(targetModel, targetHumanoid, cfg.StaggerDuration, now)
				end

				local targetRoot = getRootPart(targetModel)
				if targetRoot then
					applyShockwaveLaunch(targetRoot, forward, cfg.KnockbackSpeed, cfg.UpwardLift, cfg.KnockbackDuration)
				end
			end
		elseif not part.Anchored then
			local assemblyRoot = part.AssemblyRootPart or part
			if not assemblyRoot.Anchored and not pushedAssemblies[assemblyRoot] then
				pushedAssemblies[assemblyRoot] = true
				local impulseDir = (forward * 0.85 + Vector3.new(0, 0.35, 0)).Unit
				assemblyRoot:ApplyImpulse(impulseDir * assemblyRoot.AssemblyMass * cfg.PhysicsImpulse)
			end
		end
	end

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "Shockwave",
		Origin = origin,
		Direction = forward,
		MaxRange = cfg.Range,
	})

	task.delay(cfg.CastRecovery, function()
		local state = PlayerCombatState.GetState(player)
		if state and state.ActionState == "Attacking" then
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

type ActiveThunderDrop = {
	StartY: number,
	StartTime: number,
}

local _activeThunderDrops: { [Player]: ActiveThunderDrop } = {}

local function handleThrustersStart(player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "ThrustersStart",
		Origin = rootPart.Position,
	})
end

local function handleThrustersStop(player: Player)
	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "ThrustersStop",
	})
end

local function handleThunderDropStart(player: Player, now: number)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.ThunderDrop
	PlayerCombatState.SetCooldown(player, "ThunderDropStart", cfg.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")

	_activeThunderDrops[player] = {
		StartY = rootPart.Position.Y,
		StartTime = now,
	}

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "ThunderDropStart",
		Origin = rootPart.Position,
	})
end

local function handleThunderDropImpact(player: Player, now: number)
	local record = _activeThunderDrops[player]
	if not record then
		return
	end
	_activeThunderDrops[player] = nil

	local state = PlayerCombatState.GetState(player)
	if state and state.ActionState == "Attacking" then
		PlayerCombatState.SetActionState(player, "Idle")
	end

	local character = player.Character
	local rootPart = if character then getRootPart(character) else nil
	if not character or not rootPart then
		return
	end

	local cfg = CombatConfig.ThunderDrop
	local impactPos = rootPart.Position
	local dropHeight = math.clamp(record.StartY - impactPos.Y, cfg.MinHeight, cfg.MaxScaleHeight)
	local alpha = (dropHeight - cfg.MinHeight) / math.max(1, cfg.MaxScaleHeight - cfg.MinHeight)
	local radius = cfg.BaseRadius + (cfg.MaxRadius - cfg.BaseRadius) * alpha
	local damage = math.round(cfg.BaseDamage + (cfg.MaxDamage - cfg.BaseDamage) * alpha)

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	local overlappingParts = workspace:GetPartBoundsInRadius(impactPos, radius, overlapParams)
	local hitModels: { [Model]: boolean } = {}
	local hitElectricTargets: { [Instance]: boolean } = {}
	local pushedAssemblies: { [BasePart]: boolean } = {}

	for _, part in overlappingParts do
		local electricTarget = findElectricTarget(part)
		if electricTarget and not hitElectricTargets[electricTarget] then
			hitElectricTargets[electricTarget] = true
			triggerElectricExplosion(electricTarget, now)
			continue
		end

		local targetModel, targetHumanoid = findTargetCharacter(part)
		if targetModel and targetHumanoid then
			if targetModel ~= character and not hitModels[targetModel] and targetHumanoid.Health > 0 then
				hitModels[targetModel] = true

				local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
				if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
					PlayerCombatState.ApplyDamage(targetPlayer, damage)
					PlayerCombatState.ApplyStagger(targetPlayer, cfg.StaggerDuration, now)
				else
					targetHumanoid:TakeDamage(damage)
					applyNpcStagger(targetModel, targetHumanoid, cfg.StaggerDuration, now)
				end

				local targetRoot = getRootPart(targetModel)
				if targetRoot then
					local away = targetRoot.Position - impactPos
					local radialDir = if away.Magnitude > 1e-3 then away.Unit else Vector3.new(1, 0, 0)
					applyShockwaveLaunch(targetRoot, radialDir, cfg.KnockbackSpeed, cfg.UpwardLift, 0.24)
				end
			end
		elseif not part.Anchored then
			local assemblyRoot = part.AssemblyRootPart or part
			if not assemblyRoot.Anchored and not pushedAssemblies[assemblyRoot] then
				pushedAssemblies[assemblyRoot] = true
				local away = assemblyRoot.Position - impactPos
				local flatAway = Vector3.new(away.X, 0, away.Z)
				local dir = if flatAway.Magnitude > 1e-3 then flatAway.Unit else Vector3.new(1, 0, 0)
				local impulseDir = (dir * 0.8 + Vector3.new(0, 0.45, 0)).Unit
				assemblyRoot:ApplyImpulse(impulseDir * assemblyRoot.AssemblyMass * cfg.PhysicsImpulse)
			end
		end
	end

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "ThunderDropImpact",
		Origin = impactPos,
		Radius = radius,
		DidHit = true,
	})
end

type ActiveGrenade = {
	Id: number,
	CasterUserId: number,
	CasterCharacter: Model,
	Position: Vector3,
	Velocity: Vector3,
	FuseRemaining: number,
	Bounces: number,
	IsStopped: boolean,
	StuckPart: BasePart?,
	StuckOffset: Vector3,
	RayParams: RaycastParams,
}

local _activeGrenades: { ActiveGrenade } = {}

local function detonateGrenade(g: ActiveGrenade, now: number)
	local cfg = CombatConfig.ShockGrenade
	local detonatePos = g.Position

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	if g.CasterCharacter.Parent then
		overlapParams.FilterDescendantsInstances = { g.CasterCharacter }
	end

	local overlappingParts = workspace:GetPartBoundsInRadius(detonatePos, cfg.Radius, overlapParams)
	local hitModels: { [Model]: boolean } = {}
	local hitElectricTargets: { [Instance]: boolean } = {}
	local pushedAssemblies: { [BasePart]: boolean } = {}

	for _, part in overlappingParts do
		local electricTarget = findElectricTarget(part)
		if electricTarget and not hitElectricTargets[electricTarget] then
			hitElectricTargets[electricTarget] = true
			triggerElectricExplosion(electricTarget, now)
			continue
		end

		local targetModel, targetHumanoid = findTargetCharacter(part)
		if targetModel and targetHumanoid then
			if targetModel ~= g.CasterCharacter and not hitModels[targetModel] and targetHumanoid.Health > 0 then
				hitModels[targetModel] = true

				local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
				if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
					PlayerCombatState.ApplyDamage(targetPlayer, cfg.Damage)
					PlayerCombatState.ApplyStagger(targetPlayer, cfg.StaggerDuration, now)
				else
					targetHumanoid:TakeDamage(cfg.Damage)
					applyNpcStagger(targetModel, targetHumanoid, cfg.StaggerDuration, now)
				end

				local targetRoot = getRootPart(targetModel)
				if targetRoot then
					local away = targetRoot.Position - detonatePos
					local radialDir = if away.Magnitude > 1e-3 then away.Unit else Vector3.new(1, 0, 0)
					applyShockwaveLaunch(targetRoot, radialDir, cfg.KnockbackSpeed, cfg.UpwardLift, 0.24)
				end
			end
		elseif not part.Anchored then
			local assemblyRoot = part.AssemblyRootPart or part
			if not assemblyRoot.Anchored and not pushedAssemblies[assemblyRoot] then
				pushedAssemblies[assemblyRoot] = true
				local away = assemblyRoot.Position - detonatePos
				local flatAway = Vector3.new(away.X, 0, away.Z)
				local dir = if flatAway.Magnitude > 1e-3 then flatAway.Unit else Vector3.new(1, 0, 0)
				local impulseDir = (dir * 0.8 + Vector3.new(0, 0.45, 0)).Unit
				assemblyRoot:ApplyImpulse(impulseDir * assemblyRoot.AssemblyMass * cfg.PhysicsImpulse)
			end
		end
	end

	broadcastVfx({
		CasterUserId = g.CasterUserId,
		ActionId = "ShockGrenadeDetonate",
		Origin = detonatePos,
		MaxRange = cfg.Radius,
		ProjectileId = g.Id,
	})
end

local function stepGrenades(dt: number)
	if #_activeGrenades == 0 then
		return
	end

	local now = os.clock()
	local cfg = CombatConfig.ShockGrenade

	for i = #_activeGrenades, 1, -1 do
		local g = _activeGrenades[i]
		g.FuseRemaining -= dt

		if g.StuckPart and g.StuckPart.Parent then
			g.Position = g.StuckPart.CFrame:PointToWorldSpace(g.StuckOffset)
		elseif not g.IsStopped then
			g.Velocity -= Vector3.new(0, cfg.Gravity * dt, 0)
			local stepVec = g.Velocity * dt
			if stepVec.Magnitude > 1e-4 then
				local result = workspace:Spherecast(g.Position, 0.75, stepVec, g.RayParams)
				if not result then
					result = workspace:Raycast(g.Position, stepVec, g.RayParams)
				end

				if result then
					local hitPos = result.Position
					local n = result.Normal

					if findElectricTarget(result.Instance) then
						g.Position = hitPos
						detonateGrenade(g, now)
						table.remove(_activeGrenades, i)
						continue
					end

					local targetModel, targetHumanoid = findTargetCharacter(result.Instance)
					if
						targetModel
						and targetHumanoid
						and targetModel ~= g.CasterCharacter
						and targetHumanoid.Health > 0
						and result.Instance:IsA("BasePart")
					then
						g.StuckPart = result.Instance
						g.StuckOffset = result.Instance.CFrame:PointToObjectSpace(hitPos)
						g.Position = hitPos
						g.Velocity = Vector3.zero
						g.IsStopped = true
						g.FuseRemaining = math.min(g.FuseRemaining, 0.45)

						broadcastVfx({
							CasterUserId = g.CasterUserId,
							ActionId = "ShockGrenadeBounce",
							Origin = hitPos,
							Direction = Vector3.zero,
							ProjectileId = g.Id,
						})
					elseif g.Bounces < cfg.MaxBounces then
						g.Bounces += 1
						local v = g.Velocity
						local reflected = v - (2 * v:Dot(n)) * n
						g.Velocity = reflected * cfg.BounceRestitution
						g.Position = hitPos + n * 0.78

						broadcastVfx({
							CasterUserId = g.CasterUserId,
							ActionId = "ShockGrenadeBounce",
							Origin = g.Position,
							Direction = g.Velocity,
							ProjectileId = g.Id,
						})
					else
						g.IsStopped = true
						g.Position = hitPos + n * 0.78
						g.Velocity = Vector3.zero

						broadcastVfx({
							CasterUserId = g.CasterUserId,
							ActionId = "ShockGrenadeBounce",
							Origin = g.Position,
							Direction = Vector3.zero,
							ProjectileId = g.Id,
						})
					end
				else
					g.Position += stepVec
				end
			end
		end

		if g.FuseRemaining <= 0 then
			detonateGrenade(g, now)
			table.remove(_activeGrenades, i)
		end
	end
end

local function handleShockGrenade(player: Player, aimTarget: Vector3, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.ShockGrenade
	if not PlayerCombatState.HasEnergy(player, cfg.EnergyCost) then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, cfg.EnergyCost) then
		return
	end

	PlayerCombatState.SetCooldown(player, "ShockGrenade", cfg.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")

	local origin = getBoltOrigin(character) or (rootPart.Position + Vector3.new(0, 0.5, 0))
	local offset = aimTarget - origin
	local dir = if offset.Magnitude > 1e-3 then offset.Unit else rootPart.CFrame.LookVector
	local initialVel = dir * cfg.ThrowSpeed + Vector3.new(0, cfg.UpwardBoost, 0)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true

	_nextProjectileId += 1
	local projectileId = _nextProjectileId

	table.insert(_activeGrenades, {
		Id = projectileId,
		CasterUserId = player.UserId,
		CasterCharacter = character,
		Position = origin,
		Velocity = initialVel,
		FuseRemaining = cfg.FuseDuration,
		Bounces = 0,
		IsStopped = false,
		StuckPart = nil,
		StuckOffset = Vector3.zero,
		RayParams = rayParams,
	})

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "ShockGrenadeThrow",
		Origin = origin,
		Direction = initialVel,
		ProjectileId = projectileId,
	})

	task.delay(cfg.CastRecovery, function()
		local state = PlayerCombatState.GetState(player)
		if state and state.ActionState == "Attacking" then
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

local _grindingPlayers: { [Player]: number } = {}

local function closestPointOnRailPart(rail: BasePart, worldPos: Vector3): Vector3
	local size = rail.Size
	local localPos = rail.CFrame:PointToObjectSpace(worldPos)
	local clampedLocal: Vector3
	if size.Z >= size.X and size.Z >= size.Y then
		local half = size.Z * 0.5
		clampedLocal = Vector3.new(0, 0, math.clamp(localPos.Z, -half, half))
	elseif size.X >= size.Y then
		local half = size.X * 0.5
		clampedLocal = Vector3.new(math.clamp(localPos.X, -half, half), 0, 0)
	else
		local half = size.Y * 0.5
		clampedLocal = Vector3.new(0, math.clamp(localPos.Y, -half, half), 0)
	end
	return rail.CFrame:PointToWorldSpace(clampedLocal)
end

local function isNearGrindRail(position: Vector3, maxDistance: number): boolean
	for _, inst in CollectionService:GetTagged(CombatConfig.Grind.Tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			local closest = closestPointOnRailPart(inst, position)
			if (closest - position).Magnitude <= maxDistance then
				return true
			end
		end
	end
	return false
end

local function handleGrindStart(player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	if not isNearGrindRail(rootPart.Position, CombatConfig.Grind.SnapRadius + 8) then
		return
	end

	_grindingPlayers[player] = 0
	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "GrindStart",
		Origin = rootPart.Position,
	})
end

local function handleGrindStop(player: Player)
	if _grindingPlayers[player] == nil then
		return
	end
	_grindingPlayers[player] = nil
	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "GrindStop",
	})
end

local function stepGrinding(dt: number)
	if next(_grindingPlayers) == nil then
		return
	end

	local cfg = CombatConfig.Grind
	local maxDist = cfg.SnapRadius + 10
	local toStop: { Player } = {}

	for player, accum in _grindingPlayers do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then getRootPart(character) else nil
		if
			player.Parent ~= Players
			or not character
			or not humanoid
			or humanoid.Health <= 0
			or not rootPart
			or not isNearGrindRail(rootPart.Position, maxDist)
		then
			table.insert(toStop, player)
		else
			local nextAccum = accum + dt
			if nextAccum >= 0.10 then
				PlayerCombatState.RestoreEnergy(player, cfg.EnergyPerSecond * nextAccum)
				_grindingPlayers[player] = 0
			else
				_grindingPlayers[player] = nextAccum
			end
		end
	end

	for _, player in toStop do
		handleGrindStop(player)
	end
end

type ActiveVortex = {
	Id: number,
	CasterUserId: number,
	CasterCharacter: Model,
	Position: Vector3,
	Direction: Vector3,
	Remaining: number,
	TickAccum: number,
	KarmaAlignment: CombatTypes.KarmaAlignment,
}

local _activeVortices: { ActiveVortex } = {}

local function applyVortexPull(targetRoot: BasePart, velocity: Vector3, duration: number)
	if targetRoot.Anchored then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "VortexPullAttachment"
	attachment.Parent = targetRoot

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = "VortexPullVelocity"
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linearVelocity.MaxAxesForce = Vector3.new(90000, 90000, 90000)
	linearVelocity.VectorVelocity = velocity
	linearVelocity.Parent = targetRoot

	task.delay(duration, function()
		if linearVelocity.Parent then
			linearVelocity:Destroy()
		end
		if attachment.Parent then
			attachment:Destroy()
		end
	end)
end

local function stepVortices(dt: number)
	if #_activeVortices == 0 then
		return
	end

	local now = os.clock()
	local cfg = CombatConfig.IonicVortex

	for i = #_activeVortices, 1, -1 do
		local v = _activeVortices[i]
		v.Remaining -= dt
		v.TickAccum += dt

		local nextPos = v.Position + v.Direction * cfg.TravelSpeed * dt
		local groundParams = RaycastParams.new()
		groundParams.FilterType = Enum.RaycastFilterType.Exclude
		if v.CasterCharacter.Parent then
			groundParams.FilterDescendantsInstances = { v.CasterCharacter }
		end
		local gHit = workspace:Raycast(nextPos + Vector3.new(0, 12, 0), Vector3.new(0, -32, 0), groundParams)
		if gHit then
			nextPos = Vector3.new(nextPos.X, gHit.Position.Y + 0.5, nextPos.Z)
		end
		v.Position = nextPos

		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		if v.CasterCharacter.Parent then
			overlapParams.FilterDescendantsInstances = { v.CasterCharacter }
		end

		if v.Remaining <= 0 then
			local parts = workspace:GetPartBoundsInRadius(v.Position + Vector3.new(0, 6, 0), cfg.PullRadius, overlapParams)
			local flungModels: { [Model]: boolean } = {}
			local flungProps: { [BasePart]: boolean } = {}

			for _, part in parts do
				local targetModel, targetHumanoid = findTargetCharacter(part)
				if targetModel and targetHumanoid then
					if targetModel ~= v.CasterCharacter and not flungModels[targetModel] and targetHumanoid.Health > 0 then
						flungModels[targetModel] = true
						local tRoot = getRootPart(targetModel)
						if tRoot then
							local away = tRoot.Position - v.Position
							local dir = if away.Magnitude > 1e-3 then away.Unit else Vector3.new(1, 0, 0)
							applyShockwaveLaunch(tRoot, dir, cfg.FinalFlingSpeed, 34, 0.28)
						end
					end
				elseif not part.Anchored then
					local root = part.AssemblyRootPart or part
					if not root.Anchored and not flungProps[root] then
						flungProps[root] = true
						local away = root.Position - v.Position
						local flat = Vector3.new(away.X, 0, away.Z)
						local dir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(1, 0, 0)
						root:ApplyImpulse((dir * 0.8 + Vector3.new(0, 0.5, 0)).Unit * root.AssemblyMass * cfg.FinalFlingSpeed)
					end
				end
			end

			broadcastVfx({
				CasterUserId = v.CasterUserId,
				ActionId = "IonicVortexEnd",
				Origin = v.Position,
				ProjectileId = v.Id,
				KarmaAlignment = v.KarmaAlignment,
			})
			table.remove(_activeVortices, i)
			continue
		end

		if v.TickAccum >= cfg.TickInterval then
			v.TickAccum = 0
			local parts = workspace:GetPartBoundsInRadius(v.Position + Vector3.new(0, 6, 0), cfg.PullRadius, overlapParams)
			local hitModels: { [Model]: boolean } = {}
			local hitProps: { [BasePart]: boolean } = {}
			local hitElectric: { [Instance]: boolean } = {}

			for _, part in parts do
				local electricTarget = findElectricTarget(part)
				if electricTarget and not hitElectric[electricTarget] then
					if (part.Position - v.Position).Magnitude <= cfg.DamageRadius then
						hitElectric[electricTarget] = true
						triggerElectricExplosion(electricTarget, now)
					end
					continue
				end

				local targetModel, targetHumanoid = findTargetCharacter(part)
				if targetModel and targetHumanoid then
					if targetModel ~= v.CasterCharacter and not hitModels[targetModel] and targetHumanoid.Health > 0 then
						hitModels[targetModel] = true
						local tRoot = getRootPart(targetModel)
						if tRoot then
							local toCenter = Vector3.new(v.Position.X - tRoot.Position.X, 0, v.Position.Z - tRoot.Position.Z)
							local dist = toCenter.Magnitude
							local inward = if dist > 1e-3 then toCenter / dist else Vector3.zero
							local tangent = Vector3.new(-inward.Z, 0, inward.X)
							local pullVel = inward * cfg.PullStrength + tangent * cfg.SwirlStrength + Vector3.new(0, cfg.LiftSpeed, 0)
							applyVortexPull(tRoot, pullVel, cfg.TickInterval)

							if dist <= cfg.DamageRadius then
								local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
								if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
									PlayerCombatState.ApplyDamage(targetPlayer, cfg.DamagePerTick)
									PlayerCombatState.ApplyStagger(targetPlayer, 0.35, now)
								else
									targetHumanoid:TakeDamage(cfg.DamagePerTick)
									applyNpcStagger(targetModel, targetHumanoid, 0.35, now)
								end
							end
						end
					end
				elseif not part.Anchored then
					local root = part.AssemblyRootPart or part
					if not root.Anchored and not hitProps[root] then
						hitProps[root] = true
						local toCenter = Vector3.new(v.Position.X - root.Position.X, 0, v.Position.Z - root.Position.Z)
						local dist = toCenter.Magnitude
						local inward = if dist > 1e-3 then toCenter / dist else Vector3.zero
						local tangent = Vector3.new(-inward.Z, 0, inward.X)
						local impDir = (inward * 0.6 + tangent * 0.65 + Vector3.new(0, 0.45, 0)).Unit
						root:ApplyImpulse(impDir * root.AssemblyMass * cfg.PhysicsPullImpulse)
					end
				end
			end
		end
	end
end

local function handleIonicVortex(player: Player, aimTarget: Vector3, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.IonicVortex
	if not PlayerCombatState.HasEnergy(player, cfg.EnergyCost) then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, cfg.EnergyCost) then
		return
	end

	PlayerCombatState.SetCooldown(player, "IonicVortex", cfg.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Attacking")

	local flatOffset = Vector3.new(aimTarget.X - rootPart.Position.X, 0, aimTarget.Z - rootPart.Position.Z)
	local look = rootPart.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local direction = if flatOffset.Magnitude > 1e-3
		then flatOffset.Unit
		elseif flatLook.Magnitude > 1e-3 then flatLook.Unit
		else Vector3.new(0, 0, -1)

	local origin = rootPart.Position + direction * 8
	local alignment = PlayerCombatState.GetKarmaAlignment(player)

	_nextProjectileId += 1
	local projectileId = _nextProjectileId

	table.insert(_activeVortices, {
		Id = projectileId,
		CasterUserId = player.UserId,
		CasterCharacter = character,
		Position = origin,
		Direction = direction,
		Remaining = cfg.Duration,
		TickAccum = 0,
		KarmaAlignment = alignment,
	})

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "IonicVortexStart",
		Origin = origin,
		Direction = direction,
		Speed = cfg.TravelSpeed,
		MaxRange = cfg.TravelSpeed * cfg.Duration,
		ProjectileId = projectileId,
		KarmaAlignment = alignment,
	})

	task.delay(cfg.CastRecovery, function()
		local state = PlayerCombatState.GetState(player)
		if state and state.ActionState == "Attacking" then
			PlayerCombatState.SetActionState(player, "Idle")
		end
	end)
end

type ActiveKineticHold = {
	Part: BasePart,
	StartedAt: number,
	AlignPos: AlignPosition,
	AlignOri: AlignOrientation,
	Attachment: Attachment,
}

local _kineticHolds: { [Player]: ActiveKineticHold } = {}

local function releaseKineticHold(player: Player, broadcastEnd: boolean)
	local hold = _kineticHolds[player]
	if not hold then
		return
	end
	_kineticHolds[player] = nil
	if hold.AlignPos.Parent then
		hold.AlignPos:Destroy()
	end
	if hold.AlignOri.Parent then
		hold.AlignOri:Destroy()
	end
	if hold.Attachment.Parent then
		hold.Attachment:Destroy()
	end
	player:SetAttribute("IsKineticHolding", false)
	if broadcastEnd then
		broadcastVfx({
			CasterUserId = player.UserId,
			ActionId = "KineticGrabEnd",
		})
	end
end

local function handleKineticGrab(player: Player, aimTarget: Vector3, now: number)
	if _kineticHolds[player] then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.KineticPulse
	if not PlayerCombatState.HasEnergy(player, cfg.EnergyCost) then
		return
	end

	local origin = rootPart.Position + Vector3.new(0, 1.0, 0)
	local offset = aimTarget - origin
	local aimDir = if offset.Magnitude > 1e-3 then offset.Unit else rootPart.CFrame.LookVector
	local minDot = math.cos(math.rad(cfg.GrabConeDegrees * 0.5))

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	local bestPart: BasePart? = nil
	local bestDist = cfg.GrabRange
	for _, part in workspace:GetPartBoundsInRadius(origin, cfg.GrabRange, overlapParams) do
		if part.Anchored then
			continue
		end
		local targetModel, targetHum = findTargetCharacter(part)
		if targetModel and targetHum then
			continue
		end
		local root = part.AssemblyRootPart or part
		if root.Anchored or root.AssemblyMass > 500 then
			continue
		end
		local toPart = root.Position - origin
		local dist = toPart.Magnitude
		if dist > 1e-3 and dist <= bestDist then
			if aimDir:Dot(toPart / dist) >= minDot then
				bestDist = dist
				bestPart = root
			end
		end
	end

	if not bestPart then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, cfg.EnergyCost) then
		return
	end

	local att = Instance.new("Attachment")
	att.Name = "KineticHoldAttachment"
	att.Parent = bestPart

	local holdPos = rootPart.Position + rootPart.CFrame.LookVector * cfg.HoldDistance + Vector3.new(0, cfg.HoldHeightOffset, 0)

	local alignPos = Instance.new("AlignPosition")
	alignPos.Name = "KineticAlignPosition"
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = att
	alignPos.Position = holdPos
	alignPos.MaxForce = 1e6
	alignPos.Responsiveness = 28
	alignPos.Parent = bestPart

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "KineticAlignOrientation"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = att
	alignOri.CFrame = bestPart.CFrame
	alignOri.MaxTorque = 1e5
	alignOri.Responsiveness = 16
	alignOri.Parent = bestPart

	_kineticHolds[player] = {
		Part = bestPart,
		StartedAt = now,
		AlignPos = alignPos,
		AlignOri = alignOri,
		Attachment = att,
	}
	player:SetAttribute("IsKineticHolding", true)

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "KineticGrabStart",
		TargetPart = bestPart,
	})
end

local function handleKineticThrow(player: Player, aimTarget: Vector3, now: number)
	local hold = _kineticHolds[player]
	if not hold then
		return
	end
	local part = hold.Part
	releaseKineticHold(player, false)

	local character = player.Character
	local rootPart = if character then getRootPart(character) else nil
	if not part.Parent or not character or not rootPart then
		broadcastVfx({
			CasterUserId = player.UserId,
			ActionId = "KineticGrabEnd",
		})
		return
	end

	local cfg = CombatConfig.KineticPulse
	PlayerCombatState.SetCooldown(player, "KineticGrab", cfg.Cooldown, now)

	local toTarget = aimTarget - part.Position
	local throwDir = if toTarget.Magnitude > 1e-3 then toTarget.Unit else rootPart.CFrame.LookVector
	part.AssemblyLinearVelocity = throwDir * cfg.ThrowSpeed + Vector3.new(0, cfg.UpwardBoost, 0)

	local impacted = false
	local touchedConn: RBXScriptConnection? = nil
	local function disconnectImpact()
		if touchedConn then
			touchedConn:Disconnect()
			touchedConn = nil
		end
	end

	touchedConn = part.Touched:Connect(function(hit: BasePart)
		if impacted or hit:IsDescendantOf(character) or not hit.CanCollide then
			return
		end
		local hitNow = os.clock()
		local hitElectric = findElectricTarget(hit) or findElectricTarget(part)
		if hitElectric then
			impacted = true
			disconnectImpact()
			triggerElectricExplosion(hitElectric, hitNow)
			return
		end

		local targetModel, targetHum = findTargetCharacter(hit)
		if targetModel and targetHum and targetModel ~= character and targetHum.Health > 0 then
			impacted = true
			disconnectImpact()
			local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
			if targetPlayer and PlayerCombatState.GetState(targetPlayer) then
				PlayerCombatState.ApplyDamage(targetPlayer, cfg.ImpactDamage)
				PlayerCombatState.ApplyStagger(targetPlayer, cfg.StaggerDuration, hitNow)
			else
				targetHum:TakeDamage(cfg.ImpactDamage)
				applyNpcStagger(targetModel, targetHum, cfg.StaggerDuration, hitNow)
			end
		end
	end)

	task.delay(2.5, disconnectImpact)

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "KineticThrow",
		Origin = part.Position,
		Direction = throwDir,
		TargetPart = part,
	})
end

local function stepKineticHolds()
	if next(_kineticHolds) == nil then
		return
	end
	local now = os.clock()
	local cfg = CombatConfig.KineticPulse
	local toRelease: { Player } = {}

	for player, hold in _kineticHolds do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then getRootPart(character) else nil
		local state = PlayerCombatState.GetState(player)
		if
			player.Parent ~= Players
			or not hold.Part.Parent
			or not character
			or not humanoid
			or humanoid.Health <= 0
			or not rootPart
			or (state and state.ActionState == "Staggered")
			or (now - hold.StartedAt) >= cfg.MaxHoldDuration
		then
			table.insert(toRelease, player)
		else
			hold.AlignPos.Position = rootPart.Position
				+ rootPart.CFrame.LookVector * cfg.HoldDistance
				+ Vector3.new(0, cfg.HoldHeightOffset, 0)
		end
	end

	for _, player in toRelease do
		releaseKineticHold(player, true)
	end
end

local _shardCheckAccum = 0

local function stepBlastShards(dt: number)
	_shardCheckAccum += dt
	if _shardCheckAccum < 0.08 then
		return
	end
	_shardCheckAccum = 0

	local cfg = CombatConfig.BlastShard
	local shards = CollectionService:GetTagged(cfg.Tag)
	if #shards == 0 then
		return
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then getRootPart(character) else nil
		if character and humanoid and humanoid.Health > 0 and rootPart then
			for _, shard in shards do
				if shard:IsA("BasePart") and shard.Parent and shard:IsDescendantOf(workspace) then
					if (shard.Position - rootPart.Position).Magnitude <= cfg.CollectRadius then
						local shardPos = shard.Position
						shard:Destroy()
						PlayerCombatState.AddBlastShard(player)
						broadcastVfx({
							CasterUserId = player.UserId,
							ActionId = "BlastShardCollected",
							Origin = shardPos,
						})
					end
				end
			end
		end
	end
end

local function handleRadarPulse(player: Player, now: number)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end
	if PlayerCombatState.IsOnCooldown(player, "RadarPulse", now) then
		return
	end

	local cfg = CombatConfig.RadarPulse
	PlayerCombatState.SetCooldown(player, "RadarPulse", cfg.Cooldown, now)

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "RadarPulse",
		Origin = rootPart.Position,
		MaxRange = cfg.Range,
	})
end

local function handleLightningTether(player: Player, aimTarget: Vector3, now: number)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then getRootPart(character) else nil
	if not character or not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local cfg = CombatConfig.LightningTether
	if not PlayerCombatState.HasEnergy(player, cfg.EnergyCost) then
		return
	end

	local origin = getBoltOrigin(character) or (rootPart.Position + Vector3.new(0, 0.5, 0))
	local offset = aimTarget - origin
	if offset.Magnitude < 1e-3 then
		return
	end
	local dir = offset.Unit

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local result = workspace:Raycast(origin, dir * cfg.MaxRange, rayParams)
	if not result then
		result = workspace:Spherecast(origin, 1.0, dir * cfg.MaxRange, rayParams)
	end
	if not result then
		return
	end

	local targetModel, targetHum = findTargetCharacter(result.Instance)
	if targetModel and targetHum and targetHum.Health > 0 then
		return
	end

	if not PlayerCombatState.ConsumeEnergy(player, cfg.EnergyCost) then
		return
	end

	PlayerCombatState.SetCooldown(player, "LightningTether", cfg.Cooldown, now)

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "LightningTether",
		Origin = origin,
		HitPosition = result.Position,
		DidHit = true,
	})
end

local function handleDrainStart(player: Player, now: number)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = getRootPart(character)
	if not humanoid or humanoid.Health <= 0 or not rootPart then
		return
	end

	local state = PlayerCombatState.GetState(player)
	if not state or state.Energy >= state.MaxEnergy then
		return
	end

	local drainConfig = CombatConfig.Drain
	local sourceInstance, sourcePart, sourcePos = findClosestPowerSource(rootPart.Position, drainConfig.Range)
	if not sourceInstance or not sourcePos then
		return
	end

	local acUnit = findDrainableAcAncestor(sourceInstance)
	local acState: DrainableAcState? = nil
	if acUnit then
		if isAcDepleted(acUnit, now) then
			return
		end
		acState = getOrCreateAcState(acUnit)
		if acState.Energy <= 0 then
			return
		end
	end

	PlayerCombatState.SetCooldown(player, "DrainStart", drainConfig.Cooldown, now)
	PlayerCombatState.SetActionState(player, "Draining")

	broadcastVfx({
		CasterUserId = player.UserId,
		ActionId = "DrainStart",
		Origin = rootPart.Position,
		SourcePosition = sourcePos,
		TargetPart = sourcePart,
	})

	stopDrainLoop(player)
	_drainLoops[player] = task.spawn(function()
		local tickInterval = drainConfig.TickInterval
		local energyPerTick = drainConfig.EnergyPerSecond * tickInterval
		local maxBreakDist = drainConfig.Range + drainConfig.BreakRangeBuffer

		while true do
			task.wait(tickInterval)

			local currentState = PlayerCombatState.GetState(player)
			if not currentState or currentState.ActionState ~= "Draining" then
				break
			end

			local currentChar = player.Character
			local currentHum = if currentChar then currentChar:FindFirstChildOfClass("Humanoid") else nil
			local currentRoot = if currentChar then getRootPart(currentChar) else nil
			if not currentChar or not currentHum or currentHum.Health <= 0 or not currentRoot then
				endDrain(player, true)
				break
			end

			local currentSourcePos = getSourcePositionAndPart(sourceInstance)
			if not currentSourcePos or (currentSourcePos - currentRoot.Position).Magnitude > maxBreakDist then
				endDrain(player, true)
				break
			end

			if currentState.Energy >= currentState.MaxEnergy then
				endDrain(player, true)
				break
			end

			if acUnit and acState then
				if isAcDepleted(acUnit, os.clock()) or acState.Energy <= 0 then
					endDrain(player, true)
					break
				end
				local grant = math.min(energyPerTick, acState.Energy)
				acState.Energy = math.max(0, acState.Energy - grant)
				local newEnergy = PlayerCombatState.RestoreEnergy(player, grant)
				if acState.Energy <= 0 then
					depleteAcUnit(acUnit, player.UserId, currentSourcePos, sourcePart)
					endDrain(player, true)
					break
				end
				if newEnergy >= currentState.MaxEnergy then
					endDrain(player, true)
					break
				end
			else
				local newEnergy = PlayerCombatState.RestoreEnergy(player, energyPerTick)
				if newEnergy >= currentState.MaxEnergy then
					endDrain(player, true)
					break
				end
			end
		end

		if _drainLoops[player] == coroutine.running() then
			_drainLoops[player] = nil
		end
	end)
end

local function handleDrainStop(player: Player)
	endDrain(player, true)
end

local function onActionRequest(player: Player, rawPayload: unknown)
	if typeof(rawPayload) ~= "table" then
		return
	end

	local payloadTable = rawPayload :: { [string]: unknown }
	local rawActionId = payloadTable.ActionId
	if typeof(rawActionId) ~= "string" or not CombatConfig.AllowedActions[rawActionId] then
		return
	end

	local actionId = rawActionId :: CombatActionId
	local now = os.clock()

	if actionId == "ThrustersStart" then
		handleThrustersStart(player)
		return
	elseif actionId == "ThrustersStop" then
		handleThrustersStop(player)
		return
	elseif actionId == "ThunderDropImpact" then
		handleThunderDropImpact(player, now)
		return
	elseif actionId == "GrindStart" then
		handleGrindStart(player)
		return
	elseif actionId == "GrindStop" then
		handleGrindStop(player)
		return
	elseif actionId == "KineticThrow" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if aimTarget then
			handleKineticThrow(player, aimTarget, now)
		end
		return
	elseif actionId == "RadarPulse" then
		handleRadarPulse(player, now)
		return
	elseif actionId == "ToggleKarma" then
		local current = PlayerCombatState.GetKarmaAlignment(player)
		local nextValue = if current == "Good" then -75 else 75
		local nextAlign = PlayerCombatState.SetKarma(player, nextValue)
		AmpPropService.SetKarmaAlignment(player, nextAlign)
		return
	end

	local allowed = PlayerCombatState.CanStartAction(player, actionId, now)
	if not allowed then
		return
	end

	if actionId == "ToggleAmpEquip" then
		local cfg = CombatConfig.AmpEquip
		local equipped = not PlayerCombatState.IsAmpEquipped(player)
		local duration = if equipped then cfg.EquipDuration else cfg.UnequipDuration
		local accepted = if equipped then AmpPropService.EquipPersistent(player, cfg.EquipSwapDelay)
			else AmpPropService.UnequipPersistent(player, cfg.UnequipSwapDelay)
		if not accepted then
			return
		end
		PlayerCombatState.SetCooldown(player, actionId, cfg.Cooldown, now)
		PlayerCombatState.SetAmpEquipped(player, equipped)
		broadcastVfx({
			CasterUserId = player.UserId,
			ActionId = if equipped then "AmpEquip" else "AmpUnequip",
			Duration = duration,
		})
	elseif actionId == "AmpMelee" then
		if not PlayerCombatState.IsAmpEquipped(player) or not AmpPropService.IsInHand(player) then
			return
		end
		local aimDirection = sanitizeDirection(payloadTable.AimDirection)
		handleAmpMelee(player, aimDirection, now)
	elseif actionId == "LightningBolt" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleLightningBolt(player, aimTarget, now)
	elseif actionId == "Shockwave" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleShockwave(player, aimTarget, now)
	elseif actionId == "ShockGrenade" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleShockGrenade(player, aimTarget, now)
	elseif actionId == "IonicVortex" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleIonicVortex(player, aimTarget, now)
	elseif actionId == "KineticGrab" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleKineticGrab(player, aimTarget, now)
	elseif actionId == "LightningTether" then
		local aimTarget = isFiniteVector3(payloadTable.AimTarget)
		if not aimTarget then
			return
		end
		handleLightningTether(player, aimTarget, now)
	elseif actionId == "ThunderDropStart" then
		handleThunderDropStart(player, now)
	elseif actionId == "DrainStart" then
		handleDrainStart(player, now)
	elseif actionId == "DrainStop" then
		handleDrainStop(player)
	end
end

function CombatService.InterruptDrain(player: Player)
	endDrain(player, true)
end

function CombatService.Start(actionRemote: RemoteEvent, vfxRemote: RemoteEvent, syncRemote: RemoteEvent)
	_actionRemote = actionRemote
	_vfxRemote = vfxRemote

	PlayerCombatState.BindSyncRemote(syncRemote)
	PlayerCombatState.BindDrainInterrupt(function(player: Player)
		endDrain(player, true)
	end)
	actionRemote.OnServerEvent:Connect(onActionRequest)
	syncRemote.OnServerEvent:Connect(function(player: Player)
		PlayerCombatState.SyncToClient(player)
	end)

	if _projectileHeartbeatConn then
		_projectileHeartbeatConn:Disconnect()
	end
	_projectileHeartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		stepProjectiles(dt)
		stepGrenades(dt)
		stepGrinding(dt)
		stepVortices(dt)
		stepKineticHolds()
		stepBlastShards(dt)
	end)
end

function CombatService.CleanupPlayer(player: Player)
	_activeThunderDrops[player] = nil
	releaseKineticHold(player, true)
	handleGrindStop(player)
	endDrain(player, false)
	PlayerCombatState.RemovePlayer(player)
end

return CombatService
