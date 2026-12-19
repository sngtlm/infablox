"""Blender 5.3. Generate wall fittings and matching window cutouts in an isolated scene.
Coordinates in studs: lateral X, outward depth, height relative to the grab lip.
"""
from pathlib import Path
import bpy as b, bmesh, json, random
from math import pi, sin, cos, radians
from mathutils import Vector as V, Matrix as M

D=Path(__file__).resolve().parent
window=b.context.window
original=window.scene
scene=b.data.scenes.new("Canal Works")
window.scene=scene
scene.unit_settings.system='METRIC'
palette={
    'Iron':('343a3a','Metal',.81,.62),
    'Soot':('1a2326','Metal',.52,.79),
    'Brass':('b68a57','Metal',.8,.43),
    'Copper':('985c3b','CorrodedMetal',.72,.65),
    'Verdigris':('497465','Metal',.49,.78),
    'Tin':('8c9a95','Metal',.8,.53),
    'Enamel':('c5bca4','Metal',.38,.61),
    'Marl':('bca890','Concrete',.02,.89),
    'Stone':('897363','Slate',.03,.81),
    'Cold':('50d7ff','Neon',.04,.20)
}
materials={}
for key,(rgb,kind,metal,roughness) in palette.items():
    mat=b.data.materials.new('Canal_'+key)
    mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    col=tuple((x/255)**2.2 for x in bytes.fromhex(rgb))+(1,)
    mat.diffuse_color=col
    for label,val in [('Base Color',col),('Metallic',metal),('Roughness',roughness)]:
        bs.inputs[label].default_value=val
    if key=='Cold':
        bs.inputs['Emission Color'].default_value=col
        bs.inputs['Emission Strength'].default_value=2
    materials[key]=mat

spec={'palette':palette,'props':{},'windows':{}}
rng=random.Random(1927)
def begin(label,width,projection,offset):
    global group,meshes,entry,origin
    group=b.data.collections.new(label)
    scene.collection.children.link(group)
    meshes={}
    entry={'width':width,'projection':projection,'pieces':{}}
    origin=V((offset,0,4.3))
    spec['props'][label]=entry

def at(x,d,z):
    return V((x,-d,z))

def box(key,x,d,z,w,depth,h,edge=0,angle=0):
    bm=meshes.setdefault(key,bmesh.new())
    verts=bmesh.ops.create_cube(bm,size=1)['verts']
    rot=M.Rotation(radians(angle),3,'X')
    for v in verts:
        v.co=at(x,d,z)+rot@(v.co*V((w,depth,h)))
    if edge:
        edges=set(e for v in verts for e in v.link_edges)
        bmesh.ops.bevel(bm,geom=list(edges)+verts,offset=edge,segments=1,affect='EDGES')

def rod(key,p,q,r,n=12):
    a,c=at(*p),at(*q)
    bm=meshes.setdefault(key,bmesh.new())
    trans=M.Translation((a+c)*.5)@(c-a).to_track_quat('Z','Y').to_matrix().to_4x4()
    bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r,depth=(c-a).length,matrix=trans)

def bolt(x,d,z,r=.051):
    rod('Iron',(x,d-.022,z),(x,d+.021,z),r*1.38,10)
    rod('Brass',(x,d+.017,z),(x,d+.06,z),r,6)

def patina(x,d,z,width,key='Copper',n=6):
    # Small edge chips, biased toward the lower seams.
    for i in range(n):
        box(key,x+width*((i+.5+rng.uniform(-.3,.3))/n-.5),d,z-rng.uniform(0,.023),
            rng.uniform(.047,.165),.012,rng.uniform(.018,.045))

def finish():
    for key,bm in meshes.items():
        name=group.name+'_'+key
        mesh=b.data.meshes.new(name)
        bm.normal_update()
        bm.to_mesh(mesh)
        bm.free()
        mesh.validate()
        mesh.update()
        mesh.materials.append(materials[key])
        uv=mesh.uv_layers.new(name='Planar')
        for face in mesh.polygons:
            n=face.normal
            u=V((0,0,1)).cross(n).normalized() if abs(n.z)<.96 else V((1,0,0))
            v=n.cross(u)
            for i in face.loop_indices:
                p=mesh.vertices[mesh.loops[i].vertex_index].co
                uv.data[i].uv=(p.dot(u)*.4,p.dot(v)*.4)
        lo=V(map(min,zip(*(v.co for v in mesh.vertices))))
        hi=V(map(max,zip(*(v.co for v in mesh.vertices))))
        center=(lo+hi)*.5
        for v in mesh.vertices:
            v.co=(v.co-center)*.28
        mesh.update()
        obj=b.data.objects.new(name,mesh)
        obj.location=(origin+center)*.28
        group.objects.link(obj)
        count=len(mesh.loop_triangles)
        assert 0<count<20000
        entry['pieces'][name]=[key,*[round(c,6) for c in (*center,*(hi-lo))],count]

