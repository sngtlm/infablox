"""Run with Blender 5.3. Bake the R15 pose channels and export local joint rotations."""
import bpy as b, math, json
from mathutils import Matrix as M, Vector as V
from math import sin, cos, pi, radians
from pathlib import Path
D=Path(__file__).resolve().parent
s=b.context.scene
for obj in list(s.objects):
    if obj.name!='R15' and not obj.name.startswith('Preview '):
        s.collection.objects.unlink(obj)
rig=s.objects['R15']
rig.hide_set(False)
rig.animation_data_clear()
for a in list(b.data.actions):a.use_fake_user=False
s.render.fps=30
s.render.fps_base=1
s.timeline_markers.clear()
s.name='Parkour'
bones=rig.pose.bones
B=M(((-1,0,0),(0,0,1),(0,1,0)))
def R(x=0,y=0,z=0):
    return M.Rotation(radians(y),3,'Y')@M.Rotation(radians(z),3,'Z')@M.Rotation(radians(x),3,'X')
def ease(t):
    return .5-.5*cos(pi*max(0,min(1,t)))
def sample(keys,t):
    i=max(k for k in keys if k<=t)
    j=min(k for k in keys if k>=t)
    if i==j:return keys[i]
    f=ease((t-i)/(j-i))
    return [a+(b-a)*f for a,b in zip(keys[i],keys[j])]
# pelvic rise, approach, lean, gaze, shoulder, elbow, hand, hip, knee, ankle
hang=[-.17,.015,-6,21,82,61,-47,51,82,20]
coil=[-.24,.068,-17,28,98,54,-49,103,132,28]
reach=[-.07,.018,4,16,148,21,-56,17,39,19]
keys={
 'LedgeHangIdle':(60,True,{0:hang,60:hang}),
 'LedgeJumpCoil':(5,False,{0:hang,2:[-.19,.039,-10,23,86,62,-50,65,96,22],5:coil}),
 'LedgeJumpUp':(11,False,{0:coil,3:[-.06,.043,-4,22,63,45,-23,36,55,8],5:[.012,-.011,3,15,103,41,-30,-12,21,-14],8:reach,9:reach,11:hang}),
 'LedgeShimmyLeft':(18,True,{0:hang,18:hang}),
 'LedgeShimmyRight':(18,True,{0:hang,18:hang}),
 'LedgeMantle':(12,False,{0:hang,2:[-.12,.061,-16,19,61,71,-39,77,95,15],5:[.026,.11,-35,33,19,77,-36,65,94,17],8:[.076,.078,-44,30,3,24,9,51,77,17],10:[-.09,.02,-26,24,18,22,-13,67,104,26],12:[-.054,0,-13,12,12,25,-7,43,63,19]})}
def motion(name,i,n,pose):
    lift,near,lean,gaze,arm,elbow,wrist,hip,knee,ankle=pose
    phase=2*pi*i/n
    direction=(-1 if name.endswith('Left') else 1) if 'Shimmy' in name else 0
    breath=sin(phase) if 'Idle' in name else 0
    drag=direction*sin(phase)
    shift=-.037*drag+.009*breath
    rise=lift+.008*breath-.023*abs(drag)
    yaw=-9*drag+2*breath
    head=9*sin(phase)**3 if 'Idle' in name else -18*direction*(1-cos(phase))*.5
    P=R(lean*.32,yaw,-5*drag)
    C=R(lean,-yaw*.65,6*drag)
    r={'HumanoidRootPart':R(),'LowerTorso':P,'UpperTorso':P.transposed()@C,'Head':R(gaze+3*breath,head,-2*drag)}
    for side,d in [('Left',-1),('Right',1)]:
        lead=direction*d
        u=i/n
        step=sin(pi*min(1,max(0,2*u-(0 if lead>0 else 1))))**2 if lead else 0
        foot=sin(pi*min(1,max(0,(u-(.1 if lead>0 else .53))/.46)))**2 if lead else 0
        arc=(ease((u-(0 if lead>0 else .5))*2)-ease(u))*direction
        pop=sin(pi*u)**2
        vault=pop if 'Mantle' in name else 0
        drive=pop if 'JumpUp' in name else 0
        # Stagger the reaching arm and trailing foot.
        a=arm+step*17-1.8*breath+d*(drive*12-vault*7)
        e=elbow+step*13+d*drive*6
        spread=d*7+arc*64+drag*5
        r[side+'UpperArm']=C.transposed()@R(a,-d*8,spread)
        r[side+'LowerArm']=R(e)
        r[side+'Hand']=R(wrist-step*26,0,-spread*.45)
        h=hip+d*6+foot*22+d*drive*15+vault*(57 if d==1 else -38)
        k=knee+foot*25+d*4+vault*(21 if d==1 else -34)
        r[side+'UpperLeg']=P.transposed()@R(h,-d*8,d*10+arc*32)
        r[side+'LowerLeg']=R(-k)
        r[side+'Foot']=R(ankle+5*foot)
    return r,V((shift,rise,-near))
data={'bones':[(p.name,p.parent.name if p.parent else '') for p in bones],'clips':{}}
actions=[]
rig.animation_data_create()
for name,(n,loop,k) in keys.items():
    act=b.data.actions.new(name)
    actions.append(act)
    act.use_fake_user=True
    rig.animation_data.action=act
    rows=[]
    prev={}
    for i in range(n+1):
        r,xyz=motion(name,i,n,sample(k,i))
        for p in bones:
            rest=p.bone.matrix_local.to_3x3()
            q=(rest.transposed()@B.transposed()@r[p.name]@B@rest).to_quaternion()
            if p.name in prev and q.dot(prev[p.name])<0:q.negate()
            prev[p.name]=q
            p.rotation_mode='QUATERNION'
            p.rotation_quaternion=q
            p.keyframe_insert('rotation_quaternion',frame=i+1,group=p.name)
            if p.name=='LowerTorso':
                p.location=rest.transposed()@B.transposed()@xyz
                p.keyframe_insert('location',frame=i+1,group=p.name)
        s.frame_set(i+1)
        row=list(B@bones['LowerTorso'].bone.matrix_local.to_3x3()@bones['LowerTorso'].location)
        for p in bones:
            rest=B@p.bone.matrix_local.to_3x3()
            row.extend((rest@p.matrix_basis.to_3x3()@rest.transposed()).to_quaternion())
        rows.append([round(x*100000) for x in row])
    if loop:assert rows[0]==rows[-1]
    data['clips'][name]=[loop,rows]
rig.animation_data.action=actions[0]
s.frame_start=1;s.frame_end=61;s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(D/'Parkour.blend'),compress=True)
(D/'poses.json').write_text(json.dumps(data,separators=(',',':')).replace('],[','],\n[')+'\n')
