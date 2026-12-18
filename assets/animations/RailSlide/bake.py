"""Bake in an isolated Blender scene using the project R15 rest bones."""
import bpy as b, math, json
from mathutils import Matrix as M, Vector as V
from math import sin,cos,pi,sqrt,radians
from pathlib import Path
D=Path(__file__).resolve().parent
with b.data.libraries.load(str(D.parent/'Parkour'/'Parkour.blend')) as (src,dst):
    dst.objects=[x for x in src.objects if x=='R15' or x.startswith('Preview ')]
s=b.data.scenes.new("RailSlide")
b.context.window.scene=s
for obj in dst.objects:s.collection.objects.link(obj)
rig=next(o for o in s.objects if o.type=='ARMATURE')
rig.animation_data_clear()
s.render.fps=30
bones=rig.pose.bones
B=M(((-1,0,0),(0,0,1),(0,1,0)))
def R(x=0,y=0,z=0):
    return M.Rotation(radians(y),3,'Y')@M.Rotation(radians(z),3,'Z')@M.Rotation(radians(x),3,'X')
def frame(y,front):
    y=y.normalized()
    x=front.cross(y).normalized()
    return M((x,y,x.cross(y))).transposed()
# pelvic sink, hip yaw, forward fold, bank, left/right spread, elbow bends, foot lifts
base=[.202,33,31,8,58,41,14,24,0,0]
compress=[.354,48,48,14,38,35,56,71,0,0]
keys={
'RailSlideEnter':{0:[.035,6,8,0,86,89,7,8,.06,.39],2:[.125,24,18,-5,79,68,9,17,0,.14],4:compress,6:base},
'RailSlideLoop':{0:base,36:base},
'RailSlideLeanLeft':{0:base,24:base},
'RailSlideLeanRight':{0:base,24:base},
'RailSlideJump':{0:base,2:compress,4:[.078,21,21,3,74,64,22,22,0,0],5:[.026,14,9,0,89,80,13,18,.04,.01],7:[.048,2,12,-7,95,79,12,32,.11,.35],9:[.066,-11,21,-9,73,52,23,39,.24,.41]}}
def motion(name,i,n,k,studio=False):
    a=max(j for j in k if j<=i);c=min(j for j in k if j>=i)
    t=(1-cos(pi*(i-a)/max(1,c-a)))/2
    sink,yaw,fold,bank,ls,rs,le,re,lf,rf=[x+(y-x)*t for x,y in zip(k[a],k[c])]
    phase=2*pi*i/n
    side=int(name.endswith('Right'))-int(name.endswith('Left'))
    lean=side*(1-cos(phase))/2
    wave=sin(phase) if n>=24 else 0
    pulse=sin(phase*4) if n>=24 else 0
    shift=.113*lean+.018*wave
    sink+=.062*abs(lean)+.014*wave+.0035*pulse
    bank+=24*lean+3*wave
    P=R(-fold*.28,yaw,-bank*.32)
    C=R(-fold+2*wave,yaw*.48-14*lean,-bank)
    r={'HumanoidRootPart':M.Identity(3),'LowerTorso':P,'UpperTorso':P.transposed()@C,
       'Head':C.transposed()@R(-fold*.32,-11*lean,-bank*.41)}
    hx,A,L=(.17425,.3222,.3533) if studio else (.105,.42,.4)
    offset=V((shift,-sink,-.045))
    for label,d in [('Left',-1),('Right',1)]:
        spread=(ls if d<0 else rs)-d*(20*lean+4*wave)+pulse*1.3
        upper=R(-16 if d<0 else 14,-d*16,d*spread)
        r[label+'UpperArm']=C.transposed()@upper
        r[label+'LowerArm']=R((le if d<0 else re)+2*wave)
        r[label+'Hand']=R(-10,0,d*6)
        start=P@V((hx*d,0 if studio else -.01,0))+offset
        end=V((0,-A-L+(0 if studio else -.01)+(lf if d<0 else rf),d*.262))
        axis=(end-start).normalized()
        length=min((end-start).length,A+L-.0001)
        direction=V((d*.73+lean*.34,0,-1))
        bend=(direction-axis*direction.dot(axis)).normalized()
        u=(length**2+A**2-L**2)/(2*length)
        mid=axis*u+bend*sqrt(max(0,A*A-u*u))
        thigh=frame(-mid,bend)
        shin=frame(mid-axis*length,bend)
        r[label+'UpperLeg']=P.transposed()@thigh
        r[label+'LowerLeg']=thigh.transposed()@shin
        r[label+'Foot']=shin.transposed()@R(0,12 if d<0 else 43)
    return r,offset
data={'bones':[(p.name,p.parent.name if p.parent else '') for p in bones],'clips':{}}
actions=[]
rig.animation_data_create()
for name,k in keys.items():
    n=max(k);loop=n>=24
    act=b.data.actions.new(name)
    actions.append(act)
    act.use_fake_user=True
    rig.animation_data.action=act
    rows=[]
    prev={}
    for i in range(n+1):
        r,xyz=motion(name,i,n,k)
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
        adapted,_=motion(name,i,n,k,True)
        row=list(B@bones['LowerTorso'].bone.matrix_local.to_3x3()@bones['LowerTorso'].location)
        for p in bones:
            rest=B@p.bone.matrix_local.to_3x3()
            local=adapted[p.name] if p.name.endswith(('Leg','Foot')) else rest@p.matrix_basis.to_3x3()@rest.transposed()
            row.extend(local.to_quaternion())
        rows.append([round(x*100000) for x in row])
    if loop:assert rows[0]==rows[-1]
    data['clips'][name]=[loop,rows]
rig.animation_data.action=actions[1]
s.frame_start=1;s.frame_end=37;s.frame_set(1)
b.data.libraries.write(str(D/'RailSlide.blend'),{s,*actions},fake_user=True,compress=True)
(D/'poses.json').write_text(json.dumps(data,separators=(',',':')).replace('],[','],\n[')+'\n')
print([(a.name,a.frame_range[:]) for a in actions])
