"""Six architectural districts. Units in metres, registered to the 1.80 m DCSS grid.
Run Blender -b --factory-startup --python realms.py. Positive local depth
faces the visible cell. All moving objects originate at local pivots.
"""
from pathlib import Path
exec(compile(Path(__file__).with_name("masonry.py").read_text("utf8"),"masonry.py","exec"))
import json
rng.seed(7681)
ivory=(.854,.814,.70)
bone=(.788,.715,.546)
gold=(.94,.626,.205)
black=(.097,.098,.139)
bronze=(.566,.325,.112)
slate=(.197,.249,.315)
ash=(.368,.397,.457)
coal=(.19,.127,.13)
coral=(1.,.415,.10)
hot=(1.,.718,.21)
moss=(.388,.624,.163)
bay=(.076,.376,.234)
bark=(.298,.188,.117)
pool=(.096,.65,.773)
foam=(.57,.934,1.)
mauve=(.54,.315,.684)
shade=(.185,.12,.304)

def hull(x,h,d,rx,ry,rz,c,n=7,rows=4,shear=0,rough=0):
    """Faceted ellipsoid with optional sheer and intentionally chipped edges."""
    belts=[]
    for j in range(1,rows):
        a=pi*(j/rows-.5); belt=[]
        for k in range(n):
            b=(k+.22*(j%2))*tau/n
            t=1+rng.uniform(-rough,rough) if rough else 1.
            belt.append(p(x+rx*cos(b)*cos(a)*t+shear*sin(a),h+ry*sin(a)*t,d+rz*sin(b)*cos(a)*t))
        belts.append(belt)
    for i in range(n):
        j=(i+1)%n
        m.face([p(x-shear,h-ry,d),belts[0][i],belts[0][j]],col(c,.54))
        for k in range(len(belts)-1):
            a,b=belts[k:k+2]
            value=col(c,(.7+.30*(k+1)/len(belts))*rng.uniform(.88,1.05))
            m.face([a[i],b[i],b[j],a[j]],value,[.8,1.,1.,.8])
        m.face([p(x+shear,h+ry,d),belts[-1][j],belts[-1][i]],col(c,1.13))
def line(points,width,c,n=6):
    for j in range(len(points)-1):
        m.rib(p(*points[j]),p(*points[j+1]),width[j],width[j],c,width[j+1]/width[j],n)
def disk(x,y,z,r,depth,c,n=16,end=1.0):
    m.rib(p(x,y,z-depth),p(x,y,z),r,r,c,end,n)
def wheel(x,y,z,r,w,depth,c,n=24,from_a=0.,to_a=tau):
    for k in range(n):
        a,b=[from_a+(to_a-from_a)*(i/n) for i in (k,k+1)]
        def v(t,r1,d):return p(x+cos(t)*r1,y+sin(t)*r1,z+d)
        m.face([v(a,r-w,0),v(a,r+w,0),v(b,r+w,0),v(b,r-w,0)],c)
        for t,rs,k0 in [(1,r+w,.65),(-1,r-w,.45)]:
            m.face([v(a,rs,0),v(a,rs,-depth),v(b,rs,-depth),v(b,rs,0)][::t],col(c,k0))
def petal(a,b,half,c,bank=.0,down=.0):
    a=p(*a);b=p(*b)
    spine=b-a
    side=spine.cross(Vector((0,0,1)))
    if side.length<.001:side=Vector((1,0,0))
    delta=side.normalized()*half
    q=a+spine*.46+Vector((0,0,down))
    for sign in [-1,1]:
        m.face([a,q+delta*sign+Vector((0,0,bank*sign)),b,q+Vector((0,0,half*.34))][::sign],c,[.5,.93,1.,.8][::sign])
def fronds(x,h,d,size,amount=11):
    for j in range(amount):
        t=j*2.4; r=rng.uniform(.31,.73)*size
        c=rng.choice([moss,bay,(.26,.57,.286),(.436,.72,.314),(.556,.698,.174)])
        petal((x,h,d),(x+r*cos(t),h+size*rng.uniform(.14,.84),d+r*sin(t)),.111*size,c,.024,size*.11)
def crest(x,h,d,r,c):
    for j in range(8):
        t=j*pi/4
        m.face([p(x+cos(t-.32)*r*.39,h+sin(t-.32)*r*.39,d),p(x+cos(t)*r*(.71 if j%2 else 1),h+sin(t)*r*(.71 if j%2 else 1),d),p(x+cos(t+.32)*r*.39,h+sin(t+.32)*r*.39,d),p(x,h,d+r*.15)],c,[.56,1.,.93,.99])
def plinth(z,w,stones):
    h=0.
    for width,hg,deep0,c in stones:
        m.block(0,h+hg*.5,z,width*w,hg,deep0*w,c,.012)
        h+=hg
    return h
def fragments(c,n=8):
    for _ in range(n):
        s=rng.uniform(.04,.119)
        hull(rng.uniform(-.71,.71),s*.25,rng.uniform(1.04,1.29),s,.61*s,s*.85,col(c,rng.uniform(.68,1.04)),5,3,rough=.31)

