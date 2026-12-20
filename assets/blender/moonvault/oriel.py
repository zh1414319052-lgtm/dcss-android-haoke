"""Blender workshop additions for the vault kit. Dimensions are in Godot
units. All faces have authored gradients and use one pigment attribute.
Imported by carve.py after the base modules have been built."""
rng=Random(214)
obsidian=(.083,.119,.186)
turquoise=(.078,.734,.812)
coral=(.885,.223,.097)
lapis=(.12,.283,.735)
ivory=(.90,.84,.65)
weathered=(.411,.564,.546)
rose=(.706,.192,.355)
pearl=(.824,.92,1.)

def disc(m,x,y,z,r,c,n=40):
    m.face([p(x+r*cos(i*tau/n),y+r*sin(i*tau/n),z) for i in range(n)],c)

# Studded eight-flower rose window. The sapphire, amber and jade plates are
# inset behind projecting bronze cames and individual cusps, not a flat decal.
m=Module("Oculus")
cy=1.03
disc(m,0,cy,.919,.752,obsidian)
for r,t,d,c in [(.738,.034,.93,stone),(.693,.024,.973,brass),(.648,.012,.981,gilt),(.394,.014,.982,brass),(.198,.015,.988,brass),(.11,.012,1.01,gilt)]:
    m.arc(0,cy,r,t,c,56,vert=True,depth=d)
def V(a,r,s=0,z=.947):
    return p(cos(a)*r-sin(a)*s,cy+sin(a)*r+cos(a)*s,z)
for i in range(8):
    a=i*pi/4
    f=a+pi/8
    for sign,c in [(-1,turquoise),(1,(.23,.57,.99))]:
        m.face([V(a,.123), V(a,.346,.108*sign), V(a,.59,.048*sign), V(a,.622), V(a,.34,0,.964)],c,[1.2,.94,.77,.6,1.1])
        m.face([V(f,.201),V(f,.316,.054*sign),V(f,.377),V(f,.323,0,.984)],coral,[.53,1.,.95,1.12])
        m.face([V(f,.415),V(f,.591,sign*.125),V(f,.639),V(f,.548,0,.963)],lapis if i%2==0 else rose,[1.,.56,.73,1.05])
        m.rib(V(a,.191,0,1.005),V(a,.349,.115*sign,.997),.009,.011,brass,n=4)
        m.rib(V(a,.349,.115*sign,.997),V(a,.634,0,.995),.01,.011,brass,n=4)
    m.face([V(a,.132),V(a,.241,-.025),V(a,.333),V(a,.241,.025)],ivory)
    m.gem(.678*cos(f),cy+.678*sin(f),1.,.038,.046,gilt)
    for j in range(3):
        m.gem(.73*cos(a+j*.16),cy+.73*sin(a+j*.16),.98,.017,.017,ivory)
disc(m,0,cy,.976,.101,ivory,14)
m.gem(0,cy,1.02,.06,.091,turquoise,.045)
for x in [-.64,.64]:
    m.block(x,.326,.985,.092,.51,.14,blue)
    m.block(x,.49,.985,.149,.11,.19,brass)
m.block(0,.146,.974,1.514,.142,.204,blue,.027)
m.block(0,.218,.989,1.609,.05,.246,brass,.018)
m.build()

def candle(m,x,d,h,r,base=0.):
    # fluted beeswax, cup, drip, and a two-colour flame
    m.rib(p(x,base,d),p(x,base+.046,d),r*1.52,r*1.52,brass,1.23,n=7)
    m.rib(p(x,base+.034,d),p(x,base+h,d),r,r,ivory,.88,n=8)
    m.rib(p(x+r*.59,base+h*.57,d+r*.69),p(x+r*.59,base+h,d+r*.69),r*.105,r*.11,ivory,1.7,n=4)
    m.rib(p(x,base+h,d),p(x,base+h+.04,d),.006,.006,obsidian,n=4)
    m.rib(p(x,base+h+.031,d),p(x+.016,base+h+.154,d),.036,.036,(1.,.833,.242),.063,n=5)
    m.gem(x,base+h+.062,d+.024,.017,.043,(1.,1.,.78),.009)

