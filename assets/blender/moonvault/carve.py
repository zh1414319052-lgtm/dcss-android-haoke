"""Moonvault | reusable carved photic stonework for the existing DCSS grid.
Run with Blender 5.2 in background. Native X right, -Y forward, Z up, metres.
Everything within an architectural module shares a material/draw call. Hand-set
vertex pigments include baked undercut gradients. The shader adds surface grain.
"""
from pathlib import Path
exec(compile(Path(__file__).with_name('masonry.py').read_text('utf8'),'masonry.py','exec'))

# The coping has continuous joints. No paper-thin black roof plane.
m=Module('Coping')
for j in range(4):
    n=3 if j%2==1 else 2
    x=-.90
    for i in range(n):
        w=(1.8/n+rng.uniform(-.113,.113)) if i<n-1 else .90-x
        m.block(x+w*.5,rng.uniform(-.040,-.013),(j-1.5)*.45,w-.012,.151,.454,
                col(stone,rng.uniform(.62,.92)),rng.uniform(.018,.037),chip=.011)
        x+=w
m.build()

# Outer wall jamb. Y is ALWAYS positive up in the exported GLB. Base pivot is
# always the tile centre, so lowering the lip cannot expose a hole at a corner.
m=Module('Cornice')
for h,w,th,front,c in [(0.094,1.807,.188,1.015,deep),(.211,1.804,.058,1.052,stone),
                       (.26,1.80,.032,1.014,iron),(1.74,1.801,.064,.98,deep),
                       (1.79,1.81,.034,1.029,brass),(1.85,1.81,.085,1.055,stone)]:
    m.block(0,h,(front+.892)/2,w,th,front-.892,c,.01)
m.build()
m=Module('Pier')
for h,w,th,d,c in [(.10,.38,.2,.35,deep),(.232,.34,.07,.31,stone),(.303,.265,.074,.25,brass),
                   (.885,.224,1.105,.21,stone),(1.454,.269,.06,.25,edge),(1.498,.276,.03,.26,brass),
                   (1.581,.30,.13,.28,stone),(1.69,.383,.095,.34,deep),(1.772,.413,.051,.38,brass),(1.85,.43,.10,.40,stone)]:
    m.block(-.83,h,.89+d*.5,w,th,d,c,.015)
for x in [-.908,-.83,-.752]:
    m.rib(p(x,.326,1.102),p(x,1.435,1.102),.026,.032,edge,1,6)
m.gem(-.83,1.581,1.18,.062,.084,gilt)
m.build()

# Recessed pointed windows. A broken quatrefoil inset in the archivolt.
m=Module("Lancet")
def curve(side,t,r):
    return (side*((1-t)*(1+.55*t))*r, .965+t*(.45+r*.4))
for s in [-1,1]:
    m.face([p(0,.285,.931),p(s*.5,.285,.931),p(s*.5,.965,.931),p(0,.965,.931)],blue)
    for i in range(8):
        t=i/8; u=(i+1)/8
        def point(f,r,d):
            x,h=curve(s,f,r);return p(x,h,d)
        m.face([p(0,.965,.93),point(t,.51,.93),point(u,.51,.93)],blue)
        m.face([point(t+.003,.44,1.044),point(t+.003,.59,1.044),point(u-.003,.59,1.044),point(u-.003,.44,1.044)],col(stone, rng.uniform(.83,1.1)))
        m.face([point(t,.44,.93),point(t,.44,1.044),point(u,.44,1.044),point(u,.44,.93)],deep)
        m.face([point(t,.59,.908),point(t,.59,1.044),point(u,.59,1.044),point(u,.59,.908)],col(stone,.75))
        m.rib(point(t,.57,1.05),point(u,.57,1.05),.018,.018,edge,1,4)
        m.rib(point(t,.435,1.05),point(u,.435,1.05),.012,.012,brass,1,4)
    m.block(s*.528,.62,.985,.115,.69,.16,stone)
    m.block(s*.509,.963,1.01,.192,.074,.204,edge)
    m.block(s*.515,.34,1.01,.21,.12,.23,stone)
    m.rib(p(s*.475,.38,1.07),p(s*.475,.95,1.07),.026,.026,edge,1,6)
for i in range(-3,4):
    x=i*.116
    m.rib(p(x,.33,.963),p(x,1.55-abs(x)*1.215,.963),.016,.016,iron,1,4)
    m.gem(x,.86-abs(x)*.35,.981,.032,.076,brass,.025)
m.arc(0,1.24,.176,.026,edge,16,0,tau,True,1.015)
for i in range(4):
    t=i*pi/2
    m.arc(.073*cos(t),1.24+.073*sin(t),.061,.011,brass,8,0,tau,True,1.048)
