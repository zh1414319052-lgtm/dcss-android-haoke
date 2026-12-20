"""Portrait hall. Camera looks down the same entrance, before play begins."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from stage import *
preview='final' not in sys.argv
rng=random.Random(32859)
sc=begin(1120 if preview else 2640,510 if preview else 1200,7 if preview else 42,
         -.56,(.024,.044,.089))
wall=make_mat("Carven ashlar",(.66,.78,.92),.68,tex='wall')
floor=make_mat("Wet slate",(.65,.85,1.),.36,tex='floor')
brass=make_mat("Hammered sun",(.70,.33,.071),.341,.75)
iron=make_mat("Black iron",(.048,.077,.110),.49,.66)
black=make_mat("Steps",(.086,.147,.23),.54,.13)
lantern=make_mat("Burning wick",(.91,.24,.041),.35,0.,(1.,.20,.012,8.1))
moon=make_mat("Star patina",(.31,.71,.82),.34,.13,(.058,.54,1.,2.25))
night=make_mat("Recess",(.014,.052,.09),.73)
def pin(loc,r,dye,stretch=1.):
    x,y,z=loc
    pts=[(x+r*cos(i*tau/7),y+r*sin(i*tau/7),z) for i in range(7)]
    pts.extend([(x,y,z+stretch*r),(x,y,z-.72*stretch*r)])
    faces=[(i,(i+1)%7,7)for i in range(7)]+[((i+1)%7,i,8) for i in range(7)]
    return geo("Mote",pts,faces,dye)
def ring(x,y,z,r0,r1,mat,start=0,end=tau,n=64):
    pts=[]
    for i in range(n+1):
        a=start+(end-start)*i/n
        for r in [r0,r1]:
            pts.append((x+cos(a)*r,y,z+sin(a)*r))
    return geo("Oculus",pts,[(2*j,2*j+1,2*j+3,2*j+2)for j in range(n)],mat)
def vault(x,y,z,r,w,depth,count):
    for i in range(count):
        a=i*pi/count+.003;b=(i+1)*pi/count-.003
        verts=[(x+cos(t)*rad,y+d,z+sin(t)*rad)for d in [-depth*.5,depth*.5]for rad in [r,r+w]for t in [a,b]]
        o=geo('Voussoir',verts,[(0,2,3,1),(4,5,7,6),(1,3,7,5),(4,6,2,0),(2,6,7,3),(4,0,1,5)],black if i%2 else iron)
        mod=o.modifiers.new("Arris","BEVEL");mod.width=.014;mod.segments=2
    for j in [r+.052,r+w-.021]:
        ring(x,y-.006-depth/2,z,j-.014,j+.014,brass,0.,pi)
def candle(at,i):
    x,y,z=at
    h=.17+rng.random()*.30
    box("Candle",(x,y,z+h/2.),(.065,.065,h),brass,.014)
    pin((x,y,z+h+.043),.029,lantern,2.3)
    if i%3==0:light('Glimmer','POINT',(x,y,z+h+.06),1.95,(1.,.324,.068),.074)
def brazier(x,y,z,d):
    part("Pier",(x+.6225,y+.727,z-.13),scale=(.75,.75,.91))
    box("Stone",(x,y,z-.29),(.47,.43,.68),black,.043)
    for dz in [-.59,.01]:
        box("Gold filet",(x,y,z+dz),(.56,.52,.056),brass,.017)
    for i in range(9):
        px=x+.11*cos(tau*i/5);py=y+.11*sin(tau*i/5)
        pin((px,py,z+1.75+rng.uniform(.0,.135)),.061,lantern,rng.uniform(2.40,5.21))
    box("Firebox",(x,y,z+1.6),(.49,.49,.146),iron,.05)
    box("Firebox rim",(x,y,z+1.72),(.54,.54,.046),brass,.009)
    light('Embers','POINT',(x,y-.12,z+1.93),365,(1.,.246,.047),.25)
    for k in range(21):
        pin((x+rng.gauss(0.,.18),y+rng.uniform(-.1,.1),z+2.13+rng.random()*1.65),rng.uniform(.005,.014),lantern,2.18)
cam((0,-9.3,1.69),(0,3.62,2.94),27.4)
box("Pavement",(0,0,-.09),(29,31,.18),floor,.0,.211)
for j in range(8):
    y=j*.43+1.
    box("Rise",(0,y,j*.123+.052),(8.8,.447,.136),floor,.014,.184)
    box("Bronze edge",(0,y-.231,j*.123+.098),(8.77,.036,.013),brass,.004)
box("Dais",(0,6.,.50),(12.,4.6,1.03),floor,.019,.20)
part('Astrolabe',(0,-2.31,.0),scale=1.25)
part('Orrery',(0,-2.31,.0),scale=1.25)
part('Lightwork',(0,-2.31,.0),scale=1.25)
for s in [-1,1]:
    box("Outer wall",(s*5.19,1.,4.),(.47,22.,9.),wall,.009,(.165,.241))
    box("Gable",(s*4.78,6.88,4.1),(4.28,.64,8.2),wall,.03,(.19,.24))
    for j in range(5):
        y=-3.3+2.5*j
        for key in ['Pier','Pennant' if j%2==0 else 'Lancet','Cornice','TrailingIvy']:
            part(key,(s*5.66,y,.0),(0,0,-pi*.5*s),(1.414,1.32,2.61))
        # Offset piers on the front edge of the colonnade, facing the viewer.
        x=s*(4.2 if j>1 else 4.61)
        box("Monolith",(x,y,3.5),(.51,.56,7.0),wall,.032,.22)
        part('Pier',(x+1.207,y+1.31,0),(0,0,0),(1.45,1.37,2.54))
        for t in [0.,4.73]:
            box("Band",(x,y,t+.06),(.71,.78,.116),brass,.022)
        part('TrailingIvy',(x+.78,y+1.434,1.01),scale=(1.23,1.68,2.11))
    part("Pennant",(3.61*s,7.92,.36),scale=(1.74,1.54,3.34))
    part("Lancet",(3.48*s,7.91,-.28),scale=(1.78,1.46,1.68))
    part("CopperBeech" if s<0 else "Willow",(s*5.05,-.85,0.),(0.,0.,s*.2),(1.43,1.61,2.42))
    for j in range(17):
        y=rng.uniform(-6.2,4.4)
        x=rng.uniform(3.61,4.62)
        part(rng.choice(['Fern','Scree','Primrose','Thistle','Fallen']),(s*x,y,.055),(0,0,y),rng.uniform(.7,1.89))
    for j in range(15):
        candle((s*(3.05+rng.random()*.80),rng.gauss(.41,.22),.0),j)
    for j in range(11):
        candle((s*(1.52+rng.random()*1.38),rng.gauss(4.15,.21),1.03),j)
    for x,y,z in [(4.86,-.77,.74),(4.17,1.75,1.52),(2.69,3.97,.8)]:
        brazier(x*s,y,z,s)
    light('Clerestory','POINT',(s*3.13,4.29,4.3),197,(1.,.31,.054),.56)
    light('Side sconce','POINT',(s*3.55,-2.82,2.71),167,(1.,.342,.087),.26)
    part("Pennant",(s*3.67,1.98,2.07),scale=(1.32,1.44,2.61))
    for y in [6.3,8.6,10.9]:
        x=2.46*s
        box('Pilaster',(x,y,2.33),(.65,.58,4.66),wall,.031,.202)
        part("Pier",(x+.947,y+1.09,0),scale=(1.15,1.22,2.32))
    part('TrailingIvy',(2.79*s+.69,7.,2.33),scale=(1.21,1.39,1.72))
# At the vanishing point a circular tracery window reflects on the risers.
for y in [6.3,8.6,10.9]:
    vault(0,y,4.37,2.16,.645,.59,19)
box("Recess",(0,12.,4.),(12,.5,10),night)
for s in [-1,1]:
    for j in range(7):
        t=pi*.5*j/7.
        x=s*(2.31+sin(t)*.91)
        z=4.24+j*.37
        box("Gable tracery",(x,6.,z),(.69,.45,.29),wall,.018,.18)
    for j in range(4):
        y=-.86+1.88*j
        part('TrailingIvy',(s*3.73+.49,y,2.68),scale=(1.34,1.70,1.42))
box("Tympanum",(0,6.68,7.94),(10,.82,1.47),wall,.029,.205)
for i in [0,1]:
    vault(0,3.2+i*1.08,4.27,3.4+i*.24,.33,.49,27)
for y in [1.61,4.12]:
    light('Bluelight','POINT',(.0,y,6.09),161,(.046,.34,.72),.23)
for r in [2.71,2.58,2.16,2.04,1.95,1.89,1.06,.98,.54]:
    ring(0,11.32,4.52,r-.021,r+.021,moon if r in [2.58,2.04,.54] else brass)
for i in range(12):
    t=i*pi/6.
    ring(1.216*cos(t),11.16,4.52+1.216*sin(t),.791,.825,brass)
    ring(1.216*cos(t),11.17,4.52+1.216*sin(t),.725,.753,moon)
    pin((2.348*cos(t),11.15,4.52+2.348*sin(t)),.117,moon)
part('Meridian',(0.,6.26,3.32),scale=2.8)
part('Heart',(0.,6.26,3.32),scale=2.8)
for j in range(187):
    loc=(rng.uniform(-4.6,4.6),rng.uniform(-4.,5.),rng.uniform(.28,5.46))
    pin(loc,rng.uniform(.0017,.012),moon if j%2 else lantern,1.35)
light('Backlight','AREA',(0,9.1,4.19),877,(.032,.64,1.),4.2,(0,-4.,2.1))
light('Sapphire','POINT',(0,5.75,3.48),127,(.027,.81,1.),.73)
light('Moonlight','AREA',(-2.8,-.9,6.2),477,(.134,.48,1.),4.,(0,-1.,0.))
light('Bounce','AREA',(2.3,-6.2,4.1),310,(.26,.51,1.),4.1,(0.,2.,2.9))
light('Pool','POINT',(0,-2.07,.64),29,(.08,.67,1.),.31)
fog=bpy.data.materials.new("Aerial perspective")
fog.use_nodes=True
nt=fog.node_tree
nt.nodes.remove(nt.nodes.get('Principled BSDF'))
vol=nt.nodes.new('ShaderNodeVolumePrincipled')
vol.inputs["Density"].default_value=.014
vol.inputs["Anisotropy"].default_value=.29
vol.inputs['Color'].default_value=(.42,.62,.83,1.)
nt.links.new(vol.outputs["Volume"],nt.nodes.get("Material Output").inputs["Volume"])
box("Nave atmosphere",(0,2.,4.),(11.3,21.,8.3),fog)
if not preview:
    sc.render.image_settings.file_format='JPEG'
    sc.render.image_settings.quality=94
render(sc,QA/'gallery_preview.png' if preview else ART/'moonvault/gallery.jpg',None if preview else ROOT/'Gallery.blend')