# A votive figure carved into a broken clerestory. Feather planes are
# individually folded around a sharp edge and a recessed hood.
m=Module("Seraph")
plinth(1.07,1.,[(1.02,.124,.42,ash),(.79,.049,.39,brass),(.71,.132,.344,deep),(.822,.043,.41,ivory)])
wheel(0,1.42,1.126,.399,.030,.053,gold,29,-1.39,3.55)
wheel(0,1.42,1.109,.361,.009,.037,brass,24,-.98,3.92)
for j in range(11):
    t=j*.316
    m.rib(p(.422*cos(t),1.42+.422*sin(t),1.101),p(.489*cos(t),1.42+.489*sin(t),1.111),.017,.018,gilt,.4,4)
m.rib(p(0,.34,1.14),p(-.025,1.19,1.17),.32,.24,ivory,.45,10)
for i in range(7):
    a=(i-3)*.46
    m.rib(p(.263*sin(a),.347,1.14+cos(a)*.225),p(.093*sin(a)-.04,1.163,1.283+cos(a)*.028),.062,.051,col(ivory,rng.uniform(.84,1.06)),.34)
hull(-.027,1.211,1.199,.198,.207,.169,ivory,9,4)
hull(-.059,1.422,1.216,.177,.206,.162,ivory,9,5,-.022)
hull(-.065,1.407,1.337,.115,.148,.074,deep,8,4,-.022)
hull(-.06,1.396,1.378,.087,.118,.069,stone,8,4,-.012)
for side in [-1,1]:
    line([(-.064,1.566,1.309),(-.061+.147*side,1.451,1.34),(-.056+.195*side,1.234,1.307)],[.074,.056,.033],ivory,6)
    m.rib(p(-.064,1.555,1.38),p(-.064+.142*side,1.44,1.37),.019,.016,brass,.73,5)
    m.rib(p(-.041,1.349,1.296),p(.283*side,1.244,1.217),.027,.023,gold,.75,5)
for sign in [-1,1]:
    line([(.179*sign,1.33,1.16),(.277*sign,1.095,1.279),(0.,1.154,1.407)],[.125,.102,.063],stone)
    for j in range(9):
        reach=.802-j*.044
        y=2.038-j*.145
        x=.122+j*.013
        root=p(x*sign,1.38-j*.045,1.051)
        tip=p(sign*reach,y,1.066)
        fold=p(sign*(reach+x)*.58,(y+1.38-j*.045)*.5,1.158)
        for v in [-1,1]:
            m.face([root,fold+Vector((0,.064,v*.101)),tip,fold][::v],col(ivory,1. if v==1 else .83),[.53,.89,1.,.88])
        m.rib(root,tip,.009,.013,brass,.25,4)
crest(.0,1.12,1.486,.137,gilt)
m.gem(0.,1.13,1.507,.038,.064,foam)
fragments(stone)
m.build()

m=Module("ShatteredRib")
for j in range(8):
    h=.143+j*.205
    x=-.35-.041*j
    if j==0:m.block(x,.083,1.093,.695,.166,.47,edge,chip=.018)
    m.rib(p(x,h,1.086),p(x-.038,h+.19,1.08),.23,.222,col(stone,rng.uniform(.66,1.15)),.98,9)
    if j in [1,6]:m.rib(p(x,h+.021,1.086),p(x-.016,h+.07,1.082),.244,.249,brass,.98,9)
for i in range(3):
    m.block(.23,.14+i*.129,1.171,.69,.148,.242,col(stone,1-.093*i),.021,.29*i-.19,chip=.03)
fragments(ash,11)
m.build()

# Forest. A twisting trunk rises from two buttress roots on the wall itself.
m=Module("Elder")
for i in range(8):
    a=i*tau/8
    x=cos(a);z=sin(a)
    line([(.715*x,.043,.924+.525*max(0.,z)),(.42*x,.328,.94+.38*z),(.145*x,.963,.87+.229*z),
          (.062*x-.116,1.43,.762+.192*z),(.155*x+.093,2.15,.721+.228*z)],
         [.027,.12,.137,.108,.054],col(bark,rng.uniform(.77,1.49)),6)
def frond(origin,azimuth,length,c,spread=1.):
    dir=p(cos(azimuth),rng.uniform(-.59,.39),sin(azimuth))
    side=p(-sin(azimuth),0.,cos(azimuth))
    tip=origin+dir*length
    m.rib(origin,tip,.009,.008,col(bark,1.27),.21,4)
    for j in range(3):
        t=.18+j*.316
        for u in [-1,1]:
            start=origin.lerp(tip,t)
            d=length*(.62-.27*t)*spread
            end=start+(dir*.78+side*(.79*u))*d+p(0,rng.uniform(-.074,.068),0.)
            width=(dir*.79-side*.66*u)*d*.301
            fold=start.lerp(end,.48)+p(0.,.021,0.)
            leaf=col(c,rng.uniform(.67,1.25))
            m.face([start,fold-width,end,fold+p(.0,.025,.019)],leaf,[.49,.92,1.16,.88])
            m.face([start,fold+p(.0,.025,.019),end,fold+width],col(leaf,.88),[.54,.86,1.,.8])
