# Freigestellte Ansichten (Farbe und Normalen) für Bildkarten: blender -b --python trees.py -- name hoehe_px [objekt-index ...]
import bpy,sys,math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];name=a[0];res=int(a[1]);want=[int(x) for x in a[2:]]
Q='M:/Godot Games v2/einhand-fahrer/quellen/'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=f'{Q}{name}/{name}.gltf')
S=bpy.context.scene
obs=sorted([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:o.name)
S.render.engine='CYCLES';S.cycles.samples=24;S.cycles.use_denoising=False;S.render.film_transparent=True
S.cycles.transparent_max_bounces=24;S.cycles.max_bounces=3
try:
    pr=bpy.context.preferences.addons['cycles'].preferences
    for t in('OPTIX','CUDA'):
        try: pr.compute_device_type=t
        except TypeError: continue
        pr.get_devices()
        for d in pr.devices: d.use=d.type!='CPU'
        S.cycles.device='GPU';break
except Exception as e: print('CPU',e)
S.view_settings.view_transform='Standard';S.render.image_settings.color_mode='RGBA'
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True
bg=next(n for n in w.node_tree.nodes if n.type=='BACKGROUND');bg.inputs[0].default_value=(1,1,1,1);bg.inputs[1].default_value=.75
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN'));sun.data.energy=1.6;sun.data.angle=.6;sun.rotation_euler=(.5,.35,0);S.collection.objects.link(sun)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c'));S.collection.objects.link(cam);S.camera=cam;cam.data.type='ORTHO'
for i,o in enumerate(obs):
    if want and i not in want: continue
    for q in obs: q.hide_render=q is not o
    bb=[o.matrix_world@Vector(c) for c in o.bound_box]
    lo=Vector([min(b[k] for b in bb) for k in range(3)]);hi=Vector([max(b[k] for b in bb) for k in range(3)])
    d=max(hi.x-lo.x,hi.y-lo.y);h=hi.z-lo.z;c=(lo+hi)/2
    S.render.resolution_y=res;S.render.resolution_x=max(8,round(res*d/h/8)*8)
    cam.data.ortho_scale=max(h,d) if h>=d else d
    for v in range(2):
        an=math.pi/2*v
        cam.location=c+Vector((math.sin(an),-math.cos(an),0))*40;cam.rotation_euler=(math.pi/2,0,an)
        S.render.filepath=f'{Q}blend/cards/{name}_{i}_{v}.png';bpy.ops.render.render(write_still=True)
    print('CARD',name,i,round(d,2),round(h,2))
