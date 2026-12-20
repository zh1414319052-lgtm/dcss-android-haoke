"""Independent, geometry-only Cycles reference of a recorded entrance.
Input is a fixed-seed desktop DCSS room at the same field of view as Android.
No game screenshots are loaded by this script. No postprocess tone matching.
Run in Blender 5.2 with -- study0_play [final] [name]
"""
import sys,json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from stage import *
args=sys.argv[sys.argv.index('--')+1:]
if 'realms' in args: QA=SRC/'docs/game/qa-realms-20261219'
if 'ember' in args: QA=SRC/'docs/game/qa-ember-20261219'
token=args[0]
final='final' in args
label=args[2] if len(args)>2 else token
data=json.loads((QA/(token+'.json')).read_text(encoding='utf8'))
ratio=data.get('aspect',2.2)
height=800 if final else 430
width=round(height*ratio)
sc=begin(width,height,24 if final else 6,-.13,(.11,.192,.359),'AgX - Medium High Contrast')
sc.cycles.max_bounces=3
C=Matrix([(1.,0.,0.,0.),(0.,0.,-1.,0.),(0.,1.,0.,0.),(0.,0.,0.,1.)])
def xyz(p):return (p[0],-p[2],p[1])
def basis(xf):return Matrix([(*axis,1. if i==3 else 0.) for i,axis in enumerate(xf)]).transposed()
def matrix(xf):return C@basis(xf)@C.inverted()
def mesh_item(rec):
    verts=rec['vertices']
    idx=rec['indices']
    name=rec['name']
    # Raster contact discs are replaced by real shadows.
    if rec.get("actor") and max(rec.get('tint',[1]))<.02 and not rec.get('colors'):return
    obj=geo(name,[xyz(verts[i:i+3]) for i in range(0,len(verts),3)],
             [(idx[i],idx[i+2],idx[i+1]) for i in range(0,len(idx)-2,3)])
    obj.matrix_world=matrix(rec['matrix'])
    if rec['actor']:
        for f in obj.data.polygons: f.use_smooth=True
    if 'colors' in rec:
        cols=obj.data.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        for el,c in zip(cols.data,rec['colors']):
            el.color=(int(c[:2],16)/255.,int(c[2:4],16)/255.,int(c[4:],16)/255.,1.)
        metallic=any(w in name.lower() for w in ['armour','helmet','bracer','shield','steel','blade','metal'])
        mat=make_mat('Cast / '+name,(1.17,1.09,1.02),.33 if metallic else .53,.37 if metallic else .04,vc=True)
    elif rec.get('tex','') in ('wall_pbr_albedo.png','floor_pbr_albedo.png') and rec.get('uv'):
        stone=rec['tex'].split('_')[0]
        gain=tuple(v**2.1 for v in rec['tint'])
        emit=tuple(v**1.9 for v in rec.get('emit',[0,0,0]))
        mat=make_mat('Stairwell basalt '+str((stone,gain,emit)),gain,.77,.06,(*emit,1.),tex=stone)
        uv=obj.data.uv_layers.new(name="UVMap")
        sx,sy,_=rec['uv_scale']
        for loop in obj.data.loops:
            k=2*loop.vertex_index
            uv.data[loop.index].uv=(sx*rec['uv'][k],1-sy*rec['uv'][k+1])
    else:
        hue=rec.get('tint',[.37,.38,.39])
        tint=tuple(v**1.87 for v in hue)
        emission=(*rec['emit'],2.85) if 'emit' in rec else None
        mat=make_mat(name+str(tint),tint,.61,.0,emission)
    finish(obj,mat)

