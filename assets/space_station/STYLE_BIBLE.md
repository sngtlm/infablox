# InfaBlox Space Station — Master Style Bible & Modular Asset Standards

This document defines the canonical architectural language, modular snap grid, shared PBR material system, pivot/export conventions, and hard-surface quality standards for the **InfaBlox Orbital Space Station** environment asset library. All future packs (Packs 4–7) **must** adhere to these exact datum lines, material names, clearance rules, and pivot conventions so every asset snaps seamlessly with Packs 1–3.

---

## 1. Aesthetic Direction — "Spacious Far-Galaxy Orbital Station"

- **Architectural Identity:** Monumental, sleek deep-space orbital infrastructure combining clean satin-white ceramic composite armor plating with heavy gunmetal titanium structural ribs, machined brushed-steel mechanical detailing, anodized hazard-brass utility accents, recessed cyan strip lighting, and dark space-grade armored glazing.
- **inFAMOUS 2 Traversal & Combat Readability:**
  - **High-Contrast Material Hierarchy:** Bright ceramic-white structural bays separate cleanly from dark titanium framing and high-contrast traversal landmarks.
  - **Climb & Parkour Cues:** Dedicated climbable surfaces (`W09_Parkour_ClimbWall`) deliberately invert to a dark titanium body with bold, protruding brushed-steel ledges trimmed in anodized hazard brass (`MAT_Accent_HazardBrass`) spaced at clean `4`-stud vertical intervals (`Y = 4, 8, 12` studs in Roblox).
  - **Vertical & Grapple Landmarks:** Double-height `32`-stud atrium columns (`W08_Atrium_Column`) feature vertical fluted ribs for wall-jumping and a `360°` mid-height glowing cyan collar (`Z = 16` studs) with cardinal brass tether anchor lugs for Lightning Tether readability.
  - **Battle-Damaged Storytelling:** Damaged variants hot-swap 1:1 with standard pieces while exposing believable internal engineering—recessed dark structural I-beams, internal truss bracing, severed/bent brushed-steel and brass conduit pipes, and jagged fractured armor or glass edges.

---

## 2. Scale, Coordinate System & Export Conventions

| Standard | Specification |
| :--- | :--- |
| **Unit Scale** | `1 Blender unit = 1 Roblox stud` (reference: R15 character ≈ `5.5` studs tall) |
| **Standard Wall Module** | `16` studs wide (`X ∈ [-8, +8]`) × `16` studs tall (`Z ∈ [0, 16]`) |
| **Double-Height Atrium Module** | `16` studs wide (`X ∈ [-8, +8]`) × `32` studs tall (`Z ∈ [0, 32]`) |
| **Pillar / Trim Grid Increment** | `4`-stud modular increments (`4 × 16 × 4` corner pillars, `6 × 32 × 6` atrium columns, `12 × 32 × 6` buttresses) |
| **Pivot Origin** | **Bottom-center `(0, 0, 0)`**, resting flat on `Z = 0` (`min_Z = 0.000`) |
| **Forward Axis** | Facing forward along **`-Y`** in Blender → exported via `axis_forward='-Z'`, `axis_up='Y'` so front maps cleanly to Roblox **`-Z`** (`LookVector`) and up maps to **`+Y`** |
| **Transforms & Topology** | Applied transforms (`Loc = (0,0,0)`, `Rot = (0,0,0)`, `Scale = (1,1,1)`), outward-facing normals, zero ngons (`≤ 4` verts per face for clean tangent space), zero duplicate vertices (`remove_doubles` at `2e-4`), zero degenerate/zero-area faces, zero loose geometry, zero non-manifold edges, zero Z-fighting coplanar faces (`0` pairs `< 0.03` studs) |
| **Viewport & Camera Depth Precision** | Because `1 BU = 1 stud` (`16–32`-unit assets across `100+`-unit grids), **every `VIEW_3D` space and scene camera** in all pack `.blend` files MUST use **`clip_start = 0.25`** (or `0.5`) and **`clip_end = 1000.0`** — never `0.001` or `0.01`, which destroys 24-bit Z-buffer precision in real-time rasterizers |
| **UV Mapping** | Non-distorted triplanar box-projected UVs scaled at **`1 UV tile = 8 studs`** for seamless Roblox `SurfaceAppearance` compatibility |
| **FBX Export Settings** | `global_scale=1.0`, `apply_unit_scale=True`, `apply_scale_options='FBX_SCALE_ALL'`, `axis_forward='-Z'`, `axis_up='Y'`, `mesh_smooth_type='FACE'`, `use_tspace=True`, `bake_anim=False` |

---

## 3. Universal Horizontal Datum Lines & Modular Snap Grammar

Every modular wall, pillar, archway, doorway, and atrium bay aligns to these shared vertical datum heights (Blender `Z` / Roblox `Y`):

