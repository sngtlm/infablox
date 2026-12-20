"""Run either bake.py via blender -b --factory-startup -P <path>.
The Blender preview and Roblox body use different limb proportions.
Author in metres, Y up, facing -Z. Bake local joint rotations per skeleton.
"""
import bpy
import json
from math import cos, pi, radians, sqrt
from mathutils import Matrix as M, Vector as V

B = M(((-1,0,0),(0,0,1),(0,1,0)))
SIDES = [('Left',-1),('Right',1)]


def R(x=0,y=0,z=0):
    return M.Rotation(radians(y),3,'Y') @ M.Rotation(radians(z),3,'Z') @ M.Rotation(radians(x),3,'X')


def ease(t):
    return .5-.5*cos(pi*min(1,max(0,t)))


def sample(keys, frame):
    a = max(k for k in keys if k <= frame)
    b = min(k for k in keys if k >= frame)
    if a == b:
        return keys[a]
    t = ease((frame-a)/(b-a))
    return [u+(v-u)*t for u,v in zip(keys[a],keys[b])]


def elbow(delta, pole, a, b):
    # Two-link IK with an explicit bend plane. Never stretch a limb.
    length = delta.length
    assert abs(a-b) < length < a+b, (tuple(delta),length,a+b)
    axis = delta.normalized()
    bend = (pole-axis*pole.dot(axis)).normalized()
    along = (a*a-b*b+length*length)/(2*length)
    return axis*along+bend*sqrt(max(0,a*a-along*along))


def bake(directory, spec, motion, initial, groups):
    name = directory.name
    file = directory/(name+'.blend')
    with bpy.data.libraries.load(str(file)) as (src, dst):
        assert not any(n in bpy.data.actions for n in spec), 'Use a fresh background process'
        dst.scenes = [name]
        dst.actions = list(src.actions)
    scene = dst.scenes[0]
    bpy.context.window.scene = scene
    scene.render.fps, scene.render.fps_base = 30, 1
    rig = scene.objects['R15']
    rig.animation_data_clear()
    rig.animation_data_create()
    bones = list(rig.pose.bones)
    assert len(bones)==16 and bones[1].name=='LowerTorso'
    rest = {p.name:B@p.bone.matrix_local.to_3x3() for p in bones}
    keep = {a for a in dst.actions if a.name not in spec}
    output = {}
    for key,(end,loop) in spec.items():
        old = bpy.data.actions.get(key)
        if old:
            old.name = 'Previous '+key
        action = bpy.data.actions.new(key)
        keep.add(action)
        action.use_fake_user = True
        rig.animation_data.action = action
        prev = {}
        rows = []
        scale = 10**7 if key.startswith(('LedgeAim','LedgeReach')) else 10**5
        for i in range(end+1):
            f = i%end if loop else i
            rot,offset = motion(key,f,end,False)
            studio,translation = motion(key,f,end,True)
            row = list(translation)
            for p in bones:
                m = rest[p.name]
                q = (m.transposed()@rot[p.name]@m).to_quaternion()
                if p.name in prev and q.dot(prev[p.name])<0:
                    q.negate()
                prev[p.name] = q
                p.rotation_mode = 'QUATERNION'
                p.rotation_quaternion = q
                p.keyframe_insert('rotation_quaternion',frame=i+1,group=p.name)
                if p.name=='LowerTorso':
                    p.location = m.transposed()@offset
                    p.keyframe_insert('location',frame=i+1,group=p.name)
                row.extend(studio[p.name].to_quaternion())
            rows.append([round(x*scale) for x in row])
        assert not loop or rows[0]==rows[-1]
        output[key] = [loop,rows]
        print(key,end+1)
    scene.frame_start = 1
    scene.frame_end = spec[initial][0]+1
    rig.animation_data.action = bpy.data.actions[initial]
    scene.frame_set(1)
    assert set(output)=={k for _,_,keys in groups for k in keys}
    for json_name,installer,keys in groups:
        data = {'bones':[(p.name,p.parent.name if p.parent else '') for p in bones],
                'clips':{k:output[k] for k in keys}}
        payload = json.dumps(data,separators=(',',':')).replace('],[','],\n[')+'\n'
        path = directory/installer
        code = path.read_text()
        start = code.index('[=[\n')+4
        stop = code.index(']=])',start)
        path.write_text(code[:start]+payload+code[stop:],newline='\n')
        (directory/json_name).write_text(payload,newline='\n')
    bpy.data.libraries.write(str(file),{scene,*keep},fake_user=True,compress=True)
