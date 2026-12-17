# French Quarter Corner

The InfaBlox model lives in `Workspace.CityBlockout.Buildings.FrenchQuarterCorner`. Its ground pivot is (-70, 0, -73). The 42 × 36 stud masonry footprint faces +Z and +X. The cornices, galleries and fire escape bring the overall bounds to 49.22 × 47.68 × 42.05 studs (X, Y, Z).

## Files

- Open `FrenchQuarterCorner.blend` to edit the five visual collections. `Preview.png` shows the Blender geometry before the Studio lettering and collision pass.
- `build.py` regenerates the base geometry in Blender 5.3, the GLB and the module manifest. Run in a clean scene or a copy of the directory because it overwrites these outputs.
- `FrenchQuarterCorner.glb` contains 57 material batches, 72,024 triangles overall and 15,000 triangles in the largest batch. `MeshIds.json` maps each batch to its Studio mesh asset.
- `Install.luau` is an Edit-mode command bar installer with an embedded copy of the manifest and the tested R15 adjustments. It does not run in the game. If the geometry changes, refresh the embedded JSON from `modules.json` and retest.

## Rebuild in a separate place

1. In Studio, ensure Workspace contains CityBlockout with a Buildings container. Leave the target lot clear.
2. Import the GLB with the default 3D importer, keeping the separate mesh parts and default name. Select only the resulting root model in Workspace.
3. Run the entire installer in the Studio command bar. It replaces that raw import with the organized model. It refuses to overwrite an existing FrenchQuarterCorner.
4. Check the signs, stone trim, balcony floors and collision before saving. The Studio pass uses built-in materials, editable SurfaceGui lettering and anchored collision parts. Visible ironwork is nonblocking.

## Traversal checks

The controller probes 1.1 studs into the wall. Concealed sill and belt returns intercept that ray. Ground-level display transoms place the first grip at 8.3 studs to allow time for the humanoid to leave the ground. Upper sill heights are 21.5 and 36.5 studs. The lintel tops are 13.7, 28.95 and 44.1 studs.

Studio playtest used an R15 character positioned near each opening, a jump state and upward velocity, then checked the existing controller's IsLedgeHanging attribute and root height after settling. All 52 sills passed within 0.16 stud of the target height. A separate Space input from the asphalt also latched. Edit-mode checks sampled the center and both sides of 52 sills and 52 lintels. All 312 top probes passed. These isolated checks do not certify every possible continuous climb or mantle route.