m.gem(0,1.24,1.068,.043,.067,frost)
m.gem(0,1.615,1.068,.094,.105,edge)
m.block(0,.32,1.015,1.281,.086,.237,stone)
m.build()

# A folded, split-tail ceremonial standard with brass sewn emblems.
m=Module("Pennant")
m.rib(p(-.46,1.688,1.104),p(.46,1.688,1.104),.026,.026,brass,1,8)
for s in [-1,1]:m.gem(s*.435,1.687,1.115,.055,.069,gilt)
def cloth(x,t,b=0):
    drop=.39*(1-abs(x/.35))+.095*cos(19*x)
    return p(x,1.68-(.96+drop)*t,1.089+.029*sin(29*x+t)+.05*(t**2)+b)
for j in range(20):
    x=-.35+.70*j/20; xx=x+.035
    for i in range(12):
        a=i/12; b=(i+1)/12
        m.face([cloth(x,a),cloth(xx,a),cloth(xx,b),cloth(x,b)],brass if i==10 or j in [1,18] else col(silk,.86+.09*sin(27*x)))
m.arc(0,1.176,.148,.011,brass,24,0,tau,True,1.156)
for j in range(8):
    a=tau*j/8; r=.24 if j%2==0 else .182
    m.face([p(.032*cos(a+pi*.42),1.176+.032*sin(a+pi*.42),1.164),
            p(r*cos(a),1.176+r*sin(a),1.164),p(.032*cos(a-pi*.42),1.176+.032*sin(a-pi*.42),1.164)],gilt)
m.gem(0,1.175,1.17,.05,.078,brass)
m.build()

def make_leaf(o,tip,w,c):
    axis=tip-o; normal=axis.cross(Vector((0,1,.35))).normalized()*w
    middle=o+axis*.47
    root=middle+Vector((0,-.013,.007))
    for s in [1,-1]:
        side=middle+normal*s
        m.face((o,side,root),col(c,.83),(.4,.95,1))
        m.face((root,side,tip),c,(1,.95,1.12))
for kind in ['TrailingIvy','Fern','Fallen']:
    m=Module(kind)
    if kind=='TrailingIvy':
        for stem in range(4):
            x=-.76+stem*.125; z=1.864
            o=p(x,z,1.08)
            for j in range(rng.randint(5,11)):
                x+=rng.uniform(-.024,.052);z-=rng.uniform(.055,.105)
                t=p(x,z,1.08+.035*sin(j*2+stem));m.rib(o,t,.009,.008,leaf,.95,3)
                s=(-1)**j
                make_leaf(o,t+p(s*rng.uniform(.066,.153),-.024,.044),rng.uniform(.038,.076),col(leaf,rng.uniform(.8,1.55)))
                o=t
    elif kind=='Fern':
        for i in range(12):
            t=i*2.4; x=.27*cos(t);y=.27*sin(t); sz=rng.uniform(.5,1.12)
            a=p(0,.006,0)
            for j in range(1,6):
                f=j/5; b=p(x*f*sz,sz*sin(2*f)*(.21+.015*(i%5)),y*f*sz)
                m.rib(a,b,.006,.006,leaf,.85,3)
                for s in [-1,1]:
                    make_leaf(a,b+p((x+s*y)*.26,.038,(y-s*x)*.26),.026*(1.2-f*.62),col(leaf,rng.uniform(.77,1.52)))
                a=b
    else:
        for j in range(13):
            a=rng.uniform(0,tau); o=p(rng.uniform(-.56,.56),.012,rng.uniform(-.43,.43))
            make_leaf(o,o+p(.127*cos(a),.008,.128*sin(a)),.032,rng.choice([brass,leaf,(.65,.36,.10)]))
    m.build()

m=Module("Scree")
for i in range(14):
    x=rng.uniform(-.86,.86);d=rng.uniform(-.15,.12)
    a=rng.uniform(.035,.159);t=rng.uniform(0,pi);h=rng.uniform(.025,.077)
    o=p(x,.014,d); ring=[p(x+a*cos(t+tau*j/5),.01,d+a*.77*sin(t+tau*j/5)) for j in range(5)]
    for j in range(5):m.face([ring[j],ring[(j+1)%5],o+p(.01,h,.025)],col(stone,rng.uniform(.55,.97)))
m.build()

# Threshold seal. The lines are cut geometry, not a painted lighting plate.
m=Module('Orrery')
for r,b,w,c in [(.836,.026,.086,deep),(.774,.031,.041,brass),(.743,.026,.036,deep),(.58,.032,.01,brass),(.55,.031,.015,edge),(.35,.021,.01,iron)]:
    m.arc(0,b,r,w,c,48)
for i in range(12):
    a=i*tau/12; r=.661
    m.arc(0,.037,r,.062,col(stone,.65 if i%2==0 else .85),5,a+.012,a+tau/12-.012)
    x=r*cos(a);d=r*sin(a)
    m.block(x,.058,d,.088,.04,.088,brass,.009,a+.78)
