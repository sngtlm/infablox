--!strict

export type ActionState = "Idle" | "Attacking" | "Staggered" | "Draining"

export type KarmaAlignment = "Good" | "Evil"

export type KarmaPalette = {
	Core: Color3,
	Primary: Color3,
	Secondary: Color3,
	Light: Color3,
}

export type KarmaConfig = {
	DefaultKarma: number,
	MinKarma: number,
	MaxKarma: number,
	Palettes: {
		Good: KarmaPalette,
		Evil: KarmaPalette,
	},
}

export type CombatActionId =
	"AmpMelee"
	| "LightningBolt"
	| "Shockwave"
	| "ShockGrenade"
	| "DrainStart"
	| "DrainStop"
	| "ThrustersStart"
	| "ThrustersStop"
	| "ThunderDropStart"
	| "ThunderDropImpact"
	| "GrindStart"
	| "GrindStop"
	| "IonicVortex"
	| "KineticGrab"
	| "KineticThrow"
	| "RadarPulse"
	| "LightningTether"
	| "ToggleKarma"
	| "ToggleAmpEquip"

export type VfxEventId =
	CombatActionId
	| "AmpEquip"
	| "AmpUnequip"
	| "LightningBoltImpact"
	| "ShockGrenadeThrow"
	| "ShockGrenadeBounce"
	| "ShockGrenadeDetonate"
	| "IonicVortexStart"
	| "IonicVortexEnd"
	| "KineticGrabStart"
	| "KineticGrabEnd"
	| "BlastShardCollected"
	| "ElectricExplosion"
	| "AcDepleted"

export type CombatStateSnapshot = {
	AmpEquipped: boolean,
	Energy: number,
	MaxEnergy: number,
	Health: number,
	MaxHealth: number,
	ActionState: ActionState,
	ComboStep: number,
	Karma: number,
	KarmaAlignment: KarmaAlignment,
	BlastShards: number,
}

export type ActionRequestPayload = {
	ActionId: CombatActionId,
	AimDirection: Vector3?,
	AimTarget: Vector3?,
}

export type TargetStaggeredPayload = {
	TargetModel: Model,
	Position: Vector3,
	StaggerDuration: number,
}

export type VfxBroadcastPayload = {
	CasterUserId: number,
	ActionId: VfxEventId,
	KarmaAlignment: KarmaAlignment?,
	ComboStep: number?,
	Origin: Vector3?,
	Direction: Vector3?,
	Forward: Vector3?,
	Speed: number?,
	MaxRange: number?,
	ProjectileId: number?,
	HitPosition: Vector3?,
	HitPositions: { Vector3 }?,
	HitTargets: { Model }?,
	DidHit: boolean?,
	TriggerSkeletonFlash: boolean?,
	SourcePosition: Vector3?,
	TargetPart: BasePart?,
	TargetModel: Model?,
	Duration: number?,
	Radius: number?,
}

export type AmpHitConfig = {
	Damage: number,
	Cooldown: number,
	CastRecovery: number,
	EnergyCost: number,
	EnergyGainOnHit: number,
	Range: number,
	HitboxSize: Vector3,
	StaggerDuration: number,
	KnockbackSpeed: number,
	KnockbackDuration: number,
}

export type BoltConfig = {
	Damage: number,
	Cooldown: number,
	CastRecovery: number,
	EnergyCost: number,
	Range: number,
	Speed: number,
	ProjectileSpeed: number,
	ProjectileRadius: number,
	SkeletonFlashEveryHits: number,
	KnockbackSpeed: number,
	KnockbackDuration: number,
}

export type DrainConfig = {
	Range: number,
	BreakRangeBuffer: number,
	EnergyPerSecond: number,
	Cooldown: number,
	TickInterval: number,
	SourceTag: string,
	DrainableAcTag: string,
	ClimbDrainRange: number,
	AcEnergyCapacity: number,
	AcRechargeCooldown: number,
}

export type StaggerConfig = {
	DefaultDuration: number,
}

export type ShockwaveConfig = {
	EnergyCost: number,
	Cooldown: number,
	CastRecovery: number,
	Range: number,
	ConeAngleDegrees: number,
	Damage: number,
	StaggerDuration: number,
	KnockbackSpeed: number,
	UpwardLift: number,
	KnockbackDuration: number,
	PhysicsImpulse: number,
}

export type ThrustersConfig = {
	MaxFallSpeed: number,
	MaxHoverDuration: number,
	AirControlSpeed: number,
}

export type ThunderDropConfig = {
	MinHeight: number,
	Cooldown: number,
	DiveSpeed: number,
	BaseRadius: number,
	MaxRadius: number,
	MaxScaleHeight: number,
	BaseDamage: number,
	MaxDamage: number,
	StaggerDuration: number,
	KnockbackSpeed: number,
	UpwardLift: number,
	PhysicsImpulse: number,
}

