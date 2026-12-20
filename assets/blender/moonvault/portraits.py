"""Make UI cameos from this project's six playable meshes, in the same wardrobe.
Blender 5.2 background. No external textures or composited screenshots.
"""
from pathlib import Path
from mathutils import Vector
import bpy,sys,math
root=Path(__file__).resolve().parents[3]/'godot-mobile'/'assets'
dest=root/'moonvault'/'heroes'
heroes=['hero_dwarf_knight','char_minotaur','char_elf_mage','char_human_knight','char_dragonborn','char_beak_priest']
# actor name, camera centre below crown, width, exposure, view azimuth
# Each row uses the rig and the upper silhouette of its own model.
frames=[
(.218,.53,0.,-1.12),(.159,.44,.48,-1.12),(.165,.397,-.15,-1.12),
(.165,.396,-.1,-1.12),(.173,.421,0.,-1.12),(.167,.396,.15,-1.12),
(.196,.483,.16,.96),(.16,.424,.49,1.22),(.17,.453,.41,.97),
(.175,.427,-.12,-1.16),(.18,.439,.28,.88),(.176,.431,.27,-1.23),
(.174,.439,.21,1.03),(.168,.408,.01,-1.18),(.188,.461,.4,1.24),
(.189,.46,.18,-.86),(.213,.516,.35,1.18),(.222,.527,.32,-1.2),
(.19,.466,.10,.91),(.19,.468,.44,-1.03)]
heroes.extend(["char_dryad","char_barbarian","mon_orc_warrior","char_aurelian","char_starkeeper","char_dark_knight","char_morbex","mon_skeleton","mon_zombie_fiend","char_sea_occultist","mon_kobold","mon_goblin_berserker","char_forge_knight","char_deep_dweller"])
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
preview='preview' in args
if preview: dest=Path(__file__).resolve().parents[3]/'docs/game/qa-20261219/portraits'
dest.mkdir(exist_ok=True,parents=True)
def look(o,p):
    o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
def light(sc,tag,at,center,rgb,strength,size):
    data=bpy.data.lights.new(tag,'AREA')
    data.energy=strength
    data.shape='DISK';data.size=size;data.color=rgb
    ob=bpy.data.objects.new(tag,data)
    ob.location=center+Vector(at)
    sc.collection.objects.link(ob)
    look(ob,center)

def render(i):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.import_scene.gltf(filepath=str(root/'pbr_kit'/'chars'/(heroes[i]+'.glb')))
    sc=bpy.context.scene
    sc.render.engine='CYCLES'
    sc.cycles.samples=4 if preview else 28
    sc.cycles.max_bounces=3
    sc.cycles.use_denoising=True
    sc.render.threads_mode='FIXED'
    sc.render.threads=8
    sc.render.resolution_x=sc.render.resolution_y=260 if preview else (464 if i<6 else 320)
    sc.render.resolution_percentage=100
    sc.render.film_transparent=True
    sc.render.image_settings.file_format='PNG'
    sc.render.image_settings.color_mode='RGBA'
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look='AgX - High Contrast'
    centre,span,ev,az=frames[i]
    sc.view_settings.exposure=-1.02+ev
    sc.world=bpy.data.worlds.new('Sapphire')
    sc.world.color=(.106,.143,.217)
    # Neutral idle pose. Imported GLBs include a set of weapon props.
    for o in sc.objects:
        if o.animation_data:
            if o.animation_data.action:
                act=[a for a in bpy.data.actions if 'idle' in a.name.lower()]
                if act: o.animation_data.action=act[0]
        if o.type=='MESH' and any(k in o.name.lower() for k in ('maul','held','-axe','-sword','staff','bow','shield','dagger','spear','flail','greatsword','longsword','mace','hammer','katana','pike','knife','icosphere','wand-body','crystal','attach-')):
            o.hide_render=True
    sc.frame_set(1)
    dg=bpy.context.evaluated_depsgraph_get()
    pts=[o.matrix_world@v.co for x in sc.objects if x.type=='MESH' and not x.hide_render for o in [x.evaluated_get(dg)] for v in o.data.vertices]
    foot=min(p.z for p in pts);top=max(p.z for p in pts)
    h=top-max(0.,foot)
    # Orient using the character's actual head, not the rig's yaw root.
    arm=next(x for x in sc.objects if x.type=='ARMATURE')
    bone=next((b for b in arm.pose.bones if b.name.lower()=='head'),None)
    pos=arm.matrix_world@((bone.head*.58+bone.tail*.42)) if bone else Vector((0,0,foot+h*.81))
    mid=Vector((pos.x,pos.y,top-h*centre))
    width=h*span
    print('CAMEO',i,"foot,top",round(foot,2),round(top,2),pos,mid,"Meshes",','.join(o.name for o in sc.objects if o.type=='MESH' and not o.hide_render))
    for mat in bpy.data.materials:
        if not mat.node_tree:continue
        for n in mat.node_tree.nodes:
            if n.type=='BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value=.375
                n.inputs['Metallic'].default_value=.11
    cam=bpy.data.objects.new('Cameo',bpy.data.cameras.new('Cameo'))
    sc.collection.objects.link(cam)
    sc.camera=cam
    cam.location=mid+Vector((az,-2.70,-.125 if i not in (1,7) else -.54))
    look(cam,mid)
    cam.data.type='ORTHO'
    cam.data.ortho_scale=width
    light(sc,'Amber',(-1.52,-1.32,1.35),mid,(1,.63,.31),147.,.83)
    light(sc,'Pearl',(.41,-1.25,.57),mid,(.54,.72,1),41. if i in (1,7) else 21.,1.02)
    light(sc,'Sunset',(-.76,.89,.09),mid,(1,.26,.058),154.,.59)
    light(sc,'Moon',(.79,.65,1.),mid,(.25,.71,1.),159.,.54)
    sc.render.filepath=str(dest/(heroes[i]+'.png'))
    bpy.ops.render.render(write_still=True)
for i in range(len(heroes)):
    if any(s.isdigit() for s in args) and str(i) not in args:continue
    render(i)
