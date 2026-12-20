"""Original handheld props in the Moonvault palette. Run with Blender 5.2 --background.
Local Y-up dimensions match the hero socket in Godot. The .blend catalogue is spaced
out only after GLB export. Pigment includes contact darkening at collars and fluting.
"""
import sys,json
from pathlib import Path
exec(compile(Path(__file__).with_name("masonry.py").read_text("utf8"),"masonry.py","exec"))
target=out.parent/"ember"
assert target.is_dir()
met=mat.copy()
mat.name="Madder leather and oak"
mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value=.69
met.name="Hammered bronze and steel"
met.node_tree.nodes.get("Principled BSDF").inputs["Metallic"].default_value=.43
met.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value=.38
wood=(.66,.372,.172)
oak=(.81,.498,.253)
burn=(.286,.113,.07)
leather=(.405,.195,.145)
band=(.34,.312,.305)
steel=(.525,.572,.63)
edge=(.915,.86,.738)
ivory=(.951,.839,.621)
gold=(.926,.666,.32)
copper=(.681,.383,.179)
jade=(.192,.797,.751)
sea=(.065,.311,.321)
red=(.683,.14,.081)
ink=(.109,.128,.175)
blue=(.147,.281,.474)
kits={}
def begin(tag):
    global key,hilt,blade
    key=tag
    hilt=Module(tag+"-matte")
    blade=Module(tag+"-metal")
def finish():
    kit=[]
    for m in [hilt,blade]:
        if not m.f:continue
        ob=m.build()
        if m is blade:ob.data.materials[0]=met
        assert not ob.data.validate() and len(ob.data.vertices)>4
        assert all(poly.area>1e-11 for poly in ob.data.polygons), key
        kit.append(ob)
    kits[key]=kit
def line(m,a,b,r,c,end=None,n=7):
    if end==None:end=r
    m.rib(p(*a),p(*b),r,r,c,max(end,.00012)/r,n)
def tube(m,a,b,r,c,end=None,n=10,x=0,z=0):
    line(m,(x,a,z),(x,b,z),r,c,end,n)
def lozenge(m,rings,c,n=10,start=0,tints=None):
    # Each ring specifies height, width and depth radii, optional X/Z offsets
    rows=[]
    for params in rings:
        y,w,d,x,z,spin=(list(params)+[0.,0.,0.])[:6]
        rows.append([p(x+w*cos(start+spin-i*tau/n),y,z+d*sin(start+spin-i*tau/n)) for i in range(n)])
    m.face(rows[0][::-1],col(c,.47));m.face(rows[-1],col(c,1.16))
    for k in range(len(rows)-1):
        for i in range(n):
            j=(i+1)%n
            color=col(c,(1 if tints==None else tints[i%len(tints)])*(.92 if k==0 else 1.))
            m.face([rows[k][i],rows[k][j],rows[k+1][j],rows[k+1][i]],color,[.77,.81,1.,1.])
    return rows
def hoop(y,r,w=.031,c=gold,x=0,z=0,n=10):
    tube(blade,y-w*.5,y+w*.5,r,c,n=n,x=x,z=z)
    tube(blade,y+w*.24,y+w*.5,r*1.016,col(c,1.28),r*.96,n,x,z)
def wrap(a,b,r,steps,c=leather):
    tube(hilt,a,b,r*.90,col(c,.51),n=9)
    for j in range(steps):
        y=a+(j+.5)*(b-a)/steps
        dh=.455*(b-a)/steps
        lozenge(hilt,[(y-dh,r*.96,r*.96),(y+dh,r,r)],col(c,1.+.08*sin(j*3.2)),8)
def knob(y,r,c=gold):
    lozenge(blade,[(y-r,.42*r,.42*r),(y-r*.51,.94*r,.94*r),(y+.34*r,r,r),(y+r,.61*r,.61*r)],c,8)
def boss(x,y,z,s,c=jade):
    for side in [-1,1]:
        if side==1:blade.gem(x,y,z,s,s*1.35,c,s*.52)
        else:
            m=Module("back")
            m.gem(-x,y,z,s,s*1.35,c,s*.52)
            for points,shade in zip(m.f,m.c[::3]):
                blade.face([p(-m.v[i].x,m.v[i].z,m.v[i].y) for i in points],shade)
