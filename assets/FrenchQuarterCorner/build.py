"""InfaBlox / FrenchQuarterCorner. Run in Blender 5.3 with --python build.py.
Coordinates in studs: X along the shopfront, Y into the block, Z up.
Each local elevation uses (run, outward offset, height) in the helpers below.
"""
import bpy as b, json, random
from math import pi, cos, sin, tan, atan2, hypot, radians
from mathutils import Vector as V, Matrix as M
from pathlib import Path
D=Path(__file__).resolve().parent
rng=random.Random(315)
s=b.data.scenes.new('FrenchQuarterCorner')
ctx=b.context
ctx.window.scene=s
s.unit_settings.system='METRIC'
s.world=b.data.worlds.new('Quarter daylight')
s.world.color=(.25,.31,.4)
groups={}
for key in ('Facade','Windows','Balconies','Signs','Roof'):
    groups[key]=b.data.collections.new(key)
    s.collection.children.link(groups[key])
# Roblox palette and physical finishes
palette={
 'Brick':('904f40','Brick'), 'Kiln':('713e34','Brick'), 'Oxide':('b36246','Brick'),
 'Plaster':('c3a47e','Concrete'), 'Stain':('a38263','Concrete'),
 'Stone':('dbc39d','Concrete'),'Ash':('91806b','Slate'),'Base':('706658','Slate'),
 'Iron':('232a2b','Metal'),'Rust':('473735','CorrodedMetal'),'Verde':('365854','WoodPlanks'),
 'Teal':('1f3839','Wood'),'Trim':('efe0b8','Wood'),'Pane':('223440','Glass'),
 'Amber':('b97a43','Glass'),'Ruby':('762b30','Metal'),'Gold':('bd8547','Metal'),
 'Glow':('ffb757','Neon'),'Tube':('ff4150','Neon'),'Ice':('98eafa','Neon'),
 'Pitch':('403e41','Slate'),'Black':('151b20','Metal')}
def rgb(h):return tuple(int(h[j:j+2],16) for j in (0,2,4))
materials={}
for key,(h,kind) in palette.items():
    m=b.data.materials.new('FQ_'+key)
    m.use_nodes=True
    q=m.node_tree.nodes.get('Principled BSDF')
    c=tuple((x/255)**2.2 for x in rgb(h))+(1,)
    m.diffuse_color=c
    q.inputs['Base Color'].default_value=c
    q.inputs['Metallic'].default_value=.73 if kind=='Metal' else .44 if kind=='CorrodedMetal' else 0
    q.inputs['Roughness'].default_value=.27 if kind in ['Metal','Glass'] else .77
    if kind=='Neon':
        q.inputs['Emission Color'].default_value=c
        q.inputs['Emission Strength'].default_value=3
    materials[key]=m
batches={}
solids=[]
data={'groups':list(groups),'palette':palette,'meshes':{},'solids':solids,'lights':[]}
def wall(x,y,theta):
    global O,U,N,A
    O=V((x,y,0));U=V((cos(theta),sin(theta),0));N=V((sin(theta),-cos(theta),0));A=theta
Z=V((0,0,1))
def point(x,d,z):return O+U*x+N*d+Z*z
def nums(v):return [round(i,5) for i in v]
def collider(n,x,d,z,w,t,h,tag=False,pitch=0):
    solids.append([g,n,*nums(point(x,d,z)),*nums((w,t,h,A,pitch)),int(tag)])
def add(k,verts,faces):
    key=(g,k)
    if key not in batches or len(batches[key][-1][1])+len(faces)>7500:
        batches.setdefault(key,[]).append(([],[]))
    vs,fs=batches[key][-1]
    idx=len(vs)
    vs.extend(verts)
    fs.extend(tuple(idx+i for i in f) for f in faces)
def prism(k,poly,d,t):
    # ccw in facade plane seen from street
    l=len(poly)
    add(k,[point(x,v,z) for v in (d+t/2,d-t/2) for x,z in poly],
        [tuple(range(l)),tuple(reversed(range(l,2*l)))]+
        [(i,i+l,(i+1)%l+l,(i+1)%l) for i in range(l)])