for i in range(9):
    a=2.4*i
    h=1.26+.083*i
    x=.719*cos(a);z=.692+.656*sin(a)
    end=(x,h+.359,z)
    node=(.51*x,h,.5*z+.39)
    line([(0.,h-.38,.767),node,end],[.16,.077,.031],col(bark,rng.uniform(.93,1.37)))
    pal=[(.254,.53,.301),(.412,.59,.167),(.08,.39,.266),(.096,.461,.316),(.475,.678,.224)]
    for j in range(3):
        t=2.4*j+a
        hue=rng.choice(pal)
        top=p(*end)+p(.252*cos(t),j*.095-.094,.197*sin(t))
        m.rib(p(*node),top,.036,.036,bark,.34,5)
        for v in range(4):
            ta=t+v*1.593+rng.uniform(-.31,.31)
            frond(top,ta,rng.uniform(.254,.386),hue)
    if i%2==0:
        origin=p(*end)
        for j in range(7):
            dest=origin+p(.035*sin(j),-.113,.043*cos(j))
            m.rib(origin,dest,.008,.008,bay,.98,3)
            for u in [-1.,1.]:
                point=dest+p(.1*u,-.06,.077)
                m.face([origin,dest+p(.043*u,-.041,.017),point,dest+p(.09*u,.016,.064)],col(bay,1.38),[.69,.94,1.27,1.])
            if j==6:hull(dest.x,dest.z-.073,-dest.y,.038,.106,.038,(.51,.976,.841),5,3)
            origin=dest
for i in range(4):
    x=rng.uniform(-.731,.733)
    y=rng.uniform(.15,1.1)
    z=1.07
    for j in range(3):
        q=x+.069*j
        hull(q,y+.081*j,z,.133-j*.018,.044,.191,coral if j%2 else gold,7,3)
fronds(.495,.03,1.11,.67)
fronds(-.565,.04,1.19,.51)
m.build()

m=Module("IvyVeil")
for i in range(6):
    x=-.69+i*.278
    h=rng.uniform(.46,1.48)
    curve=[(x+sin(t*5.67+i)*.06,1.995-t*h,.917+.186*cos(1.32*t)) for t in [j/6 for j in range(7)]]
    line(curve,[.018,.02,.016,.015,.014,.011,.005],moss,4)
    for j in range(9):
        t=j*.114;r=.126+.023*sin(j)
        a=(x+sin(t*5.67+i)*.061,1.945-t*h,.912+.18*cos(1.32*t))
        petal(a,(a[0]+(-1)**j*r,a[1]-r*.79,a[2]+r*.79),.072,rng.choice([moss,bay,(.38,.811,.293)]),.02)
    if i%2==0:
        q=curve[-1]
        hull(q[0],q[1]-.086,q[2],.045,.117,.057,(.43,1.,.70),6,4)
m.build()

m=Module("Orchid")
fronds(.0,.0,.0,.54)
for j in range(4):
    a=j*2.399
    x=.18*cos(a); z=.18*sin(a);h=.33+.12*cos(j*5.1)
    m.rib(p(x*.5,.006,z*.5),p(x,h,z),.009,.011,bay,.57)
    for k in range(5):
        t=k*1.2566
        petal((x,h,z),(x+.122*cos(t),h+.058,z+.122*sin(t)),.051,(.45,.979,.921),.013,-.015)
    hull(x,h+.053,z,.031,.048,.033,hot,5,3)
m.build()

m=Module("Undergrowth")
for i in range(3):fronds((i-1)*.373,.0,.0,.399+.135*i,8)
m.build()


# Basalt smelter with hot channels under an actual wrought cage.
m=Module('Kiln')
for i in [-1,1]:
    x=.647*i
    for k in range(5):
        u=.211+k*.37
        m.block(x,u,1.012,.316,.345,.326,col(coal,.8+.18*(k%2)),.032,chip=.019)
        if k in [1,3]:
            m.block(x,u-.157,1.019,.378,.073,.369,bronze,.018)
            m.gem(x,u-.155,1.215,.056,.071,gold)
    line([(.75*i,.12,1.119),(.55*i,.33,1.2),(.555*i,.866,1.18)],[.08,.08,.063],iron)
m.block(0,.851,.957,1.014,1.47,.109,black)
for j in range(9):
    x=(j-4)*.097
    m.block(x,.614,1.024,.11,.788,.078,coral)
    low=.441+.186*sin(j*2.5)
    m.gem(x,.544,1.061,.078,low,hot)
disk(0,.965,1.025,.443,.048,coral,16)
disk(0,.966,1.045,.337,.038,hot,16)
for i in range(9):
    a=(i+.5)*pi/9
    u=lambda t,r,d:p(cos(t)*r,.956+sin(t)*r,d)
    a0=a-.151;a1=a+.151
    for r0,r1,z,clr in [(.38,.593,1.15,col(ash,1. if i%2 else .75)),(.409,.435,1.166,bronze)]:
        m.face([u(a0,r0,z),u(a0,r1,z),u(a1,r1,z),u(a1,r0,z)],clr)
    m.face([u(a0,.38,1.15),u(a1,.38,1.15),u(a1,.38,1.022),u(a0,.38,1.022)],coal)