| Elevation (studs) | Structural Band | Cross-Asset Snap Alignment |
| :--- | :--- | :--- |
| **`0.00 – 1.40`** | Sloped Titanium Baseboard Plinth | Shared across `W01`, `W02`, `W03`, `W04`, `W05`, `W06`, `W07`, `W09`, `W10`, `W11` |
| **`1.40 – 1.65`** | Brushed-Steel Kick Groove | Continuous reveal groove + brass pilaster collar lock at `1.32 – 1.72` |
| **`1.65 – 5.58`** | Lower Armor Dado Zone | Ceramic armor bays / louver vents / observation sill substructure |
| **`5.58 – 6.18`** | Mid-Belt Structural Rail | Aligns directly with **`W02_Parapet_HalfWall` top mantle (`6.0` studs)**, `W07` center brass ring, and `W04` pier collar |
| **`6.18 – 13.60`** | Hero Architectural Zone | Hatches (`W01`), viewports (`W03`), power conduits (`W05`), climb ledges (`W09`), doorway/arch portals (`W10`/`W11`) |
| **`13.60 – 14.30`** | Upper Recessed Cyan Light Cove | Continuous recessed `MAT_Emissive_StationCyan` strip light with divider ribs |
| **`14.30 – 16.00`** | Crown Cornice Header | Aligns directly with **`W04` Mid-Deck Cross-Truss Transom (`14.75 – 17.25`)** and **`W08` Glowing Tether Collar (`14.60 – 17.40`)** |
| **`16.00 – 32.00`** | Double-Height Atrium Zone | Soaring bays (`W04`), fluted upper shaft (`W08`), swept truss buttress (`W12`); unified crown cornice at **`32.00`** |
| **`X = ±8.00`** | Flush Vertical Half-Pilasters | `0.88`-stud half-pilasters on both ends of every `16`-wide wall fuse cleanly into a `1.76`-stud structural rib when snapped edge-to-edge |

---

## 4. Shared PBR Material Library (Reusable Across Packs 1–7)

All assets share these exact 9 named Blender materials (8 core architectural/emissive/glazing materials from Pack 1 plus the canonical 9th translucent energy shield material added in Pack 3). Do not rename or duplicate material datablocks across packs.

| Blender Material Name | Hex Swatch | Metallic | Roughness | Extra PBR / Emission | Intended Usage |
| :--- | :--- | :---: | :---: | :--- | :--- |
| `MAT_Hull_CeramicWhite` | `#D6DCE2` | `0.15` | `0.38` | Clearcoat `0.14` (Roughness `0.26`) | Primary satin off-white composite armor panels, hatch doors, column shafts, swept fins |
| `MAT_Frame_TitaniumDark` | `#2B323B` | `0.82` | `0.42` | — | Structural pilasters, baseboards, cornices, window frames, climb wall core, arch ribs |
| `MAT_Trim_BrushedSteel` | `#6B7685` | `0.88` | `0.30` | — | Machined trim fascias, vertical power conduits, trusses, sill ledges, louvers, hex bolts |
| `MAT_Accent_HazardBrass` | `#C98A32` | `0.70` | `0.35` | — | Parkour handhold edge trim, parapet rail inlays, tether lugs, collar rings, conduit insulators |
| `MAT_Glass_Viewport` | `#0E1B26` | `0.08` | `0.08` | Alpha `0.65`, Transmission `0.22`, IOR `1.52`, Coat `0.85`; EEVEE `surface_render_method='DITHERED'`, `use_transparency_overlap=False` | Armored space-grade viewport glazing & shattered glass shards (solid thickness `≥ 0.08` studs; `0.14–0.28` studs across Packs 1–3) |
| `MAT_Emissive_StationCyan` | `#5CE1FF` | `0.00` | `0.20` | Emission `#5CE1FF`, Strength `4.5` | Recessed cove strip lighting, conduit plasma channels, archway vault lights, tether collars |
| `MAT_Emissive_WarmStrip` | `#FFCC88` | `0.00` | `0.24` | Emission `#FFCC88`, Strength `3.0` | Hangar aviation beacons, keypad indicators, parapet marker lights, fault warning sparks |
| `MAT_Damage_ExposedDark` | `#171A1F` | `0.75` | `0.62` | — | Scorched internal hull cavities, exposed structural I-beams, damaged column steel core |
| `MAT_Field_EnergyBarrier` | `#38D8FF` | `0.00` | `0.06` | Alpha `0.36`, Transmission `0.45`, IOR `1.15`, Coat `0.40`, Emission `#4CE6FF` (Strength `2.4`); EEVEE `surface_render_method='DITHERED'`, `use_transparency_overlap=False` | Translucent pressurized atmosphere containment forcefields & energy barriers (`D06` and future reactor/security shields; solid thickness `≥ 0.12` studs, `0.14` studs in Pack 3) |

---

## 5. Hard-Surface Craftsmanship, Minimum Layer Clearance & Poly Budget Standards

