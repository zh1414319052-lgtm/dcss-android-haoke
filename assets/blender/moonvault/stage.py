"""Lighting and material sources for the Moonvault gallery and camera studies.
All geometry and pigments come from the kit authored in carve.py.
"""
import sys, math, random, bpy
from math import sin,cos,pi,tau,radians
from mathutils import Matrix,Vector,Euler
from pathlib import Path
ROOT=Path(__file__).resolve().parent
SRC=ROOT.parents[2]
QA=SRC/'docs/game/qa-20261219'
ART=SRC/'godot-mobile/assets'
TEX=ART/'pbr_kit/textures'
def begin(width,height,samples,exposure,world_color=(.036,.066,.14),contrast='AgX - Medium High Contrast'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.render.engine='CYCLES'
    sc.cycles.samples=samples
    sc.cycles.max_bounces=4
    sc.cycles.transparent_max_bounces=5
    sc.cycles.volume_bounces=1
    sc.cycles.use_denoising=True
    sc.cycles.adaptive_threshold=.036
    sc.render.threads_mode='FIXED'
    sc.render.threads=10
    sc.render.resolution_x=width
    sc.render.resolution_y=height
    sc.render.resolution_percentage=100
    sc.render.film_transparent=False
    sc.render.image_settings.file_format='PNG'
    sc.render.image_settings.color_mode='RGB'
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look=contrast
    sc.view_settings.exposure=exposure
    sc.world=bpy.data.worlds.new('Midnight Blue')
    sc.world.color=world_color
    with bpy.data.libraries.load(str(ROOT/'Moonvault.blend'),link=False) as (src,dst):
        dst.objects=[s for s in src.objects]
    for o in dst.objects:
        if not o:continue
        PIECES[o.name]=o.data
        o.data.use_fake_user=True
    if 'realms' in sys.argv:
        with bpy.data.libraries.load(str(ROOT/'Realms.blend'),link=False) as (src,dst):
            dst.objects=list(src.objects)
        for obj in dst.objects:
            if obj:
                PIECES[obj.name]=obj.data
                obj.data.use_fake_user=True
    return sc
PIECES={}
CACHE={}
def place(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj
def finish(obj,mat):
    if not obj.data.materials:obj.data.materials.append(mat)
    obj.material_slots[0].link='OBJECT'
    obj.material_slots[0].material=mat
    return obj
def make_mat(name,color=(.25,.3,.375),rough=.57,metal=.0,glow=None,tex=None,vc=False):
    if name in CACHE:return CACHE[name]
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    nt=m.node_tree;n=nt.nodes;L=nt.links.new
    bs=n.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    if glow:
        bs.inputs['Emission Color'].default_value=(*glow[:3],1.)
        bs.inputs['Emission Strength'].default_value=glow[3]
    if vc:
        attr=n.new('ShaderNodeVertexColor');attr.layer_name='Pigment'
        mul=n.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY'
        mul.inputs[0].default_value=1.
        mul.inputs[2].default_value=(*color,1)
        L(attr.outputs[0],mul.inputs[1])
        L(mul.outputs[0],bs.inputs['Base Color'])
        noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=39.
        noise.inputs['Detail'].default_value=3.
        bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.34
        bump.inputs['Distance'].default_value=.008
        L(noise.outputs[0],bump.inputs['Height']);L(bump.outputs[0],bs.inputs['Normal'])
    if tex:
        def read(t,linear):
            im=n.new('ShaderNodeTexImage')
            im.image=bpy.data.images.load(str(TEX/(tex+'_pbr_'+t+'.png')),check_existing=True)
            if linear:im.image.colorspace_settings.name='Non-Color'
            im.extension='REPEAT'
            return im.outputs[0]
        alb=read('albedo',False)
        normal=read('normal',True)
        mul=n.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY'
        mul.inputs[0].default_value=1.;mul.inputs[2].default_value=(*color,1)
        L(alb,mul.inputs[1]);L(mul.outputs[0],bs.inputs['Base Color'])
        bm=n.new('ShaderNodeNormalMap')
        bm.inputs[0].default_value=1.02
        L(normal,bm.inputs['Color']);L(bm.outputs[0],bs.inputs['Normal'])
        orm=read('orm',True)
        sep=n.new('ShaderNodeSeparateColor')
        L(orm,sep.inputs[0])
        rw=n.new('ShaderNodeMath');rw.operation='MULTIPLY_ADD'
        rw.inputs[1].default_value=.4;rw.inputs[2].default_value=rough-.21
        L(sep.outputs[1],rw.inputs[0]);L(rw.outputs[0],bs.inputs['Roughness'])
    CACHE[name]=m
    return m

def pigment(key,dim=1.):
    leaf=key in ['Primrose','Fern','Thistle','Willow','CopperBeech','Foxglove','Fallen','TrailingIvy','Hellebore','Marigolds','Elder','IvyVeil','Orchid','Undergrowth','Lotus']
    brass=key in ['Orrery','Lightwork','Meridian','Astrolabe','Exedra','GreatWheel','MinuteWheel','Treasury','GiltEdge','Coffer']
    emit=(.082,.82,1.,2.6) if key=='Lightwork' else ((.004,.32,.67,.91) if key=='Heart' else None)
    factor=(1.08,1.17,1.09) if leaf else ((.45,.57,.66) if key=='Coping' else (.89,.89,.92))
    if key=='Heart': return make_mat('Star sapphire',(.063,1.19,1.55),.175,.46,emit,vc=True)
    ident=key+str(dim)
    if ident in CACHE:return CACHE[ident]
    m=make_mat(ident,tuple(v*dim for v in factor),.43 if brass else (.73 if leaf else .55),.39 if brass else 0.,emit,vc=True)
    # Coloured glass, phosphorescent flora, candle flames and inset lamps.
    lum={'Oculus':1.17,'Glowcap':.62,'Hearthrose':.57,'Votive':.29,'Vigil':.23,'Scriptorium':.088,'Seraph':.157,'Orchid':.43,'IvyVeil':.14,'Jet':.47,'Curtain':.377,'Spindrift':.55,'Revenant':1.28,'Bier':.173,'BierFlame':.51,'Fault':.58,'Cinders':.31,'Kiln':.87,'GreatWheel':.138,'MinuteWheel':.127,'Treasury':.092,'Reliquary':.108,'Lotus':.31}.get(key)
    if lum:
        nt=m.node_tree
        body=nt.nodes.get('Principled BSDF')
        color=next(n for n in nt.nodes if n.type=='VERTEX_COLOR')
        nt.links.new(color.outputs[0],body.inputs['Emission Color'])
        body.inputs['Emission Strength'].default_value=lum*dim
    return m
def part(key,loc=(0,0,0),rot=(0,0,0),scale=1.,matrix=None,mat=None):
    obj=place(bpy.data.objects.new(key,PIECES[key]))
    finish(obj,mat or pigment(key))
    if matrix is not None:obj.matrix_world=matrix
    else:
        obj.location=loc;obj.rotation_euler=rot
        obj.scale=(scale,)*3 if isinstance(scale,(int,float)) else scale
    return obj
def geo(name,vertices,faces,mat=None):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces);mesh.update()
    o=place(bpy.data.objects.new(name,mesh))
    if mat:finish(o,mat)
    return o
def box(name,loc,extent,mat,bevel=0.,units=1.,offset=(0.,0.)):
    x,y,z=[e/2 for e in extent]
    verts=[(a*x,b*y,d*z)for d in (-1,1) for b in (-1,1) for a in (-1,1)]
    faces=[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(1,3,7,5),(0,4,6,2)]
    ob=geo(name,verts,faces,mat)
    ob.location=loc
    mesh=ob.data
    tex=mesh.uv_layers.new(name='UVMap')
    ux,uy=(units,units) if isinstance(units,(float,int)) else units
    for k,poly in enumerate(mesh.polygons):
        for li in poly.loop_indices:
            p=Vector(verts[mesh.loops[li].vertex_index])+Vector(loc)
            u,v=(p.x,p.y) if k<2 else ((p.x,p.z) if k<4 else (-p.y,p.z))
            tex.data[li].uv=(u*ux+offset[0],v*uy+offset[1])
    if bevel>0:
        mod=ob.modifiers.new('Rounded nosing','BEVEL')
        mod.width=bevel;mod.segments=2
    return ob
def aim(ob,p):
    ob.rotation_euler=(Vector(p)-ob.location).to_track_quat('-Z','Y').to_euler()
def cam(at,to,lens=30.):
    o=place(bpy.data.objects.new('Study',bpy.data.cameras.new('Camera')))
    bpy.context.scene.camera=o
    o.location=at;o.data.lens=lens
    aim(o,to)
    return o
def light(name,kind,at,power,rgb,size=1.,to=None):
    d=bpy.data.lights.new(name,kind);d.color=rgb;d.energy=power
    o=place(bpy.data.objects.new(name,d))
    o.location=at
    if kind=='AREA':d.size=size;d.shape='DISK'
    elif kind=='SUN':d.angle=size
    else:d.shadow_soft_size=size
    if to is not None:aim(o,to)
    return o
def render(sc,dest,save=None):
    sc.render.filepath=str(dest)
    print('RENDER',sc.render.resolution_x,sc.render.resolution_y,str(dest),flush=True)
    if save:
        bpy.ops.wm.save_as_mainfile(filepath=str(save),relative_remap=True)
    bpy.ops.render.render(write_still=True)