for i in range(8):
    a=i*tau/8
    m.face([p(.15*cos(a-.54),.041,.15*sin(a-.54)),p(.525*cos(a),.044,.525*sin(a)),p(.15*cos(a+.54),.041,.15*sin(a+.54))],brass)
m.build()
m=Module("Lightwork")
for r,w in [(.82,.008),(.724,.011),(.326,.008)]:
    m.arc(0,.068,r,w,frost,56)
for i in range(12):
    a=tau*i/12+.262
    def mark(x,y):
        return p((.654+y)*cos(a)-x*sin(a),.083,(.654+y)*sin(a)+x*cos(a))
    lines=[((-.04,-.038),(-.04,.042)),((-.04,.04),(.018,-.015)),((.018,-.015),(.044,.032))]
    if i%3==1:lines=[((-.045,.0),(0,.044)),((0,.044),(.045,0)),((0,.044),(0,-.04))]
    if i%3==2:lines=[((-.044,-.036),(.033,.02)),((-.044,.036),(.033,-.02)),((.033,.02),(.033,-.02))]
    for A,B in lines:m.rib(mark(*A),mark(*B),.008,.008,frost,1,4)
m.build()
# The pilgrimage gate is a sun suspended inside a broken brass armillary.
# All moving pieces share the same object-space pivot. A fine wisp of light
# hangs inside the cage, well above the etched foundation.
m=Module("Meridian")
for i in [0,1,2,3]:
    m.arc(0,0,.379,.016,brass,16,i*pi/2+.075,(i+1)*pi/2-.075,True)
    m.arc(0,0,.339,.006,gilt,16,i*pi/2+.03,(i+1)*pi/2-.03,True)
    t=i*pi/2
    m.gem(.379*cos(t),.379*sin(t),.0,.042,.071,gilt)
    for j in range(1,7):
        a=t+j*pi/14
        m.rib(p(.374*cos(a),.374*sin(a),0),p(.402*cos(a),.402*sin(a),0),.006,.005,brass,.84,4)
for s in (-1,1):
    m.rib(p(0,s*.18,0),p(0,s*.343,0),.018,.018,brass,.45,5)
    m.gem(s*.254,0,0,.058,.035,edge)
m.build()
m=Module("Heart")
for i in range(6):
    a=i*tau/6; b=a+tau/6
    l=p(.107*cos(a),.017,.107*sin(a)); r=p(.107*cos(b),.017,.107*sin(b))
    m.face([l,r,p(0,.238,0)],col(frost,rng.uniform(.83,1.2)),(.74,1.09,1))
    m.face([r,l,p(0,-.21,0)],col(frost,rng.uniform(.44,.89)),(.97,.8,.6))
for i in range(4):
    a=i*pi*.5
    x=.379*cos(a); h=.379*sin(a)
    for d in [-.02,.02]:
        m.gem(x,h,d,.021,.039,frost,.018 if d>0 else -.018)
m.build()

# Copper beech and a frost-leaf variant. The trunk is grown along crooked
# splines. Curled sprays of leaves follow the outer canopy, spaced in 3D.
def branch(path,radii,c,n=7):
    rings=[]
    for k,pt in enumerate(path):
        aim=(path[min(k+1,len(path)-1)]-path[max(k-1,0)]).normalized()
        if k==0: u=aim.orthogonal().normalized()
        v=aim.cross(u).normalized()
        u=v.cross(aim).normalized()
        ring=[pt+(u*cos(t*tau/n)+v*sin(t*tau/n))*radii[k]*(1.11 if t%2 else .93) for t in range(n)]
        rings.append(ring)
    for j in range(n):
        pigment=col(c,rng.uniform(.68,1.18))
        for k in range(len(path)-1):
            i=(j+1)%n
            m.face([rings[k][j],rings[k][i],rings[k+1][i],rings[k+1][j]],pigment,(.73,.89,1.,.87))

def spray(a,scale,c,k):
    for j in range(k):
        t=tau*j/k+rng.uniform(-.2,.2)
        dir=p(cos(t),rng.uniform(-.6,.41),sin(t))
        side=p(-sin(t),0,cos(t))
        reach=scale*rng.uniform(.67,1.16)
        tip=a+dir*reach
        mid=a+dir*reach*.55+p(0,.044,0)
        color=col(c,rng.uniform(.68,1.17))
        m.rib(a,tip,.007,.007,col(color,.69),.33,3)
        for s in [-1,1]:
            for f in [.25,.44,.64,.81]:
                root=a.lerp(tip,f)+p(0,.03*(1.-f),0)
                length=scale*(.75-f*.39)
                end=root+(dir*.49+side*(.78*s))*length+p(0,rng.uniform(-.058,.068),0)
                v=(dir*.85-side*.52*s)*length*.22
                center=(root+end)*.5
                outer=center+v
                inner=center-v
                front=center+p(0,.022,.007)
                m.face([root,inner,end,front],col(color,.85),(.61,.91,1.09,.98))
                m.face([root,front,end,outer],color,(.57,.98,1.2,.89))