- **Zero Primitive Boxes:** Every module must feature layered architectural depth—explicit geometric chamfer bevels (`0.02–0.05` studs), recessed armor panel reveals, protruding framing ribs, bolted flanges, recessed light coves, and finished rear faces.
- **Zero-Z-Fighting & Minimum Layer Clearance Rule (Mandatory for Packs 1–7):**
  - **Minimum Proud Offset (`≥ 0.05` studs, recommended `0.06–0.10` studs):** Every layered architectural detail (armor plates, fascia strips, louver vents, light coves, hatches, brass trim inlays, tie collars, hex bolts) must sit strictly proud of its backing surface by **`≥ 0.05` studs** (ideally `0.06–0.10` studs), OR cleanly cut/inset the backing geometry so two faces never share the same plane.
  - **Buried Hidden Back/End Faces (`≥ 0.08` studs):** Never leave an applied plate, bolt, or beam's hidden back face flush with (`< 0.05` studs from) a solid wall plane behind it—embed hidden back faces **`≥ 0.08` studs** deep inside the host solid (and keep buried faces staggered `≥ 0.06` studs clear of other buried planes inside the wall).
  - **Monolithic Outer Perimeter & Arch Frames:** Build wall perimeters (baseboard + pilasters + cornice) and continuous arch rings as **single watertight manifold frames** so corner joints and snap planes (`X = ±8`, `Z = 0`, `Z = 16`, `Z = 32`) never have coplanar overlapping faces.
  - **Solid Armored Glazing:** Give every glass pane (`MAT_Glass_Viewport`) solid physical thickness **`≥ 0.08` studs** (`0.28` studs in Pack 1), bury glass edges cleanly inside frame pockets (`≥ 0.10` studs clear of mullion/bezel edges), and set `surface_render_method = 'DITHERED'` with `use_transparency_overlap = False` for flicker-free real-time EEVEE/Material Preview shading.
  - **Mandatory Real-Time Verification Gate:** Every pack must pass BOTH an automated `bmesh` coplanar-face audit (**`0` overlapping parallel/anti-parallel face pairs `< 0.03` studs**, `0` duplicate verts, `0` zero-area faces, `0` non-manifold edges, `0` inverted islands) AND visual inspection in **Blender's real-time Material Preview / Solid viewport** at grazing angles (never Cycles alone).
- **Poly Budget:** Target **`1,500 – 6,000` triangles** per modular asset (Pack 1 ranges from `1,860` to `5,756` triangles).
- **Damaged Variants:** Always match the outer snap frame and pivot of the standard variant 1:1. Damage must read as purposeful engineered destruction—jagged polygonal hull tears, bent/peeled panels, exposed internal I-beams, hollow severed bent conduits, warped mullions, and anchored glass shards.

---

## 6. Pack 1 — Core Structural Architecture Manifest (12 Designs / 15 Models)

- **Master Blender Library:** `pack1_architecture/pack1_architecture.blend`
- **Individual Roblox-Ready FBX Exports:** `pack1_architecture/fbx/*.fbx`
- **Catalog Contact Sheet:** `pack1_architecture/pack1_contact_sheet.png`
- **Modular Alignment Beauty Check:** `pack1_architecture/pack1_beauty_alignment_check.png`

