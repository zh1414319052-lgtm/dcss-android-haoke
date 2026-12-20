"""Field kit tailored to each species' silhouette and range of movement."""
from blocks import *
from baldric import strap
from doublet import BASE,ROBE,LEATHER_COAT,HIDE,PLATE,RING,CHAIN,DRAGON,SCALES
from jerkin import seam,brass,saddle,bronze,deep
S='Spine2'
def faulds(g,c,t,base,line,pad):
    # Two shaped side panels. The front parts over the leading knee and the
    # lining follows the thigh. Leave a cutout around the draconian tail.
    g.mark('split_coat')
    robe=t==ROBE
    mail=t in (SCALES,PLATE,RING,DRAGON)
    k=c.k
    r=min(c.calf*1.857,c.pelvis*.957)
    artisan=c.key=="kobold_hero"
    bull=c.key=="minotaur"
    bird=c.key=='tengu'
    for s,word in [(-1.,'Right'),(1.,'Left')]:
        joint=word+'UpLeg'
        hip=c.j[joint]
        knee=c.j[word+'Leg']
        def weight(p):
            f=smooth((hip[1]+.063*k-p[1])/(.147*k))
            return wblend(c.weight(p),joint,f)
        def point(q,u,layer):
            a=pi*u
            co=cos(a);si=sin(a)
            down=.391
            if robe:down=.621+.239*u+.135*si
            if mail:down=.353+.18*si
            if bull:down=.489+.079*cos(6.*a)+.051*co
            if artisan and not robe:down=.339-.146*co
            if bird and robe:down=.541+.51*u+.047*sin(a*5.)
            if layer:down*=.691+.059*co
            down+=.038*sin(a*3.+s*1.03)
            y=mix(c.y(.165),mix(hip,knee,clamp(down))[1],q)
            h=c.u(y)
            root=c.section(max(h,-.137),s*(.071+a*.943),pad+k*(.009+.011*layer))
            root[1]=y
            f=clamp((hip[1]-y)/(hip[1]-knee[1]))
            bone=mix(hip,knee,f)
            v=smooth((.097-h)/.221)
            edge=.009*k+.038*k*q*q+.018*k*layer
            if c.key=='drac' and co<0.:edge+=.056*k
            fold=k*(.0052*cos(6.*pi*u+2.*q)+.003*sin(3.*pi*u-.65*q))*(1. if robe else .623)
            side=c.pelvis+r*(1.144-.342*f)+k*(.009*q+.009*layer)+fold
            if robe:side+=q*q*.029*k
            lateral=edge+(side-edge)*si**.761
            depth=r*(1.387-.367*f)+(.016+.013*layer+.014*robe*q*q)*k+fold
            tension=co*depth*(1.+.089*si)
            tail=V((bone[0]+s*(lateral-c.pelvis),y,bone[2]+tension+.004*k))
            return mix(root,tail,v)
        def dye(v,u,q,i,j,p):
            return v*(.813+.194*sin(pi*u)+.108*cos(q*5.*tau+u*1.91)+.057*sin(5.*q+1.7*i))
        for layer in range(2 if mail or robe or bull else 1):
            cloth=not layer or robe
            col=(c.lining if layer==0 and (mail or robe) else c.base) if not layer else (c.cloak if robe else base)
            if bull:col='522522' if layer else '781f20'
            if not layer and t==LEATHER_COAT:col=base
            rows=[[point(h,u,layer) for u in np.linspace(0.,1.,25)] for h in np.linspace(1.,0.,14)]
            g.rings(rows,col,weight,CLOTH if cloth else LEATHER if bull else IRON,False,False,s<0.,paint=dye)
            rim=ANTIQUE if mail or robe or bull else OX
            seam(g,rows[0],deep,weight,.0048*k)
            seam(g,rows[1],rim,weight,.003*k,LACE)
            for j in [0,-1]:
                seam(g,[pts[j] for pts in rows],rim,weight,.0034*k,LACE)
            if layer and mail:
                for j in [1,6,12,18,23]:
                    a=pi*j/24.
                    pin(g,rows[3][j],.0068*k,GOLDEN,weight,unit(s*X*sin(a)+Z*cos(a)),False)
                for j in [5,12,19]:seam(g,[pts[j] for pts in rows],deep,weight,.004*k)
            if layer and bull:
                for j in [2,6,10,14,18,22]:
                    seam(g,[pts[j] for pts in rows],deep,weight,.007*k)
                    pin(g,rows[3][j],.008*k,brass,weight,unit(s*X*sin(j*pi/24.)+Z*cos(j*pi/24.)),False)
            if layer and robe:
                for j in (3,9,15,21):
                    a=s*pi*j/24.
                    p=rows[2][j]+.002*k*(X*sin(a)+Z*cos(a))
                    crest(g,p,.018*k,CHAMP,weight,axis=X*cos(a)-Z*sin(a),spikes=4)