for j in range(-3,4):
    x=.114*j
    m.rib(p(x,.265,1.133),p(x,.979+sqrt(.15-x*x),1.133),.024,.028,black,1)
for h in [.369,.927]:
    m.block(0,h,1.165,.99,.065,.063,iron)
for y in [.141,.197,.248]:
    m.block(0,y,1.131,1.132,.076,.38,ash if y!=.197 else bronze)
for j in range(22):
    hull(rng.uniform(-.51,.51),.28+rng.random()*.054,rng.uniform(1.16,1.372),.091,.072,.063,rng.choice([hot,coal,coral]),5,3,rough=.34)
crest(0,1.486,1.22,.18,brass)
m.build()

m=Module("Fault")
for j in range(10):
    x=(j-4.5)*.166
    h=rng.uniform(.495,2.196)
    r=.185+rng.uniform(-.022,.031)
    d=.823+.043*(j%2)
    m.rib(p(x,.0,d),p(x+.047*cos(j),h,d),r,r,col(ash,.69+.3*sin(j)),.72,6)
    m.rib(p(x,.11,d+.18),p(x-.032,.753*h,d+.142),.011,.014,coral,.19,4)
for k in range(5):
    x=(k-2)*.147
    h=rng.uniform(.697,1.32)
    m.block(x,1.311,1.078,.174,1.06,.089,coral,.02)
    m.block(x,h*.5+.069,1.105,.149,h,.065,hot,.018)
for t in [-1.,1.]:
    m.block(.424*t,.958,1.113,.129,1.831,.192,coal,.026)
    m.block(.407*t,.744,1.251,.079,1.37,.229,bronze)
    m.block(.257*t,.161,1.343,.71,.171,.119,slate)
m.block(.0,.14,1.187,.899,.065,.314,coral)
m.block(.0,1.764,1.101,1.22,.224,.267,ash)
fragments(coal)
m.build()

m=Module("Cinders")
for i in range(25):
    h=rng.uniform(.049,.185)
    hull(rng.uniform(-.531,.531),h*.39,rng.uniform(-.17,.17),h,h*.77,h*.91,rng.choice([coal,slate,coral,coal,ash]),5,3,rough=.32)
m.build()

# Crypt. Layered burial vault, bronze funerary mask, sealed sarcophagus.
def skull(x,h,d,s):
    hull(x,h,d,s*.77,s*.826,.735*s,bone,8,5)
    m.block(x,h-s*.622,d+s*.265,.87*s,.72*s,.718*s,bone,s*.107)
    for side in [-1.,1.]:
        hull(x+side*s*.344,h-.133*s,d+.622*s,.244*s,.243*s,.159*s,black,6,3)
        hull(x+side*s*.35,h-.143*s,d+.747*s,.066*s,.071*s,.054*s,pool,5,3)
    m.gem(x,h-.463*s,d+.774*s,.1*s,.171*s,black,.004)
    for j in range(3):
        m.rib(p(x+s*.186*(j-1),h-.87*s,d+s*.63),p(x+s*.19*(j-1),h-.65*s,d+s*.63),s*.021,s*.024,iron,.48,4)
m=Module("Reliquary")
for i in [-1,1]:
    for j in range(5):
        m.block(.692*i,.196+.361*j,1.045,.312,.334,.284,col(ash,.711+.31*(j%2)),chip=.022)
    m.block(.504*i,.811,1.131,.112,1.297,.232,stone,.015)
    m.rib(p(.503*i,.134,1.265),p(.504*i,1.553,1.265),.029,.03,bronze,1.,5)
m.block(0,.911,.972,1.057,1.703,.113,black)
wheel(0,1.18,1.242,.498,.053,.165,slate,18,0.,pi)
wheel(0,1.18,1.262,.481,.013,.071,brass,18,0.,pi)
wheel(0,1.188,1.091,.387,.016,.06,mauve)
skull(0,1.211,1.226,.319)
for y in [.082,.426,.745]:
    m.block(.0,y,1.16,1.03,.086,.295,ash)
for i in [-1,0,1]:
    skull(i*.288,.607,1.183,.126)
    skull((i+.04)*.289,.277,1.18,.114)
for j in [-1,1]:
    m.gem(.448*j,1.54,1.259,.064,.19,(.267,.88,.902))
fragments(ash)
m.build()

m=Module("Bier")
plinth(1.111,1.,[(1.656,.109,.516,slate),(1.488,.061,.464,brass),(1.382,.376,.446,ash),(1.604,.081,.539,slate),(1.68,.11,.566,stone)])
for j in range(7):
    m.block((j-3)*.20,.356,1.347,.134,.302,.047,deep)
    if j%2==1:m.gem((j-3)*.2,.352,1.39,.047,.095,brass)