| ID | Asset Name | Variant | FBX Filename | Nominal Size (W × H × D) | Verified Bounds (W × H × D) | Triangles | Materials | Design & Gameplay Notes |
| :---: | :--- | :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| **`W01`** | `Bulkhead_Solid` | Standard | `W01_Bulkhead_Solid_Standard.fbx` | `16 × 16 × 2` | `16.00 × 16.00 × 2.06` | `4,392` | 7 | Hero modular bulkhead with ceramic armor bays, bolted octagonal service hatch, brass latch, lower louver vent, mid & upper cyan light coves. |
| **`W01`** | `Bulkhead_Solid` | Damaged | `W01_Bulkhead_Solid_Damaged.fbx` | `16 × 16 × 2` | `16.00 × 16.00 × 2.17` | `4,488` | 7 | 1:1 hot-swappable breach: torn center-right hull, crooked hanging hatch plate, exposed dark I-beams, 4 severed/bent steel & brass conduits, broken cyan cove with fault light. |
| **`W02`** | `Parapet_HalfWall` | Standard | `W02_Parapet_HalfWall.fbx` | `16 × 6 × 1.5` | `16.00 × 6.00 × 1.52` | `1,860` | 6 | Mezzanine/rooftop cover & mantle wall aligning cleanly with `W01` mid-rail (`6.0` studs); heavy chamfered rail with brass inlays & steel top grip plates. |
| **`W03`** | `Viewport_Window` | Standard | `W03_Viewport_Window_Standard.fbx` | `16 × 16 × 2` | `16.00 × 16.00 × 2.06` | `3,584` | 6 | Chamfered octagonal armored space viewport with twin mullions, lower safety rail, brushed-steel sill ledge, brass tie-downs, and ceramic cheek buttresses. |
| **`W03`** | `Viewport_Window` | Damaged | `W03_Viewport_Window_Damaged.fbx` | `16 × 16 × 2` | `16.00 × 16.00 × 2.69` | `3,808` | 8 | Breached viewport with anchored jagged corner glass shards, snapped left mullion, buckled right mullion, bent safety bar, and cracked lower-right dado plate. |
| **`W04`** | `Atrium_ObservationBay` | Standard | `W04_Atrium_ObservationBay.fbx` | `16 × 32 × 2.5` | `16.00 × 32.00 × 2.58` | `3,908` | 7 | Monumental double-height panoramic glass bay: soaring mullions, cantilevered observation sill, exposed K-truss mid-deck transom (`Z = 16`), overhead cyan light header. |
| **`W05`** | `Conduit_AlcoveWall` | Standard | `W05_Conduit_AlcoveWall.fbx` | `16 × 16 × 2.5` | `16.00 × 16.00 × 2.56` | `5,704` | 7 | Deep industrial energy alcove housing 3 vertical brushed-steel power conduits, bolted clamps, brass insulator collars, and 2 glowing vertical cyan plasma channels. |
| **`W06`** | `Corner_45Bulkhead` | Standard | `W06_Corner_45Bulkhead.fbx` | `16 × 16 × 2` | `16.00 × 16.00 × 2.26` | `2,408` | 5 | 45°-chamfered octagonal corner bulkhead with mitered ends, angled side armor wings, brass knuckle clasps, octagonal medallion, and continuous wrapped trim lines matching `W01`. |
| **`W07`** | `Corner_TrimPillar` | Standard | `W07_Corner_TrimPillar.fbx` | `4 × 16 × 4` | `4.12 × 16.00 × 4.12` | `3,088` | 5 | Symmetrical 90° wall-joint cap pillar with ceramic cardinal cladding, 3 anodized brass collar rings, and recessed vertical cyan light strips on all 4 diagonal chamfers. |
| **`W08`** | `Atrium_Column` | Standard | `W08_Atrium_Column_Standard.fbx` | `6 × 32 × 6` | `6.00 × 32.00 × 6.00` | `5,300` | 6 | Full-height octagonal atrium column for wall-jumping & Lightning Tether: flared base plinth, 8 vertical fluted ribs, glowing mid-height cyan/brass tether collar (`Z = 16`), flared ceiling capital. |
| **`W08`** | `Atrium_Column` | Damaged | `W08_Atrium_Column_Damaged.fbx` | `6 × 32 × 6` | `6.00 × 32.00 × 6.00` | `5,756` | 7 | Battle-damaged column exposing inner dark steel core, ring bulkheads, diagonal cross-bracing, bent conduits, cracked cladding shards, and fractured mid-height tether collar. |
| **`W09`** | `Parkour_ClimbWall` | Standard | `W09_Parkour_ClimbWall.fbx` | `16 × 16 × 2.5` | `16.00 × 16.00 × 2.56` | `4,592` | 7 | Purpose-built inFAMOUS climb wall: high-contrast dark titanium bulkhead with 3 protruding brushed-steel handhold ledges at `Z = 4, 8, 12` studs, hazard-brass edge trim, corbel brackets, and subtle warm guide lights. |
| **`W10`** | `Grand_Archway` | Standard | `W10_Grand_Archway.fbx` | `16 × 16 × 3` | `16.00 × 16.00 × 3.27` | `2,736` | 5 | Wide chamfered octagonal open portal (`11.0` studs clear width × `12.5` studs clear height) with 3-rib thick vaulting, flush recessed overhead & 45°-shoulder cyan glow strips, and brass crown keystone. |
| **`W11`** | `Doorway_Bulkhead` | Standard | `W11_Doorway_Bulkhead.fbx` | `16 × 16 × 2.5` | `16.00 × 16.00 × 2.80` | `3,976` | 7 | Blast-door ready bulkhead with exact centered `8.0 × 10.0` stud recessed door pocket/track, side cyan/warm security access panels, and cantilevered top drive lintel with brass lock pins. |
| **`W12`** | `Exterior_HullButtress` | Standard | `W12_Exterior_HullButtress.fbx` | `12 × 32 × 6` | `12.00 × 32.00 × 6.24` | `4,012` | 6 | Sweeping tapered structural fin/buttress for hangar & atrium walls: splayed base, hourglass ceramic cheek fins, open pass-through X-bracing truss cutouts, vertical cyan spine strips, and 3 brass-caged warm hangar beacons. |

---

## 7. Visual Catalog & Alignment Verification

### Pack 1 Catalog Contact Sheet (`2400 × 1800`)
![Pack 1 Catalog Contact Sheet](pack1_architecture/pack1_contact_sheet.png)