# Arcane book stacks form a completely different stretch of corridor.
m=Module("Scriptorium")
m.block(0,.909,.926,1.50,1.699,.089,obsidian,.021)
for x in [-.719,.719]:
    m.block(x,.907,1.012,.089,1.74,.25,iron,.022)
    for h in [.149,1.558,1.769]:m.block(x,h,1.025,.14,.067,.245,brass,.012)
for h in [.119,.546,.941,1.356,1.719]:
    m.block(0,h,1.027,1.51,.066,.261,iron)
    m.block(0,h+.012,1.16,1.45,.012,.013,brass,.005)
leather=[(.19,.25,.28),(.397,.206,.126),(.651,.3,.198),(.416,.176,.23),(.168,.413,.38),(.21,.299,.53)]
for row,bot in enumerate([.161,.589,.989,1.398]):
    x=-.628
    while x<.5:
        w=rng.uniform(.045,.127)
        h=rng.uniform(.185,.292) if row!=3 else rng.uniform(.135,.241)
        d=rng.uniform(1.084,1.12)
        tone=rng.choice(leather)
        if x>.226 and row==2:break
        m.block(x+w*.48,bot+h*.5,d,w-.008,h,.115,tone,.012)
        for r in [.162,.79]:
            if rng.random()>.22:
                m.face([p(x+.01,bot+h*r,d+.059),p(x+w-.012,bot+h*r,d+.059),p(x+w-.012,bot+h*r+.019,d+.059),p(x+.01,bot+h*r+.019,d+.059)],col(gilt,rng.uniform(.56,1)))
        x+=w
for i in range(3):
    m.block(.444,1.028+i*.072,1.061,.32,.066,.179,rng.choice(leather),.012,angle=rng.uniform(-.13,.13))
    m.block(.442,1.028+i*.072,1.154,.296,.043,.02,ivory,.007)
m.block(0,1.794,.982,1.535,.083,.292,blue)
m.build()

# The reliquary is a carved, hooded guardian with gilded pinions and a sword.
m=Module("Vigil")
m.block(0,.341,.968,1.14,.49,.212,blue,.031)
for y,w,h,d,c in [(.093,1.411,.136,.405,stone),(.22,1.273,.107,.357,weathered),(.298,1.184,.034,.33,brass),(.527,1.30,.107,.413,stone),(.615,1.42,.067,.503,brass)]:
    m.block(0,y,1.05,w,h,d,c,.025)
for x in [-.416,.416]:m.gem(x,.409,1.104,.085,.113,brass)
m.arc(0,1.791,.439,.029,brass,34,vert=True,depth=1.019)
m.arc(0,1.791,.391,.012,gilt,34,vert=True,depth=1.028)
for j in range(17):
    a=pi*j/16
    m.rib(p(.446*cos(a),1.791+.446*sin(a),1.018),p((.53+.06*(j%2))*cos(a),1.791+(.53+.06*(j%2))*sin(a),1.016),.023,.017,gilt,.07,n=4)
# scalloped scapular, shoulders and faceted cowl
m.rib(p(0,.639,1.086),p(0,1.551,1.076),.27,.194,weathered,.681,n=9)
m.rib(p(0,1.324,1.09),p(0,1.565,1.09),.176,.142,blue,1.36,n=8)
m.rib(p(0,1.581,1.063),p(0,1.904,1.137),.17,.177,stone,.59,n=8)
m.rib(p(0,1.904,1.137),p(0,2.01,1.073),.115,.12,weathered,.115,n=7)
m.gem(0,1.753,1.256,.106,.143,obsidian,.041)
m.gem(0,1.726,1.303,.037,.087,brass,.029)
for s in (-1,1):
    for i in range(7):
        end=p(s*(.717-.008*(i-3)**2),2.283-i*.136,.988)
        mid=p(s*(.411+.032*i),1.805-i*.094,1.095)
        start=p(s*.167,1.38-i*.089,1.114)
        m.rib(start,mid,.085,.043,col(weathered,1.-i*.052),1.18,n=5)
        m.rib(mid,end,.096,.045,col(ivory,1.-i*.057),.025,n=5)
        m.rib(mid+p(0,0,.055),end,.014,.012,brass,.15,n=4)
    m.rib(p(s*.066,1.267,1.415),p(s*.299,1.397,1.205),.087,.092,weathered,1.26,n=7)
    m.rib(p(s*.299,1.397,1.205),p(s*.216,1.588,1.11),.112,.11,blue,1.04,n=7)
    m.rib(p(s*.171,1.575,1.10),p(s*.371,1.486,1.105),.111,.162,brass,.46,n=6)
    for j in range(3):
        m.rib(p(s*(.063+j*.088),.64,1.271-.026*j),p(s*(.039+j*.06),1.248,1.241),.036,.034,stone,.64,n=4)
    m.rib(p(s*.12,1.852,1.214),p(s*.104,1.619,1.25),.022,.017,gilt,.61,n=4)
