"""Build a reusable cast street standard, lantern facing local +X. Dimensions in studs."""
import bpy, math
from pathlib import Path
from mathutils import Vector
from math import cos, sin, pi
out=Path(__file__).parent
win=bpy.context.window
orig=win.scene
scene=bpy.data.scenes.new("Canal Street")
win.scene=scene
def surface(name,hexcolor,metal):
    global points,faces
    points,faces=[],[]
    mat=bpy.data.materials.new(name)
    mat.diffuse_color=tuple((c/255)**2.2 for c in bytes.fromhex(hexcolor))+(1,)
    mat.metallic=metal
    mat.roughness=.44
    return mat
def finish(mat):
    mesh=bpy.data.meshes.new(mat.name)
    mesh.from_pydata(points,[],faces)
    mesh.validate()
    mesh.update()
    mesh.materials.append(mat)
    obj=bpy.data.objects.new(mat.name,mesh)
    scene.collection.objects.link(obj)
    print(mat.name,len(mesh.loop_triangles))
def tube(path,n=10):
    start=len(points)
    for i,(x,z,r) in enumerate(path):
        a=path[max(i-1,0)]
        b=path[min(i+1,len(path)-1)]
        t=math.atan2(b[0]-a[0],b[1]-a[1])
        for j in range(n):
            angle=2*pi*j/n
            points.append(tuple(.28*v for v in (x+r*cos(angle)*cos(t),r*sin(angle),z-r*cos(angle)*sin(t))))
            if i:
                p=start+(i-1)*n+j
                q=start+(i-1)*n+(j+1)%n
                faces.append((p,q,q+n,p+n))
    faces.extend([tuple(reversed(range(start,start+n))),tuple(range(len(points)-n,len(points)))])
def turn(x,*profile,n=12):
    tube([(x,z,r) for z,r in profile],n)
iron=surface("Foundry","343838",.68)
turn(0,(0,.41),(.14,.41),(.21,.34),(1.1,.3),(1.28,.23),(1.4,.174),(14.93,.146),(15,.22),(15.09,.22))
turn(0,(14.07,.18),(14.13,.23),(14.59,.23),(14.66,.18))
tube([(0,11.08,.093),(.76,11.08,.09),(.96,11.15,.095),(1.05,11.3,.09),(1.05,11.62,.085)])
turn(1.05,(11.47,.13),(11.55,.19),(11.62,.13),(11.75,.28),(11.82,.3))
turn(1.05,(12.64,.46),(12.73,.46),(12.86,.29),(12.89,.12),(13,.1))
for d in (-1,1):
    tube([(1.05+d*r,h,.029) for h,r in [(11.8,.25),(12.23,.47),(12.5,.48),(12.67,.42)]],6)
tube([(0,14.35,.085),(.38,14.35,.085)])
finish(iron)
brass=surface("Oxide","A28A5C",.62)
turn(0,(15.08,.23),(15.15,.19),(15.19,.08))
for h,r in [(1.34,.22),(7.7,.19),(11.06,.21),(14.81,.174)]:
    turn(0,(h-.046,r),(h+.046,r))
turn(1.05,(12.69,.47),(12.73,.47))
for d in (.26,.36):
    tube([(d,14.35,.14),(d+.064,14.35,.14)])
finish(brass)
glass=surface("Opaline","DBC7A3",.08)
turn(1.05,(11.8,.25),(12.23,.462),(12.48,.47),(12.66,.42))
finish(glass)
bpy.context.view_layer.update()
bpy.data.libraries.write(str(out/"Standard.blend"),{scene},fake_user=True,compress=True)
bpy.ops.export_scene.gltf(filepath=str(out/"Standard.glb"),use_active_scene=True,export_format="GLB",export_apply=True)
win.scene=orig