camera=cam((0.,-8.,5.),(0.,0.,0.))
camera.matrix_world=C@basis(data['cam'])
camera.data.sensor_fit='VERTICAL'
camera.data.sensor_height=24.
camera.data.lens=12./math.tan(radians(data['fov'])*.5)
camera.data.clip_start=.035
print('CAM',camera.matrix_world.translation[:],camera.data.lens,'mm, vertical',data['fov'],'aspect',ratio,flush=True)
floor=make_mat('Silver ashlar',(.76,.89,1.),.376,.023,tex='floor')
wall=make_mat('Nave masonry',(.79,.88,1.),.58,.01,tex='wall')
brass=make_mat('Sunwards',(.64,.31,.07),.39,.63)
water=make_mat('Channel',(.02,.20,.27),.20,.41)
night=make_mat('Deep vault',(.001,.002,.006),1.,0.,(.001,.004,.013,1.))
# Porous, basalt capstones with a separate microfaceted lichen patina.
# Use the floor's grain with a generated projection since the kit is unwrapped
# in world space on GLES. Pigment values in the source are linear.
caps=make_mat("Lichen capstones",(.087,.148,.225),.80,.0,vc=True)
t=caps.node_tree
shader=t.nodes.get('Principled BSDF')
shader.inputs['Specular IOR Level'].default_value=.17
texture=t.nodes.new("ShaderNodeTexNoise")
texture.inputs['Scale'].default_value=6.8
texture.inputs['Detail'].default_value=5.
ao=t.nodes.new('ShaderNodeMixRGB')
ao.blend_type='MULTIPLY'
ao.inputs[0].default_value=.73
t.links.new(t.nodes.get('Mix (Legacy)').outputs[0] if t.nodes.get('Mix (Legacy)') else next(n for n in t.nodes if n.type=='MIX_RGB' and n!=ao).outputs[0],ao.inputs[1])
t.links.new(texture.outputs[0],ao.inputs[2])
t.links.new(ao.outputs[0],shader.inputs['Base Color'])
# Same world-space mapping as the app. The offset appears to reverse because
# Godot and Blender store opposite V coordinates.
ox,oz=data['origin'][0],data['origin'][2]
sun=data.get('sun_origin')
sx,sy,_=xyz(sun) if sun is not None else (-ox,oz,0.)
def skylight(material,ev):
    # Project the actual window pattern, in metres, over the real ashlar.
    # This is a Cycles material. There are no screenshot or camera UV inputs.
    tree=material.node_tree;n=tree.nodes;L=tree.links.new
    geo=n.new("ShaderNodeNewGeometry")
    def vec(op,source,arg=None):
        v=n.new('ShaderNodeVectorMath')
        v.operation=op
        L(source,v.inputs[0])
        if arg is not None:
            if isinstance(arg,tuple):v.inputs[1].default_value=arg
            else:L(arg,v.inputs[1])
        return v.outputs[0]
    position=geo.outputs['Position']
    height=n.new('ShaderNodeSeparateXYZ')
    L(position,height.inputs[0])
    shear=n.new('ShaderNodeVectorMath')
    shear.operation='SCALE'
    shear.inputs[0].default_value=(1.24,.69,-1.)
    L(height.outputs[2],shear.inputs['Scale'])
    pos=vec('ADD',position,shear.outputs[0])
    pos=vec('SUBTRACT',pos,(sx-2.44,sy-4.37,0.))
    rotation=n.new('ShaderNodeVectorRotate')
    rotation.rotation_type='Z_AXIS'
    rotation.inputs['Angle'].default_value=-.54
    L(pos,rotation.inputs[0])
    pos=vec('DIVIDE',rotation.outputs[0],(17.,12.2,1.))
    pos=vec('FRACTION',vec('ADD',pos,(.5,.5,.0)))
    uv=vec('ADD',vec('MULTIPLY',vec('SUBTRACT',pos,(.5,.5,.0)),(.0732*17.,.124*12.2,1.)),(.5,.5,0.))
    glass=n.new('ShaderNodeTexImage')
    glass.image=bpy.data.images.load(str(ART/'moonvault/glasslight.png'),check_existing=True)
    glass.extension='CLIP'
    L(uv,glass.inputs['Vector'])
    pigment=vec('MULTIPLY',glass.outputs[0],(.79,.85,1.16))
    intensity=n.new('ShaderNodeMapRange')
    dist=n.new('ShaderNodeVectorMath');dist.operation='DISTANCE'
    L(position,dist.inputs[0])
    dist.inputs[1].default_value=(sx,sy,0.) if sun is not None else (-475.,-475.,0.)
    L(dist.outputs['Value'],intensity.inputs['Value'])
    intensity.interpolation_type='SMOOTHSTEP'
    intensity.inputs[1].default_value=2.17
    intensity.inputs[2].default_value=3.52
    intensity.inputs[3].default_value=.13*ev
    intensity.inputs[4].default_value=ev
    bs=n.get('Principled BSDF')
    L(pigment,bs.inputs['Emission Color'])
    L(intensity.outputs[0],bs.inputs['Emission Strength'])
skylight(floor,.461)
skylight(wall,.162)
# Natural points of illumination and dyed stone come from the architectural
# specification. No value depends on a game capture.
finish_set={0:(floor,wall)}
for n,ink in enumerate(data.get('palette',[])):
    if n==0:continue
    marr=[]
    for name,c,r,e in [('floor',(.76,.89,1.),.376,.461),('wall',(.79,.88,1.),.58,.162)]:
        d=make_mat(name+' · '+str(n),tuple(a*b**1.7 for a,b in zip(c,ink)),r*(.71 if n==4 else 1.),.024,tex=name)
        skylight(d,e*(.57 if n==5 else .303))
        marr.append(d)
    finish_set[n]=marr
for k,(x,y,feat,h,vis) in enumerate(data['tiles']):
    paving,ashlar=finish_set[data['terrain'][k] if 'terrain' in data else 0]
    center=(x*1.8,-y*1.8)
    if feat.startswith('wall_'):
        box('Tile wall',(*center,h/2),(1.8,1.8,h),ashlar,.004,(.185,.26),(ox*.185,0))
    elif feat in ['stairs_down','branch_down']:continue
    elif feat.startswith('water'):
        box('Moat',(*center,-.169),(1.8,1.8,.12),water,.0)
    else:
        box('Floor',(*center,-.115),(1.8,1.8,.23),paving,.000,.207,(ox*.207,-oz*.207))