export type ShockGrenadeConfig = {
	EnergyCost: number,
	Cooldown: number,
	CastRecovery: number,
	ThrowSpeed: number,
	UpwardBoost: number,
	Gravity: number,
	FuseDuration: number,
	Radius: number,
	Damage: number,
	StaggerDuration: number,
	KnockbackSpeed: number,
	UpwardLift: number,
	PhysicsImpulse: number,
	BounceRestitution: number,
	MaxBounces: number,
}

export type GrindConfig = {
	Tag: string,
	SnapRadius: number,
	GrindSpeed: number,
	GrindCoastSpeed: number,
	GrindBoostSpeed: number,
	GrindBoostAccel: number,
	GrindBoostDecel: number,
	EnergyPerSecond: number,
	JumpUpBoost: number,
	JumpForwardBoost: number,
	RegrabCooldown: number,
	RailEndExitBoost: number,
}

export type IonicVortexConfig = {
	EnergyCost: number,
	Cooldown: number,
	CastRecovery: number,
	Duration: number,
	TravelSpeed: number,
	PullRadius: number,
	DamageRadius: number,
	TickInterval: number,
	DamagePerTick: number,
	PullStrength: number,
	SwirlStrength: number,
	LiftSpeed: number,
	FinalFlingSpeed: number,
	PhysicsPullImpulse: number,
}

export type MovementConfig = {
	WalkSpeed: number,
	SprintSpeed: number,
	AimWalkSpeed: number,
	BackpedalSpeed: number,
	BackwardDotThreshold: number,
	MoveIntentThreshold: number,
	IdleSpeedThreshold: number,
	RunEnterSpeed: number,
	RunExitSpeed: number,
	WalkRefSpeed: number,
	BackpedalRefSpeed: number,
	RunRefSpeed: number,
	MinWalkRate: number,
	MaxWalkRate: number,
	MinRunRate: number,
	MaxRunRate: number,
	JumpMinHoldDuration: number,
	JumpToFallVelY: number,
	WallJumpHoldDuration: number,
	FadeTimes: {
		Idle: number,
		Walk: number,
		WalkBack: number,
		Run: number,
		Jump: number,
		WallJump: number,
		Fall: number,
	},
}

export type CameraConfig = {
	DefaultFov: number,
	SprintFov: number,
	AimFov: number,
	DrainFov: number,
	DefaultOffset: Vector3,
	SprintOffset: Vector3,
	AimOffset: Vector3,
	DrainOffset: Vector3,
	BlendSpeed: number,
	YawTurnSpeed: number,
	WallJumpFovBoost: number,
	WallJumpPulseDuration: number,
}

export type ParkourConfig = {
	WallJumpDetectDistance: number,
	WallJumpUpVelocity: number,
	WallJumpPushVelocity: number,
	WallJumpAlongVelocity: number,
	WallJumpCooldown: number,
	WallJumpMaxNormalY: number,
	WallJumpRayCount: number,
	WallDetectDistance: number,
	LedgeClearanceHeight: number,
	MinLedgeHeight: number,
	MaxLedgeHeight: number,
	MantleDuration: number,
	LedgeHopUpVelocity: number,
	LedgeJumpUpVelocity: number,
	LedgeJumpGravityScale: number,
	LedgeHopCooldown: number,
	LedgeJumpWindup: number,
	LedgeSideHopWindup: number,
	LedgeSideHopVelocity: number,
	LedgeSideHopUpVelocity: number,
	LedgeGrabSettleTime: number,
	NarrowLedgeMaxWidth: number,
	ShimmySpeed: number,
}

export type PoleRideConfig = {
	Tag: string,
	GlowTag: string,
	DetectRadius: number,
	RideOffset: number,
	PoleRideStartSpeed: number,
	PoleRideSpeed: number,
	PoleRideAccel: number,
	PoleLaunchUpVelocity: number,
	PoleLaunchForwardVelocity: number,
	KickoffUpVelocity: number,
	KickoffPushVelocity: number,
	RegrabCooldown: number,
}

export type KineticPulseConfig = {
	EnergyCost: number,
	Cooldown: number,
	GrabRange: number,
	GrabConeDegrees: number,
	HoldDistance: number,
	HoldHeightOffset: number,
	MaxHoldDuration: number,
	ThrowSpeed: number,
	UpwardBoost: number,
	ImpactDamage: number,
	ImpactRadius: number,
	StaggerDuration: number,
}

export type BlastShardConfig = {
	Tag: string,
	CollectRadius: number,
	ShardsPerCore: number,
	EnergyPerCore: number,
	MaxBonusCores: number,
}

export type RadarPulseConfig = {
	Cooldown: number,
	Range: number,
	PingDuration: number,
}

export type LightningTetherConfig = {
	EnergyCost: number,
	Cooldown: number,
	MaxRange: number,
	PullSpeed: number,
	MaxPullDuration: number,
	ReleaseUpBoost: number,
	StopDistance: number,
}

export type ElectricTargetConfig = {
	Tag: string,
	ExplosionRadius: number,
	ExplosionDamage: number,
	ExplosionStaggerDuration: number,
	ExplosionKnockbackSpeed: number,
	ExplosionKnockbackDuration: number,
	RespawnDelay: number,
}