def wing(g,c,s,side,t):
    # Feather tips echo the tengu's folded flight feathers at the shoulder.
    A=side+'Arm';B=side+'ForeArm'
    a,b=c.j[A],c.j[B]
    r=c.a;k=c.k
    along=unit(b-a)
    for i in range(8):
        t0=mix(-1.59,1.45,i/7.)
        n=unit(cos(t0)*Y+sin(t0)*Z)
        axis=unit(cross(along,n))
        root=mix(a,b,.008+.092*(i%2))+n*r*1.305
        points=[]
        u=(.217+.039*sin(i*1.81)+.022*cos(t0))*k
        for h,rad,offset in [(0.,.012,-.017),(.22,.025,.003),(.43,.024,.021),(.676,.018,.023),(.914,.009,.024),(1.,.001,.019)]:
            o=root+along*h*u+n*k*offset-Z*.046*h*h
            points.append([o+axis*rad*x+n*(.007-.008*abs(x)) for x in (-1.,-.4,.0,.4,1.)])
        g.rings(points,shade('1c2947','4589c7',.38+.264*sin(i*4.62)),A,FEATHER,False,False,
           paint=lambda b,h,v,i,j,p:b*(.864+.26*sin(h*2.98)+.15*cos(v*8.27)))
        seam(g,[row[2] for row in points],ANTIQUE if i%3==1 else '92abc7',A,.00188*k,LACE)
    for h,width,radius in [(-.105,.09,1.11),(.018,.12,1.421),(.106,.041,1.56)]:
        d=mix(a,b,h)
        g.cord([d-along*width*k*.5,d+along*width*k*.5],[r*radius*.92,r*radius],NAVY if h<.04 else SILVER,A,LEATHER if h<.04 else IRON,16,1,Z)
def scaled(g,c,s,side):
    A=side+'Arm';B=side+'ForeArm'
    a,b=c.j[A],c.j[B]
    arm=unit(b-a);k=c.k
    for j in range(3 if s<0 else 2):
        rows=[]
        for x,r in [(-.16,1.263),(-.083,1.788),(.018,1.931),(.095,1.962),(.126,1.97),(.142,1.744)]:
            row=[]
            for v in np.linspace(-2.124,2.091,19):
                along=.058+.136*j+x+.091*cos(v)
                pt=mix(a,b,along)+(Y*cos(v)+Z*sin(v))*(r-.107*j)*c.a
                row.append(pt)
            rows.append(row)
        g.rings(rows,'424965' if j%2 else '566885',A,IRON,False,False,s<0,
            paint=lambda b,h,t,i,j,p:b*(.789+.279*sin(pi*t)+.108*sin(5.*t+2.*h)))
        seam(g,rows[3],brass,A,.0064*k,GOLD)
        for i in (1,5,9,13,17):
            v=mix(-2.124,2.091,i/18)
            pin(g,rows[2][i],.0063*k,CHAMP,A,Y*cos(v)+Z*sin(v),False)
        if not j:crest(g,rows[2][9]+Y*.005*k,.042*k,GOLDEN,A,axis=Z,up=X,spikes=8,gem=c.jewel)


