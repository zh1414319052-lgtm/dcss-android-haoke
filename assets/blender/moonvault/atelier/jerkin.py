"""Field garments over a fitted torso. Each layer follows a seam curve on the
same body surface, so straps and belt loops follow bending at the lower ribs.
"""
from blocks import *
import doublet as dbl
S="Spine2"
oak='743e27';sienna='884c2d';saddle='5c3021';deep='291a20';thread='e1b978';brass='c9924a'
edge='311e1b';bronze='8e5229';iron='475364';silver='9b9887'
def seam(g,points,c,w,thickness=.003,kind=LEATHER):
    g.cord(points,thickness,c,w,kind,5,1,caps=False)
def weave(g,c,top,bottom,dye,pad,mat=LEATHER,start=-pi,end=pi,steps=36,n=5,trim=True):
    rows=[]
    for j in range(n):
        v=j/(n-1.);points=[]
        for i in range(steps+1):
            a=mix(start,end,i/steps)
            h=mix(bottom(a),top(a),v)
            d=pad(h,a) if callable(pad) else pad
            points.append(c.section(h,a,d+c.k*(.0012+.0027*sin(v*pi))))
        rows.append(points)
    g.rings(rows,dye,c.weight,mat,False,False,paint=lambda b,u,t,i,j,v:
        b*(.714+.296*u+.084*sin(t*7*pi+.72*u)+.149*sin(pi*u)))
    if trim:
        seam(g,rows[0],edge,c.weight,.0039*c.k)
        seam(g,rows[-1],bronze if mat==LEATHER else brass,c.weight,.0028*c.k,GOLD)
    return rows
def buttons(g,c,pts,dye=GOLDEN):
    for p in pts:
        pin(g,p,.0056*c.k,dye,c.weight,unit((p-c.axis(p[1]))*V((1.,0.,1.))),False)
def mantle(g,c,main,leather,robe):
    # Folded asymmetrical scarf. The throat remains visible above the lining.
    k=c.k
    neck=c.neck
    rows=[]
    for j in range(11):
        v=j/10.
        pts=[]
        for a in np.linspace(-pi,pi,43):
            co=cos(a);si=sin(a)
            y=neck[1]+k*(-.077-.064*max(.0,co)**3+.016*si+v*(.119+.047*max(.0,co)**3)-.031*max(0.,co)**2*v)
            x=.061+.047*(1.-v)+.035*(1.-v)**2
            z=.057+.058*(1.-v)**1.54
            crease=(.009*sin(v*4.4*pi+1.72*si)+.004*sin(a*3.+v*3.6))
            x+=crease;z+=crease
            pts.append(neck+V((x*si*k,(y-neck[1]),(z*co-.009+.025*max(0.,co)**3*(1.-v))*k)))
        rows.append(pts)
    g.rings(rows,main,S,CLOTH,False,False,False,paint=lambda b,u,t,i,j,v:b*(.736+.131*u+.11*sin(t*tau+u*15.)+.178*sin(pi*u)))
    seam(g,rows[0],c.lining,S,.004*k,CLOTH)
    seam(g,rows[-1],main,S,.004*k,CLOTH)
    seam(g,rows[-2],thread if not robe else CHAMP,S,.0019*k,LACE)
    # An engraved sunburst secures the top corner on the bow side.
    p=rows[3][26]
    r=ry(.648)
    g.oval(p+r@V((.0,.0,.003)),(.032,.034,.012),saddle,S,LEATHER,14,6,r)
    o=p+r@V((.0,.0,.011))
    circle(g,o,.026,.003,brass,S,axis=r[:,0])
    crest(g,o,.031*k,GOLDEN,S,axis=r[:,0],spikes=8,gem=c.jewel)