export type SoundEqSpec = {
	LowGain: number,
	MidGain: number,
	HighGain: number,
}

export type SoundLayerSpec = {
	SoundId: string,
	Volume: number,
	BasePitch: number,
	PitchJitter: number,
	StartTime: number?,
	MaxDuration: number?,
	Distortion: number?,
	Eq: SoundEqSpec?,
}

export type SoundSpec = {
	SoundId: string,
	Volume: number,
	BasePitch: number,
	PitchJitter: number,
	RollOffMaxDistance: number,
	Looped: boolean,
	StartTime: number?,
	MaxDuration: number?,
	ReplacePrevious: boolean?,
	Distortion: number?,
	Eq: SoundEqSpec?,
	SecondaryLayer: SoundLayerSpec?,
}

export type AudioConfig = {
	LightningCast: SoundSpec,
	LightningImpact: SoundSpec,
	WallJump: SoundSpec,
	LedgeGrab: SoundSpec,
	AmpSwing1: SoundSpec,
	AmpSwing2: SoundSpec,
	AmpSwing3: SoundSpec,
	AmpHit: SoundSpec,
	DrainLoop: SoundSpec,
	ElectricExplosion: SoundSpec,
	Shockwave: SoundSpec,
	ThrustersLoop: SoundSpec,
	ThunderDropImpact: SoundSpec,
	GrenadeThrow: SoundSpec,
	GrenadeBeep: SoundSpec,
	GrenadeDetonate: SoundSpec,
	GrindLoop: SoundSpec,
	GrindBoostLoop: SoundSpec,
	IonicVortexCast: SoundSpec,
	IonicVortexLoop: SoundSpec,
	KineticGrabLoop: SoundSpec,
	KineticThrow: SoundSpec,
	ShardCollect: SoundSpec,
	RadarPulse: SoundSpec,
	TetherFire: SoundSpec,
	PoleRideLoop: SoundSpec,
	PoleLaunch: SoundSpec,
}

export type AnimationsConfig = {
	AmpEquip: string,
	AmpUnequip: string,
	AmpDraw: string,
	AmpSwing1: string,
	AmpSwing2: string,
	AmpSwing3: string,
	LedgeHangIdle: string,
	LedgeJumpCoil: string,
	LedgeJumpUp: string,
	LedgeShimmyLeft: string,
	LedgeShimmyRight: string,
	LedgeReachLeft: string,
	LedgeReachRight: string,
	LedgeAimLeft: string,
	LedgeAimRight: string,
	LedgeMantle: string,
	RailSlideEnter: string,
	RailSlideLoop: string,
	RailSlideBoost: string,
	RailSlideLeanLeft: string,
	RailSlideLeanRight: string,
	RailSlideJump: string,
}

export type AmpEquipConfig = {
	Cooldown: number,
	EquipDuration: number,
	EquipSwapDelay: number,
	UnequipDuration: number,
	UnequipSwapDelay: number,
}

export type ElectricVfxConfig = {
	BurstLifetime: number,
	ArcLifetime: number,
	FlashBrightness: number,
	FlashRange: number,
	ArcCount: number,
	SparkCount: number,
	WallRadius: number,
	BootLifetime: number,
	SlashRadius: number,
	SlamRadius: number,
	SlashLifetime: number,
	SlashTilt: number,
	SlashSweep: number,
	FinisherDelay: number,
	ImpactRadius: number,
	MuzzleRadius: number,
	JetRadius: number,
	TetherRadius: number,
	BoltLength: number,
	BoltWidth: number,
	HelixDiameter: number,
	HelixHeight: number,
	HelixSpeed: number,
	ComboFade: number,
}

export type CombatConfigType = {
	ElectricVfx: ElectricVfxConfig,
	AmpEquip: AmpEquipConfig,
	DefaultMaxEnergy: number,
	DefaultMaxHealth: number,
	ComboWindowSeconds: number,
	ComboResetCooldown: number,
	MaxComboStep: number,
	AmpMelee: { AmpHitConfig },
	AmpCombo: { AmpHitConfig },
	LightningBolt: BoltConfig,
	Shockwave: ShockwaveConfig,
	ShockGrenade: ShockGrenadeConfig,
	Thrusters: ThrustersConfig,
	ThunderDrop: ThunderDropConfig,
	Grind: GrindConfig,
	IonicVortex: IonicVortexConfig,
	Movement: MovementConfig,
	Camera: CameraConfig,
	Parkour: ParkourConfig,
	PoleRide: PoleRideConfig,
	KineticPulse: KineticPulseConfig,
	BlastShard: BlastShardConfig,
	RadarPulse: RadarPulseConfig,
	LightningTether: LightningTetherConfig,
	Karma: KarmaConfig,
	Drain: DrainConfig,
	Stagger: StaggerConfig,
	ElectricTarget: ElectricTargetConfig,
	Audio: AudioConfig,
	Animations: AnimationsConfig,
	AllowedActions: { [string]: boolean },
}

return {}
