"""Run in a fresh background Blender process with the exported ClimbProps.blend."""
from pathlib import Path
import bpy as b
from mathutils import Vector
D=Path(__file__).resolve().parent
s=b.data.scenes["Canal Works"]
b.context.window.scene=s
assert len(s.objects)==22
for area in b.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.region_3d.view_location=(.08,0,.84)
        view.region_3d.view_rotation=Vector((-2.82,9,-2.16)).to_track_quat('-Z','Y')
        view.region_3d.view_distance=6.2
        view.overlay.show_overlays=False
        view.shading.type='SOLID'
        view.shading.color_type='MATERIAL'
        view.shading.show_cavity=True
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(D/'ClimbProps.blend'),compress=True)
c=b.data.objects.new('PreviewCam',b.data.cameras.new('PreviewCam'))
s.collection.objects.link(c)
c.location=(2.9,-9,3)
c.rotation_euler=(Vector((.08,0,.84))-c.location).to_track_quat('-Z','Y').to_euler()
c.data.type='ORTHO'
c.data.ortho_scale=5.6
s.camera=c
s.render.engine='BLENDER_WORKBENCH'
s.display.shading.color_type='MATERIAL'
s.display.shading.light='STUDIO'
s.display.shading.show_cavity=True
s.display.shading.cavity_type='BOTH'
s.display.shading.show_shadows=True
s.view_settings.view_transform='Standard'
s.render.resolution_x=1500
s.render.resolution_y=560
s.render.resolution_percentage=100
s.render.filepath=str(D/'Preview.png')
b.ops.render.render(write_still=True)