def fitted(g,c,t):
    k=c.k
    is_ranger=c.key=='human'
    leather=t==dbl.LEATHER_COAT
    robe=t==dbl.ROBE
    hide=t==dbl.HIDE
    dye=c.cloak if not leather else '174d43' if is_ranger else c.base
    g.mark("chest")
    # Neck target lies just below the base of the skull.
    neck,head=c.neck,c.focus
    R=.049*k if is_ranger else .045*k
    points=[c.axis(c.y(.82)),c.axis(c.y(.938)),neck,mix(neck,head,.39),mix(neck,head,.72),head+.009*Y*k]
    weights=[(c.shoulder-.027*k,S),(neck[1],'Neck'),(head[1]-.028*k,'Head')]
    g.cord(points,[(R*1.74,R*1.28),(R*1.53,R*1.17),(R*1.097,R*1.059),
            (R*.931,R*1.008),(R,R),(R*1.133,R*1.073)],
        'd18e65' if is_ranger else 'edb4ab',lambda p:span(weights,p[1]),SKIN,19,2,X,
        paint=lambda b,h,t,i,j,v:b*(.68+.156*sin(2.89*h)-.063*cos(t*tau)))
    rows=[]
    for h,*_ in c.rows:
        pts=[]
        for i in range(41):
            a=(i/40.-.5)*tau
            ripple=.00293*sin(a*9.+1.74*sin(h*12.))+.00236*cos(16.*a-1.26*h)
            pts.append(c.section(h,a,k*(.0013+ripple)))
        rows.append(pts)
    g.rings(rows,dye,c.weight,CLOTH,False,False,paint=lambda b,u,t,i,j,p:
          b*c.rows[i][4]*(.935+.089*sin(t*13.73*pi+.62*u)+.062*sin(t*31*pi+u*1.032)))
    g.mark("front")
    if leather or hide:
        # Curved laminated plackart. Cut away beneath both arms.
        def top(a):return .835-.073*sin(a)**6-.013*cos(4*a)
        def foot(a):return .11+.026*sin(a)**2
        def pit(a):return .477+.076*abs(sin(a))
        tone=saddle if hide else oak
        weave(g,c,top,foot,tone,.007*k,steps=48,n=22,trim=False)
        for j in range(3):
            f=lambda a:.204+.104*j+.046*cos(2.*a)+.028*abs(sin(a))
            r=weave(g,c,lambda a:f(a)+.113,lambda a:f(a)-.027,lit(saddle,1.064+.096*j),(.015-.0011*j)*k,
                     steps=38,n=6,trim=True)
            buttons(g,c,[r[2][i] for i in (11,15,23,27)],brass)
        top_rows=weave(g,c,top,pit,lit(sienna,.978),.012*k,steps=48,n=13)
        for s in (-1.,1.):
            def welt(x):
                path=[]
                for f in np.linspace(.0,1.,18):
                    h=mix(.563,.773,f);a=s*(.187+.694*f-.124*sin(f*pi)+x)
                    path.append(c.section(h,a,.0164*k))
                return path
            seam(g,welt(0.),'482821',c.weight,.0053*k)
            seam(g,welt(.043),thread,c.weight,.00154*k,LACE)
            buttons(g,c,welt(.246)[1::4])
            # Embossed flanks and front lacing, bound in dull bronze.
            pts=[c.section(.818-.437*f,s*(.758+.516*f+.041*sin(3.146*f)),(.0174+.0032*cos(4.724*f))*k) for f in np.linspace(0.,1.,19)]
            seam(g,pts,deep,c.weight,.007*k)
            seam(g,[a+X*s*.004*k for a in pts],brass,c.weight,.0032*k,GOLD)
        for j in range(4):
            a=.124+.032*j
            for s in (-1.,1.):
                h=.258+j*.074
                u=[c.section(h,a*s,.021*k),c.section(h+.032,.0,.025*k),c.section(h+.063,-a*s,.021*k)]
                buttons(g,c,u[::2],ANTIQUE)
                g.cord(u,.0033*k,edge,c.weight,LEATHER,5,2)
        lining=weave(g,c,lambda a:.913-.186*abs(cos(a))**4,lambda a:.811-.191*abs(cos(a))**4,
              dye,.019*k,CLOTH,steps=44,n=8)
        seam(g,lining[1],'ca9d61',c.weight,.0021*k,LACE)
    else:robe_front(g,c,robe)
    mantle(g,c,dye,leather,robe)
    return dye