### Modular Trim & Height Alignment Beauty Check (`W01 Standard` + `W01 Damaged` + `W04` + `W08`)
![Pack 1 Alignment Beauty Check](pack1_architecture/pack1_beauty_alignment_check.png)

---

## 8. Pack 2 — Floors, Catwalks, Ceilings & Vertical Connectors Manifest (12 Designs / 14 Models)

- **Master Blender Library:** `pack2_decks_ceilings/pack2_decks_ceilings.blend`
- **Individual Roblox-Ready FBX Exports:** `pack2_decks_ceilings/fbx/*.fbx`
- **Catalog Contact Sheet:** `pack2_decks_ceilings/pack2_contact_sheet.png`
- **Pack 1 + Pack 2 Modular Alignment Beauty Check:** `pack2_decks_ceilings/pack2_beauty_alignment_check.png`
- **Automated Audit Gate:** Verified `0` coplanar/near-coplanar overlapping face pairs (`< 0.03` studs), `0` thin same-island faces, `0` duplicate vertices (`2e-4`), `0` zero-area faces, `0` loose geometry, `0` non-manifold edges, `0` inverted islands, `0` ngons (`≤ 4` verts/face), `min_Z = 0.000` on all 14 models, and `clip_start = 0.25 / clip_end = 1000.0` across all `VIEW_3D` spaces and scene cameras.

### Pack 2 Modular Deck & Vertical Connector Snap Rules
- **Standard Deck Thickness (`1.00` stud):** Floor tiles (`F01`, `F02`, `F03`) occupy `Z ∈ [0.00, 1.00]`. Place at `Z = -1.00` for a flush `Z = 0.00` ground deck beneath Pack 1 baseboards, or at `Z = 15.00` for a `Z = 16.00` mezzanine walking surface aligned directly with `W01` top cornice, `W04` mid-deck cross-truss transom (`14.75–17.25`), and `W08` glowing tether collar (`14.60–17.40`).
- **Mezzanine Overlook & Catwalk Deck Alignment:** `F08_Mezzanine_BalconyEdge` (`16 × 1.50 × 8`) places its finished upper slab at `Z_local ∈ [0.50, 1.50]` above `0.50`-stud sculpted underside corbels — place at `Z = 14.50` to lock flush at `Z = 16.00` with `F01`. `F05_Catwalk_Straight` and `F06_Catwalk_Junction` (`1.35` total height) place their walkable tread deck at `Z_local = 1.00` with `0.35`-stud side kick-plates — place at `Z = 15.00` for flush `Z = 16.00` mezzanine bridges.
- **Vertical Connector Standard (`12 × 8 × 16`, `26.6°` incline):** Both `S01_Stair_Flight` (16 steps × `0.5` rise × `1.0` run) and `S02_Transit_Ramp` share an identical `12.00 × 8.00 × 16.00` envelope: **1 flight = `8`-stud mid-landing**, **2 flights = exact `16`-stud full deck rise**.
- **Overhead Ceiling & Gantry Datum (`Z = 32.00` cap):** Place `C01_Ceiling_CofferedBay` (`16 × 2 × 16`) at `Z = 30.00` (or `Z = 14.00` for single-story halls) and `C02_Overhead_GantryTruss` (`8 × 4 × 32`) at `Z = 28.00` to lock flush with `W04`/`W08` atrium crowns (`Z = 32.00`).
- **Armored Guardrail Glazing:** `F07_Catwalk_Guardrail` (Standard & Damaged) uses `0.14`-stud solid `MAT_Glass_Viewport` panes (`surface_render_method = 'DITHERED'`, `use_transparency_overlap = False`).

