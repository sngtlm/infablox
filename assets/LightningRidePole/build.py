"""Blender 5.3. Model in studs, +Y away from the wall. Export a Studio primitive manifest."""
import bpy as b, json, math
from mathutils import Vector as V
from pathlib import Path
D=Path(__file__).resolve().parent
s=b.data.scenes.new('LightningRidePole')
b.context.window.scene=s
s.unit_settings.system='METRIC'
palette={'Shell':('484a46','CorrodedMetal'),'Rim':('858883','Metal'),'Iron':('27292c','Metal'),
 'Oxide':('955435','CorrodedMetal'),'Brass':('bb8346','Metal'),'Clay':('c2b899','CeramicTiles'),
 'Charge':('78deff','Neon'),'Pilot':('ffac2e','Neon'),'Void':('11191e','SmoothPlastic')}
materials={}
for k,(rgb,kind) in palette.items():
    m=b.data.materials.new('Pole '+k)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    color=tuple((int(rgb[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    m.diffuse_color=color
    p.inputs['Base Color'].default_value=color
    p.inputs['Roughness'].default_value=.33 if kind=='Metal' else .68
    p.inputs['Metallic'].default_value=.85 if kind=='Metal' else .56 if kind=='CorrodedMetal' else 0
    if kind=='Neon':
        p.inputs['Emission Color'].default_value=color
        p.inputs['Emission Strength'].default_value=4
    if kind=='CorrodedMetal':
        nodes=m.node_tree.nodes
        noise=nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value=9
        noise.inputs['Detail'].default_value=6
        tex=nodes.new('ShaderNodeTexCoord')
        ramp=nodes.new('ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].color=(.09,.035,.014,1)
        ramp.color_ramp.elements[0].position=.31
        ramp.color_ramp.elements[1].color=color
        ramp.color_ramp.elements[1].position=.59
        for a,z in [(tex.outputs['Object'],noise.inputs[0]),(noise.outputs[0],ramp.inputs[0]),(ramp.outputs[0],p.inputs['Base Color'])]:
            m.node_tree.links.new(a,z)
    materials[k]=m
groups={}
parts=[]
def shape(name,key,center,size,axis=None):
    if group not in groups:
        groups[group]=b.data.collections.new(group)
        s.collection.children.link(groups[group])
    if axis:
        b.ops.mesh.primitive_cylinder_add(vertices=12,radius=size[1]*.14,depth=size[0]*.28)
    else:b.ops.mesh.primitive_cube_add(size=1)
    o=b.context.object
    o.name=name
    for c in list(o.users_collection): c.objects.unlink(o)
    groups[group].objects.link(o)
    o.location=V(center)*.28
    if axis:o.rotation_euler=V(axis).to_track_quat('Z','Y').to_euler()
    else:
        for v in o.data.vertices:
            v.co=V([v.co[i]*size[i]*.28 for i in range(3)])
        bevel=o.modifiers.new('Edge wear','BEVEL')
        bevel.width=min(.012,min(size)*.04)
        bevel.segments=1
    o.data.materials.append(materials[key])
    parts.append([group,name,key,*[round(x,5) for x in (*center,*size,*(axis or []))]])
def block(n,k,x,y,z,w,d,h):shape(n,k,(x,y,z),(w,d,h))
def rod(n,k,a,c,d):
    a,c=V(a),V(c)
    shape(n,k,(a+c)/2,((c-a).length,d,d),tuple((c-a).normalized()))
def band(n,k,z,d,h,x=0,y=1.34):rod(n,k,(x,y,z-h/2),(x,y,z+h/2),d)
group='Line'
band('Shaft','Rim',23.07,.32,39.14)
block('Conductor','Charge',0,1.505,23.15,.056,.032,38.7)
for side in (-1,1):
    def xat(z):
        return side*(.219+.174*max(0,1-abs(z-8)/2.05)+.132*max(0,1-abs(z-29)/1.72))
    points=[3.45,5.95,8,10.05,27.28,29,30.72,42.65]
    for a,c in zip(points,points[1:]):
        rod('Bus','Iron',(xat(a),1.33,a),(xat(c),1.33,c),.172)
    for j in range(83):
        z=3.76+.47*j
        band('Ferrule','Rim' if j%4 else 'Shell',z,.222,.145,xat(z),1.33)
group='Entry'
block('Backplate','Shell',-.32,.105,2.35,2.09,.33,2.68)
block('Breaker','Iron',-.32,.75,2.35,1.94,1.18,2.53)
block('Door','Shell',-.32,1.355,2.35,1.79,.12,2.26)
block('Louvre recess','Void',-.32,1.435,2.37,1.43,.07,1.42)
for i in range(6):block('Vent','Rim',-.32,1.49,1.83+i*.215,1.25,.094,.078)
for z in [1.21,3.51]:block('Fold','Oxide',-.32,.84,z,1.98,1.25,.11)
block('Lamp cage','Iron',0,1.372,3.58,.98,.45,.414)
block('Entry light','Pilot',0,1.61,3.58,.732,.094,.249)
for d in [-1,1]:
    block('Latch','Brass',-.32+d*.76,1.49,2.37,.065,.115,.36)
group='Anchors'
for z in (5.55,11.95,18.35,24.75,31.15,37.55,41.55):
    block('WallPlate','Shell',0,.079,z,1.4,.27,.92)
    block('Clevis','Iron',0,.704,z,.49,1.12,.45)
    rod('Gusset','Oxide',(0,.18,z-.37),(0,1.19,z-.06),.16)
    for d in [-1,1]:rod('Bolt','Rim',(.498*d,.21,z),(.498*d,.34,z),.205)
    band('Clamp','Iron',z,.88,.43)
    band('Strap','Oxide',z,.919,.155)
group='Porcelain'
for z in (8,29):
    band('Coupler','Shell',z,.514,1.79)
    for i in range(-3,4):
        band('Insulator','Clay' if i%2 else 'Iron',z+.217*i,.608,.113)
    for side in [-1,1]:band('Contact','Brass',z+side*.914,.56,.158)
group='Emitter'
for z,d,h,k in [(42.05,.73,.51,'Shell'),(42.36,.86,.13,'Brass'),(42.65,.55,.53,'Iron'),
                (42.99,.94,.17,'Rim'),(43.15,.74,.17,'Charge'),(43.32,.92,.16,'Iron'),(43.46,.65,.15,'Brass'),(43.59,.409,.14,'Charge')]:
    band('Emitter',k,z,d,h)
for z in [42.51,42.71,42.89]:band('Bushing','Clay',z,.8,.091)
for name,z in [('PoleBottom',3.5),('PoleTop',42.88),('LaunchPoint',44.12)]:
    ob=b.data.objects.new(name,None)
    s.collection.objects.link(ob)
    ob.location=V((0,1.34,z))*.28
    ob.empty_display_size=.085
    ob.empty_display_type='SINGLE_ARROW'
    if name=='LaunchPoint':ob.rotation_euler.x=-math.atan(.24)
for area in b.context.window.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active
        space.region_3d.view_location=(0,.28,6.16)
        space.region_3d.view_rotation=V((.3,-1,-.06)).to_track_quat('-Z','Y')
        space.region_3d.view_distance=18
        space.shading.color_type='MATERIAL'
        space.overlay.show_overlays=False
b.data.libraries.write(str(D/'LightningRidePole.blend'),{s},fake_user=True,compress=True)
(D/'pole.json').write_text(json.dumps({'palette':palette,'parts':parts},separators=(',',':')).replace('],[','],\n['))
print(len(parts))
