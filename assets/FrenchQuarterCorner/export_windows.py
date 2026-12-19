"""Extract the three retained elevations from the tier-adjusted building, Blender 5.3."""
from pathlib import Path
import bpy, bmesh
from mathutils import Vector
import json

D = Path(__file__).resolve().parent
window = bpy.context.window
original = window.scene
scene = bpy.data.scenes.new('Retained window elevations')
window.scene = scene
try:
    with bpy.data.libraries.load(str(D/'FrenchQuarterCorner.blend')) as (lib, dst):
        dst.objects = [n for n in lib.objects if n.startswith('FQ_Windows_')]
    info = {}
    for obj in dst.objects:
        key = obj.name.split('.')[0]
        if key in {'FQ_Windows_Gold0', 'FQ_Windows_Glow0'}:
            continue
        scene.collection.objects.link(obj)
        bpy.context.view_layer.update()
        mesh = obj.data
        obj.name = key.replace('FQ_Windows_', 'Retained_')
        cut = -.28*20.55
        bm = bmesh.new()
        bm.from_mesh(mesh)
        west = {v for v in bm.verts if (obj.matrix_world @ v.co).x < cut}
        assert west and not any((a in west)!=(b in west) for a,b in (e.verts for e in bm.edges))
        bmesh.ops.delete(bm, geom=list(west), context='VERTS')
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        points = [obj.matrix_world @ v.co for v in mesh.vertices]
        lo = Vector(map(min, zip(*points)))
        hi = Vector(map(max, zip(*points)))
        center = (hi+lo)*.5
        for v in mesh.vertices:
            v.co += obj.location-center
        obj.location = center
        mesh.update()
        count = len(mesh.loop_triangles)
        assert 0 < count < 20000
        info[key] = [round(n/.28,6) for n in (*center,*(hi-lo))]+[count]
    assert len(info)==13
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(D/'RetainedWindows.glb'),export_format='GLB',
                              use_active_scene=True,export_yup=True,export_animations=False)
    print(json.dumps(info))
finally:
    window.scene = original
    bpy.data.scenes.remove(scene)