| ID | Asset Name | Variant | FBX Filename | Nominal Size (W × H × D) | Verified Bounds (W × H × D) | Triangles | Materials | Design & Gameplay Notes |
| :---: | :--- | :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| **`F01`** | `Deck_Plating` | Standard | `F01_Deck_Plating_Standard.fbx` | `16 × 1 × 16` | `16.00 × 1.00 × 16.00` | `2,776` | 5 | Hero modular floor deck: chamfered ceramic-white slabs, dark titanium expansion seams, recessed brushed-steel tie-down center pocket, and corner anodized-brass bolt plates. |
| **`F01`** | `Deck_Plating` | Damaged | `F01_Deck_Plating_Damaged.fbx` | `16 × 1 × 16` | `16.00 × 1.60 × 16.00` | `2,336` | 7 | 1:1 hot-swappable deck breach: torn/buckled central floor plates revealing recessed dark sub-floor grating, exposed structural beams, and severed glowing cyan under-deck cables. |
| **`F02`** | `Industrial_Grate` | Standard | `F02_Industrial_Grate.fbx` | `16 × 1 × 16` | `16.00 × 1.00 × 16.00` | `1,704` | 3 | Open industrial grating deck: heavy titanium perimeter frame, recessed cross-ribs, corner brass tie plates, and layered open brushed-steel grate bars letting lower lighting show through. |
| **`F03`** | `Walkway_LitStrip` | Standard | `F03_Walkway_LitStrip.fbx` | `16 × 1 × 16` | `16.00 × 1.00 × 16.00` | `1,936` | 5 | Concourse guide tile: wide central ceramic transit lane flanked by twin recessed `MAT_Emissive_StationCyan` light channels with brushed-steel diffuser ribs and armored borders. |
| **`F04`** | `Hangar_LandingPad` | Standard | `F04_Hangar_LandingPad.fbx` | `32 × 1.25 × 32` | `32.00 × 1.25 × 32.00` | `5,128` | 6 | Monumental open combat arena pad: recessed octagonal central landing deck, bold hazard-brass docking chevrons, 4 heavy perimeter mechanical clamps, and warm/cyan approach beacons. |
| **`F05`** | `Catwalk_Straight` | Standard | `F05_Catwalk_Straight.fbx` | `8 × 1.35 × 16` | `8.00 × 1.35 × 16.00` | `2,260` | 5 | Suspended elevated walkway (`1.0` walkable deck + `0.35` side kick-plates): central underside titanium spine girder, grooved steel treads, bolted end flanges, brass & cyan side markers. |
| **`F06`** | `Catwalk_Junction` | Standard | `F06_Catwalk_Junction.fbx` | `8 × 1.35 × 8` | `8.00 × 1.35 × 8.00` | `2,108` | 5 | Symmetrical 4-way / T / corner catwalk hub snapping cleanly with `F05` on all 4 sides: octagonal ceramic center plate, recessed cyan halo ring, underside cross-girders, brass corner plates. |
| **`F07`** | `Catwalk_Guardrail` | Standard | `F07_Catwalk_Guardrail_Standard.fbx` | `16 × 4 × 0.8` | `16.00 × 4.00 × 0.80` | `2,068` | 5 | Sleek modular safety railing matching `W02` aesthetic: angled dark titanium stanchions, `0.14`-thick solid armored glass panels, brushed-steel top handrail, vertical cyan accents, brass end caps. |
| **`F07`** | `Catwalk_Guardrail` | Damaged | `F07_Catwalk_Guardrail_Damaged.fbx` | `16 × 4 × 0.8` | `16.00 × 4.00 × 1.56` | `2,004` | 6 | Breached guardrail with bent/snapped center stanchion, twisted open rail gap, and anchored jagged corner armored glass shards for dynamic jump/knockback lanes. |
| **`F08`** | `Mezzanine_BalconyEdge` | Standard | `F08_Mezzanine_BalconyEdge.fbx` | `16 × 1.5 × 8` | `16.00 × 1.50 × 8.00` | `2,012` | 5 | Cantilevered atrium overlook lip for ledge-mantling & Thunder Drop vantage points: finished `1.0`-stud upper ceramic deck, continuous hazard-brass front lip, 4 underside titanium corbels, twin recessed cyan soffit lights. |
| **`C01`** | `Ceiling_CofferedBay` | Standard | `C01_Ceiling_CofferedBay.fbx` | `16 × 2 × 16` | `16.00 × 2.00 × 16.00` | `2,388` | 6 | Deep architectural coffered ceiling tile: heavy perimeter titanium beams, stepped octagonal ceramic coffer surround, brushed-steel central vent louvers, and twin recessed cyan panel light bays. |
| **`C02`** | `Overhead_GantryTruss` | Standard | `C02_Overhead_GantryTruss.fbx` | `8 × 4 × 32` | `8.00 × 4.00 × 32.00` | `4,180` | 5 | Monumental `32`-stud open-web K-braced steel space-frame gantry for **Lightning Tether (`V`)** grappling & high-altitude Blast Shards: titanium chord beams, diagonal steel struts, continuous underside cyan spine, and 3 anodized-brass tether anchor rings. |
| **`S01`** | `Stair_Flight` | Standard | `S01_Stair_Flight.fbx` | `12 × 8 × 16` | `12.00 × 8.00 × 16.00` | `2,948` | 4 | Crisp `26.6°` sci-fi stair flight (16 steps × `0.5` rise × `1.0` run): heavy angled titanium side stringers with brushed-steel fascia & bolts, grooved non-slip treads, and recessed cyan riser glow strips. |
| **`S02`** | `Transit_Ramp` | Standard | `S02_Transit_Ramp.fbx` | `12 × 8 × 16` | `12.00 × 8.00 × 16.00` | `2,376` | 7 | Smooth `26.6°` sprint/combat incline matching `S01`'s exact envelope: wide ceramic-and-steel grooved traction lane, raised chamfered titanium side curbs, hazard-brass entry/exit thresholds, and recessed cyan/warm curb guide pips. |