def robe_front(g,c,robe):
    k=c.k;w=c.weight
    for index,s in enumerate((-1.,1.)):
        cols=[]
        for j in range(7):
            pts=[];f=j/6
            for h in np.linspace(.185,.884,25):
                a=s*((.082+f*.302)*(.626+.34*h)+.43*smooth((h-.54)/.42))
                pts.append(c.section(h,a,(.008+.005*sin(pi*f))*k))
            cols.append(pts)
        g.rings(list(zip(*cols)),c.base,w,CLOTH,False,False,flip=s<0,paint=lambda b,h,t,i,j,v:b*(.82+.29*sin(t*pi)))
        for j in [1,6]:
            seam(g,cols[j],GOLDEN if j==1 else c.cloak,w,.0029*k,LACE)
        if robe:
            path=[p+.005*k*Z for p in cols[2][2:18:3]]
            for v in path:g.prism(v,(.006,.011,.005),CHAMP,w,GOLD)
    if robe:
        p=c.section(.596,.0,.021*k)
        for j in range(2):
            pts=[c.section(.596+.312*v*v-.046*j*(1.-abs(v)),.705*v,.022*k) for v in np.linspace(-1.,1.,31)]
            seam(g,pts,brass,w,.00243*k,GOLD)
        g.prism(p,(.038,.072,.019),GOLDEN,w,GOLD)
        g.prism(p+.017*Z,(.021,.049,.012),c.jewel,w,IRIS)

def trail(g,c,t,dye):
    robe=t==dbl.ROBE;hard=t==dbl.LEATHER_COAT
    g.mark('split_coat')
    k=c.k
    for sign,word in [(-1.,'Right'),(1.,'Left')]:
        A=word+'UpLeg';thigh,knee=c.j[A],c.j[word+'Leg']
        def weight(p):
            z=(c.y(.096)-p[1])/(.188*k)
            return wblend(c.weight(p),A,smooth(z))
        layers=2 if hard or robe else 1
        for layer in range(layers):
            pts=[]
            for v in np.linspace(1.,0.,18):
                row=[]
                for j in range(23):
                    u=j/22;side=sin(u*pi)
                    a=mix(.137 if not layer else .496,pi-.16,u)
                    # Divided coat with cut-back fronts and pointed rear tabs.
                    length=(.771+.27*u if robe else .371+.342*u)*(.751 if layer else 1.)
                    length*=.801+(.34 if not layer else .239)*side+.074*sin(11.36*u+sign)
                    if robe:length=min(1.03,length)
                    y=mix(c.y(.162),mix(thigh,knee,length)[1],v)
                    h=c.u(y)
                    root=c.section(max(h,-.132),sign*a,(.008+.008*layer)*k)
                    root[1]=y
                    f=smooth((.079-h)/.287)
                    d=mix(thigh,knee,clamp((thigh[1]-y)/(thigh[1]-knee[1])))
                    flare=(.018*v**1.9+.0075*cos(6.*pi*u-v*2.)*v) if robe else (.005*v+.0023*sin(9.*pi*u-1.5*v))
                    width=.185-.012*f+.013*v+layer*.008
                    runout=.019+.018*v+.058*v**1.492+layer*.027
                    sx=runout+(width+flare-runout)*side**.83
                    depth=.114+.014*(1.-v)+flare+layer*.011
                    pt=V((d[0]+sign*(sx*k-c.pelvis),y,d[2]+cos(u*pi)*depth*k))
                    row.append(mix(root,pt,f))
                pts.append(row)
            surface=oak if hard and layer else c.base if layer else dye
            g.rings(pts,surface,weight,LEATHER if hard and layer else CLOTH,False,False,flip=sign<0,
                paint=lambda b,h,t,i,j,p:b*(.816+.239*sin(pi*h)-.129*cos(t*9.*pi+.44*h)+.049*sin(t*19.*pi+h)))
            seam(g,pts[0],deep,weight,.0044*k)
            seam(g,pts[1],thread if layer else brass,weight,.0027*k,LACE)
            seam(g,[a[0] for a in pts],brass if layer else c.lining,weight,.0031*k,LACE)
            if layer:
                if robe:
                    for j in (3,8,13,18):
                        f=sign*mix(.29,2.84,j/22)
                        o=pts[3][j]
                        crest(g,o,.021*k,brass,weight,axis=unit(X*cos(f)-Z*sin(f)),spikes=4)
                else:
                    for j in range(2,22,4):
                        a=mix(.49,3.,j/22)*sign
                        pin(g,pts[2][j],.0045*k,GOLDEN,weight,X*sin(a)+Z*cos(a),False)