def path(m,P,r,c,n=7):
    if isinstance(r,float):r=[r]*len(P)
    for i in range(1,len(P)):line(m,P[i-1],P[i],r[i-1],c,r[i],n)

def knotwood(name="club",bristled=False):
    begin(name)
    wrap(-.107,.161,.033,7)
    knob(-.121,.043,band)
    hoop(-.083,.038,.018,copper)
    hoop(.166,.038,.025,band)
    # Off-axis cut oak billet, with an irregular split running from the tip.
    rings=[(.132,.027,.028),(.26,.047,.042,.008),(.415,.061,.064,.005),(.49,.084,.079,-.006),
           (.653,.101,.096,-.017),(.731,.111,.113,-.037),(.796,.096,.095,-.051),(.814,.071,.069,-.052)]
    rows=lozenge(hilt,rings,wood,10,-.21,[.82,1.23,1.11,.75,1.18,.87,1.27,.79,1.07,.95])
    for side in range(10):
        a=rows[2][side]; b=rows[3][side]; c=rows[4][side]; d=rows[5][side]; e=rows[6][side]
        hilt.rib(a,b,.006,.005,burn,.93,4)
        hilt.rib(b,c,.006,.005,burn,.87,4)
        hilt.rib(c,d,.005,.004,col(oak,1.14),1.3,4)
        hilt.rib(d,e.lerp(rows[-1][side],(side%3)*.23),.007,.007,col(oak,.94),.11,4)
    tube(hilt,.812,.818,.06,oak,x=-.052)
    tube(hilt,.817,.82,.033,wood,x=-.052)
    for x,y,r,w in [(.007,.303,.059,.032),(-.017,.603,.111,.063)]:
        hoop(y,r,w,band,x)
        hoop(y-w*.48,r*1.018,.009,copper,x)
        for i in range(7):
            angle=i*tau/7
            co,si=cos(angle),sin(angle)
            rad=.013 if w>.04 else .009
            line(blade,(x+(r-.012)*co,y,r*si-si*.012),(x+(r+.01)*co,y,r*si+.01*si),rad,edge,rad*.73,6)
    if bristled:
        for ring,y,r,x in [(0,.506,.078,-.01),(1,.724,.103,-.036)]:
            for i in range(7):
                a=(i+ring*.5)*tau/7
                line(blade,(x+.87*r*cos(a),y,.87*r*sin(a)),(x+1.93*r*cos(a),y+.034,1.93*r*sin(a)),.031,steel,0.,5)
    finish()