hull(-.506,.822,1.11,.147,.116,.141,ivory,9,4)
m.rib(p(-.411,.804,1.11),p(.686,.78,1.11),.163,.15,bone,.42,9)
for i in [-1,1]:
    line([(-.373,.82,1.231),(-.147,.863,1.235),(.136,.94,1.105)],[.072,.048,.037],stone)
m.block(0.,1.656,1.05,1.612,.272,.209,slate)
for i in [-1,1]:
    wheel(.551*i,1.637,1.214,.106,.024,.051,gold,12)
    for q in range(3):
        x=.567*i+.09*q*i
        m.rib(p(x,.726,1.179),p(x,.912+.109*q,1.179),.033,.033,ivory,1)
        hull(x,.978+.109*q,1.179,.032,.079,.041,(.31,.69,1.),5,3)
m.build()

m=Module("Revenant")
hull(0.,.22,0.,.117,.159,.121,(.383,.728,1.),8,4)
hull(0.,.202,.067,.085,.117,.08,shade,8,4)
for sign in [-1.,1.]:
    hull(.034*sign,.22,.143,.017,.026,.016,foam,5,3)
for j in range(11):
    t=j*tau/11
    def point(i,k):
        a=t+i*tau/11
        r=[.177,.125,.266][k]
        return p(cos(a)*r+.075*k,[.122,-.115,-.424+.102*cos(5*a)][k],sin(a)*r)
    for k in [0,1]:
        m.face([point(0,k),point(1,k),point(1,k+1),point(0,k+1)],(.37,.756,.991),[1.,1.,.25,.25])
m.build()


# Cistern with a sculpted fish and fluted limestone, water stops at the lip.
m=Module("Fountain")
for i in [-1,1]:
    m.rib(p(.681*i,.142,1.048),p(.681*i,1.777,1.048),.137,.137,ivory,.86,9)
    for h in [.149,.33,1.63,1.791]:
        m.rib(p(.681*i,h-.048,1.048),p(.681*i,h+.045,1.048),.17,.167,brass,.88,9)
wheel(0,1.083,1.052,.598,.069,.099,ivory,22,0.,pi)
wheel(0,1.083,1.066,.583,.01,.041,gold,22,0.,pi)
disk(0,1.157,1.051,.467,.09,(.123,.363,.451),24)
for j in range(19):
    t=j/19*tau
    m.rib(p(.32*cos(t),1.153+.32*sin(t),1.035),p(.463*cos(t),1.153+.463*sin(t),1.057),.013,.017,brass,.28)
hull(0,1.32,1.18,.302,.267,.239,ivory,10,5)
for i in [-1.,1.]:
    hull(.196*i,1.375,1.334,.085,.093,.077,brass)
    hull(.199*i,1.384,1.401,.03,.048,.036,pool)
    for q in range(5):
        a=p(.183*i,1.419-q*.07,1.259)
        b=p((.291+q*.031)*i,1.721-.154*q,1.083)
        m.face([a,b,p(b.x, b.z-.128,1.126),p(.272*i,1.241,1.283)],[stone,ivory][q%2])
disk(0,1.208,1.403,.151,.137,bronze,12)
wheel(.0,1.208,1.433,.121,.032,.046,gold,12)
disk(0.,1.208,1.425,.102,.019,black,12)
plinth(1.195,1.,[(1.431,.111,.479,ash),(1.489,.047,.548,brass),(1.322,.22,.486,stone)])
m.block(0.,.354,1.49,1.392,.117,.091,ivory)
for s in [-1.,1.]:m.block(s*.646,.384,1.241,.094,.15,.488,ivory)
for j in [-2,-1,0,1,2]:m.gem(.25*j,.274,1.517,.114,.078,(.145,.72,.71))
m.build()

m=Module("Jet")
for i in range(8):
    x=(i-3.5)*.019
    line([(x,1.208,1.428),(x,1.159,1.486),(x,.913,1.487),(x*.869,.621,1.429),(x*1.30,.393,1.415)],
         [.018,.016,.017,.014,.017],[pool,foam,(.139,.776,.867)][i%3],4)
m.block(.0,.394,1.214,1.218,.022,.433,pool,.003)
for j in range(13):
    s=rng.uniform(.024,.054)
    hull(rng.uniform(-.201,.193),.417+rng.random()*.067,1.38+rng.random()*.071,s,s*1.19,s,foam,5,3)
m.build()

m=Module("Aqueduct")
for i in [-1.,1.]:
    m.block(.776*i,.786,.94,.196,1.471,.18,stone)
    m.block(.773*i,1.535,.982,.225,.092,.21,brass)
m.block(0,.817,.933,1.285,1.425,.072,(.061,.221,.28))
for j in range(4):
    x=(j-1.5)*.357
    for h in [.175,.338,1.172]:
        m.block(x,h,.979,.326,.059,.104,ivory)
    wheel(x,1.217,1.015,.159,.028,.079,ivory,11,.0,pi)
    for j in [-1,1]:
        m.rib(p(x+j*.121,.305,.99),p(x+j*.121,1.237,.99),.046,.041,stone,.59,7)