def belt(g,c,robe):
    g.mark('belt')
    k=c.k;w=c.weight
    line=lambda a:.166-.024*sin(a+.291)
    surface=weave(g,c,lambda a:line(a)+.058,lambda a:line(a)-.052,deep,.025*k,steps=44)
    for sign in (-1.,1.):
        seam(g,surface[2+int(sign)],oak,w,.0027*k,LEATHER)
    for a in (-2.162,-1.284,-.616,.514,1.271,1.994,2.94):
        t=line(a)
        p=c.section(t,a,.032*k)
        axis=X*sin(a)+Z*cos(a)
        g.cord([p-Y*.039*k,p+Y*.036*k],(.013*k,.007*k),sienna,w,LEATHER,9,1,axis=unit(cross(axis,Y)))
        pin(g,p+axis*.006*k,.0055*k,GOLDEN,w,axis,False)
    p=c.section(line(0.),.0,.037*k)
    g.oval(p,(.047,.039,.013),oak,w,LEATHER,15,6)
    circle(g,p+.01*Z,(.041,.032),.006,brass,w)
    crest(g,p+.017*Z,.029*k,CHAMP,w,spikes=8 if robe else 4,gem=c.jewel)
    # Flapped field pouch follows the belt to the outer hip.
    a=1.396
    q=c.section(.037,a,.031*k)
    rot=ry(a)
    for x in (-.031,.031):
        path=[q+rot@V((x,-.016,.009)),q+rot@V((x,.063,.0)),c.section(line(a)+.034,a+x*5.62,.029)]
        g.cord(path,[(.009,.0045)]*3,saddle,w,LEATHER,8,2,axis=rot@X)
    g.lathe([(-.07,.052,.024),(-.051,.063,.034),(.039,.061,.032),(.056,.054,.016)],oak,w,LEATHER,14,q,rot)
    g.oval(q+rot@V((0.,.022,.023)),(.064,.034,.019),sienna,w,LEATHER,12,6,rot)
    g.cord([q+rot@V((.0,y,.041-.074*abs(y))) for y in (-.046,.004,.055)],[(.011,.004)]*3,deep,w,LEATHER,8,2,axis=rot@X)
    pin(g,q+rot@V((0.,.009,.047)),.008,brass,w,rot@Z)
def sew(g,c,t):
    dye=fitted(g,c,t)
    trail(g,c,t,dye)
    belt(g,c,t==dbl.ROBE)
    sleeves(g,c,t,dye)