### Pack 2 Catalog Contact Sheet (`2400 × 1800`)
![Pack 2 Catalog Contact Sheet](pack2_decks_ceilings/pack2_contact_sheet.png)

### Pack 1 + Pack 2 Modular Alignment Beauty Check (`W01`, `W04`, `W08` × `F01`, `F05`, `F07`, `F08`, `S01`, `C01`, `C02`)
![Pack 1 + Pack 2 Alignment Beauty Check](pack2_decks_ceilings/pack2_beauty_alignment_check.png)

---

## 9. Pack 3 — Doors, Airlocks & Entryways Manifest (6 Hero Designs / 12 Models)

- **Master Blender Library:** `pack3_doors_airlocks/pack3_doors_airlocks.blend`
- **Individual Roblox-Ready FBX Exports:** `pack3_doors_airlocks/fbx/*.fbx`
- **Catalog Contact Sheet:** `pack3_doors_airlocks/pack3_contact_sheet.png`
- **Pack 1 + 2 + 3 Modular Alignment Beauty Check:** `pack3_doors_airlocks/pack3_beauty_alignment_check.png`
- **Automated Audit Gate:** Verified `0` coplanar/near-coplanar overlapping face pairs (`< 0.03` studs), `0` thin same-island faces, `0` duplicate vertices (`2e-4`), `0` zero-area faces, `0` loose geometry, `0` non-manifold edges, `0` inverted islands, `0` ngons (`≤ 4` verts/face), `min_Z = 0.000` on all 12 models, and `clip_start = 0.25 / clip_end = 1000.0` across all `VIEW_3D` spaces and scene cameras.

### Pack 3 Modular Doorway & Portal Snap Rules
- **`W11` Doorway Pocket Inserts (`8.00 × 10.00` exact):** Place `D01_BlastDoor_Hydraulic` (Closed / Open / Damaged) or `D03_Promenade_SlidingDoor` (Closed / Open) at the **exact same world `(X, Y, Z)` origin and rotation as `W11_Doorway_Bulkhead`**. Outer pocket jambs sit at `Y ∈ [-0.40, +0.40]` cleanly inside `W11`'s `[-0.46, +0.46]` recessed door track, and floor guide rails rise to `Z = 0.22` (`0.08` proud of `W11`'s `0.14` sill) for zero inter-asset Z-fighting.
- **Full-Bay Bulkhead Portals (`16.00 × 16.00` exact):** `D02_Airlock_CircularIris` (Closed / Open) and `D06_Forcefield_BarrierFrame` share `W01`'s exact `X = ±8.00` flush half-pilasters (`Y ∈ [-1.00, +1.00]`), `0.00–1.40` baseboard, `13.60–14.30` upper cyan cove, and `14.30–16.00` crown cornice so they drop seamlessly into any Pack 1 bulkhead run.
- **Hangar Mega-Gate (`32.00 × 24.00 × 4.00` exact):** `D05_Hangar_MegaGate` (Closed / Open) aligns **1:1** across `F04_Hangar_LandingPad`'s `32.00`-stud span, opening a soaring `25.0 × 17.4` stud clear hangar bay portal.
- **Utility Hatch (`6.00 × 8.00 × 1.20`):** `D04_Service_Hatch` (Closed / Open) features a monolithic octagonal coaming frame and a `105°` outward-swinging Open leaf with finished interior X-bracing.
- **Solid Glazing & Atmosphere Shield:** `D03` armored glass panes, `D04` peep-porthole glazing (`MAT_Glass_Viewport`), and `D06`'s translucent atmosphere barrier (`MAT_Field_EnergyBarrier`) all use **`0.14`-stud solid thickness** with `surface_render_method = 'DITHERED'` and `use_transparency_overlap = False`.

