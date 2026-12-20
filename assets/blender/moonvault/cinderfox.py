"""Cinderfox, original fox-shaped wisp for the existing Foxfire monster.
Run headless in Blender. Model faces +Z in Godot. UV.x is flame flexibility.
No skeleton dependency. UV.y encodes two foreleg / backleg animation pairs.
"""
from pathlib import Path
import json
exec(compile(Path(__file__).with_name("masonry.py").read_text("utf8"),"masonry.py","exec"))
target=out.parent/"ember"
qa=base.parents[2]/"docs/game/qa-ember-20261219"
m=Module("Cinderfox")
attributes=[]
black=(.127,.042,.054)
char=(.29,.043,.062)
russet=(.81,.103,.023)
poppy=(1.,.196,.035)
amber=(1.,.513,.052)
gold=(1.,.758,.154)
pale=(1.,.865,.51)
milk=(1.,.956,.82)
iris=(.95,1.,.93)
# The contours converge towards the true constriction of each joint.
# Loft faces are flat, the variation in pigment follows the arc of a ring.
def surface(vs,colors,weights):
    m.face([p(*q) for q in vs],(1,1,1))
    m.c[-len(vs):]=colors
    attributes.extend(weights)
def tube(knots,n=9,angle=0,leg=0,mask=None):
    pts=[Vector(k[:3]) for k in knots]
    f=None
    stack=[]
    for i,k in enumerate(knots):
        loc=pts[i]
        w,h,c=k[3:6]
        amount=k[6] if len(k)>6 else 0.
        tangent=(pts[min(len(pts)-1,i+1)]-pts[max(0,i-1)]).normalized()
        if f is None:f=Vector((1,0,0)) if abs(tangent.x)<.83 else Vector((0,0,1))
        u=(f-f.dot(tangent)*tangent).normalized()
        v=tangent.cross(u)
        f=u
        layer=[]
        for j in range(n):
            theta=angle+tau*j/n
            radial=u*(cos(theta)*w)+v*(sin(theta)*h)
            q=loc+radial
            color=mask(i,j,q,radial,c) if mask else c
            color=col(color,.94+.067*radial.normalized().y+.017*cos(3*theta))
            layer.append((q,color,(amount,leg*i/max(1,len(knots)-1))))
        stack.append(layer)
    def face(items):surface(*zip(*items))
    for a,b in zip(stack,stack[1:]):
        for j in range(n):
            k=(j+1)%n
            face([a[j],a[k],b[k],b[j]])
    face(list(reversed(stack[0])))
    face(stack[-1])
def wedge(a,b,c,d,tint,inner):
    q=[Vector(v) for v in [a,b,c,d]]
    for i,j,k,l in [(0,1,2,3),(0,2,3,1),(1,3,2,0),(0,3,1,2)]:
        vs=[q[i],q[j],q[k]]
        if (vs[1]-vs[0]).cross(vs[2]-vs[0]).dot(q[l]-vs[0])>0:vs.reverse()
        surface(vs,[tint if l==3 else inner]*3,[(0,0)]*3)
def underside(i,j,q,r,c):
    return pale if r.y<-r.length*.43 else c
# A slender arched back, large chest, a pale flame beneath the jaw.
tube([(0,.62,-.46,.045,.061,russet),(0,.664,-.355,.139,.129,poppy),
      (0,.685,-.214,.148,.143,amber),(0,.683,-.078,.142,.14,poppy),
      (0,.661,.05,.173,.174,russet),(0,.674,.159,.18,.194,amber),
      (0,.751,.268,.156,.172,pale),(0,.81,.299,.107,.092,gold)],12,mask=underside)
# Head tapers from broad cheeks to a narrow upturned muzzle.
def mask(i,j,q,r,c):
    if i in (1,2,3,4) and r.y<-r.length*.22:return milk if i>=2 else pale
    if abs(r.x)<.047 and r.y>0 and i in (2,3,4):return gold
    return c