m.block(0,1.511,.95,1.448,.206,.139,stone)
for j in range(13):
    x=(j-6)*.103
    m.gem(x,1.505,1.029,.048,.071,[brass,pool][j%2])
m.block(0,.083,1.112,1.694,.156,.424,ivory)
m.build()
m=Module("Curtain")
for i in range(18):
    x=(i-8.5)*.061
    hue=[(.147,.646,.776),(.427,.785,.822),(.141,.59,.736),(.194,.759,.883)][i%4]
    a=(x,.142,1.274);b=(x,1.339,1.078)
    for j in range(6):
        def coord(ind,dir):
            t=ind/6
            return p(x+.033*dir,1.338-t*1.173,1.076+.167*t*t+.023*sin(i))
        m.face([coord(j,-1),coord(j+1,-1),coord(j+1,1),coord(j,1)],hue)
    hull(x,.159,1.221,.086,.052+rng.uniform(.0,.054),.075,foam,5,3)
m.build()
m=Module("Spindrift")
for i in range(33):
    x=rng.uniform(-.526,.526)
    y=rng.uniform(0,.41)
    z=1.31+rng.uniform(-.012,.106)
    r=rng.uniform(.007,.022)
    hull(x,y+.125,z,r,r*1.487,r,foam,4,2)
m.build()
m=Module("Lotus")
for j in range(6):
    x=(j-2.5)*.215
    d=rng.uniform(-.15,.135)
    hull(x,.04,d,.155,.031,.152,bay,8,3)
    if j%2==0:
        for b in range(10):
            t=b*2.4
            petal((x,.064,d),(x+.123*cos(t),.117+.105*(b%2),d+.123*sin(t)),.045,(.986,.575,.652),.0,-.016)
        hull(x,.11,d,.051,.038,.053,hot)
m.build()

# Astronomical lock, counter-rotating gears pivot around local +Z in Godot.
def clockwork(r,count):
    wheel(0.,0.,0.,r*.806,.094*r,.041,gold,count*2)
    wheel(0.,0.,.013,r*.712,.013*r,.051,bronze,count*2)
    for k in range(count):
        t=k*tau/count
        def pt(t,a,z):return p(cos(t)*r*a,sin(t)*r*a,z)
        d=.264*tau/count
        m.face([pt(t-d,.803,.0),pt(t-d*.65,1.,.0),pt(t+d*.65,1.,.0),pt(t+d,.803,.0)],gold)
        for i in [-1,1]:
            m.face([pt(t+d*i,.844,.0),pt(t+d*i*.65,1.,.0),pt(t+d*i*.65,1.,-.06),pt(t+d*i,.844,-.06)],bronze)
        if k%3==0:
            m.rib(pt(t,.104,-.025),pt(t,.82,-.025),.055*r,.059*r,brass,.72)
            hull(r*.815*cos(t),r*.815*sin(t),.016,.033*r,.038*r,.031*r,ivory,5,3)
    disk(0.,0.,.031,r*.18,.09,brass,14)
    wheel(0.,0.,.041,r*.146,.025*r,.026,gilt,14)
    m.gem(0.,0.,.042,r*.098,r*.115,(1.,.28,.117))
m=Module("GreatWheel");clockwork(.589,24);m.build()
m=Module("MinuteWheel");clockwork(.272,15);m.build()
m=Module("Treasury")
m.block(0.,.94,.934,1.565,1.706,.112,(.193,.084,.101))
for i in [-1.,1.]:
    for j in [-1.,1.]:
        m.block(.752*i,.93,.985,.049,1.752,.142,brass)
        m.block(.0,.94+.81*j,1.012,1.46,.065,.146,gold)
        m.gem(.662*i,.938+.68*j,1.049,.056,.137,gilt)
    m.rib(p(i*.5,.288,1.01),p(-i*.476,1.633,1.01),.044,.035,bronze,1.)
wheel(0.,1.,1.056,.673,.038,.077,gold,38)
wheel(0.,1.,1.057,.615,.009,.067,gilt,36)
for j in range(16):
    a=j*tau/16
    m.rib(p(.35*cos(a),1.+.35*sin(a),1.048),p(.646*cos(a),1.+.646*sin(a),1.036),.013,.013,gold,.35,4)
for i in [-1.,1.]:
    m.block(.803*i,.926,1.01,.129,1.735,.174,slate)
    m.rib(p(.807*i,.144,1.111),p(.807*i,1.672,1.111),.047,.053,brass,.92)
m.build()
m=Module("Coffer")
for i in [-1.,1.]:
    m.block(i*.544,.855,1.,.075,1.486,.16,brass)
for j in range(9):
    x=(j-4)*.113
    m.block(x,1.16,.984,.097,1.236-.037*abs(j-4),.098,col(silk,1.33 if j%2 else .94))
crest(0,1.253,1.085,.345,gilt)
plinth(1.169,1.,[(1.36,.153,.37,slate),(1.27,.052,.383,gold),(1.145,.364,.376,bronze),(1.29,.095,.45,brass)])
for i in [-1.,1.]:
    m.block(i*.439,.376,1.36,.061,.463,.073,brass)
