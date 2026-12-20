"""Six little kinetic sculptures. +Z in game is the nose of the carp and
the long axis of the feather. The moth, clock and flower hinge at the origin.
All meshes and vertex colours are original. No raster cards.
"""
from pathlib import Path
exec(compile(Path(__file__).with_name("masonry.py").read_text("utf8"),"masonry.py","exec"))
import json
rng.seed(923417)
pearl=(1.,.928,.742)
amber=(1.,.625,.205)
scarlet=(1.,.316,.073)
light=(.658,.962,1.)
emerald=(.222,.819,.557)
night=(.142,.121,.267)
indigo=(.387,.276,.826)
iris=(.718,.507,.961)
ink=(.124,.105,.187)
def band(m,a,b,c,d,dye,shine=(1.,1.,1.,1.)):
    m.face([a,b,c,d],dye,shine)
def radial(u,h,t,off=0):
    return p(u*cos(t)-off*sin(t),h,u*sin(t)+off*cos(t))
def rosette(m,x,y,z,r,h,c,n=8):
    for j in range(n):
        a=j*tau/n
        b=a+tau/n
        m.face([p(x+r*cos(a),y,z+r*sin(a)),p(x+r*cos(b),y,z+r*sin(b)),p(x,y+h,z)],c,[.82,.86,1.])

# An asymmetrical shaft with split vanes and engraved gilt tips.
m=Module("Remex")
def plume(t,w):
    return p(.102*t*t-.048+w,.049*sin(t*3.58)+.182*abs(w),.686*(t-.51))
for i in range(7):
    m.rib(plume(i/7,0.),plume((i+1)/7,0.),.009*(1.-i/8),.008,amber,.84,4)
for s in [-1,1]:
    for i in range(15):
        a=.109+i*.052
        width=(.110+s*.014)*max(0.,sin((a-.089)*3.713))**.61
        v=min(.999,a+.129+.042*(1.-a))
        w=width*(.83 if i in [3,9] and s==1 else 1.)
        q=plume(a,0)
        r=plume(v,s*w)
        h=plume(v+.049,s*w*.952)
        t=plume(a+.053,0.)
        band(m,q,r,h,t,pearl if i%5!=1 else (1.,.801,.339),(.99,.86,1.,.957))
        if i in [4,10,12,13]:m.rib(r,q,.004,.004,amber,.48,3)
m.build()

# A flattened cluster anchored in a mortar joint. Each petal opens around
# the core as the runner moves away. The lower leaves stay close to the floor.
m=Module("Bellflower")
for k in range(8):
    a=k*tau/8
    w=.073 if k%2 else .084
    band(m,p(0,.014,0),radial(.172,.074,a,w),radial(.347,.067,a),radial(.166,.049,a,-w),emerald,(.42,.61,.96,.79))
for k in range(6):
    a=k*tau/6+.381
    d=pearl if k%2 else (.742,1.,.936)
    root=p(0.,.108,0.)
    tip=radial(.219,.214,a)
    mid=radial(.124,.147,a)
    for side in [-1,1]:
        band(m,root,mid,tip,radial(.123,.191,a,.068*side),d,(.827,.966,1.,.91))
        m.face([root,radial(.094,.165,a,.008*side),tip],light)
m.rib(p(0,.008,0),p(0,.14,0),.026,.025,emerald,.64)
rosette(m,0,.158,0,.058,.048,amber)
for k in range(6):
    a=k*tau/6
    m.rib(p(0,.17,0),radial(.066,.234,a),.007,.006,amber,.79,3)
m.build()

# Five planes of contrasting slag on a piece of hot rock.
m=Module('Clinker')
for j in range(5):
    a=j*tau/5
    b=a+tau/5
    q=radial(.073,.0,a)
    r=radial(.073,.0,b)
    t=radial(.036,.07,b+.11)
    v=radial(.036,.07,a+.11)
    band(m,q,r,t,v,scarlet if j%2 else amber,(.321,.64,1.,.724))
    m.face([q,r,p(0,-.072,0.)],(.748,.214,.062),[.39,.75,.21])
    m.face([v,t,p(0,.088,0)],pearl)
m.build()

# Moth with separated fore- and hindwings, bilateral eyespots and fine tails.
m=Module("Selene")
for side in [-1,1]:
    def wing(a,y=0):
        return p(a[0]*side,y+.03*a[0],a[1])
    for poly,colors in [
        ([(.01,.011),(.082,.104),(.185,.137),(.263,.123),(.231,.045),(.192,.006),(.106,-.028)],
        [iris,light,indigo,light,iris,indigo,iris]),
        ([(.014,.0),(.189,.015),(.168,-.064),(.103,-.129),(.094,-.242),(.054,-.096)],
        [iris,indigo,light,iris,indigo,iris])]:
        center=sum([wing(x) for x in poly],Vector())/len(poly)+p(0,.021,0.)
        for i,v in enumerate(poly):
            a,b=wing(v),wing(poly[(i+1)%len(poly)])
            m.face([a,b,center],colors[i],[.62,.98,.98])
            m.rib(a,b,.005,.005,light,.64,3)
    rosette(m,.151*side,.029,.064,.034,.018,night,6)
    rosette(m,.148*side,.047,.059,.013,.006,light,6)
    m.rib(p(0,.008,.061),p(.04*side,.035,.167),.006,.006,pearl,.33,3)