def vent():
    begin('ClimbWallVent',2.48,.78,-6)
    box('Iron',0,.063,-.77,2.46,.24,1.46,.047)
    box('Soot',0,.19,-.8,2.19,.076,1.16,.026)
    for x in (-1.146,1.146):
        box('Copper',x,.286,-.78,.13,.41,1.25,.025)
        for z in (-.29,-1.28):bolt(x,.494,z,.041)
    for i in range(6):
        box('Iron' if i%3 else 'Copper',0,.36,-.321-i*.174,2.17,.375,.058,.011,17)
    box('Iron',0,.385,-1.418,2.38,.5,.13,.021)
    box('Copper',0,.35,-.099,2.48,.86,.198,.034)
    box('Verdigris',0,.777,-.116,2.3,.036,.057)
    patina(0,.635,-1.39,2.2)
    finish()

def square():
    begin('ClimbSquareLedge',2.18,.86,-2.7)
    box('Stone',0,.168,-.695,1.9,.463,1.12,.063)
    box('Marl',0,.328,-.534,1.75,.69,.698,.059)
    box('Stone',0,.44,-.309,2.01,.653,.148,.026)
    box('Marl',0,.39,-.116,2.18,.94,.232,.035)
    for x in (-.787,.787):
        box('Iron',x,.095,-.854,.258,.246,1.13,.018)
        box('Iron',x,.433,-.84,.23,.614,.116,.015)
        rod('Copper',(x,.18,-1.243),(x,.665,-.878),.076,8)
        bolt(x,.218,-1.30)
    box('Stone',0,.668,-.568,1.13,.034,.312,.013)
    box('Marl',0,.683,-.573,1.02,.052,.229,.019)
    patina(0,.857,-.151,1.86,'Stone',4)
    finish()

def gutter():
    begin('ClimbGutter',4.32,.85,1.4)
    # Half-round copper trough with rolled edges and a return to the rain leader.
    box('Iron',0,.058,-.265,4.18,.18,.438,.024)
    for i in range(10):
        a=pi*(i+.5)/10
        box('Verdigris' if i in (2,3,7) else 'Copper',0,.432+.357*cos(a),-.103-.357*sin(a),
            4.28,.067,.129,0,a*180/pi)
    for d in (.088,.779):
        rod('Tin',(-2.19,d,-.073),(2.19,d,-.073),.073)
    for x in (-2.128,2.128):
        box('Copper',x,.426,-.245,.095,.8,.467,.028)
    for x in (-1.72,-.31,1.72):
        box('Iron',x,.045,-.497,.227,.17,.838,.019)
        rod('Iron',(x,.074,-.76),(x,.728,-.282),.064,8)
        bolt(x,.13,-.80)
        for i in range(6):
            a=pi*(i+.5)/6
            box('Iron',x,.432+.389*cos(a),-.103-.389*sin(a),.146,.058,.224,0,a*180/pi)
    x=1.025
    rod('Copper',(x,.409,-.372),(x,.409,-.861),.205)
    rod('Copper',(x,.409,-.777),(x,.235,-1.153),.172)
    rod('Verdigris',(x,.235,-1.085),(x,.235,-3.62),.169)
    rod('Copper',(x,.235,-3.55),(x,.012,-3.818),.165)
    box('Iron',x,.031,-3.79,.604,.153,.55,.035)
    for z,d in [(-.57,.409),(-1.36,.235),(-3.26,.235)]:
        rod('Tin',(x,d,z-.078),(x,d,z+.078),.23)
        if d<.4:
            box('Iron',x,.052,z,.83,.18,.187,.022)
            for off in (-.318,.318):bolt(x+off,.139,z,.04)
    finish()