tube([(0,.825,.133,.088,.083,russet),(0,.83,.226,.20,.191,amber),
      (0,.821,.323,.246,.195,poppy),(0,.807,.404,.235,.169,poppy),
      (0,.788,.502,.156,.104,amber),(0,.763,.562,.099,.073,milk),
      (0,.763,.666,.05,.04,gold)],14,mask=mask)
tube([(0,.770,.64,.051,.037,char),(0,.772,.685,.044,.03,black),(0,.774,.703,.02,.012,black)],8)
for s in (-1,1):
    # Swept-back ears, dark outer liner and luminous face triangle.
    tube([(.118*s,.916,.322,.122,.072,amber),(.172*s,1.017,.296,.109,.079,poppy),
          (.218*s,1.129,.257,.075,.053,russet),(.273*s,1.248,.236,.009,.01,char)],7)
    wedge((s*.099,.966,.413),(s*.247,.979,.390),(s*.269,1.222,.265),(s*.168,1.06,.367),char,black)
    wedge((s*.136,1.001,.407),(s*.227,1.013,.379),(s*.246,1.148,.311),(s*.181,1.062,.372),gold,poppy)
    # Deliberately large slanted brows and jewel eyes for a mobile silhouette.
    tube([(.048*s,.826,.546,.01,.015,russet),(.113*s,.853,.529,.032,.037,char),
          (.164*s,.879,.487,.035,.042,black),(.238*s,.909,.398,.004,.004,char)],7)
    tube([(.066*s,.836,.554,.005,.008,amber),(.118*s,.854,.552,.024,.022,iris),
          (.164*s,.871,.514,.019,.025,milk),(.203*s,.9,.45,.001,.002,gold)],8)
    # Whisker triangles.
    for j in range(3):
        pos=.783-j*.045
        tube([(.17*s,pos,.389,.048,.061,milk),(.216*s,pos+.008,.334,.069,.067,milk),
              ((.354-.04*j)*s,pos+.061,.196-j*.026,.005,.009,gold)],5)
    # Front legs reach forward with bent wrists. The rear ones tuck behind.
    ext=.032*s
    tube([(.103*s,.656,.11,.074,.086,russet),(.124*s,.532,.15,.063,.057,poppy),
          (.138*s,.463,.31+ext,.045,.049,amber),(.142*s,.456,.396+ext,.038,.04,char),
          (.147*s,.422,.459+ext,.044,.046,pale),(.144*s,.431,.508+ext,.029,.033,milk)],7,leg=.33)
    tube([(.091*s,.642,-.292,.099,.097,poppy),(.106*s,.508,-.30,.066,.074,russet),
          (.115*s,.503,-.493,.053,.05,amber),(.096*s,.456,-.569,.04,.039,char),
          (.105*s,.437,-.68+ext,.037,.032,pale),(.109*s,.44,-.704+ext,.016,.02,milk)],7,leg=.85)
    # Winglets of warm filigree, not extra limbs.
    for j in range(2):
        tube([(.13*s,.694+j*.042,.079,.048,.035,pale),(.162*s,.751+j*.037,-.113,.053,.044,gold,.04),
              (.196*s,.835+j*.051,-.278,.038,.036,amber,.17),(.152*s,.822+j*.092,-.444,.005,.004,poppy,.39)],6)
# Main plume with white core, and displaced split wisps.
tube([(0,.65,-.34,.089,.087,russet),(.012,.697,-.49,.128,.112,poppy,.02),
      (.05,.806,-.613,.181,.148,amber,.11),(.04,.957,-.7,.152,.149,gold,.21),
      (-.01,1.071,-.729,.112,.119,pale,.48),(-.043,1.166,-.803,.069,.073,gold,.72),
      (-.061,1.218,-.945,.01,.013,poppy,1.)],10)
