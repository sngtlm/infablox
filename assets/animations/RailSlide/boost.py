"""Run in a fresh Blender session with -b --factory-startup -P boost.py.

Add only the boost action. Reuse the first wire contact of RailSlideLoop
separately on the Blender and Studio skeletons, which have different hips.
"""
import bpy
import json
from math import atan2, degrees, pi, radians, sin
from mathutils import Matrix, Quaternion
from pathlib import Path

DIR = Path(__file__).resolve().parent
FILE = DIR / 'RailSlide.blend'
NAME = 'RailSlideBoost'
LOOP = 'RailSlideLoop'
BASIS = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))


def rotation(pitch=0, yaw=0, roll=0):
    return (Matrix.Rotation(radians(yaw), 3, 'Y')
            @ Matrix.Rotation(radians(roll), 3, 'Z')
            @ Matrix.Rotation(radians(pitch), 3, 'X'))


def propulsion(t, pelvis, studio):
    # Torso absorbs slower gusts. The gaze stays just above the rail tangent.
    load = sin(t)
    gust = sin(2*t - .4)
    chest = rotation(-54 + 1.2*load + .28*sin(5*t), -8 + gust, -3 + 1.3*sin(t-.5))
    gaze = rotation(2 + .45*sin(t-.3), .6*gust, -.8 + .4*load)
    poses = {'UpperTorso': pelvis.transposed() @ chest,
             'Head': chest.transposed() @ gaze}
    # Compensate for the R15 shoulder joint sitting inboard of the elbow.
    inset = degrees(atan2(.500534, .773932)) if studio else 0
    for side, d in [('Left', -1), ('Right', 1)]:
        flutter = .68*sin(5*t + d*.8) + .32*sin(8*t - d*.42)
        sweep = -81 + 1.7*d + 1.2*load + flutter
        spread = 20 - 2*d + 1.3*d*gust + .6*flutter
        arm = rotation(sweep) @ rotation(roll=d*(spread-inset))
        forearm = rotation(sweep + 16 + 1.4*sin(2*t+d)) @ rotation(roll=d*(spread-6))
        # The local -Y palm normal faces backward (+Z) with a small outward cant.
        palm = rotation(-89 + 1.8*flutter, d*(6 + gust), d*2)
        poses[side+'UpperArm'] = chest.transposed() @ arm
        poses[side+'LowerArm'] = arm.transposed() @ forearm
        poses[side+'Hand'] = forearm.transposed() @ palm
    return poses


def build():
    with bpy.data.libraries.load(str(FILE)) as (src, dst):
        assert LOOP in src.actions and not set(src.actions).intersection(bpy.data.actions.keys())
        dst.scenes = ['RailSlide']
        dst.actions = [n for n in src.actions if n != NAME]
    scene = dst.scenes[0]
    assert scene.render.fps / scene.render.fps_base == 30
    rig = scene.objects['R15']
    rig.animation_data.action = bpy.data.actions[LOOP]
    scene.frame_set(1)
    bones = list(rig.pose.bones)
    rest = {p.name: BASIS @ p.bone.matrix_local.to_3x3() for p in bones}
    hold = {p.name: p.rotation_quaternion.copy() for p in bones}
    location = rig.pose.bones['LowerTorso'].location.copy()
    hip = rest['LowerTorso']
    pelvis = hip @ hold['LowerTorso'].to_matrix() @ hip.transposed()
    data = json.loads((DIR/'poses.json').read_text())
    assert [p.name for p in bones] == [n for n, parent in data['bones']]
    contact = data['clips'][LOOP][1][0]
    studio_hip = Quaternion([x/100000 for x in contact[7:11]]).normalized().to_matrix()
    action = bpy.data.actions.new(NAME)
    action.use_fake_user = True
    rig.animation_data.action = action
    rows, previous = [], {}
    for frame in range(31):
        t = 2*pi*(frame % 30)/30
        moving = propulsion(t, pelvis, False)
        studio = propulsion(t, studio_hip, True)
        row = contact.copy()
        for j, bone in enumerate(bones):
            name = bone.name
            q = hold[name].copy()
            if name in moving:
                m = rest[name]
                q = (m.transposed() @ moving[name] @ m).to_quaternion()
                if name in previous and previous[name].dot(q) < 0:
                    q.negate()
                previous[name] = q
                row[3+4*j:7+4*j] = [round(x*100000) for x in studio[name].to_quaternion()]
            assert bone.rotation_mode == 'QUATERNION'
            bone.rotation_quaternion = q
            bone.keyframe_insert('rotation_quaternion', frame=frame+1, group=name)
            if name == 'LowerTorso':
                bone.location = location
                bone.keyframe_insert('location', frame=frame+1, group=name)
        rows.append(row)
    assert rows[0] == rows[-1]
    rig.animation_data.action = bpy.data.actions[LOOP]
    scene.frame_set(1)
    payload = json.dumps({'bones':data['bones'], 'clips':{NAME:[True,rows]}},
                         separators=(',',':')).replace('],[','],\n[')+'\n'
    installer = DIR/'InstallBoost.luau'
    code = installer.read_text()
    start = code.index('[=[\n')+4
    end = code.index(']=])',start)
    bpy.data.libraries.write(str(FILE), {scene, action, *dst.actions}, fake_user=True, compress=True)
    (DIR/'boost.json').write_text(payload, newline='\n')
    installer.write_text(code[:start]+payload+code[end:], newline='\n')
    print(NAME, action.frame_range[:], '30 fps')


if __name__ == '__main__':
    build()