m.gem(0.,.386,1.377,.152,.163,gold)
m.gem(0.,.386,1.398,.087,.093,(.82,.126,.067))
for j in range(50):
    x=rng.uniform(-.56,.56)
    z=rng.uniform(1.01,1.322)
    h=.712-.143*abs(x)+rng.random()*.1
    m.rib(p(x,h-.094,z),p(x+.019,h,z+.016),.052,.055,rng.choice([gold,gilt,brass]),1.,7)
m.build()

m=Module("GiltEdge")
for z in [.705,.819]:
    m.block(0,.011,z,1.8,.014,.026,brass,.003)
for i in range(7):
    x=(i-3)*.25
    m.face([p(x-.096,.025,.756),p(x,.025,.813),p(x+.096,.025,.756),p(x,.025,.712)],gilt)
m.build()

# A small dove. Its wing tips are articulated in the material shader, while
# game code moves the torso along a ballistic climb away from the player.
m=Module("Finch")
hull(.0,.0,.0,.054,.063,.116,ivory,7,4)
hull(.0,.047,.084,.051,.046,.057,ivory,7,4)
m.rib(p(.0,.052,.119),p(.0,.036,.178),.023,.017,gold,.04)
for i in [-1.,1.]:
    for j in range(5):
        m.face([p(.024*i,.028,.074-j*.029),p(i*.179,.054,.049-j*.024),p((.341-.02*j)*i,.034,.033-j*.045),p(.163*i,.073,-.105),p(.038*i,.035,-.038)],col(ivory,1-j*.078))
    m.face([p(.026*i,.02,-.04),p(.096*i,.006,-.181),p(.0,-.017,-.153)],edge)
m.build()

# Worn, low material groups at the seams of four contiguous walkable tiles.
# They stop well short of the centre of any tile. Their largest dimension
# can extend along a grout line. They never identify a gameplay entity.
def strip(chain,width,c,h=.013):
    xs=[p(x,h,z) for x,z in chain]
    last=None
    for i,pt in enumerate(xs):
        u=xs[min(i+1,len(xs)-1)]-xs[max(i-1,0)]
        side=Vector((-u.y,u.x,.0)).normalized()*width*(.61+.39*sin(pi*(i+.21)/(len(xs)-.5)))
        if last is not None:m.face([last[0],last[1],pt+side,pt-side],c,[.68,.78,1.08,.93])
        last=(pt-side,pt+side)
def arcband(x,z,r,start,extent,w,c,h=.014):
    n=round(8+abs(extent)*5)
    strip([(x+r*cos(start+extent*i/n),z+r*sin(start+extent*i/n)) for i in range(n+1)],w,c,h)
def flake(x,z,h,r,c,tilt=.0):
    t=rng.uniform(0,tau)
    o=p(x,h,z)
    outer=[]
    for i in range(6):
        a=t+tau*i/6;d=r*rng.uniform(.7,1.18)
        outer.append(o+p(cos(a)*d,tilt*d*sin(a),sin(a)*d*.81))
    for i in range(6):
        m.face([outer[i],outer[(i+1)%6],o+p(.0,r*.24,.0)],col(c,rng.uniform(.66,1.13)),[.69,.81,1.])
m=Module('Quill')
# A procession of lost mosaic feathers, with broken gold borders.
for j in range(4):
    t=.33*j-.34
    x=.31*j-.53;z=.051*j-.052
    c=ivory if j%2 else brass
    def pin(a,b):return(x+sin(t)*a+cos(t)*b,z+cos(t)*a-sin(t)*b)
    strip([pin(-.59,.0),pin(-.13,.0),pin(.19,.034),pin(.59,.132)],.017,col(c,.86))
    for s in [-1,1]:
        for k in range(6):
            if rng.random()<.21:continue
            start=-.328+.117*k
            d=.132*(1.-.055*k)*s
            pt=.017*k
            poly=[pin(start,pt),pin(start+.088,pt),pin(start+.279,pt+d*.812),pin(start+.17,pt+d)]
            m.face([p(a,.012+.002*j,b) for a,b in poly],c,[.53,.91,.78,.61])
for i in range(11):
    flake(rng.uniform(-.79,.89),rng.uniform(-.31,.34),.016,rng.uniform(.025,.063),stone)
m.build()
m=Module('RootGarden')
# Daisies growing through a fissure and threadlike lateral roots.
for i in range(3):
    pts=[]
    for k in range(7):
        t=k/6
        x=t*1.762-.881
        z=.127*sin(t*5.62+i*.463)+.138*(i-1)+.04*sin(16.*t+i)
        pts.append((x,.017+.037*sin(t*pi),z))
    line(pts,[.011,.039,.048,.066,.062,.032,.012],col(bark,1.19+.13*i),5)
    for j in range(4):
        a=pts[j+1]
        line([a,(a[0]+.116,.016,a[2]-.116),(a[0]+.205,.009,a[2]-.288)],[.027,.018,.003],bark,4)