def ac():
    begin('ClimbACUnit',3.48,1.32,6.35)
    box('Tin',0,.56,-1.02,3.36,1.236,1.9,.068)
    box('Enamel',0,.615,-.093,3.48,1.41,.186,.032)
    box('Iron',0,.637,-1.938,3.413,1.357,.159,.028)
    box('Enamel',0,1.199,-1.009,3.32,.17,1.735,.034)
    box('Soot',-.369,1.288,-1.012,2.285,.065,1.446,.022)
    for i in range(10):
        box('Tin' if i%4 else 'Iron',-.369,1.348,-.389-i*.137,2.182,.139,.034,.007,19)
    for x in (-1.532,-.94,.21,.784):
        box('Enamel' if x in (-1.532,.784) else 'Iron',x,1.418,-1.016,.049,.042,1.462)
    for x in (-1.679,1.679):
        for i in range(6):
            box('Iron',x,.276+.126*i,-1.06,.028,.067,.996)
    box('Iron',1.18,1.296,-1.011,.639,.065,1.43,.025)
    box('Tin',1.18,1.333,-.953,.542,.059,1.203,.029)
    box('Soot',1.18,1.373,-.593,.482,.046,.215,.021)
    box('Cold',1.18,1.408,-.591,.384,.062,.096)
    for z in (-.983,-1.293):
        rod('Iron',(1.18,1.36,z),(1.18,1.46,z),.115)
        box('Enamel',1.18,1.463,z,.032,.02,.12)
    for x in (-1.225,1.225):
        box('Iron',x,.042,-2.072,.268,.21,1.59,.019)
        box('Iron',x,.653,-2.056,.239,1.406,.159,.021)
        rod('Copper',(x,.094,-2.718),(x,1.157,-2.085),.075,8)
        bolt(x,.149,-2.74)
    for x in (-1.593,1.593):
        for z in (-.267,-1.766):bolt(x,1.28,z,.035)
    for z in (-.122,-1.821):
        patina(0,1.318 if z>-.3 else 1.284,z,3.25,'Copper',9)
    rod('Soot',(.924,.75,-2.004),(.924,.75,-2.34),.058,8)
    rod('Soot',(.924,.75,-2.3),(.924,0,-2.605),.057,8)
    rod('Copper',(.924,.75,-2.103),(.924,.75,-2.223),.093)
    finish()

def cutouts():
    # The building's existing windows share meshes across all elevations.
    # Keep the original storefronts and all upper bays outside the three routes.
    coll=b.data.collections.new("Installation")
    scene.collection.children.link(coll)
    with b.data.libraries.load(str(D.parent/'FrenchQuarterCorner'/'FrenchQuarterCorner.blend')) as (lib,dst):
        dst.objects=[n for n in lib.objects if n.startswith("FQ_Windows_")]
    for obj in dst.objects:
        key=obj.name.split('.')[0]
        if key in {'FQ_Windows_Gold0','FQ_Windows_Glow0'}:continue
        coll.objects.link(obj)
        b.context.view_layer.update()
        mesh=obj.data
        def omit(v):
            x,y,z=obj.matrix_world@v.co/.28
            return x< -20.55 or (z>16 and ((y< -17 and abs(x+10)<3.4) or
                (x>20 and abs(y+1)<3.4) or (y>17 and abs(x)<3.4)))
        bm=bmesh.new()
        bm.from_mesh(mesh)
        drop={v for v in bm.verts if omit(v)}
        assert not any((a in drop)!=(c in drop) for a,c in (e.verts for e in bm.edges)),key
        bmesh.ops.delete(bm,geom=list(drop),context='VERTS')
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        coords=[obj.matrix_world@v.co for v in mesh.vertices]
        lo=V(map(min,zip(*coords)))
        hi=V(map(max,zip(*coords)))
        center=(lo+hi)*.5
        for v in mesh.vertices:v.co+=obj.location-center
        obj.location=center
        mesh.update()
        count=len(mesh.loop_triangles)
        assert 0<count<20000
        spec['windows'][key]=[round(a/.28,6) for a in (*center,*(hi-lo))]+[count]
        obj.name='Fit_'+key[11:]
        mesh.name=obj.name
    assert spec['windows']['FQ_Windows_Black0'][-1]==34*12

try:
    vent()
    square()
    gutter()
    ac()
    b.context.view_layer.update()
    b.data.libraries.write(str(D/'ClimbProps.blend'),{scene},fake_user=True,compress=True)
    cutouts()
    b.context.view_layer.update()
    b.ops.export_scene.gltf(filepath=str(D/'ClimbProps.glb'),export_format='GLB',
                            use_active_scene=True,export_yup=True,export_animations=False)
    (D/'kit.json').write_text(json.dumps(spec,indent=2)+'\n')
    print('Props:',[(k,sum(v[-1] for v in rec['pieces'].values())) for k,rec in spec['props'].items()])
    print('Windows:',len(spec['windows']),max(v[-1] for v in spec['windows'].values()))
finally:
    window.scene=original
    b.data.scenes.remove(scene)
