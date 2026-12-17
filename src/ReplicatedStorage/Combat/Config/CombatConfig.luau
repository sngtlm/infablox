--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CombatTypes = require(ReplicatedStorage.Combat.Types.CombatTypes)

export type CombatConfigType = CombatTypes.CombatConfigType

local AmpMeleeSteps: { CombatTypes.AmpHitConfig } = table.freeze({
	-- Step 1: Quick opener swing
	table.freeze({
		Damage = 12,
		Cooldown = 0.26,
		CastRecovery = 0.20,
		EnergyCost = 0,
		EnergyGainOnHit = 4,
		Range = 7,
		HitboxSize = Vector3.new(6, 5.5, 7),
		StaggerDuration = 0.35,
		KnockbackSpeed = 16,
		KnockbackDuration = 0.10,
	}),
	-- Step 2: Follow-up cross swing
	table.freeze({
		Damage = 16,
		Cooldown = 0.28,
		CastRecovery = 0.22,
		EnergyCost = 0,
		EnergyGainOnHit = 6,
		Range = 7.5,
		HitboxSize = Vector3.new(6.5, 5.5, 7.5),
		StaggerDuration = 0.35,
		KnockbackSpeed = 20,
		KnockbackDuration = 0.10,
	}),
	-- Step 3: Charged Amp finisher
	table.freeze({
		Damage = 28,
		Cooldown = 0.45,
		CastRecovery = 0.30,
		EnergyCost = 0,
		EnergyGainOnHit = 10,
		Range = 8.5,
		HitboxSize = Vector3.new(7.5, 6, 8.5),
		StaggerDuration = 0.75,
		KnockbackSpeed = 48,
		KnockbackDuration = 0.16,
	}),
})