for s in [-1,1]:
    tube([(.029*s,.64,-.404,.063,.078,poppy),(.128*s,.648,-.559,.109,.091,amber,.17),
         (.183*s,.695,-.673,.089,.085,poppy,.33),(.229*s,.796,-.734,.072,.061,gold,.53),
         (.241*s,.865,-.77,.039,.046,pale,.67),(.204*s,.948+.05*s,-.849,.006,.006,amber,.93)],7)
    tube([(.019*s,.71,-.394,.043,.034,poppy,.1),(.133*s,.852,-.513,.072,.057,gold,.26),
          (.155*s,1.028,-.561,.033,.031,amber,.54),(.121*s,1.109,-.634,.002,.003,poppy,.87)],6)
# Enamel spark above the muzzle.
wedge((0,.901,.494),(-.043,.966,.446),(0,1.012,.377),(.043,.966,.446),milk,milk)
tube([(0,.948,.424,.021,.025,gold),(0,.998,.39,.036,.024,milk),(0,.98,.445,.013,.012,iris)],6)
obj=m.build()
mesh=obj.data
assert len(attributes)==len(mesh.vertices)
uv=mesh.uv_layers.new(name="Flicker")
for loop in mesh.loops:
    tail,leg=attributes[loop.vertex_index]
    uv.data[loop.index].uv=(tail,1.-leg)
tris=sum(len(f.vertices)-2 for f in mesh.polygons)
assert tris<3800 and all(v.co.length<1.7 for v in mesh.vertices)
obj.select_set(True)
bpy.context.view_layer.objects.active=obj
mat.name="Sunlit ginger"
surface_node=nt.nodes.get("Principled BSDF")
nt.links.new(vc.outputs[0],surface_node.inputs["Emission Color"])
surface_node.inputs["Emission Strength"].default_value=.295
bpy.ops.export_scene.gltf(filepath=str(target/"cinderfox.glb"),export_format="GLB",export_yup=True,use_selection=True,export_materials='EXPORT',export_vertex_color='ACTIVE',export_normals=True,export_texcoords=True)
(base/"fox_stats.json").write_text(json.dumps({"triangles":tris,"faces":len(mesh.polygons),"points":len(mesh.vertices)},indent=2),encoding="utf8")
print("FOX",tris,len(mesh.vertices),flush=True)

sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=8
sc.cycles.use_denoising=True
sc.render.resolution_x=568
sc.render.resolution_y=494
sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.world=bpy.data.worlds.new("After midnight")
sc.world.use_nodes=True
sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value=(.013,.027,.054,1.)
sc.world.node_tree.nodes.get("Background").inputs["Strength"].default_value=.71
sc.render.image_settings.file_format='PNG'
def face_to(o):
    o.rotation_euler=(p(0,.79,-.09)-o.location).to_track_quat('-Z','Y').to_euler()
def light(pos,color,power,diam):
    data=bpy.data.lights.new("Warm light",type="AREA")
    data.energy=power
    data.shape='DISK'
    data.size=diam
    data.color=color
    o=bpy.data.objects.new("Lantern",data)
    sc.collection.objects.link(o)
    o.location=p(*pos)
    face_to(o)
light((1.2,3.,2.),(1.,.78,.6),61,2.)
light((-1.4,2.,-1.),(1.,.35,.14),74,1.4)
light((-1.8,2.6,1.),(.42,.74,1.),40,2.8)
cam=bpy.data.cameras.new("Portrait")
sc.camera=bpy.data.objects.new("Cinderfox study",cam)
sc.collection.objects.link(sc.camera)
cam.type='ORTHO'
cam.ortho_scale=2.
for key,pos in [("side",(3.,1.3,1.5)),("iso",(2.,4.1,3.)),("back",(-1.1,4.3,-2.4))]:
    sc.camera.location=p(*pos)
    face_to(sc.camera)
    if key=="iso":bpy.ops.wm.save_as_mainfile(filepath=str(base/"Cinderfox.blend"),relative_remap=True)
    sc.render.filepath=str(qa/("fox_"+key+".png"))
    bpy.ops.render.render(write_still=True)