def power(g,c,side,s,a,b,d,weight):
    A=side+'Arm'
    arm=unit(b-a)
    k=c.k
    R=c.a
    # A broad deltoid, cut underneath the armpit, then a rounded biceps and a
    # long tapered triceps. Concentrate definition on the swinging upper arm.
    rows=[]
    profile=[(-.223,.912),(-.134,1.127),(-.045,1.245),(.075,1.317),(.181,1.295),(.27,1.203),
             (.375,1.093),(.442,1.12),(.549,1.158),(.652,1.102),(.742,1.017),(.842,.872),(.96,.831),
             (1.034,.871),(1.112,.988),(1.224,1.039),(1.357,.978),(1.611,.799),(1.785,.681),(1.964,.582),(2.076,.496)]
    for h,r in profile:
        loc=mix(a,b,h) if h<=1. else mix(b,d,h-1.)
        row=[]
        for v in np.arange(22)*tau/22:
            upper=max(0.,cos(v));front=max(0.,sin(v))
            flex=(.212*exp(-((h-.528)/.181)**2)*front**3+.129*exp(-((h-.146)/.197)**2)*upper)
            flex+=.094*max(0.,-sin(v))*exp(-((h-.443)/.195)**2)
            flex-=.086*exp(-((h-.373+.111*sin(v))/.118)**2)*upper
            flex-=.047*exp(-((h-.47)/.309)**2)*cos(v*3.+.879)
            radius=(r+flex)*R
            row.append(loc+Y*(radius*cos(v)+.041*R)+Z*radius*sin(v)*.97)
        rows.append(row)
    g.rings(rows,c.skin,weight,FUR,True,True,s<0,
         paint=lambda b,h,v,i,j,p:b*(.79+.199*sin(1.+v*tau)+.083*cos(v*9.*pi+1.65*h)+.071*cos(1.27*i)))
    # Knotted red armband and the single heavy fighting pad on the weapon side.
    p=mix(a,b,.671)
    for t,wide,r,col,m in [(.0,.057,1.241,'85231f',CLOTH),(.032,.014,1.238,brass,GOLD),(-.032,.014,1.28,OX,LEATHER)]:
        g.cord([p+arm*(t-wide*.5)*k,p+arm*(t+wide*.5)*k],
               [r*R,(r-.038)*R],col,A,m,16,1,Z)
    if s<0:
        for i in range(3):
            plate=[]
            for u,r in [(-.204,1.139),(-.072,1.496),(.0,1.55),(.09,1.59),(.172,1.577),(.174,1.392)]:
                layer=[]
                for theta in np.linspace(-1.887,1.96,21):
                    along=.072+i*.149+u+.051*cos(theta)
                    unit0=Y*cos(theta)+Z*sin(theta)
                    layer.append(mix(a,b,along)+(r-.063*i)*R*unit0)
                plate.append(layer)
            g.rings(plate,OX if i else '68412b',A,LEATHER,False,False,True)
            seam(g,plate[4],ANTIQUE,A,.006*k,GOLD)
            for j in (2,5,10,15,18):
                th=mix(-1.887,1.96,j/20)
                pin(g,plate[3][j],.009*k,GOLDEN,A,Y*cos(th)+Z*sin(th),False)
    else:
        p=mix(a,b,.264)
        g.cord([p-arm*.012*k,p+arm*.025*k],[1.338*R,1.306*R],saddle,A,LEATHER,17,1,Z)
        for theta in (-1.446,-.722,.0,.722,1.446):
            n=Y*cos(theta)+Z*sin(theta)
            pin(g,p+n*1.316*R,.009*k,GOLDEN,A,n,False)

