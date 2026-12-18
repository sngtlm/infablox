# French Quarter Corner

The InfaBlox model lives in `Workspace.CityBlockout.Buildings.FrenchQuarterCorner`. Its ground pivot is (-70, 0, -73). The 42 × 36 stud masonry footprint faces +Z and +X. The cornices, galleries and fire escape bring the overall bounds to 49.22 × 43.60 × 42.05 studs (X, Y, Z).

## Files

- Open `FrenchQuarterCorner.blend` to edit the five visual collections. `Preview.png` shows the Blender geometry with the updated tier spacing.
- `build.py` regenerates the base geometry in Blender 5.3, the GLB and the module manifest. Run in a clean scene or a copy of the directory because it overwrites these outputs.
- `FrenchQuarterCorner.glb` contains 57 material batches, 72,024 triangles overall and 15,000 triangles in the largest batch. `MeshIds.json` maps each batch to its Studio mesh asset.
- `Install.luau` is an Edit-mode command bar installer with an embedded copy of the manifest and the tested R15 adjustments. It does not run in the game. If the geometry changes, refresh the embedded JSON from `modules.json` and retest.

## Rebuild in a separate place

1. In Studio, ensure Workspace contains CityBlockout with a Buildings container. Leave the target lot clear.
2. Import the GLB with the default 3D importer, keeping the separate mesh parts and default name. Select only the resulting root model in Workspace.
3. Run the entire installer in the Studio command bar. It replaces that raw import with the organized model. It refuses to overwrite an existing FrenchQuarterCorner.
4. Check the signs, stone trim, balcony floors and collision before saving. The Studio pass uses built-in materials, editable SurfaceGui lettering and anchored collision parts. Visible ironwork is nonblocking.

## Traversal checks

Use the GLB as an import template. The installer applies the final transforms in Studio. The editable Blender scene already has them applied.

The climbable tops are 8.5, 20, 31.5 and 43 studs above street level. Only the 52 window sills and 12 parapet sections carry ClimbLedge. The untagged window trim does not collide. The galleries have vertical clearance slots for jumps in front of the windows, with walkable infill between bays. The slots are in collision only.

Use Space to launch from a hang and tap Space again in reach of the next sill. At the tested 72 studs/s launch and 196.2 studs/s² gravity, the rise is about 13.2 studs. Adding the 6.2-stud grab range still leaves the tier two levels up out of reach on an ordinary ledge hop. Other movement powers are independent.