def sleeves(g,c,t,dye):
    g.mark("sleeves")
    k=c.k;R=c.a
    robe=t==dbl.ROBE
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'Arm';B=side+'ForeArm';D=side+'Hand'
        a,b,d=(c.j[n] for n in (A,B,D))
        upper=unit(b-a)
        path=[];radius=[]
        for h,r,z in [(-.22,.74,.03),(-.14,1.014,.051),(-.02,1.177,.13),
                (.11,1.25,.167),(.26,1.23,.102),(.32,1.188,.052),
                (.41,1.046,-.03),(.51,1.112,-.04),(.583,1.115,-.046),
                (.699,1.029,-.062),(.731,.971,-.044),(.764,1.017,-.058),
                (.838,.934,.032),(.891,1.,-.008),(.932,.924,-.034),
                (.995,.909,.0),(1.049,.86,.043),(1.112,.923,.012),
                (1.183,1.022,-.035),(1.244,1.,-.056),(1.38,.934,-.032),
                (1.5,.824,-.012),(1.73,.677,.0),(1.911,.583,.0),(2.,.538,.0),(2.077,.481,.0)]:
            path.append((mix(a,b,h) if h<1. else mix(b,d,h-1.))+Y*z*R)
            radius.append((r*R*(.92 if h<1. else .943),r*R))
        def weight(p):
            h=dot(p-a,upper)/np.linalg.norm(b-a)
            return span([(-.246,'Spine2'),(-.05,wblend(A,'Spine2',.43)),(.149,A),(.824,A),(1.172,B),(1.629,B),(1.857,D)],h)
        inner=shade(c.base,'201b2b',.31)
        g.cord(path,radius,inner,weight,CLOTH,16,1,Z,paint=lambda b,u,v,i,j,p:
            b*(.863+.128*sin(v*6.22-.93)+.077*sin(i*4.46+v*11.)+.102*sin(v*14.+.507*u)))
        # Turned sleeve or an overlapping bow-arm pauldron. The leading plates
        # have a curved bottom edge to leave the inside of the elbow free.
        def shell(a0,a1,h,r,w,drape=0.):
            pts=[]
            for angle in np.linspace(a0,a1,23):
                sy=cos(angle);sz=sin(angle)
                along=h+w*(sy-.17*sz)
                pt=mix(a,b,along)+Y*R*(.112*(1.-h)+sy*r-drape*max(0.,-sy))+Z*R*(.99*r*sz)
                pts.append(pt)
            return pts
        if robe:
            prof=[(-.192,.841),(-.114,1.148),(.015,1.472),(.109,1.41),(.315,1.286),(.56,1.357),(.714,1.541),(.838,1.542),(.879,1.622),(.911,1.604)]
            layers=[]
            for h,r in prof:layers.append(shell(-pi,pi,h,r,-.107*h,.979*max(.0,h)**2))
            g.rings(layers,dye,A,CLOTH,False,False,s<0,paint=lambda b,h,q,i,j,v:b*(.886+.21*h+.099*sin(q*14.*pi+.526*h)))
            for j,tone in [(-3,brass),(-1,thread)]:
                seam(g,layers[j],tone,A,.003*k,LACE)
            # Short embroidered shoulder cape with its inner corner tucked
            # into the raised neck. Shoulder caps cover the knitted lining.
            hood=[shell(-2.14,2.14,x,r,.069) for x,r in [(-.255,.941),(-.18,1.264),(-.01,1.593),(.114,1.586),(.261,1.51),(.319,1.48)]]
            g.rings(hood,c.lining,weight,CLOTH,False,False,s<0)
            seam(g,hood[-1],thread,weight,.0039*k,LACE)
            seam(g,hood[-2],brass,weight,.0023*k,LACE)
            crest(g,hood[3][11]+Y*.001*k,.034*k,CHAMP,weight,axis=Z,up=X,spikes=6,gem=c.jewel)
        else:
            # Woodsmoke dyed gambeson over the darker sleeve.
            rows=[shell(-pi,pi,f,r,.0) for f,r in [(-.193,.826),(-.057,1.238),(.068,1.353),
                    (.159,1.331),(.36,1.227),(.524,1.217),(.582,1.189),(.603,1.211),(.629,1.181)]]
            g.rings(rows,dye,A,CLOTH,False,False,s<0,
                paint=lambda b,h,q,i,j,p:b*(.872+.129*sin(pi*h)+.083*sin(3.92*i+19.36*q)))
            seam(g,rows[-3],deep,A,.006*k)
            seam(g,rows[-2],brass,A,.0034*k,LACE)
            n=(3 if s>0 else 2) if t!=dbl.BASE else 1
            for j in range(n):
                v=j/max(1,n-1);height=.058+.171*j
                rad=(1.601-.1*v)-.07*(s<0)
                span0=2.11-.25*v
                stack=[]
                for x,r in [(-.174,-.181),(-.098,.0),(.023,.032),(.136,.031),(.157,.011),(.17,-.039),(.17,-.196)]:
                    stack.append(shell(-span0,span0,height+x,rad+r,.066*max(v,.4)))
                g.rings(stack,shade(oak,sienna,.787-.455*v),A,LEATHER,False,False,s<0,
                        paint=lambda b,h,q,i,j,p:b*(.88+.115*sin(pi*q)+.123*cos(1.6*i)))
                seam(g,stack[3],brass if not j else bronze,A,.0033*k,GOLD)
                for ii in (2,6,11,16,20):
                    theta=mix(-span0,span0,ii/22.)
                    pin(g,stack[2][ii],(.0061 if ii==11 else .0048)*k,thread,A,Y*cos(theta)+Z*sin(theta),False)