def extra(g,c,t,pad):
    k=c.k;w=c.weight
    g.mark("front")
    if c.key=='tengu' and t==ROBE:
        # Twin rows of feather embroidery follow the breast.
        for s in (-1.,1.):
            for i in range(6):
                x=i/5.
                q=.807-.082*i
                start=c.section(q,s*.117,pad+.016*k)
                tip=c.section(q+.072,s*(1.054-.447*x),pad+.014*k)
                bend=c.section(q+.029,s*(.695-.337*x),pad+.036*k)
                g.cord([start,bend,tip],[.0019,.012*k,.001],'85c4ea' if not i%2 else '7c8fc4',w,FEATHER,7,4,Y)
                g.cord([start+Z*.007,bend+Z*.007,tip+Z*.004],[.001,.003,.001],CHAMP,w,LACE,5,3)
        for j in (0,1):
            pts=[c.section(.394+.31*abs(a)**.844+.066*j,a,pad+.026*k) for a in np.linspace(-1.,1.,25)]
            g.cord(pts,.0026*k,brass,w,GOLD,5)
    if c.key=='kobold_hero' and t==LEATHER_COAT:
        points=[]
        norms=[]
        for i in range(25):
            f=i/24.;theta=mix(-1.118,.798,f)
            p=c.section(mix(.271,.869,f),theta,pad+.015*k)
            points.append(p);norms.append(X*sin(theta)+Z*cos(theta))
        strap(g,points,norms,.036*k,'422128',w,k,(2,17,23))
        for index,j in enumerate((5,9,13)):
            p=points[j]+norms[j]*.023*k
            orient=ry(mix(-1.118,.798,j/24))@rz(-.536)
            g.lathe([(-.041,.008,.008),(-.031,.016,.016),(.013,.016,.016),(.022,.01,.01),(.034,.01,.01)],
               ['fe782d','66d3f3','e583cc'][index],w,IRIS,10,p,orient)
            g.lathe([(-.018,.017,.017),(-.002,.017,.017)],OX,w,LEATHER,10,p,orient)
            g.lathe([(.019,.012,.012),(.025,.014,.014),(.03,.014,.014),(.036,.011,.011),(.041,.009,.009)],GOLDEN,w,GOLD,10,p,orient)
        for s in (-1.,1.):
            o=c.section(.229,s*1.352,pad+.024*k);f=ry(s*1.352)@rz(.432*s)
            g.lathe([(-.083,.015,.015),(-.068,.021,.021),(.061,.021,.021),(.081,.018,.018)],LINEN,w,CLOTH,12,o,f)
            for y in (-.04,.04):
                g.lathe([(y-.009,.023,.023),(y+.009,.023,.023)],OX,w,LEATHER,11,o,f)
    if c.key=='drac' and t==BASE:
        for i in range(6):
            u=.759-i*.084
            rows=[]
            for v in (-.055,-.037,.0,.047,.067):
                row=[]
                for a in np.linspace(-1.,1.,13):
                    a0=a*(.671+.226*u)
                    row.append(c.section(u+v+.094*abs(a)**1.258,a0,.019*k+cos(v*24.)*.008))
                rows.append(row)
            g.rings(rows,shade('27567d','818ba4',u*.696),w,SCALE,False,False,detail=1.,paint=lambda b,v,f,i,j,p:b*(.781+.238*sin(pi*f)+.168*cos(i*1.27)))
            seam(g,rows[1],'9bb0ad',w,.00275*k,SCALE)
        for s in (-1.,1.):
            pts=[c.section(h,s*(.672+.461*(h-.312)),.028*k) for h in np.linspace(.193,.873,18)]
            g.cord(pts,.0082*k,OX,w,LEATHER,6)
            seam(g,[p+.004*k*Z for p in pts],ANTIQUE,w,.0036*k,GOLD)
        # Vent around the sacrum. The other end of the tail stays free.
        p=c.j['Tail']-Z*.041*k
        circle(g,p,(.102*k,.084*k),.009*k,OX,'Hips',axis=-X,up=Y)
        circle(g,p-.007*k*Z,(.101*k,.083*k),.0042*k,ANTIQUE,'Hips',axis=-X,up=Y)
    if c.key=='dwarf' and t in (SCALES,PLATE,CHAIN,RING):
        for s in (-1.,1.):
            pts=[]
            for h in np.linspace(.176,.856,20):
                a=s*(.762+.168*sin((h-.31)*4.41))
                pts.append(c.section(h,a,pad+.022*k))
            g.cord(pts,[(.017*k,.009*k)]*len(pts),OX,w,LEATHER,8,1,X)
            for j in [2,8,12,17]:
                pin(g,pts[j]+Z*.009*k,.009*k,brass,w,Z,False)
    if c.key=='minotaur' and t==HIDE:
        for s in [-1.,1.]:
            for i in range(3):
                ang=s*(.657+i*.156)
                pts=[c.section(h,ang+s*.267*(h-.35),pad+.005*k) for h in np.linspace(.34,.597+.031*i,11)]
                seam(g,pts,'5f2f24',w,.0043*k,FUR)
        for j in range(3):
            o=c.section(.118,-.759+j*.153,.044*k)
            g.cord([o,o-Y*.061*k+Z*.02*k,o-Y*(.123+j*.017)*k+Z*.014*k],
                [.011,.019,.001],LINEN,w,PEARL,8,2)
            pin(g,o+Z*.011,.008,ANTIQUE,w,Z,False)