m.rib(p(0,1.36,1.407),p(0,.624,1.409),.036,.029,gilt,.17,n=4)
m.rib(p(-.136,1.198,1.411),p(.136,1.198,1.411),.022,.027,gilt,n=5)
m.gem(0,1.36,1.447,.048,.061,frost)
m.build()

m=Module("Votive")
for x,z,h,r in [(-.259,0,.201,.048),(-.098,.082,.274,.047),(.146,-.032,.393,.064),(.161,.089,.119,.055),(.299,.154,.176,.039)]:
    candle(m,x,z,h,r)
m.build()

# Moss, glowing caps and tiny stars form a second, cool botanical accent.
m=Module("Glowcap")
for x,z,h,r in [(-.36,-.051,.28,.144),(-.162,.032,.497,.193),(.081,-.061,.722,.274),(.334,.029,.307,.157),(-.064,.22,.172,.124),(.222,.267,.108,.078),(-.322,.246,.164,.094)]:
    skew=rng.uniform(-.089,.089)
    m.rib(p(x,-.04,z),p(x+skew,h,z),.136*r,.161*r,(.132,.59,.614),.63,n=5)
    x+=skew
    def cap(t,q,y):return p(x+r*q*cos(t),h+(y+.083*sin(t*3.))*r,z+r*q*sin(t))
    for j in range(9):
        a=j*tau/9;b=(j+1)*tau/9
        m.face([p(x,h-.169*r,z),cap(a,.981,-.09),cap(b,.981,-.09)],(.35,1.,.91))
        m.face([cap(a,1.,-.09),cap(b,1.,-.09),cap(b,.99,.16),cap(a,.99,.16)],frost,[1.18,1.27,.72,.6])
        m.face([cap(a,.99,.16),cap(b,.99,.16),cap(b,.54,.73),cap(a,.54,.73)],col(lapis,.8+.16*sin(j*4)),[.72,.76,1.,1.08])
        m.face([cap(a,.54,.73),cap(b,.54,.73),p(x,h+r*.81,z)],(.239,.753,.92))
    if r>.12:
        for j in range(9):
            a=tau*j/9
            m.gem(x+r*.86*sin(a),h+r*.38,z+r*.81*cos(a),.014,.015,ivory,.009)
m.build()

m=Module("Marigolds")
for j in range(14):
    x=rng.uniform(-.58,.58);z=rng.uniform(-.23,.23)
    scale=rng.uniform(.7,1.7)
    h=rng.uniform(.168,.477)
    m.rib(p(x*.86,-.01,z*.43),p(x,h,z),.008,.009,leaf,.62,n=4)
    for i in range(4):
        a=i*pi*.5+j
        tip=.146*scale
        u=p(cos(a),0,sin(a));v=p(-sin(a),0,cos(a))
        base=p(x*.88,0,z*.65)
        m.face([base,base+tip*(u*.66+p(0,.75,0)-v*.16),base+tip*(u+p(0,1.36,0)),base+tip*(u*.46+p(0,.91,0)+v*.17)],col(leaf,1.07+i*.103),[.35,.56,1.1,.83])
    for i in range(7):
        a=i*tau/7
        u=p(cos(a),0,sin(a));v=p(-sin(a),0,cos(a))
        mid=p(x,h,z)
        m.face([mid,mid+(u*.05+v*.023+p(0,.014,0))*scale,mid+(u*.07+p(0,.042,0))*scale,mid+(u*.05-v*.023+p(0,.014,0))*scale],(1.,.425,.045) if j%3 else (1.,.676,.084),[.42,1.,1.3,1.])
    m.gem(x,h+.015,z,.018*scale,.022*scale,(1.,.93,.23))
