# Canal Works climb kit

The four reusable models are in `ReplicatedStorage.Combat.Assets.ClimbProps`. The 12 placed models are under `Workspace.CityBlockout.Buildings.FrenchQuarterCorner.ClimbRoutes`. Each pivot is on the wall at grab height. Local +Z points away from the building. All pieces are anchored.

| Model | Width, studs | Height, studs | Triangles |
| --- | ---: | ---: | ---: |
| ClimbWallVent | 2.48 | 1.50 | 836 |
| ClimbSquareLedge | 2.18 | 1.42 | 656 |
| ClimbGutter | 4.38 | 4.07 | 1,604 |
| ClimbACUnit | 3.48 | 2.87 | 1,992 |

Each `Grab` part is queryable, noncolliding and tagged `ClimbLedge`. Its `Projection` is the distance to the outer edge. AC models carry `DrainableAC`. The collidable primary part `Housing` carries `PowerSource`. The separately addressable Neon indicator is `Housing.GlowStrip`, with a PointLight. Drain feedback can dim these together. The kit does not implement new drain behavior.

## Layout

Each route goes from an 8.50-stud storefront sill to a 14.16-stud lintel and four props, then the existing 43-stud parapet. The lower lintel grab boxes are raised 0.14 studs to keep all transitions below 5.9. The visible arches remain in place.

| Wall | 20.00 | 25.75 | 31.50 | 37.25 |
| --- | --- | --- | --- | --- |
| Front near X −80 | Vent | AC | Stone | Gutter |
| East near Z −72 | Stone | Vent | AC | Gutter |
| Rear near X −70 | Stone | AC | Vent | Gutter |

## Rebuild in Studio

Start with the windowless west wall and the tagged lintels used by InfaBlox. The installer expects 40 sills, 40 lintels and 12 parapets. It runs once in Edit mode. It does not install scripts into the place.

1. Insert Roblox model `99204663151441` into Workspace and select the root of the fresh import.
2. Run `Install.luau` in the command bar. It applies the model scale, palette, orientation, tags and collision. It uses the Fit meshes to clear six upper windows from the shared batches, then removes the staging import. Keep the installed instances when updating the place.
3. Run `Verify.luau` to check counts, contacts, collision, tags and route spacing. In Play mode, start at the storefront on each route, grab the first sill and tap Space once per tier. Six hops should reach the parapet. Tap again to mantle.

## Blender source

`ClimbProps.blend` contains the four editable prop collections. `Preview.png` is a Blender workbench render. Run `build.py` from Blender 5.3 to rebuild the library and export the GLB and `kit.json` using the adjacent FrenchQuarterCorner scene. Run `blender -b ClimbProps.blend --python preview.py` from this directory to save a standalone scene and render the preview. If dimensions change, refresh the embedded JSON in the Studio installer and recheck the routes.