def trident(name="trident",demonic=False):
    begin(name)
    black=col(ink,1.7) if demonic else sea
    bronze=(.665,.357,.252) if demonic else gold
    tube(hilt,-.482,.769,.026,black,n=10)
    wrap(-.117,.122,.031,6,leather)
    for y in [-.457,-.263,-.117,.119,.371,.61,.681,.734]:hoop(y,.033,.021,bronze)
    tube(blade,-.48,-.579,.033,bronze,0.,7)
    lozenge(blade,[(.67,.043,.038),(.735,.069,.053),(.817,.035,.028)],bronze,8)
    if demonic:
        # Hollow hooked sickles and a black spearhead. Same socket and
        # length as the fork, but a split silhouette even in a 40 px cell.
        ember=(1.,.255,.052)
        coldsteel=(.335,.368,.483)
        hoop(.675,.047,.043,red)
        lozenge(blade,[(.668,.041,.033),(.748,.121,.058),(.825,.068,.037),(.911,.023,.018)],coldsteel,8)
        for s in (-1,1):
            swept=[(.697,.018,.017,.043*s),(.761,.072,.039,.121*s),
                   (.861,.051,.031,.229*s),(.945,.023,.018,.211*s),(1.048,.001,.001,.141*s)]
            lozenge(blade,swept,coldsteel,6,tints=[1.63,.78,.65,1.,1.36,1.13])
            thorn=[(.616,.001,.001,.233*s),(.798,.039,.024,.203*s),(.86,.004,.004,.227*s)]
            lozenge(blade,thorn,bronze,5)
            for z in [-1,1]:
                path(blade,[(.052*s,.723,.039*z),(.142*s,.774,.04*z),(.233*s,.865,.032*z),(.211*s,.949,.016*z),(.141*s,1.048,0.)],[.013,.016,.012,.008,.001],ember,5)
                path(blade,[(.07*s,.722,0.),(.17*s,.807,.006*z),(.184*s,.861,.007*z),(.145*s,.968,0.)],[.025,.019,.009,.001],edge,5)
        lozenge(blade,[(.764,.039,.033),(.866,.086,.043),(.953,.05,.027),(1.006,.068,.028),(1.188,.002,.002)],black,4,tints=[1.3,1.09,1.7,.8])
        for s in (-1,1):
            path(blade,[(s*.086,.866,0.),(s*.051,.953,0.),(s*.068,1.006,0.),(.0,1.188,0.)],[.015,.012,.008,.001],bronze,6)
            path(blade,[(0.,.788,s*.044),(0.,.867,s*.045),(0.,1.034,s*.026),(0.,1.188,0.)],[.019,.012,.009,.001],ember,5)
        boss(0,.753,.059,.051,ember)
        finish()
        return
    boss(0,.741,.048,.034,jade)
    for side in [-1,1]:
        # Swept gold shoulders and separated tips keep all three tines visible from above.
        path(blade,[(.024*side,.742,0),(.112*side,.738,0),(.161*side,.79,0),(.161*side,.94,0)],[.039,.024,.018,.013],bronze,7)
        path(blade,[(.012*side,.714,0),(.09*side,.704,0),(.154*side,.76,0)],[.013,.009,.003],black,5)
        tip=.157*side
        lozenge(blade,[(.879,.009,.009,tip),(.917,.043,.023,tip),(.966,.025,.015,tip),(1.027,.002,.002,tip*1.03)],bronze,4)
        line(blade,(tip,.917,.018),(tip,1.016,.002),.008,ivory,.001,4)
        line(blade,(tip,.931,0),(side*.104,.876,0),.021,bronze,.0005,5)
    tube(blade,.786,1.001,.024,bronze,.017,7)
    lozenge(blade,[(.893,.01,.009),(.948,.062,.029),(1.017,.03,.019),(1.148,.001,.001)],bronze,4,tints=[1.2,.8,.63,1.1])
    for sign in [-1,1]:line(blade,(0,.95,sign*.027),(0,1.144,0),.011,ivory,0.,5)
    finish()

knotwood()
trident()


if "slice" not in sys.argv:
    exec(compile((base/"armory_props.py").read_text("utf8"),"armory_props.py","exec"))
    exec(compile((base/"armory_relics.py").read_text("utf8"),"armory_relics.py","exec"))

def publish():
    only=set(sys.argv[sys.argv.index("only")+1:]) if "only" in sys.argv else set()
    if only and not only.issubset(kits):raise ValueError(only-set(kits))
    inventory=json.loads((base/"armory_inventory.json").read_text("utf8")) if only else {}
    for tag,objs in kits.items():
        if only and tag not in only:continue
        bpy.ops.object.select_all(action='DESELECT')
        for ob in objs:ob.select_set(True)
        bounds=[(v.co.x,v.co.z,-v.co.y) for o in objs for v in o.data.vertices]
        triangles=sum(len(f.vertices)-2 for ob in objs for f in ob.data.polygons)
        assert triangles<5700
        inventory[tag]={"triangles":triangles,"min":[round(min(r),4) for r in zip(*bounds)],"max":[round(max(r),4) for r in zip(*bounds)]}
        bpy.ops.export_scene.gltf(filepath=str(target/(tag+".glb")),export_format="GLB",export_yup=True,use_selection=True,export_materials='EXPORT',export_vertex_color='ACTIVE',export_normals=True,export_texcoords=False)
    for j,(tag,objs) in enumerate(kits.items()):
        for ob in objs:ob.location=((j%7-3)*1.14,(j//7-1)*2.25,0.)
    (base/"armory_inventory.json").write_text(json.dumps(inventory,indent=2),encoding='utf8')
    bpy.ops.wm.save_as_mainfile(filepath=str(base/"Armory.blend"),relative_remap=True)
    print("SERIES",len(kits),"items",sum(i['triangles'] for i in inventory.values()),"faces",flush=True)
publish()