m.build()


# A votive sun in bloom. Sits astride four tiles, leaving their centers clear.
m=Module("Hearthrose")
for h,r,c in [(.025,.33,iron),(.049,.307,brass),(.081,.236,blue),(.136,.174,brass)]:
    m.rib(p(0,h-.036,0),p(0,h,0),r,r,c,.949,n=12)
m.arc(0,.052,.322,.013,gilt,24)
m.arc(0,.15,.179,.021,gilt,18)
for layer in range(2):
    for j in range(9):
        a=tau*(j+layer*.5)/9
        u=p(cos(a),0,sin(a))
        v=p(-sin(a),0,cos(a))
        def tip(d,h,w=0):
            return u*d*(1.-layer*.31)+p(0,h*(1.+layer*.25),0)+w*v
        A=tip(.09,.137)
        B=tip(.223,.175,.072)
        C=tip(.37,.267)
        D=tip(.223,.175,-.072)
        E=tip(.25,.141)
        for n,(x,y) in enumerate([(A,B),(B,C),(C,D),(D,A)]):
            m.face([x,y,E],(1.,.484,.068) if layer else col(brass,1.04),[1.27,1.1,.35+.16*(n%2)])
        m.rib(B,C,.012,.014,gilt,.23,n=3)
        m.rib(D,C,.012,.014,brass,.23,n=3)
        m.rib(tip(.246,.152),tip(.298,.202),.019,.016,frost,.63,n=4)
for a in range(5):
    x,z=cos(a*tau/5)*.106,sin(a*tau/5)*.106
    m.rib(p(x,.149,z),p(x*1.13,.347+.064*sin(a*5),z*1.06),.056,.055,(1.,.612,.134),.031,n=5)
m.rib(p(0,.128,0),p(0,.281,0),.081,.081,(1.,.802,.084),1.15,n=8)
m.rib(p(0,.281,0),p(-.047,.543,.047),.093,.093,(1.,.883,.29),.066,n=7)
m.build()

# Fan of hellebores and fallen red petals, never higher than the rim of a boot.
m=Module("Hellebore")
for j in range(15):
    t=tau*j/15
    x,z=.52*cos(t),.37*sin(t)
    u=p(cos(t),0,sin(t))
    v=p(-sin(t),0,cos(t))
    base=p(x,.016,z)
    for i in range(4):
        h=.982+rng.random()*.65
        side=.17 if i%2 else -.17
        n=u*(.105*i-.08)+v*side
        T=base+n*h+p(0,.111*h,0)
        C=base+n*.6*h+p(0,.167*h,0)
        m.face([base,C-u*.063,T,C+u*.053],(.12,.383,.29),[.23,.67,1.26,.86])
    A=base+p(0,.198+rng.random()*.087,0)
    m.rib(base,A,.008,.01,leaf,.43,n=4)
    for i in range(6):
        a=i*tau/6+j
        q=p(cos(a),0,sin(a));r=p(-sin(a),0,cos(a))
        m.face([A,A+q*.067-r*.049+p(0,.036,0),A+q*.108+p(0,.023,0),A+q*.071+r*.05+p(0,.044,0)],(.89,.103,.201) if j%3 else (1.,.49,.134),[.29,.92,1.38,1.18])
    m.gem(x,A.z+.024,z,.033,.026,gilt,.03)
for j in range(29):
    t=rng.uniform(0,tau)
    rad=rng.uniform(.47,1.02)
    x,z=rad*cos(t),rad*sin(t)
    A=p(x,.02,z)
    m.face([A,A+p(-.028,.009,.065),A+p(.027,.013,.12),A+p(.05,.008,.068)],rng.choice([silk,(1.,.221,.136),(.95,.483,.163)]))
m.build()

