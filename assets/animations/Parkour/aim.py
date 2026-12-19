"""Run with the Parkour scene containing both reaches active in Blender. Adds two actions only."""
import bpy as b
import json
from math import sin, cos, radians, degrees, atan2, pi, sqrt
from mathutils import Matrix as M, Vector as V
from pathlib import Path

D = Path(__file__).resolve().parent
scene = b.context.scene
rig = scene.objects['R15']
bones = rig.pose.bones
assert scene.name == 'Parkour' and scene.render.fps / scene.render.fps_base == 30
original = rig.animation_data.action
frame = scene.frame_current
basis = M(((-1,0,0),(0,0,1),(0,1,0)))
data = {'bones':[(p.name,p.parent.name if p.parent else '') for p in bones], 'clips':{}}

def R(x=0,y=0,z=0):
    return M.Rotation(radians(y),3,'Y') @ M.Rotation(radians(z),3,'Z') @ M.Rotation(radians(x),3,'X')

def pose(d, i, studio=False):
    # Keep the support chain static. Solve each rig against frame one of HangIdle.
    t = 2*pi*(i%36)/36
    breath, lag = sin(t), sin(t-.55)
    pelvis = R(-4,-d*17,-d*3)
    chest = R(-2,-d*54,-d*5)
    offset = V((-d*.018,-.19,.028))
    r = {'HumanoidRootPart':R(), 'LowerTorso':pelvis, 'UpperTorso':pelvis.transposed()@chest,
         'Head':chest.transposed()@R(3+.65*breath,-d*(107+.6*lag),-d*(2+.35*lag))}
    for side,k in [('Left',-1),('Right',1)]:
        free = d==k
        if free:
            # In Studio a standard shoulder pivot is inset from the elbow line.
            inset = degrees(atan2(.500534,.773932)) if studio else 0
            # Aim 17 degrees off the wall plane. Slightly soft elbow, extended wrist.
            upper = R(0,-k*22,k*(88-inset+.62*breath))
            lower = R(0,-k*(12+.35*lag),k*(99+.74*lag))
            palm = lower @ R(0,-k*5,k*(53+.6*cos(t)))
        else:
            waist,sx,sy,ex,ey,w = (.40055,.971604,1.446513,.500534,.773932,.806883) if studio else (.15,.226,.35,0,.31,.28)
            hip = V((0,waist,0))
            shoulder = V((k*sx,sy,0))
            elbow = V((k*ex,-ey,0))
            wrist = V((0,-w,0))
            a = R(82,-k*8,k*7)
            f = a @ R(61)
            palm = f @ R(-47,0,-k*3.15)
            idle = R(-1.92)@hip + R(-6)@shoulder
            start = pelvis@hip + chest@shoulder + (offset-V((0,-.17,-.015)))*(1/.35 if studio else 1)
            guide = idle + a@elbow - start
            target = guide + f@wrist
            axis = target.normalized()
            bend = (guide-axis*axis.dot(guide)).normalized()
            along = (elbow.length_squared-w*w+target.length_squared)/(2*target.length)
            mid = axis*along + bend*sqrt(elbow.length_squared-along*along)
            upper = (a@elbow).rotation_difference(mid).to_matrix()@a
            lower = (f@wrist).rotation_difference(target-mid).to_matrix()@f
        r[side+'UpperArm'] = chest.transposed()@upper
        r[side+'LowerArm'] = upper.transposed()@lower
        r[side+'Hand'] = lower.transposed()@palm
        load = 1 if free else -1
        r[side+'UpperLeg'] = pelvis.transposed()@R(66+6*load,-k*(9+3*load),k*(13+3*load))
        r[side+'LowerLeg'] = R(-87-6*load)
        r[side+'Foot'] = R(24)
    return r,offset

expected = {'LedgeHangIdle','LedgeJumpCoil','LedgeJumpUp','LedgeMantle',
            'LedgeShimmyLeft','LedgeShimmyRight','LedgeReachLeft','LedgeReachRight'}
assert expected.issubset(b.data.actions.keys())
for d,name,grip in [(-1,'LedgeAimLeft','RightHand'),(1,'LedgeAimRight','LeftHand')]:
    assert name not in b.data.actions
    action = b.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data.action = action
    rows = []
    prev = {}
    drift = 0
    for i in range(37):
        rot,offset = pose(d,i)
        adapted,_ = pose(d,i,True)
        for p in bones:
            rest = basis@p.bone.matrix_local.to_3x3()
            q = (rest.transposed()@rot[p.name]@rest).to_quaternion()
            if p.name in prev and prev[p.name].dot(q)<0:
                q.negate()
            prev[p.name] = q
            p.rotation_mode = 'QUATERNION'
            p.rotation_quaternion = q
            p.keyframe_insert('rotation_quaternion',frame=i+1,group=p.name)
            if p.name=='LowerTorso':
                p.location = rest.transposed()@offset
                p.keyframe_insert('location',frame=i+1,group=p.name)
        scene.frame_set(i+1)
        if i==0:
            lock = bones[grip].matrix.copy()
        drift = max(drift,(bones[grip].matrix.translation-lock.translation).length)
        row = list(offset)
        for p in bones:
            rest = basis@p.bone.matrix_local.to_3x3()
            mat = adapted[p.name] if p.name.endswith(('Arm','Hand')) else rest@p.matrix_basis.to_3x3()@rest.transposed()
            row.extend(mat.to_quaternion())
        rows.append([round(x*10000000) for x in row])
    assert drift<1e-6 and rows[0]==rows[-1]
    print(name,action.frame_range[:],grip,drift)
    data['clips'][name] = [True,rows]
rig.animation_data.action = original
scene.frame_set(frame)
keep = {a for a in b.data.actions if a.name.startswith('Ledge') or a.name=='Amp | preview onlyAction'}
b.data.libraries.write(str(D/'Parkour.blend'),{scene,*keep},fake_user=True,compress=True)
(D/'aim.json').write_text(json.dumps(data,separators=(',',':')).replace('],[','],\n[')+'\n')