for i in range(11):
    x=rng.uniform(-.73,.73);z=.16*sin(x*3)+rng.uniform(-.176,.19)
    fronds(x,.009,z,rng.uniform(.119,.317),7)
    if i%3==0:
        h=rng.uniform(.128,.244)
        m.rib(p(x,.015,z),p(x+.054,h,z),.009,.008,bay,.62,3)
        for j in range(5):
            a=tau*j/5
            petal((x+.054,h,z),(x+.054+.066*cos(a),h+.039,z+.073*sin(a)),.027,foam,.008)
        hull(x+.054,h+.043,z,.022,.031,.017,gold,5,3)
m.build()
m=Module('ForgeLink')
# A torn, scorched chain, still riveted to the stone.
for k in range(8):
    x=-.614+.173*k
    z=sin(k*.687)*.166
    tilt=1. if k%2 else .62
    for j in range(8):
        def link_corner(j):
            a=(j+.437)*pi*.25
            return p(x+.13*cos(a),.057+.046*(1.-tilt)*sin(a),z+.094*tilt*sin(a)+.038*cos(a)*cos(k*.687))
        m.rib(link_corner(j),link_corner(j+1),.026,.025,bronze if k%3==0 else iron,.995,4)
for i in range(18):
    flake(rng.uniform(-.81,.84),rng.uniform(-.386,.286),.012,rng.uniform(.021,.079),rng.choice([slate,iron,ash,coal]),.239)
m.build()
m=Module('Everlast')
# A small sheaf of purple flowers resting in a shattered marble border.
for j in range(3):
    arcband(-.147,.091,.361+j*.061,-.248,3.13,.013,brass if j==1 else stone,.014)
for j in range(16):
    t=j*.174
    flake(.581*cos(t)-.16,.472*sin(t),.026,.072,ash,.197)
for i in range(7):
    a=i*.32-1.
    pt=(.432*cos(a)+.281,.058,.312*sin(a)+.057)
    line([(-.32,.041,-.27),(.051,.044,-.171),pt],[.009,.008,.004],bay,4)
    for k in range(3):
        x,h,z=pt
        hull(x-.071*k,h+.027*(k%2),z,.059,.049,.038,col(mauve,rng.uniform(1.,1.36)),5,3)
m.build()
m=Module('RiverInlay')
# Two inlaid carp moving along the same current, no raised water tile.
for j in range(2):
    s=1-2*j
    def fish(x,z,h=.017):
        return p((x+.277)*s,h,(z+.197)*s)
    for k in range(9):
        def spine(k,v):
            a=k/9
            d=.18*sin(a*pi)**.7*v
            return fish(a*1.105-.559,.08*sin(a*5)+d)
        for side in [-1,1]:
            m.face([spine(k,0.),spine(k,side),spine(k+1,side),spine(k+1,0.)],ivory if j else brass,[1.,.61,.77,1.])
    for r in [-1,1]:
        m.face([fish(-.49,.021),fish(-.759,.202*r),fish(-.718,.018*r)],brass)
        m.face([fish(.137,.103*r),fish(-.108,.256*r),fish(-.003,.117*r)],ivory)
    flake(.632*s,.253*s,.023,.032,deep)
for j in range(3):
    strip([(-.999+k*.136,.653-.051*j+.063*sin(k*.51)) for k in range(12)],.014,pool)
m.build()
m=Module('MeridianPlate')
for k in range(4):
    arcband(.117,.029,.341+.09*k,-.24+.33*k,3.57,.023,bronze if k%2 else brass)
for k in range(17):
    t=.098+k*.227
    h=.121 if k%4==0 else .059
    strip([(.117+.594*cos(t),.029+.594*sin(t)),(.117+(.594+h)*cos(t),.029+(.594+h)*sin(t))],.022,brass,.018)
for i in [-1,1]:
    strip([(-.88,.041*i),(.03,.041*i),(.847,.023*i)],.015,gold,.022)
    m.face([p(.713*i,.026,.0),p(.024*i,.026,-.084),p(-.089*i,.026,0),p(.024*i,.026,.084)],brass,[1.,.88,.89,.72])
m.build()

kitlist=sorted(bpy.context.scene.objects,key=lambda o:o.name)
for i,o in enumerate(kitlist):
    o.select_set(True)
    assert o.type=='MESH' and o.data.vertices and not o.data.validate()
inventory={o.name:sum(max(1,len(poly.vertices)-2) for poly in o.data.polygons) for o in kitlist}
print("MODULES",len(inventory),"triangles",sum(inventory.values()))
(base/"realms_inventory.json").write_text(json.dumps(inventory,indent=2),encoding='utf8')
# Space out the editable Blender showcase. Export translates every local origin back to 0.
for j,o in enumerate(kitlist):o.location=((j%5-2)*3.7,(j//5-2)*4.,0.)
bpy.ops.wm.save_as_mainfile(filepath=str(base/"Realms.blend"),relative_remap=True)
for o in kitlist:o.location=(0.,0.,0.)
bpy.ops.export_scene.gltf(filepath=str(out/"realms.glb"),export_format="GLB",export_yup=True,export_materials='EXPORT',export_vertex_color='ACTIVE',export_normals=True,export_texcoords=False)