m.rib(p(0,0,-.105),p(0,0,.071),.013,.015,pearl,1.38,5)
m.build()

# Pearl koi. The colour field is laid along the body sections while the
# caudal and pectoral fins carry individual rays. The shader flexes the spine.
m=Module("Kohaku")
stations=[(-.39,.021,.022),(-.295,.038,.036),(-.189,.075,.063),(-.095,.109,.084),(.024,.127,.107),(.151,.118,.105),(.222,.097,.071),(.31,.058,.053),(.344,.031,.03)]
def oval(i,j):
    z,r,h=stations[i]
    a=j*tau/12
    return p(r*cos(a),h*sin(a)+.008,z)
for i in range(len(stations)-1):
    for j in range(12):
        pigment=pearl
        if (i in [1,4,6] and j<5) or (j in [0,1,2] and i in [2,5]) or (j in [3,4] and i==3):pigment=scarlet
        elif (i+j)%5==1:pigment=(1.,.822,.529)
        band(m,oval(i,j),oval(i,j+1),oval(i+1,j+1),oval(i+1,j),pigment,(.812,.936,1.,.96))
for j in range(12):
    m.face([oval(-1,j),oval(-1,j+1),p(0,.004,.36)],pearl)
    m.face([oval(0,j),oval(0,j+1),p(0,.0,-.405)],amber)
for side in [-1,1]:
    for fin in [
      [(.004,-.32),(.054,-.375),(.12,-.426),(.18,-.597),(.072,-.527),(.0,-.464)],
      [(.064,.135),(.152,.073),(.234,-.092),(.158,-.048),(.094,-.016)],
      [(.066,-.084),(.101,-.137),(.121,-.238),(.05,-.178)]]:
        v=[p(x*side,-.002+.154*x,z) for x,z in fin]
        for j in range(1,len(v)-1):
            m.face([v[0],v[j],v[j+1]],amber if j%2==0 else pearl,[.72,.92,1.])
            m.rib(v[0],v[j],.003,.004,scarlet,.59,3)
    rosette(m,side*.082,.061,.223,.024,.01,ink,7)
    rosette(m,side*.081,.072,.228,.009,.004,light,6)
    m.rib(p(side*.031,0,.344),p(side*.064,-.013,.404),.005,.005,pearl,.25,3)
for j in range(3):
    band(m,oval(2+j,3),oval(3+j,3),p(0,.15,-.125+j*.065),p(0,.144,-.218+j*.065),amber)
m.build()

# Decorative escapement. Source pivot coincides with the bearing.
m=Module("Escapement")
for r,minor in [(.37,.028),(.273,.012),(.085,.017)]:m.arc(0,.018,r,minor,gilt,28)
for j in range(16):
    a=j*tau/16
    band(m,radial(.364,.019,a,-.044),radial(.437,.019,a,-.034),radial(.437,.019,a,.034),radial(.364,.019,a,.044),amber)
    if j%2==0:
        band(m,radial(.058,.014,a,-.028),radial(.383,.014,a,-.02),radial(.383,.014,a,.02),radial(.058,.014,a,.028),gilt)
        m.face([radial(.21,.023,a-.21),radial(.229,.023,a),radial(.21,.023,a+.21)],light)
rosette(m,0,.01,0,.047,.047,light)
m.build()
objects=sorted(bpy.context.scene.objects,key=lambda o:o.name)
assert len(objects)==6 and all(not o.data.validate() for o in objects)
inventory={o.name:sum(len(q.vertices)-2 for q in o.data.polygons) for o in objects}
print(inventory)
(base/"marginalia_inventory.json").write_text(json.dumps(inventory,indent=2),encoding="utf8")
for j,o in enumerate(objects):o.location=((j%3-1)*1.4,(j//3-.5)*1.5,0.)
bpy.ops.wm.save_as_mainfile(filepath=str(base/"Marginalia.blend"),relative_remap=True)
for o in objects:o.location=(0.,0.,0.)
bpy.ops.export_scene.gltf(filepath=str(out/"marginalia.glb"),export_format="GLB",export_yup=True,export_materials="EXPORT",export_vertex_color="ACTIVE",export_normals=True,export_texcoords=False)