local CombatConfig: CombatConfigType = {
	DefaultMaxEnergy = 100,
	DefaultMaxHealth = 100,

	ComboWindowSeconds = 0.85,
	ComboResetCooldown = 0.45,
	MaxComboStep = #AmpMeleeSteps,

	AmpMelee = AmpMeleeSteps,
	AmpCombo = AmpMeleeSteps,

	LightningBolt = table.freeze({
		Damage = 18,
		Cooldown = 0.20,
		CastRecovery = 0.08,
		EnergyCost = 10,
		Range = 90,
		Speed = 180,
		ProjectileSpeed = 180,
		ProjectileRadius = 1.1,
		SkeletonFlashEveryHits = 5,
		KnockbackSpeed = 42,
		KnockbackDuration = 0.14,
	}),

	Shockwave = table.freeze({
		EnergyCost = 25,
		Cooldown = 1.6,
		CastRecovery = 0.25,
		Range = 28,
		ConeAngleDegrees = 65,
		Damage = 22,
		StaggerDuration = 0.9,
		KnockbackSpeed = 72,
		UpwardLift = 22,
		KnockbackDuration = 0.22,
		PhysicsImpulse = 85,
	}),

	ShockGrenade = table.freeze({
		EnergyCost = 30,
		Cooldown = 2.0,
		CastRecovery = 0.22,
		ThrowSpeed = 88,
		UpwardBoost = 16,
		Gravity = 95,
		FuseDuration = 1.15,
		Radius = 18,
		Damage = 40,
		StaggerDuration = 1.1,
		KnockbackSpeed = 75,
		UpwardLift = 26,
		PhysicsImpulse = 105,
		BounceRestitution = 0.45,
		MaxBounces = 2,
	}),

	Thrusters = table.freeze({
		MaxFallSpeed = -7.5,
		MaxHoverDuration = 3.5,
		AirControlSpeed = 24,
	}),

	ThunderDrop = table.freeze({
		MinHeight = 10,
		Cooldown = 2.5,
		DiveSpeed = 120,
		BaseRadius = 16,
		MaxRadius = 28,
		MaxScaleHeight = 60,
		BaseDamage = 28,
		MaxDamage = 55,
		StaggerDuration = 1.2,
		KnockbackSpeed = 80,
		UpwardLift = 28,
		PhysicsImpulse = 110,
	}),

	Grind = table.freeze({
		Tag = "GrindRail",
		SnapRadius = 4.5,
		GrindSpeed = 52,
		EnergyPerSecond = 22,
		JumpUpBoost = 42,
		JumpForwardBoost = 36,
		RegrabCooldown = 0.35,
		RailEndExitBoost = 28,
	}),

	IonicVortex = table.freeze({
		EnergyCost = 60,
		Cooldown = 12.0,
		CastRecovery = 0.55,
		Duration = 4.2,
		TravelSpeed = 24,
		PullRadius = 26,
		DamageRadius = 16,
		TickInterval = 0.25,
		DamagePerTick = 10,
		PullStrength = 58,
		SwirlStrength = 44,
		LiftSpeed = 24,
		FinalFlingSpeed = 95,
		PhysicsPullImpulse = 38,
	}),

	Parkour = table.freeze({
		WallDetectDistance = 3.2,
		LedgeClearanceHeight = 4.5,
		MinLedgeHeight = 1.2,
		MaxLedgeHeight = 5.5,
		MantleDuration = 0.24,
		LedgeHopUpVelocity = 42,
		LedgeHopCooldown = 0.30,
		ShimmySpeed = 12,
	}),

	KineticPulse = table.freeze({
		EnergyCost = 20,
		Cooldown = 1.4,
		GrabRange = 28,
		GrabConeDegrees = 55,
		HoldDistance = 10,
		HoldHeightOffset = 2.0,
		MaxHoldDuration = 5.0,
		ThrowSpeed = 125,
		UpwardBoost = 12,
		ImpactDamage = 35,
		ImpactRadius = 10,
		StaggerDuration = 1.0,
	}),

	BlastShard = table.freeze({
		Tag = "BlastShard",
		CollectRadius = 5.5,
		ShardsPerCore = 3,
		EnergyPerCore = 25,
		MaxBonusCores = 4,
	}),

	RadarPulse = table.freeze({
		Cooldown = 4.0,
		Range = 160,
		PingDuration = 3.5,
	}),

	LightningTether = table.freeze({
		EnergyCost = 15,
		Cooldown = 1.8,
		MaxRange = 85,
		PullSpeed = 95,
		MaxPullDuration = 0.65,
		ReleaseUpBoost = 32,
		StopDistance = 6.5,
	}),

	Karma = table.freeze({
		DefaultKarma = 50,
		MinKarma = -100,
		MaxKarma = 100,
		Palettes = table.freeze({
			Good = table.freeze({
				Core = Color3.fromRGB(235, 252, 255),
				Primary = Color3.fromRGB(65, 195, 255),
				Secondary = Color3.fromRGB(25, 115, 255),
				Light = Color3.fromRGB(80, 200, 255),
			}),
			Evil = table.freeze({
				Core = Color3.fromRGB(255, 235, 190),
				Primary = Color3.fromRGB(255, 55, 30),
				Secondary = Color3.fromRGB(255, 115, 20),
				Light = Color3.fromRGB(255, 75, 35),
			}),
		}),
	}),

	Drain = table.freeze({
		Range = 16,
		BreakRangeBuffer = 2,
		EnergyPerSecond = 35,
		Cooldown = 0.25,
		TickInterval = 0.1,
		SourceTag = "PowerSource",
	}),

	Stagger = table.freeze({
		DefaultDuration = 0.6,
	}),

	ElectricTarget = table.freeze({
		Tag = "ElectricTarget",
		ExplosionRadius = 16,
		ExplosionDamage = 40,
		ExplosionStaggerDuration = 0.9,
		ExplosionKnockbackSpeed = 52,
		ExplosionKnockbackDuration = 0.16,
		RespawnDelay = 8,
	}),

	Audio = table.freeze({
		LightningCast = table.freeze({
			SoundId = "rbxassetid://122898241692939", -- Dry, ultra-snappy electric spark snap
			Volume = 0.90,
			BasePitch = 1.12,
			PitchJitter = 0.08,
			RollOffMaxDistance = 95,
			Looped = false,
			StartTime = 0.02,
			MaxDuration = 0.18,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 5.5, MidGain = 2.5, HighGain = -0.5 }),
		}),
		LightningImpact = table.freeze({
			SoundId = "rbxassetid://9114237705", -- ProSoundEffects: Electric Arcing 6 (heavy arc impact)
			Volume = 0.90,
			BasePitch = 1.04,
			PitchJitter = 0.08,
			RollOffMaxDistance = 100,
			Looped = false,
			MaxDuration = 0.34,
			Eq = table.freeze({ LowGain = 6.5, MidGain = 2.5, HighGain = -1.0 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119992532", -- ProSoundEffects: Tesla Coil 3 (spark crackle)
				Volume = 0.26,
				BasePitch = 1.22,
				PitchJitter = 0.10,
				MaxDuration = 0.24,
				Eq = table.freeze({ LowGain = 2.0, MidGain = 1.5, HighGain = -2.0 }),
			}),
		}),
		AmpSwing1 = table.freeze({
			SoundId = "rbxassetid://9120972321", -- ProSoundEffects: Quick Swing Whoosh
			Volume = 0.68,
			BasePitch = 1.08,
			PitchJitter = 0.08,
			RollOffMaxDistance = 60,
			Looped = false,
			MaxDuration = 0.30,
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119992532", -- ProSoundEffects: Tesla Coil 3 (Amp arc crackle)
				Volume = 0.25,
				BasePitch = 1.14,
				PitchJitter = 0.08,
				MaxDuration = 0.22,
				Eq = table.freeze({ LowGain = 3.0, MidGain = 2.0, HighGain = -2.0 }),
			}),
		}),
		AmpSwing2 = table.freeze({
			SoundId = "rbxassetid://9120972321",
			Volume = 0.72,
			BasePitch = 1.22,
			PitchJitter = 0.08,
			RollOffMaxDistance = 60,
			Looped = false,
			MaxDuration = 0.30,
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119992532",
				Volume = 0.28,
				BasePitch = 1.26,
				PitchJitter = 0.08,
				MaxDuration = 0.24,
				Eq = table.freeze({ LowGain = 3.0, MidGain = 2.0, HighGain = -2.0 }),
			}),
		}),
		AmpSwing3 = table.freeze({
			SoundId = "rbxassetid://9120972321",
			Volume = 0.85,
			BasePitch = 0.82,
			PitchJitter = 0.06,
			RollOffMaxDistance = 75,
			Looped = false,
			MaxDuration = 0.38,
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9114236191", -- ProSoundEffects: Electric Arcing 2 (deeper finisher discharge)
				Volume = 0.45,
				BasePitch = 0.84,
				PitchJitter = 0.06,
				MaxDuration = 0.30,
				Eq = table.freeze({ LowGain = 6.5, MidGain = 2.5, HighGain = -1.0 }),
			}),
		}),
		AmpHit = table.freeze({
			SoundId = "rbxassetid://9114237693", -- ProSoundEffects: Electric Arcing 5 (contact discharge)
			Volume = 0.88,
			BasePitch = 0.96,
			PitchJitter = 0.08,
			RollOffMaxDistance = 75,
			Looped = false,
			MaxDuration = 0.30,
			Eq = table.freeze({ LowGain = 6.5, MidGain = 3.0, HighGain = -1.0 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119992532",
				Volume = 0.28,
				BasePitch = 1.15,
				PitchJitter = 0.08,
				MaxDuration = 0.24,
				Eq = table.freeze({ LowGain = 2.5, MidGain = 1.5, HighGain = -2.0 }),
			}),
		}),
		DrainLoop = table.freeze({
			SoundId = "rbxassetid://9114246115", -- ProSoundEffects: Electric Hum 15 (rising-pitch surge base)
			Volume = 0.58,
			BasePitch = 0.75,
			PitchJitter = 0.0,
			RollOffMaxDistance = 65,
			Looped = true,
			Eq = table.freeze({ LowGain = 5.0, MidGain = 2.0, HighGain = -1.5 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119993024", -- ProSoundEffects: Tesla Coil 2 (controlled crackling arc)
				Volume = 0.30,
				BasePitch = 0.92,
				PitchJitter = 0.0,
				Eq = table.freeze({ LowGain = 2.5, MidGain = 1.5, HighGain = -2.0 }),
			}),
		}),
		ElectricExplosion = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Thunder Clap boom
			Volume = 1.0,
			BasePitch = 0.92,
			PitchJitter = 0.05,
			RollOffMaxDistance = 150,
			Looped = false,
			Eq = table.freeze({ LowGain = 7.0, MidGain = 2.0, HighGain = -0.5 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9114237487", -- ProSoundEffects: Electric Arcing 4 (wide discharge)
				Volume = 0.50,
				BasePitch = 0.88,
				PitchJitter = 0.06,
				MaxDuration = 0.55,
				Eq = table.freeze({ LowGain = 5.0, MidGain = 2.0, HighGain = -1.5 }),
			}),
		}),
		Shockwave = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Punchy concussive thunder blast
			Volume = 0.95,
			BasePitch = 1.24,
			PitchJitter = 0.06,
			RollOffMaxDistance = 120,
			Looped = false,
			MaxDuration = 0.45,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 6.5, MidGain = 3.0, HighGain = -1.0 }),
		}),
		ThrustersLoop = table.freeze({
			SoundId = "rbxassetid://9114246115", -- Clean continuous electric hum/jet loop
			Volume = 0.48,
			BasePitch = 1.18,
			PitchJitter = 0.0,
			RollOffMaxDistance = 70,
			Looped = true,
			Eq = table.freeze({ LowGain = 4.0, MidGain = 2.5, HighGain = -1.5 }),
		}),
		ThunderDropImpact = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Heavy thunderclap slam boom
			Volume = 1.0,
			BasePitch = 0.84,
			PitchJitter = 0.05,
			RollOffMaxDistance = 160,
			Looped = false,
			MaxDuration = 0.65,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 7.5, MidGain = 2.5, HighGain = -0.5 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9114237487", -- Wide electric discharge crack
				Volume = 0.50,
				BasePitch = 0.90,
				PitchJitter = 0.06,
				MaxDuration = 0.55,
				Eq = table.freeze({ LowGain = 5.0, MidGain = 2.0, HighGain = -1.5 }),
			}),
		}),
		GrenadeThrow = table.freeze({
			SoundId = "rbxassetid://9120972321", -- Crisp lob whoosh
			Volume = 0.72,
			BasePitch = 1.18,
			PitchJitter = 0.08,
			RollOffMaxDistance = 65,
			Looped = false,
			MaxDuration = 0.25,
		}),
		GrenadeBeep = table.freeze({
			SoundId = "rbxassetid://122898241692939", -- Short high-voltage charge chirp
			Volume = 0.55,
			BasePitch = 1.65,
			PitchJitter = 0.06,
			RollOffMaxDistance = 75,
			Looped = false,
			StartTime = 0.02,
			MaxDuration = 0.10,
		}),
		GrenadeDetonate = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Punchy electric blast
			Volume = 0.98,
			BasePitch = 1.05,
			PitchJitter = 0.05,
			RollOffMaxDistance = 150,
			Looped = false,
			MaxDuration = 0.55,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 7.0, MidGain = 2.5, HighGain = -0.5 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9114237487", -- Electric discharge crack
				Volume = 0.45,
				BasePitch = 0.96,
				PitchJitter = 0.06,
				MaxDuration = 0.45,
				Eq = table.freeze({ LowGain = 4.5, MidGain = 2.0, HighGain = -1.5 }),
			}),
		}),
		GrindLoop = table.freeze({
			SoundId = "rbxassetid://9114246115", -- Continuous electric rail grind hum
			Volume = 0.50,
			BasePitch = 1.38,
			PitchJitter = 0.0,
			RollOffMaxDistance = 75,
			Looped = true,
			Eq = table.freeze({ LowGain = 3.5, MidGain = 3.0, HighGain = -1.0 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119993024", -- Subtle rail spark crackle
				Volume = 0.22,
				BasePitch = 1.25,
				PitchJitter = 0.0,
				Eq = table.freeze({ LowGain = 2.0, MidGain = 1.5, HighGain = -2.0 }),
			}),
		}),
		IonicVortexCast = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Heavy thunderclap storm release
			Volume = 1.0,
			BasePitch = 0.78,
			PitchJitter = 0.04,
			RollOffMaxDistance = 180,
			Looped = false,
			MaxDuration = 0.65,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 7.5, MidGain = 2.5, HighGain = -0.5 }),
		}),
		IonicVortexLoop = table.freeze({
			SoundId = "rbxassetid://9114246115", -- Roaring electric tornado hum
			Volume = 0.68,
			BasePitch = 0.72,
			PitchJitter = 0.0,
			RollOffMaxDistance = 140,
			Looped = true,
			Eq = table.freeze({ LowGain = 6.0, MidGain = 2.0, HighGain = -1.5 }),
			SecondaryLayer = table.freeze({
				SoundId = "rbxassetid://9119993024", -- Storm lightning crackle
				Volume = 0.35,
				BasePitch = 0.85,
				PitchJitter = 0.0,
				Eq = table.freeze({ LowGain = 3.0, MidGain = 1.5, HighGain = -2.0 }),
			}),
		}),
		KineticGrabLoop = table.freeze({
			SoundId = "rbxassetid://9114246115", -- Clean continuous magnetic/electric hum
			Volume = 0.45,
			BasePitch = 0.92,
			PitchJitter = 0.0,
			RollOffMaxDistance = 70,
			Looped = true,
			Eq = table.freeze({ LowGain = 4.5, MidGain = 2.0, HighGain = -2.0 }),
		}),
		KineticThrow = table.freeze({
			SoundId = "rbxassetid://133005872302726", -- Punchy concussive release snap
			Volume = 0.88,
			BasePitch = 1.42,
			PitchJitter = 0.06,
			RollOffMaxDistance = 110,
			Looped = false,
			MaxDuration = 0.35,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 6.0, MidGain = 3.0, HighGain = -1.0 }),
		}),
		ShardCollect = table.freeze({
			SoundId = "rbxassetid://122898241692939", -- Bright crystalline electric chime
			Volume = 0.85,
			BasePitch = 1.85,
			PitchJitter = 0.05,
			RollOffMaxDistance = 80,
			Looped = false,
			StartTime = 0.02,
			MaxDuration = 0.24,
			Eq = table.freeze({ LowGain = 1.0, MidGain = 3.5, HighGain = 4.0 }),
		}),
		RadarPulse = table.freeze({
			SoundId = "rbxassetid://9114246115", -- Deep sonar/electric wave ping
			Volume = 0.85,
			BasePitch = 0.62,
			PitchJitter = 0.02,
			RollOffMaxDistance = 120,
			Looped = false,
			MaxDuration = 0.60,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 5.5, MidGain = 3.0, HighGain = -1.5 }),
		}),
		TetherFire = table.freeze({
			SoundId = "rbxassetid://122898241692939", -- Snappy high-voltage whip/zip
			Volume = 0.90,
			BasePitch = 1.32,
			PitchJitter = 0.06,
			RollOffMaxDistance = 110,
			Looped = false,
			StartTime = 0.02,
			MaxDuration = 0.35,
			ReplacePrevious = true,
			Eq = table.freeze({ LowGain = 5.0, MidGain = 3.0, HighGain = -0.5 }),
		}),
	}),

	AllowedActions = table.freeze({
		AmpMelee = true,
		LightningBolt = true,
		Shockwave = true,
		ShockGrenade = true,
		DrainStart = true,
		DrainStop = true,
		ThrustersStart = true,
		ThrustersStop = true,
		ThunderDropStart = true,
		ThunderDropImpact = true,
		GrindStart = true,
		GrindStop = true,
		IonicVortex = true,
		KineticGrab = true,
		KineticThrow = true,
		RadarPulse = true,
		LightningTether = true,
		ToggleKarma = true,
	}),
}

return table.freeze(CombatConfig)