| ID | Asset Name | Variant | FBX Filename | Nominal Size (W × H × D) | Verified Bounds (W × H × D) | Triangles | Materials | Design & Gameplay Notes |
| :---: | :--- | :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| **`D01`** | `BlastDoor_Hydraulic` | Closed | `D01_BlastDoor_Hydraulic_Closed.fbx` | `8 × 10 × 1.2` | `8.00 × 10.00 × 1.20` | `4,676` | 6 | Slots 1:1 into `W11_Doorway_Bulkhead`: interlocking split ceramic/titanium blast leaves, vertical hydraulic locking rams, anodized brass chevrons, recessed cyan lock bars. |
| **`D01`** | `BlastDoor_Hydraulic` | Open | `D01_BlastDoor_Hydraulic_Open.fbx` | `8 × 10 × 1.2` | `8.00 × 10.00 × 1.20` | `2,308` | 6 | Leaves retracted cleanly into outer pocket tracks leaving a `~6.4`-stud wide unobstructed doorway with brass & cyan leading-edge trim visible in the pocket. |
| **`D01`** | `BlastDoor_Hydraulic` | Damaged | `D01_BlastDoor_Hydraulic_Damaged.fbx` | `8 × 10 × 1.2` | `8.00 × 10.00 × 1.28` | `4,160` | 6 | Jammed skewed half-open breach (`8.00` outer snap preserved): torn upper-left ceramic armor exposing recessed dark steel ribs, snapped bent hydraulic piston, warm amber fault bars. |
| **`D02`** | `Airlock_CircularIris` | Closed | `D02_Airlock_CircularIris_Closed.fbx` | `16 × 16 × 3.0` | `16.00 × 16.00 × 3.00` | `5,996` | 5 | Standalone `16×16` orbital iris airlock matching `W01` datums: beveled circular pressure ring, glowing circular cyan seal, 5 radial brass actuator clamps, 6 staggered shutter petals converging on central hex hub. |
| **`D02`** | `Airlock_CircularIris` | Open | `D02_Airlock_CircularIris_Open.fbx` | `16 × 16 × 3.0` | `16.00 × 16.00 × 3.00` | `4,944` | 5 | Iris shutter petals retracted cleanly into the outer pressure ring leaving an unobstructed `~9.5`-stud circular portal with low walk-through steel threshold for high-speed sprinting/skating. |
| **`D03`** | `Promenade_SlidingDoor` | Closed | `D03_Promenade_SlidingDoor_Closed.fbx` | `8 × 10 × 1.0` | `8.00 × 10.00 × 1.00` | `2,412` | 7 | Slots 1:1 into `W11_Doorway_Bulkhead`: `0.14`-thick solid dark armored glass panes, brushed-steel horizontal mid-rails with brass inlays, ceramic center meeting stiles with vertical cyan strips & pull handles. |
| **`D03`** | `Promenade_SlidingDoor` | Open | `D03_Promenade_SlidingDoor_Open.fbx` | `8 × 10 × 1.0` | `8.00 × 10.00 × 1.00` | `1,516` | 6 | Cleanly parted atrium sliding leaves opening a wide unobstructed concourse walkway framed by vertical cyan indicator stiles and ergonomic steel/brass handles. |
| **`D04`** | `Service_Hatch` | Closed | `D04_Service_Hatch_Closed.fbx` | `6 × 8 × 1.2` | `6.00 × 8.00 × 1.20` | `3,116` | 8 | Industrial flank/utility airlock hatch: chamfered octagonal coaming frame, heavy hinged ceramic/titanium leaf with `0.14`-thick armored peep-porthole, machined 4-spoke steel dog-latch wheel, brass hinge barrels, warm/cyan beacon. |
| **`D04`** | `Service_Hatch` | Open | `D04_Service_Hatch_Open.fbx` | `6 × 8 × 1.2` | `6.38 × 8.00 × 5.39` | `3,116` | 8 | Hatch leaf swung outward `105°` on left brass hinges exposing finished interior structural X-bracing ribs, brass emergency release lever, cyan exit marker, and open chamfered passage. |
| **`D05`** | `Hangar_MegaGate` | Closed | `D05_Hangar_MegaGate_Closed.fbx` | `32 × 24 × 4.0` | `32.00 × 24.00 × 4.00` | `6,260` | 7 | Monumental `32`-stud hangar blast shutter aligning 1:1 with `F04_Hangar_LandingPad`: side drive pylons with brass clearance chevrons, exposed overhead horizontal winch shaft & hoist drums, 3 warm aviation beacons, 4 interlocking horizontal armored shutter slabs with cyan lock bars. |
| **`D05`** | `Hangar_MegaGate` | Open | `D05_Hangar_MegaGate_Open.fbx` | `32 × 24 × 4.0` | `32.00 × 24.00 × 4.00` | `4,112` | 7 | Horizontal blast shutters retracted cleanly into upper winch housing with armored brass/cyan leading lip visible, opening a soaring `25.0 × 17.4` stud open-space hangar bay portal. |
| **`D06`** | `Forcefield_BarrierFrame` | Standard | `D06_Forcefield_BarrierFrame.fbx` | `16 × 16 × 3.0` | `16.00 × 16.00 × 3.00` | `4,780` | 6 | Atmosphere containment shield bay matching `W01` (`16×16` datums): twin angled plasma projector pylons with 3 stacked pairs of protruding brass/cyan emitter prongs, overhead twin capacitor drums, and a recessed `0.14`-thick translucent cyan `MAT_Field_EnergyBarrier` energy veil. |

### Pack 3 Catalog Contact Sheet (`2400 × 1800`)
![Pack 3 Catalog Contact Sheet](pack3_doors_airlocks/pack3_contact_sheet.png)

### Pack 1 + 2 + 3 Modular Alignment Beauty Check (`W01`, `W11`, `F01`, `F04` × `D01`, `D02`, `D03`, `D05`, `D06`)
![Pack 1 + 2 + 3 Alignment Beauty Check](pack3_doors_airlocks/pack3_beauty_alignment_check.png)