for variant in [0,1]:
    m=Module("CopperBeech" if not variant else "Willow")
    bark=(.38,.235,.18) if not variant else (.28,.29,.246)
    stem=[p(.02,-.032,.03),p(.06,.22,-.06),p(-.091,.53,-.065),
            p(-.136,.89,.03),p(.016,1.076,.136),p(.15,1.32,.104),p(.081,1.68,-.071)]
    branch(stem,[.194,.128,.103,.092,.07,.05,.019],bark,10)
    for i in range(8):
        t=i*tau/8+rng.uniform(-.21,.21)
        v=p(cos(t),0,sin(t))
        branch([stem[1]+p(-.03,.13,0),stem[1]*.33+v*.145+p(0,.061,0),v*.29+p(-.012,.03,.022),
                v*rng.uniform(.43,.67)+p(0,-.006,0)],[.06,.081,.048,.009],col(bark,.8),5)
    for i in range(10):
        t=i*2.39
        rise=.82+i*.083
        radius=rng.uniform(.33,.62) if i<=7 else .23
        v=p(cos(t),0,sin(t));u=p(-sin(t),0,cos(t))
        end=v*radius+p(0,rise+.12,0)
        s=stem[2+i//3]
        elbow=s.lerp(end,.4)+u*.064-p(0,.079,0)
        branch([s,elbow,end-u*.021-p(0,.025,0),end],[.053,.037,.019,.005],bark,6)
        color=(.70,.229,.101) if not variant else (.173,.53,.441)
        if i>=6:color=(.93,.443,.147) if not variant else (.42,.78,.56)
        spray(end,rng.uniform(.21,.289),color,7)
        for side in [-1,1]:
            pt=elbow.lerp(end,.48)+u*.21*side+p(0,.085,-.025)
            branch([elbow,pt],[.023,.007],bark,4)
            spray(pt,.21,col(color,rng.uniform(.69,1.11)),5)
        if i%2==1 or variant:
            origin=end+v*.13
            for n in range(6 if variant else 3):
                dest=origin+p(.032*cos(n),-.077,.024*sin(n))
                m.rib(origin,dest,.005,.005,bark,.96,3)
                for side in [-1,1]:
                    make_leaf(origin,dest+u*side*.059+v*.055,.026,col(color,1.34))
                origin=dest
    m.build()

# Small drifts of silver flowers bring the colour of the window light down
# into shaded corners. Their centres are embedded per-vertex in the petals.
m=Module("Primrose")
for i in range(14):
    t=i*2.4; sz=rng.uniform(.084,.261)
    a=p(.18*cos(t),.014,.152*sin(t))
    b=a+p(.098*cos(t),sz,.104*sin(t))
    m.rib(a,b,.008,.007,leaf,.5,3)
    for j in range(3):
        q=j*2.4+t
        make_leaf(a,b+p(.08*cos(q),-.063,.085*sin(q)),.026,col(leaf,rng.uniform(.77,1.49)))
    for j in range(5):
        q=j*tau/5
        v=p(.038*cos(q),.019,.038*sin(q))
        side=p(-.019*sin(q),.01,.019*cos(q))
        m.face([b,b+v+side,b+v*1.52,b+v-side],(.72,.84,.92),(.65,1,1.11,1))
    m.gem(b.x,b.z+.025,-b.y,.016,.021,gilt,.011)
m.build()

# Low flowering thickets occupy the small, attackable plant footprint.
for variant in (0,1):
    m=Module("Foxglove" if variant else "Thistle")
    leaf0=(.12,.53,.38) if variant else (.38,.57,.13)
    bloom=(.994,.422,.18) if variant else (.494,.45,.98)
    for i in range(27):
        a=i*2.4
        v=p(cos(a),0,sin(a)); u=p(-sin(a),0,cos(a))
        outer=i/27.
        height=.12+.44*(1.-outer)+rng.uniform(-.04,.06)
        length=.19+outer*.25
        w=rng.uniform(.066,.101)
        c=col(leaf0,rng.uniform(.71,1.19))
        def tip(t,s):
            return v*(.053+t*t*length)+p(0,height*(1.14*sin(t*1.92)-t*t*.22),0)+u*w*s*sin(pi*t)+p(0,w*.38*abs(s),0)
        for j in range(4):
            t=j/4; end=(j+1)/4
            for s in [-1,1]:
                m.face([tip(t,.0),tip(t,s),tip(end,s),tip(end,.0)],col(c,1 if s<0 else .79),
                    (.36+.78*t,.7+.48*t,.82+.51*t,.49+.78*t))
    for i in range(5):
        a=i*2.4
        v=p(cos(a),0,sin(a)); u=p(-sin(a),0,cos(a))
        o=p(0,.01,0)
        n=.801-i*.071
        point=v*(i*.078)+p(0,n,0)
        elbow=point*.77
        branch([o,elbow-v*.029,point],[.018,.012,.008],leaf0,4)
        for j in range(7):
            t=j*tau/7
            vv=p(cos(t),0,sin(t)); uu=p(-sin(t),0,cos(t))
            end=point+vv*.099+p(0,rng.uniform(.041,.118),0)
            m.face([point,point+vv*.049+uu*.052,end,point+vv*.049-uu*.052],bloom,(.43,.74,1.4,.96))
        m.gem(point.x,point.z+.062,-point.y,.038,.046,gilt,.038)
    m.build()

# Simple occluder for handset shadow maps. Leaves cast a coherent, soft mass,
# not 30,000 shimmering fragments per point-light face.
m=Module('CrownShadow')
branch([p(.01,.0,.0),p(-.04,.65,.0),p(.02,1.25,.03)],[.13,.10,.05],leaf,5)
for i in range(5):
    t=i*2.4
    o=p(.33*cos(t),1.06+i*.124,.33*sin(t))
    pts=[o+p(.42*cos(t+j*tau/7),0,.36*sin(t+j*tau/7)) for j in range(7)]
    for j in range(7):
        m.face([pts[j],pts[(j+1)%7],o+p(.03,.24,.011)],leaf)
        m.face([pts[(j+1)%7],pts[j],o-p(.02,.16,.02)],leaf)
m.build()

# Pivoted oak door in a carved voussoir arch. The pivot is intentionally
# 0.66 m from tile centre so the existing 95 degree door animation still fits.
m=Module("Archivolt")
for s in (-1,1):
    for z in range(4):
        m.block(.786*s,z*.30+.15,0,.237,.294,.49,col(stone,.8+.06*(z%3)),.014)
    for h,w,th,d,c in [(.09,.34,.18,.62,deep),(.202,.28,.06,.56,edge),(.25,.25,.035,.53,brass),
                       (1.12,.281,.057,.582,brass),(1.195,.326,.092,.612,edge)]:
        m.block(.786*s,h,0,w,th,d,c,.012)
    for facing in [-1,1]:
        for x in [.735,.815]:
            m.rib(p(x*s,.255,facing*.249),p(x*s,1.11,facing*.249),.032,.034,stone,1,6)
    # Small triangular spandrels shielding the top corners of the opening.
    for sign in [-1,1]:
        for j in range(7):
            a=pi*j/14; b=pi*(j+1)/14
            m.face([p(.90*s,1.938,.196*sign),p(.856*s*cos(a),1.2+.702*sin(a),.196*sign),
                    p(.856*s*cos(b),1.2+.702*sin(b),.196*sign)],col(stone,.74))
def frame(t,r,d):
    return p(r*cos(t),1.2+.805*r*sin(t),d)
for i in range(13):
    a=i*pi/13+.004;b=(i+1)*pi/13-.004
    c=col(stone,rng.uniform(.90,1.31))
    for s in (-1,1):
        d=.265*s
        m.face([frame(a,.665,d),frame(a,.888,d),frame(b,.888,d),frame(b,.665,d)],c,(.65,1.2,.95,.76))
        m.rib(frame(a,.685,d),frame(b,.685,d),.022,.019,brass,1.,4)
        m.rib(frame(a,.86,d),frame(b,.86,d),.024,.022,edge,1.,4)
        m.face([frame(a,.665,0),frame(a,.665,d),frame(b,.665,d),frame(b,.665,0)],deep)
        m.face([frame(a,.885,0),frame(a,.885,d),frame(b,.885,d),frame(b,.885,0)],col(deep,.76))
m.block(0.,1.935,.0,1.8,.15,.56,deep,.034)
m.block(0.,2.015,.0,1.82,.042,.631,brass,.009)
m.block(0.,2.087,.0,1.85,.104,.652,stone,.024)
for s in [-1,1]:
    m.block(0.,1.872,s*.287,.18,.289,.091,edge)
    m.gem(.0,1.88,s*.34,.075,.113,brass,.036*s)
    m.gem(.0,1.88,s*.378,.037,.061,frost,.024*s)
m.build()

m=Module("Doorleaf")
wood=(.367,.174,.104)
for j in range(9):
    x=(j-4)*.144
    a=1.19+.53*sqrt(1-min(1.,(abs(x)/.669)**2))
    m.block(.66+x,a*.5+.011,.0,.143,a-.015,.14,col(wood,rng.uniform(.75,1.24)),.009)
for s in [-1,1]:
    for h in [.126,.412,1.138]:
        m.block(.66,h,s*.082,1.246,.091,.048,iron,.011)
        m.block(.66,h+.037,s*.108,1.203,.013,.023,brass,.004)
        for k in range(5):
            m.gem(.115+.264*k,h,s*.111,.019,.025,gilt,.009*s)
    for x in [.089,1.233]:
        m.block(x,.717,s*.101,.044,1.326,.023,iron,.007)
    for x in [.09,1.23]:
        for h,d in [(.188,.17),(1.08,-.17)]:
            m.rib(p(x,h,s*.103),p(x+(.171 if x<.5 else -.171),h+d,s*.103),.021,.026,brass,1.,4)
    m.arc(.66,.786,.206,.039,iron,24,.0,tau,True,s*.105)
    m.arc(.66,.786,.204,.013,gilt,24,.0,tau,True,s*.141)
    for i in range(8):
        a=i*tau/8
        x=.66+.148*cos(a)
        h=.786+.148*sin(a)
        m.rib(p(.66,.786,s*.13),p(x,h,s*.131),.028,.021,brass,.18,4)
    m.gem(.66,.786,s*.14,.045,.063,frost,.022*s)
    m.arc(1.042,.731,.071,.013,brass,16,.0,tau,True,s*.146)
    m.gem(1.042,.819,s*.109,.043,.033,edge,.042*s)
    for i in range(10):
        a=i*pi/10;b=(i+1)*pi/10
        m.rib(p(.66+.558*cos(a),1.21+.445*sin(a),s*.116),p(.66+.558*cos(b),1.21+.445*sin(b),s*.116),.016,.017,brass,1.,4)
    m.gem(.66,1.403,s*.102,.113,.167,brass,.05*s)
    m.gem(.66,1.406,s*.151,.065,.092,deep,.029*s)
m.build()

# Inlaid floor mosaic for the entrance. The stone blocks are laid radially.
# It is selected only in chambers with space around the starting tile.
m=Module("Astrolabe")
def point(t,r,h=.018):
    return p(r*cos(t),h,r*sin(t))
for i in range(48):
    a=i*tau/48+.002; b=(i+1)*tau/48-.002; e=(a+b)*.5
    tone=col(blue,rng.uniform(.67,1.19))
    m.face([point(a,2.147),point(b,2.147),point(b,2.574),point(a,2.574)],tone,(.75,.85,1.,.78))
    m.face([point(a,2.17,.020),point(a,2.183,.02),point(b,2.183,.02),point(b,2.17,.02)],brass)
    if i%3:
        # The markings are abstract divisions, not readable writing.
        for j in range(1+i%2):
            t=e+(.021 if j==0 else -.039)
            m.rib(point(t,2.403,.024),point(t,2.491,.024),.014,.009,brass,1,3)
        t=e-.021
        m.rib(point(t,2.229,.024),point(e+.019,2.32,.024),.011,.01,edge,1,3)
    else:
        for j in [-1,1]:
            m.face([point(e,2.196,.027),point(e+.048*j,2.34,.025),point(e,2.521,.027)],brass if j<0 else gilt)
        m.face([point(e-.025,2.34,.032),point(e,2.427,.032),point(e+.025,2.34,.032),point(e,2.273,.032)],blue)
for i in range(8):
    a=i*tau/8+pi/48
    for s in [-1,1]:
        m.face([point(a,1.04),point(a+.119*s,1.34),point(a,2.041)],col(brass,.74 if s<0 else 1.09))
        m.face([point(a,1.17,.024),point(a+.079*s,1.36,.024),point(a,1.899,.024)],col(deep,.91 if s<0 else 1.31))
        m.face([point(a,1.3,.033),point(a+.026*s,1.44,.033),point(a,1.801,.033)],gilt)
        m.face([point(a,2.565,.021),point(a+.033*s,2.437,.022),point(a,2.683,.021)],gilt)
        for j in range(9):
            def sweep(k):
                u=k/9
                return point(a+s*(.054+.338*u),1.087+.773*sin(u*pi*.83),.021)
            m.rib(sweep(j),sweep(j+1),.013,.012,brass,1,3)
    m.face([point(a+.32,1.826),point(a+.392,1.64),point(a+.464,1.826),point(a+.392,2.031)],col(brass,.9))
    m.face([point(a+.349,1.826,.027),point(a+.392,1.72,.027),point(a+.435,1.826,.027),point(a+.392,1.93,.027)],frost)
for r,w,c in [(1.073,.016,brass),(1.101,.008,edge),(2.103,.011,edge),(2.137,.023,brass),(2.56,.018,gilt),(2.62,.008,brass)]:
    m.arc(0,.024,r,w,c,128)
m.build()

# Shattered circular border only where several outer tiles are walkable.
m=Module("Exedra")
for i in range(6):
    a=-pi/8+i*tau/48+.004; b=a+tau/48-.008
    tone=col(stone,rng.uniform(.46,.97))
    if i!=2:
        r=rng.uniform(3.91,4.13)
        m.face([point(a,3.82),point(b,3.82),point(b,r),point(a,r+.053)],tone,(.66,.83,.9,.78))
    for r,w in [(3.78,.017),(3.714,.008)]:
        m.arc(0,.018,r,w,brass,3,a,b)
    m.face([point(a+.04,3.86,.021),point(b-.03,3.86,.022),point(a+.065,4.006,.022)],deep)
for i in [-1,1]:
    m.face([point(.0,2.747),point(.041*i,3.321),point(.0,3.661)],brass if i<0 else gilt)
    m.face([point(.051*i,3.268),point(.094*i,3.543),point(.047*i,3.65)],brass)
    for j in range(8):
        a=.16+j*.021
        m.rib(point(a*i,3.55),point(a*i,3.65),.012,.008,brass,1.,3)
m.build()

# Low brass way lights stand on the two curbs. Offsets are in the stair
# holder's local coordinates, so the whole assembly follows its open side.
m=Module("Pilgrim")
for side in [-1,1]:
    x=.774*side
    m.block(x,.112,0,.093,.024,1.725,iron,.005)
    for t in [-.54,.0,.54]:
        m.gem(x,.125,t,.048,.024,gilt,.024)
    for z in [-.701,.69]:
        m.block(x,.127,z,.238,.072,.24,brass,.016)
        m.block(x,.21,z,.178,.124,.18,blue,.013)
        m.block(x,.271,z,.209,.041,.206,gilt,.012)
        for k in range(4):
            a=pi*.25+k*pi*.5
            m.rib(p(x+.105*cos(a),.29,z+.105*sin(a)),p(x+.079*cos(a),.489,z+.079*sin(a)),.021,.024,iron,1.,4)
        m.block(x,.493,z,.162,.042,.164,brass,.015)
        m.block(x,.531,z,.128,.048,.126,iron,.018)
        m.rib(p(x,.541,z),p(x,.645,z),.067,.07,gilt,.06,6)
for i in range(6):
    h=-.22*(i+1)+.008
    z=.72-(1.42/6)*i-.033
    m.block(0,h,z,1.2,.008,.028,brass,.0)
m.build()

m=Module("HoneyGlass")
for side in [-1,1]:
    for z in [-.701,.69]:
        x=.774*side
        m.rib(p(x,.277,z),p(x,.487,z),.155,.155,(1.,.53,.118),.75,8)
        m.gem(x,.552,z,.031,.035,(1.,.71,.32),.027)
m.build()

# The processional carpet uses a close-meshed, broken selvedge and a woven
# eight-point compass, drawn from the same emblem as the hanging standards.
# Only instantiated on a broad, surveyed strip of uninterrupted floor.
def aisle(name,x0,x1,hem):
    m=Module(name)
    crimson=(.456,.074,.118)
    claret=(.201,.038,.095)
    thread=(.762,.495,.211)
    brass2=(.557,.316,.142)
    def strip(l,r,low,high,c,h=.011):
        m.face([p(l,h,low),p(l,h,high),p(r,h,high),p(r,h,low)],c)
    strip(x0,x1,-.744,.744,(.089,.085,.104),.007)
    strip(x0,x1,-.719,.719,crimson)
    for sign in (1,-1):
        for offset,half,hue in [(.607,.082,claret),(.703,.008,thread),(.672,.012,thread),(.536,.008,thread),(.49,.016,brass2)]:
            strip(x0,x1,offset*sign-half,offset*sign+half,hue,.0155)
        for i in range(12):
            u=x0+(i+.5)*(x1-x0)/12
            v=.602*sign
            m.face([p(u-.072,.018,v),p(u,.018,v+.036),p(u+.072,.018,v),p(u,.018,v-.036)],brass2 if i%2 else thread)
    c=(x0+x1)*.5
    m.arc(c,.014,.386,.009,brass2,32)
    m.arc(c,.014,.42,.005,thread,32)
    for i in range(8):
        a=tau*i/8
        def ro(t,d):return p(c+d*cos(t),.018,d*sin(t))
        root=ro(a,.055)
        end=ro(a,.351 if i%2==0 else .231)
        m.face([root,ro(a+.55,.127),end],thread)
        m.face([root,end,ro(a-.55,.127)],brass2)
    for s in (-1,1):
        m.face([p(c+s*.46,.017,0),p(c+s*.562,.017,.073),p(c+s*.791,.017,0),p(c+s*.562,.017,-.073)],brass2)
    if hem:
        strip(x0,x0+.105,-.71,.71,claret,.016)
        strip(x0+.06,x0+.08,-.71,.71,thread,.018)
        for i in range(38):
            q=-.708+i*.037
            if rng.random()<.24:continue
            strip(x0-rng.uniform(.04,.157),x0+.018,q,q+.019,rng.choice((brass2,thread,crimson)),.013)
    m.build()
aisle('Processional',4.13,6.301,True)
aisle('Carpet',6.3,8.099,False)

# Shattered greenstone, not regularly laid roof tiles. A vein can cross
# multiple tiles. The same cluster gets a different local height and rotation.
def outcrop(m,x,y,z,a,b,h,t,col0):
    steps=6
    base=[]; ridge=[]
    for j in range(steps):
        phase=t-j*tau/steps
        dx=a*cos(phase)*rng.uniform(.79,1.14)
        dz=b*sin(phase)*rng.uniform(.79,1.14)
        base.append(p(x+dx,y-.016,z+dz))
        ridge.append(p(x+dx*.78+a*.09,y+h*rng.uniform(.53,.92),z+dz*.75-b*.14))
    peak=p(x-a*.11,y+h,z+b*.19)
    for j in range(steps):
        k=(j+1)%steps
        m.face((base[j],base[k],ridge[k],ridge[j]),col(col0,rng.uniform(.66,.91)),[.38,.52,1.,.91])
        m.face((ridge[j],ridge[k],peak),col(col0,rng.uniform(.77,1.1)),[.85,.98,1.15])
def quartz(m,x,y,z,height,ang,radius,lean,hue):
    A=p(x,y-.024,z)
    D=p(cos(ang)*lean,1.,sin(ang)*lean).normalized()
    R=Vector((0,0,1)).cross(D).normalized()
    F=D.cross(R)
    # The shoulder is slightly chipped, the root is buried in the matrix.
    cap=A+D*height
    bottom=[];body=[];tip=[]
    for j in range(5):
        u=tau*j/5+ang
        off=(R*cos(u)+F*sin(u))*radius
        bottom.append(A+off*.74)
        body.append(A+off+D*(height*.35))
        tip.append(A+off*.85+D*height*rng.uniform(.66,.85))
    for j in range(5):
        k=(j+1)%5
        tint=col(hue,rng.uniform(.76,1.12))
        m.face((bottom[j],bottom[k],body[k],body[j]),tint,[.15,.22,.59,.65])
        m.face((body[j],body[k],tip[k],tip[j]),tint,[.65,.59,1.,1.08])
        m.face((tip[j],tip[k],cap),col(tint,1.21),[.88,1.01,1.46])
m=Module("Geode")
for i in range(4):
    for j in range(4):
        a=(i-1.5)*.435+rng.uniform(-.049,.049)
        z=(j-1.5)*.435+rng.uniform(-.049,.049)
        outcrop(m,a,-.047,z,rng.uniform(.24,.335),rng.uniform(.22,.338),
                rng.uniform(.069,.192),rng.random(),col((.159,.36,.374),rng.uniform(.61,1.1)))
for x,z,h,n,ang in [(-.38,-.28,.54,7,2.17),(.41,.06,.29,5,.81),(-.05,.54,.14,3,.34)]:
    outcrop(m,x,.003,z,.24,.21,.127,0,(.09,.33,.27))
    for i in range(n):
        a=ang+i*2.399
        r=.0 if i==0 else rng.uniform(.105,.189)
        k=1. if i==0 else rng.uniform(.39,.85)
        hue=rng.choice([(.262,.899,.744),(.445,.971,.84),(.29,.768,.784),(.14,.653,.512)])
        quartz(m,x+cos(a)*r,.038,z+sin(a)*r,h*k+.082,a,.043+.052*k,
               .22 if i==0 else rng.uniform(.51,1.13),hue)
m.build()

# Exposed mineral seams down the front. Stay within the non-walkable
# margin of a wall, and keep the recesses around the sconces clear.
m=Module("Druse")
for t,h,x in [(-1.31,.67,-.6),(-1.82,.32,.57),(-1.75,1.49,.45)]:
    for i in range(5):
        s=rng.uniform(.057,.19)
        quartz(m,x+.054*(i-2),h-s*.38,.874,.14+s,t+pi+rng.uniform(-.5,.54),
               .043+.21*s,rng.uniform(.47,.78),col((.315,.884,.732),rng.uniform(.75,1.05)))
m.build()

# The second workshop uses the same module layout and pigments.
exec(compile((base/"oriel.py").read_text("utf8"),"oriel.py","exec"),dict(globals()))
# Portable, reproducible source. Disable .blend1 side copies.
for o in bpy.context.scene.objects: o.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(base/"Moonvault.blend"))
bpy.ops.export_scene.gltf(filepath=str(out/"moonvault.glb"),export_format='GLB',
    export_yup=True,export_materials='EXPORT',export_vertex_color='ACTIVE',export_normals=True,export_texcoords=False)