def box(k,x,d,z,w,t,h,a=0):
    poly=[(x+i*cos(a)-j*sin(a),z+i*sin(a)+j*cos(a)) for i,j in
          [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]]
    prism(k,poly,d,t)
def beam(k,x,y,u,v,d,w=.07,t=None):
    box(k,(x+u)/2,d,(y+v)/2,hypot(u-x,v-y),t or w,w,atan2(v-y,u-x))
def ring(k,x,d,z,r,t=.048,n=10):
    for i in range(n):
        a=i*2*pi/n; a1=(i+1)*2*pi/n
        beam(k,x+r*cos(a),z+r*sin(a),x+r*cos(a1),z+r*sin(a1),d,t)
def light(x,d,z,color,reach,brightness):
    data['lights'].append([*nums(point(x,d,z)),color,reach,brightness])
def shelf(n,x,z,w,depth,k='Stone',tag=True):
    # Return concealed in the wall for the controller's 1.1 stud top probe.
    h=.36 if n=='Ledge_Sill' else .32
    box(k,x,depth/2-.025,z-h/2-.035,w,depth+.05,h-.07)
    # Inclined front arris and small returns over the stone fascia
    def corners(wid,out,ht):
        return [point(x+dx,off,ht) for dx,off in [(-wid/2,out),(wid/2,out),(wid/2,-.045),(-wid/2,-.045)]]
    add(k,corners(w,depth,z-.07)+corners(w-.14,depth-.07,z),
        [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
    beam('Ash',x-w*.5+.15,z-h-.11,x+w*.5-.15,z-h-.11,depth*.35,.22,depth*.7)
    collider(n,x,(depth-1.3)*.5,z-h/2,w,depth+1.3,h,tag)
def trim(x,z,w,d,k,h):
    box(k,x,d/2-.04,z,w,d+.08,h)
def arch(x,z,w):
    for j in range(-4,5):
        def p(u,up):
            v=u/4.5
            return (x+v*(w*.5+.22*up),z+.34*(1-v*v)+.78*up)
        prism('Stone' if not j else ('Kiln','Oxide','Brick')[j%3],
              [p(j-.47,0),p(j+.47,0),p(j+.47,1),p(j-.47,1)],.23,.37)
def weather(x,lo,hi,w):
    # Ragged patches of remaining lime render, stepped to follow brick courses
    width=w
    for i in range(int((hi-lo)/.57)):
        width=max(w*.44,min(w,width+rng.uniform(-.95,1.04)))
        h=lo+.57*i
        box('Stain',x,.033,h,width+.34,.052,.572)
        box('Plaster',x+rng.uniform(-.07,.07),.075,h,width,.04,.571)
        if rng.random()<.28:
            box('Kiln',x+width*.5+.66,.054,h,1.05,.036,.45)
def window(x,z,top,shutter=False,shop=False):
    global g
    g='Windows'
    w=5.65 if shop else 3.57
    h=top-z-1.05
    mid=z+h/2
    box('Black',x,.064,mid,w+.33,.19,h+.16)
    box('Amber' if rng.random()<.27 else 'Pane',x,.166,mid,w-.23,.055,h-.27)
    for side in (-1,1):
        box('Teal' if shop else 'Trim',x+side*(w/2-.06),.233,mid,.18,.23,h+.18)
        if shutter:
            sx=x+side*(w/2+.78)
            box('Teal',sx,.177,mid,1.26,.23,h)
            for q in (-1,1):
                box('Verde',sx,.316,mid+q*h/4,1.03,.07,h*.44)
                for i in range(-2,3):
                    box('Teal',sx,.36,mid+q*h/4+i*.37,.95,.055,.073)
    for f in [0,.51,1]:
        box('Gold' if shop else 'Trim',x,.245,z+h*f,w,.185,.15 if f!=.51 else .215)
    for sx in [-1,1]:
        box('Iron' if shop else 'Ash',x+sx*w/6,.216,mid,.077,.089,h)
    if not shop:
        box('Ash',x,.21,z+h*.76,w,.09,.076)
    arch(x,top-1.18,w+.23)
    shelf('Ledge_Sill',x,z,w+.58,.92)
    shelf('Ledge_Lintel',x,top,w+.78,.62)
    for sx in (-1,1):
        cx=x+sx*(w/2-.32)
        box('Iron',cx,.29,z-.86,.18,.58,.95)
        box('Rust',cx,.38,z-.6,.29,.74,.21)
        collider('Ledge_Bracket',cx,.29,z-.86,.18,.58,.95,True)
    if not shop:
        box('Iron',x,.73,z+.93,w+.08,.088,.103)
        box('Iron',x,.73,z+.13,w+.08,.088,.11)
        for i in range(-3,4):
            box('Iron',x+i*.564,.73,z+.54,.058,.064,.85)
        for i in [-1,1]:
            beam('Iron',x+.57*i,z+.51,x+.86*i,z+.86,.73,.062)
            beam('Iron',x+.86*i,z+.86,x+1.14*i,z+.51,.73,.062)
        collider('Ledge_Bracket',x,.73,z+.93,w,.086,.103,True)
    else:
        box('Glow',x,.26,z+h-.37,w-.24,.12,.09)
def door(x):
    global g
    g='Facade'
    box('Black',x,-1.55,6.7,6,.26,13.45)
    for side in (-1,1):
        box('Base',x+side*2.83,-.8,6.7,.35,1.7,13.45)
        box('Teal',x+side*1.21,-1.34,5.38,2.35,.22,10.6)
        box('Amber',x+side*1.21,-1.195,6.5,1.93,.09,6)
        box('Verde',x+side*1.21,-1.185,1.74,1.85,.11,2.24)
        box('Gold',x+side*.29,-1.06,4.29,.11,.23,1.34)
        box('Gold',x+side*2.51,-1.18,5.45,.16,.18,10.9)
        box('Tube',x+side*2.58,.115,5.58,.106,.12,10.84)
    box('Gold',x,-1.21,10.83,5.1,.27,.22)
    box('Tube',x,.115,11,5.26,.13,.135)
    box('Ruby',x,-.8,12.26,5.75,1.85,2.34)
    box('Stone',x,-.61,.19,5.8,2.7,.38)
    collider('Entrance',x,-1.4,6,5.85,.4,12)
    collider('Threshold',x,-.61,.19,5.8,2.7,.38)
    light(x,.89,9.8,'Tube',10,1.35)
def elevation(l,r,xs,entries=(),principal=False):
    global g
    g='Facade'
    width=r-l
    mid=(r+l)/2
    spans=[l]+[v for x in entries for v in (x-2.88,x+2.88)]+[r]
    for a,c in zip(spans[::2],spans[1::2]):
        m=(a+c)/2
        box('Brick',m,-.83,6.8,c-a,1.66,13.6)
        box('Base',m,.09,1.29,c-a,.23,2.58)
        trim(m,2.62,c-a,.35,'Ash',.3)
        collider('Masonry',m,-.07,6.8,c-a,.14,13.6)
    for x in entries:door(x)
    box('Brick',mid,-.83,29.3,width,1.66,31.4)
    collider('Masonry',mid,-.07,29.3,width,.14,31.4)
    collider('WallCore',mid,-2.07,22.5,width,.7,45)
    for z in (5.5,21.5,36.5):
        for a,c in (zip(spans[::2],spans[1::2]) if z<10 else [(l,r)]):
            shelf('Ledge_Belt',(a+c)/2,z,c-a,.382,'Ash')
    for z in (13.7,28.95,44.1):
        trim(mid,z-.27,width,.42,'Base',.62)
        shelf('Ledge_Belt',mid,z,width,.54)
    for j,x in enumerate(xs):
        for idx,(z,t) in enumerate([(5.5,13.7),(21.5,28.95),(36.5,44.1)]):
            if not idx and x in entries:continue
            window(x,z,t,idx>0 and (j+idx)%3==1,principal and idx==0)
    g='Facade'
    for x in (l+.78,r-.78):
        for h in (6.6,20.87,35.94):
            box('Kiln',x,.085,h,1.13,.24,12.5)
            for z in (-5.96,5.96):
                box('Ash',x,.24,h+z,1.46,.43,.37)
    for x in xs[::3]:
        weather(x+.36,15.6,28.45,5.75)
        weather(x+1.08,30.2,43.4,5.19)
    for x in (l+.83,r-.83):
        box('Rust',x,.438,22.16,.23,.24,44.15)
        for h in (1.7,8.2,16.3,23.3,31.8,39.6,43.2):
            box('Iron',x,.43,h,.35,.32,.17)
    for i in range(14):
        x=rng.uniform(l+1,r-1)
        z=rng.choice([16.2,17.9,31.6,32.74,33.88,18.48])
        box(rng.choice(['Kiln','Oxide']),x,.019,z,1.03,.053,.44)
    g='Roof'
    cornice(mid,width)
def cornice(mid,w):
    for h,d,k,t in [(44.37,.48,'Teal',.6),(44.86,.88,'Stone',.29),(45.11,1.03,'Ash',.24),
                     (46,.11,'Kiln',1.66),(46.93,.43,'Stone',.28)]:
        box(k,mid,d/2-.42,h,w,.84+d,t)
    for j in range(int(w/1.06)):
        box('Stone',mid-w/2+.55+j*1.06,.49,44.49,.49,.52,.47)
    collider('Ledge_Cornice',mid,-.25,44.96,w,2.56,.51,True)
    collider('Ledge_Parapet',mid,-.24,46.1,w,1.29,1.95,True)
wall(0,-18,0)
elevation(-21,15,[-17,-10,-3,4,11],(11,),True)
wall(21,0,pi/2)
elevation(-12,18,[-8,-1,6,13],(-8,),True)
wall(0,18,pi)
elevation(-21,21,[-16,-8,0,8,16])
wall(-21,0,-pi/2)
elevation(-18,18,[-13.5,-4.5,4.5,13.5])
def arc(angle,radius=6):
    wall(15+radius*sin(angle),-12-radius*cos(angle),angle)
step=pi/16
for i in range(8):
    arc(step*(i+.5))
    w=12*tan(step/2)
    g='Facade'
    box('Kiln',0,-.67,22.5,w+.028,1.34,45)
    box('Base',0,.064,1.26,w+.055,.22,2.52)
    collider('CornerWall',0,-.53,22.5,w+.05,1.08,45)
    for z in (5.5,13.7,21.5,28.95,36.5,44.1):
        box('Ash',0,.11,z-.2,w+.12,.56,.4)
    for h in (9,25,40):
        box('Teal',0,.058,h,w,.18,6.23)
        box('Amber' if h==9 else 'Pane',0,.167,h,w-.134,.049,5.84)
        box('Gold',0,.22,h,w+.06,.12,.123)
    g='Roof'
    cornice(0,w+.13)
wall(0,0,0)
g='Roof'
for x,y,w,t in [(-3,0,36,36),(18,3,6,30)]:
    box('Pitch',x,-y,44.75,w,t,.64)
    collider('RoofDeck',x,-y,44.75,w,t,.64,True)
for i in range(8):
    arc(step*(i+.5))
    box('Pitch',0,-3,44.75,1.22,6.1,.64)
    collider('RoofDeck',0,-3,44.75,1.22,6.1,.64,True)
wall(0,0,0)
for x,y in [(-14,10),(8,-8)]:
    box('Brick',x,y,46.19,2.5,2.5,2.26)
    box('Ash',x,y,47.34,2.96,2.96,.37)
    box('Black',x,y,47.57,2,2,.16)
    collider('Chimney',x,y,46.23,2.73,2.73,2.45,True)
for x in [-8,-2]:
    box('Base',x,-8,45.89,5,3.7,1.63)
    box('Iron',x,-8,46.76,5.21,3.87,.23)
    for j in range(6):box('Black',x,-6.136,45.35+j*.199,4.16,.054,.103)
    collider('AirHandler',x,-8,45.94,5,3.7,1.74,True)
def rail(l,r,d,z,ornate=True):
    width=r-l
    for h,size in [(.15,.12),(2.58,.11),(3.04,.19)]:
        box('Iron',(r+l)/2,d,z+h,width+.04,size,size)
    cnt=max(1,round(width/1.57))
    k=width/cnt
    for i in range(cnt):
        x=l+(i+.5)*k
        box('Iron',x-k/2,d,z+1.54,.105,.11,3.03)
        box('Iron',x,d,z+1.53,.075,.071,2.89)
        if ornate:
            ring('Iron',x,d,z+1.36,min(.55,.41*k),.076,8)
            for sign in (-1,1):
                beam('Iron',x,z+.18,x+sign*k*.42,z+1.32,d,.063)
                beam('Iron',x,z+2.55,x+sign*k*.42,z+1.32,d,.063)
            box('Gold',x,d,z+2.8,.17,.15,.17,pi/4)
def post(x,d):
    box('Iron',x,d,22.49,.22,.24,44.98)
    for h in [0,13.7,28.95]:
        box('Iron',x,d,h+.59,.43,.42,1.17)
        for j in [1.18,12.46,12.83]:
            box('Rust',x,d,h+j,.45,.45,.18)
        for side in [-1,1]:
            beam('Iron',x,h+11.03,x+side*2.1,h+13,d,.123)
            ring('Iron',x+side*.59,d,h+12.48,.385,.083,8)
def deck(l,r,depth,z,curved=False):
    w=r-l
    m=(l+r)/2
    thick=.49
    rim=depth-.09
    box('Iron',m,depth/2,z-.275,w,depth,.53)
    box('Verde',m,depth/2,z-.05,w,depth,.1)
    collider('Ledge_Balcony',m,depth/2,z-.26,w,depth,.52,True)
    box('Gold',m,rim,z-.09,w,.22,.103)
    box('Rust',m,rim,z-.68,w,.26,.224)
    count=max(1,round(w/.69))
    for i in range(count):
        box('Glow',l+(i+.5)*w/count,depth+.04,z-.37,.143,.111,.143,pi/4)
    if z<40: rail(l,r,rim-.09,z)
    if not curved:
        for i in range(round(w/2.5)):
            box('Iron',l+.41+2.5*i,depth/2,z-.773,.197,depth,.38)
g='Balconies'
levels=(13.7,28.95,44.1)
for x,y,a,l,r in [(0,-18,0,-6.5,15),(21,0,pi/2,-12,-4.5)]:
    wall(x,y,a)
    for z in levels:deck(l,r,4.55,z)
    for j in range(round((r-l)/7)+1):post(l+.15+(r-l-.3)*j/round((r-l)/7),4.26)
for i in range(8):
    arc((i+.5)*step)
    w=10.55*tan(step/2)
    for z in levels:deck(-w,w,4.55,z,True)
    if i in (2,5):post(0,4.27)
# Side fire escape by the service lane
wall(21,0,pi/2)
for j,h in enumerate(levels):
    box('Iron',12,1.98,h-.17,10.8,4,.34)
    collider('Ledge_Balcony',12,2,h-.17,10.8,4,.34,True)
    rail(6.6,17.4,3.81,h,False)
    for x in [7,10.3,14,17]:
        box('Rust',x,1.19,h-.68,.16,2.38,.96)
    if j<2:
        direction=1 if j==0 else -1
        a=atan2(15.25,9*direction)
        for d in [4.05,6.08]:
            beam('Iron',12-4.5*direction,h-.15,12+4.5*direction,h+15.1,d,.21)
            beam('Rust',12-4.5*direction,h+2.53,12+4.5*direction,h+17.78,d,.141)
        for i in range(18):
            x=12+direction*(i-8.5)*.5
            z=h+(i+1)*15.25/18
            box('Iron',x,5.08,z-.08,.6,2.22,.16)
            if not i%3:box('Rust',x,6.08,z+1.18,.11,.116,2.55)
        collider('StairRun',12,5.08,h+7.65,17.72,2.2,.24,False,a)
    for x in [7.25,16.75]:
        box('Iron',x,5.02,h-.145,1.61,2.19,.29)
        collider('Ledge_Balcony',x,5.02,h-.145,1.61,2.19,.29,True)
for x in [6.76,7.95]:box('Rust',x,3.64,6.85,.122,.115,13.7)
for j in range(13):box('Iron',7.36,3.64,.67+j,1.27,.115,.094)
collider('AccessLadder',7.36,3.64,6.85,1.25,.24,13.7)
g='Signs'
# Rounded marquee sweeps around the corner. Lettering is editable in Studio.
for i in range(8):
    arc((i+.5)*step)
    w=10.8*tan(step/2)*2
    box('Ruby',0,4.59,12.04,w,.41,2.29)
    for z in [10.95,13.15]:
        box('Gold',0,4.72,z,w,.3,.19)
        box('Tube',0,4.91,z,w,.081,.085)
        for j in [-1,0,1]:
            box('Glow',j*.675,4.946,z+(.21 if z<12 else -.21),.117,.117,.117)
    if i in [1,6]:light(0,4.3,10.46,'Glow',12,1.4)
wall(21,0,pi/2)
for z in [15.1,27.9]:
    box('Iron',2,2.44,z,.25,4.89,.24)
    box('Gold',2,.21,z,.67,.35,1.1)
    box('Rust',2,1.3,z-.64,.17,2.62,.15)
wall(24.35,2,0)
box('Iron',0,0,21.48,3.66,.73,15.2)
for side in [-1,1]:
    box('Teal',0,.39*side,21.48,3.37,.083,14.81)
    box('Gold',1.74*side,0,21.48,.118,.93,15.21)
    box('Ice',1.52*side,.449,21.48,.065,.088,14.28)
    box('Gold',0,0,21.48+7.5*side,3.6,.93,.17)
wall(0,-18,0)
for x in (-17,-10,-3,4):
    light(x,1.55,10.87,'Glow',7,.6)
for i in range(3):
    x=-6.5+i*7.1
    for j in range(11):
        u=j/10
        y=12.71-4*u*(1-u)*1.08
        box('Glow' if j%2 else 'Tube',x+u*7,3.36,y,.155,.155,.195,pi/4)
        if j:
            beam('Black',x+(u-.1)*7,12.71-4*(u-.1)*(1.1-u)*1.08,x+u*7,y,3.36,.044)
# Clean mesh origins, one finish per mesh. A stud is 28 cm.
ctx.view_layer.update()
b.ops.object.select_all(action='DESELECT')
for (group,key),parts in batches.items():
    for idx,(vs,fs) in enumerate(parts):
        name='FQ_'+group+'_'+key+str(idx)
        lo=V(min(p[i] for p in vs) for i in range(3))
        hi=V(max(p[i] for p in vs) for i in range(3))
        center=(lo+hi)*.5
        mesh=b.data.meshes.new(name)
        mesh.from_pydata([(v-center)*.28 for v in vs],[],fs)
        mesh.update()
        mesh.materials.append(materials[key])
        uv=mesh.uv_layers.new()
        for face in mesh.polygons:
            n=face.normal
            u=Z.cross(n).normalized() if abs(n.z)<.95 else V((1,0,0))
            v=n.cross(u)
            for i in face.loop_indices:
                p=mesh.vertices[mesh.loops[i].vertex_index].co/.28+center
                uv.data[i].uv=(p.dot(u)/6,p.dot(v)/6)
        ob=b.data.objects.new(name,mesh)
        ob.location=center*.28
        groups[group].objects.link(ob)
        ob.select_set(True)
        tris=sum(len(f)-2 for f in fs)
        assert tris<20000
        data['meshes'][name]=[group,key,*nums(center),*nums(hi-lo),tris]
ctx.view_layer.update()
for area in ctx.window.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.region_3d.view_location=(0,0,6.3)
        view.region_3d.view_rotation=V((-1,1.4,-.39)).to_track_quat('-Z','Y')
        view.region_3d.view_distance=27
        view.overlay.show_overlays=False
        view.shading.type='SOLID'
        view.shading.color_type='MATERIAL'
        view.shading.show_cavity=True
b.ops.export_scene.gltf(filepath=str(D/'FrenchQuarterCorner.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_animations=False)
(D/'modules.json').write_text(json.dumps(data,indent=1)+'\n')
# Editable lettering mirrors Studio's SurfaceGui pass. Keep it out of the GLB.
def add_lettering(scene):
    import bpy
    from math import pi, sin, cos
    group=next(c for c in scene.collection.children if c.name.startswith('Signs'))
    def glyph(label,letter,x,y,z,angle,size,finish):
        font=bpy.data.curves.new(label,'FONT')
        font.body=letter
        font.align_x='CENTER'
        font.align_y='CENTER'
        font.size=size*.28
        font.extrude=.009
        font.bevel_depth=.006
        font.materials.append(next(o for o in group.objects if o.name.startswith('FQ_Signs_'+finish)).data.materials[0])
        obj=bpy.data.objects.new(label,font)
        group.objects.link(obj)
        obj.location=(x*.28,y*.28,z*.28)
        obj.rotation_euler=(pi/2,0,angle)
    for i,ch in enumerate('LIVE JAZZ'):
        if ch==' ':continue
        a=(i+.5)*pi/18
        glyph('Marquee_%02d'%i,ch,15+10.94*sin(a),-12-10.94*cos(a),12.05,a,1.88,'Glow')
    for side in (1,-1):
        for i,ch in enumerate('DINER'):
            glyph('Blade_%d_%d'%(side,i),ch,24.35,2-side*.51,21.48+(2-i)*2.65,0 if side==1 else pi,2.78,'Ice')
add_lettering(b.context.scene)
# The GLB is an unscaled import template. Match the Studio installation in the editable scene.
def set_tiers(scene):
    import bpy, math
    from mathutils import Vector
    from pathlib import Path
    import json
    spec=json.loads((Path(__file__).resolve().parent/'modules.json').read_text())
    for ob in list(scene.objects):
        name=ob.name.split('.')[0]
        if name.startswith('FQ_Roof_'):
            ob.location.z-=4.075*.28
        elif name.startswith('FQ_Windows_'):
            ob.location.z=20*.28+(ob.location.z-21.5*.28)*11.5/15
            for v in ob.data.vertices:v.co.z*=11.5/15
        else:
            ob.location.z*=40.925/45
            if ob.type=='MESH':
                for v in ob.data.vertices:v.co.z*=40.925/45
            else:ob.scale.y*=40.925/45
    mesh=bpy.data.meshes.new('Street stone')
    mesh.from_pydata([(x,y,z) for z in (-.5,.5) for y in (-.5,.5) for x in (-.5,.5)],[],
        [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)])
    stone=next(o for o in scene.objects if o.name.startswith('FQ_Windows_Stone'))
    mesh.materials.append(stone.data.materials[0])
    for group,n,x,y,z,w,t,h,a,_,tag in spec['solids']:
        if n!='Ledge_Sill' or z>10:continue
        obj=bpy.data.objects.new('Street sill',mesh)
        stone.users_collection[0].objects.link(obj)
        obj.location=Vector((x+.65*math.sin(a),y-.65*math.cos(a),8.32))*.28
        obj.scale=Vector((w,.92,.36))*.28
        obj.rotation_euler.z=a
    scene['SillTopsStuds']=[8.5,20.,31.5,43.]
set_tiers(b.context.scene)
b.data.libraries.write(str(D/'FrenchQuarterCorner.blend'),{s},fake_user=True,compress=True)
print('FQ result',len(data['meshes']),sum(v[-1] for v in data['meshes'].values()),len(solids))