# The separate stone support skirt disappears below the cutaway perimeter.
box('Beyond the light',(0,0,-1.89),(96,96,.2),night)
for name,xf,lum in data['pieces']:
    if name=="HoneyGlass":
        glass=make_mat("Amber glass",(1.,.84,.65),.32,.06,(1.,.472,.107,5.))
        part(name,matrix=matrix(xf),mat=glass)
        for sx in [-.774,.774]:
            for z in [-.701,.69]:
                light("Lamp",'POINT',matrix(xf)@Vector((sx,-z,.398)),2.95,(1.,.404,.127),.134)
    else:
        part(name,matrix=matrix(xf),mat=caps if name=='Coping' else pigment(name,lum))
        if name in ('Kiln','Fault','Revenant','Orchid','Bier','Coffer','Jet','Curtain'):
            pt,watt,color={
                'Kiln':((0,-1.29,.9),11.,(1.,.19,.042)),
                'Fault':((0,-1.209,.75),8.,(1.,.19,.042)),
                'Revenant':((0,-.08,.12),2.55,(.054,.55,1.)),
                'Orchid':((0,0,.31),3.8,(.064,1.,.48)),
                'Bier':((.52,-1.221,1.08),3.9,(.11,.55,1.)),
                'Coffer':((0,-1.29,.54),3.77,(1.,.54,.066)),
                'Jet':((0,-1.36,.651),3.28,(.052,.733,1.)),
                'Curtain':((0,-1.33,.66),6.04,(.064,.81,1.))
            }[name]
            light(name+' gleam','POINT',matrix(xf)@Vector(pt),watt*lum,color,.32)
        if name in ('Votive','Hearthrose','Oculus','Glowcap'):
            local,energy,hue={
                'Votive':((0,0,.46),6.97,(1.,.359,.071)),
                'Hearthrose':((0,0,.533),14.7,(1.,.267,.06)),
                'Oculus':((0,-1.16,1.2),4.18,(.11,.38,1.)),
                'Glowcap':((.07,-.17,.56),3.86,(.04,.55,1.))}[name]
            light(name+' light','POINT',matrix(xf)@Vector(local),energy*lum,hue,.18)
for obj in data['geometry']:mesh_item(obj)
for lamp in data['lights']:
    loc=Vector(xyz(lamp['p']))
    shade=tuple(c**1.68 for c in lamp['tone'])
    if lamp['sun']:
        light('Raking moon','SUN',loc,1.62*lamp['power'],shade,.084,loc+Vector(xyz(lamp['dir'])))
        continue
    if min(abs(loc.x),abs(loc.y))>17.:continue
    key=lamp['id']
    power=lamp['power']*(51. if key=='ExplorerFill' else (59. if max(shade)<.95 else 41.))
    light(key,'POINT',loc,power,shade,.28)
# Diffuse light entering the nave from high above the brass seal.
seal=next((Vector((x*1.8,-y*1.8,0.)) for x,y,t,h,v in data['tiles'] if t=='escape_up'),None)
if seal is not None:
    if data.get("orbit"):
        span=data.get("orbital_extent") or 1.
        awaken=data.get("orbital_open",0.)
        t=data.get("orbital_phase",0.)
        for lane in range(8):
            direction=1.-2.*(lane%2)
            phase=t*(.44+.05*(lane%4))*direction+lane*2.431
            radius=(.76+.27*sin(lane*5.43)+.24*cos(lane*7.1+t*.25)+.47*awaken)*span
            h=.23+(.84+.49*awaken)*(.5+.5*cos(phase*2.+lane))+.12*sin(phase+lane)
            loc=seal+Vector((cos(phase)*radius,-sin(phase)*radius,h*span))
            hue=(1.,.635,.178) if lane%2 else (.23,.88,1.)
            m=make_mat('Orbital '+str(lane%2),hue,.45,.1,(*hue,4.3))
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.042,location=loc)
            finish(bpy.context.object,m)
    light("Skylight",'AREA',seal+Vector((.95,1.24,4.85)),178.,(.27,.63,1.),3.16,seal)
    light("Inlay bounce",'POINT',seal+Vector((0,0,.49)),21.,(.061,.70,1.),.56)
light("Portrait bounce",'AREA',(2.85,-3.5,3.7),111.,(.97,.72,.51),3.5,(.03,0.,1.1))
print("STUDY",token,'angles',data['mode'],'exposure',sc.view_settings.exposure,'pieces',len(data['pieces']),flush=True)
render(sc,QA/('cycles_'+label+'.png'),ROOT/('Reference_'+label+'.blend') if final else None)

