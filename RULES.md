# Combat System Engineering Rules

These rules govern all Luau code in this third-person action combat project (inFAMOUS 2-inspired electric & Amp combat). Every contributor and script must adhere to them without exception.

---

## 1. Strict Client / Server Authority Separation

- **Client responsibilities (presentation & intent only):**
  - Capture player input (using Roblox's Input Action System or bound input controllers) and send **intent** to the server (e.g., `"AmpMelee"`, `"LightningBolt"`, `"DrainStart"`, `"DrainStop"`).
  - Render local VFX, SFX, camera feedback, HUD updates, and animation cues triggered by server-approved broadcasts or local cosmetic anticipation.
  - **Never** calculate, apply, or authoritatively track damage, cooldown expiration, energy deduction/regeneration, hit validation, or combat state transitions (`Idle`, `Attacking`, `Staggered`, `Draining`).

- **Server responsibilities (single source of truth):**
  - Authoritatively own and mutate all combat state (`Energy`, `MaxEnergy`, `Health`, `ActionState`, combo step/window, and per-action cooldowns) inside `ServerScriptService/Combat/State/PlayerCombatState`.
  - Validate every incoming combat action against the player's current `ActionState`, cooldown timers, `Energy` balance, character liveness, and spatial/range constraints before applying effects.
  - Perform all hit/damage resolution and modify target health exclusively on the server.
  - Broadcast approved VFX/state updates back to clients so visuals stay synchronized with server truth.

---

## 2. Networking & Zero Client-to-Client Mutation

- **No direct client-to-client state mutation:**
  - A client must never modify another player's character, `Humanoid`, attributes, or combat state directly.
  - Clients must never rely on replicated client-owned values (such as client-written `NumberValue`s or attributes) for combat decisions.

- **Validated Remote boundary:**
  - All combat actions flow exclusively through explicitly defined `RemoteEvent` / `RemoteFunction` instances under `ReplicatedStorage/Combat/Remotes`.
  - **Never trust client payloads.** Every server listener must type-check (`typeof`), whitelist-validate enum/action IDs, reject NaN/infinite/out-of-range numbers, and rate-limit or cooldown-gate every request.
  - Clients send *what action they want to attempt* and minimal aiming context (e.g., aim direction unit vector), never damage numbers, energy costs, cooldown durations, or target health deltas.
  - Server-to-client remotes (`CombatStateSync`, `CombatVfxBroadcast`) are strictly one-way read-only snapshots and visual cues.

---

## 3. Modularity & Strict Luau Typing (`--!strict`)

- **Strict mode required:**
  - Every `.luau` script (`Script`, `LocalScript`, and `ModuleScript`) **must** begin with `--!strict` on line 1.
  - Export shared data contracts, unions, and interfaces from `ReplicatedStorage/Combat/Types/CombatTypes.luau` rather than duplicating type definitions across scripts.
  - Avoid `any` unless strictly required at an untrusted `RemoteEvent` boundary, where incoming `unknown` arguments must be narrowed with runtime `typeof` guards before use.

- **Single-responsibility modules:**
  - Keep configuration data (`CombatConfig`) pure, immutable (`table.freeze`), and free of side effects.
  - Keep state management (`PlayerCombatState`) decoupled from input handling and VFX rendering.
  - Entry-point scripts (`CombatServer.server.luau`, `CombatClient.client.luau`) should remain thin bootstrappers that wire services/controllers together and contain no gameplay formulas.

---

## 4. State Machine & Configuration Invariants

- All tunable combat numbers (damage values, cooldowns, energy costs, combo windows, drain rates) live in `ReplicatedStorage/Combat/Config/CombatConfig`—never hardcoded inside controllers or handlers.
- Valid `ActionState` values are strictly `"Idle" | "Attacking" | "Staggered" | "Draining"`.
- A player in `"Staggered"` cannot initiate attacks or draining until the server clears the stagger state.
- Clean up all per-player state and connections on `Players.PlayerRemoving` to prevent memory leaks.

---

## 5. Role & Asset Boundaries

- **Codex 6.3 Astra** owns 3D models, environment geometry (`Workspace/CityBlockout`, custom props, Amp mesh, Blast Shard meshes), and custom keyframe animations.
- **Antigravity** owns Luau gameplay systems (`ReplicatedStorage/Combat`, `ServerScriptService/Combat`, `StarterPlayerScripts/Combat`), VFX, SFX, HUD, and wiring asset IDs.
- **Animation Handoff:** Keep procedural poses in `CombatAnimationController.luau` as fallbacks, and read custom `AnimationId`s from `CombatConfig.Animations` so Astra's animations can be swapped in cleanly without rewriting controller logic.
- **Model Handoff:** Scripts must target `CollectionService` tags (`GrindRail`, `PowerSource`, `BlastShard`, `ElectricTarget`) and standard rig parts rather than hardcoding geometry internals, so Astra can freely upgrade meshes and buildings without breaking combat scripts.
