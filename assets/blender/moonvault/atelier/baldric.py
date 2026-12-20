"""Bow case, suspension, shoulder mantle and fastenings. No transparent planes."""
from blocks import *

# local +Y along shaft, +Z away from wearer. Shared profile for all sizes.
def radius(y):
    t=clamp((y+.325)/.54)
    return (.058+.049*t,.043+.025*t)
def casepoint(y,a,d=.0):
    w,h=radius(y)
    return V(((w+d)*sin(a),y,(h+d)*cos(a)))
def vanish(g,p,axis,z,r,c):
    g.cord([p-axis*r,p+axis*r],r,c,None,GOLD,8,axis=z)
def shaft(g,top,bot,tip=True,dye='269a86',quality=1,phase=0.):
    top=V(top);bot=V(bot)
    a=unit(top-bot)
    b=aim(a,X if abs(dot(a,X))<.83 else Z)
    x,y,z=b.T
    p=top
    def section(lo,hi,r,col,m=FELT):
        g.cord([p-y*lo,p-y*hi],r,col,None,m,7,axis=x)
    g.cord([bot,p-.166*y,p-.02*y,p],[.006,.0068,.006,.0062],'ca8540',None,LEATHER,7,axis=x)
    section(.17,.159,.0079,GOLDEN,GOLD)
    section(.158,.029,.007,'723223')
    section(.03,.008,.0075,LINEN)
    section(.009,-.002,.0077,GOLDEN,GOLD)
    for s in (-1,1):
        g.cord([p+x*s*.004,p+x*s*.0055+.012*y],[.0039,.0028],LINEN,None,PEARL,5)
    for i in range(3):
        t=phase+tau*i/3;style=dye if i!=0 else 'ffe2a4'
        # Feather barbs are joined at the rachis, with a shallow helical turn.
        def pts(f,width):
            center=p+(-.158+.129*f)*y
            d=t+.21*f
            return [center+(x*sin(d)+z*cos(d))*r+(y*.01 if j else ZERO) for j,r in enumerate([.0054,width])]
        rows=[pts(f,v) for f,v in [(0.,.0066),(.207,.014),(.376,.018),(.54,.019),(.574,.014),(.59,.019),(.703,.021),(.752,.016),(.768,.021),(.902,.022),(1.,.021)]]
        g.rings(rows,style,None,FEATHER,False,False,paint=lambda b,h,t,i,j,q:b*(.68+.35*t+.144*h))
        if quality:
            g.cord([rows[i][1] for i in (0,1,2,3,6,9,10)],.00136,lit(style,1.24),None,FELT,4)
    if tip:
        g.cord([bot+y*.016,bot,bot-y*.026,bot-y*.085],[.009,.012,.021,.0005],SILVER,None,IRON,5)
        g.cord([bot+y*.02,bot+y*.009],.0098,GOLDEN,None,GOLD,7)

def arrow():
    g=Sculpt()
    # Nock at the origin, head towards +Z.
    shaft(g,(0.,.0,.0),(.0,.0,.621))
    return g
def quiver():
    g=Sculpt();g.mark("case")
    prof=[(-.342,.034,.026),(-.335,.056,.041)]+[(y,*radius(y)) for y in (-.326,-.26,-.204,-.078,.07,.129,.173,.21,.224)]
    g.lathe(prof,OX,None,LEATHER,28,caps=False,
        paint=lambda c,h,t,i,j,p:c*(.74+.45*(.6+.4*cos(t*tau*3.))+.17*h))
    # An open rolled rim, inward-facing lining and recessed bottom.
    g.lathe([(.224,.107,.068),(.2245,.098,.059),(.22,.094,.057),(.174,.091,.055),(-.30,.05,.032)],'2b1518',None,FELT,28,caps=False,
        paint=lambda c,h,t,i,j,p:c*(1.-.74*h))
    g.lathe([(-.315,.053,.036),(-.307,.054,.034)],'110f16',None,FELT,20)
    g.lathe([(-.362,.029,.020),(-.354,.051,.036),(-.34,.062,.046),(-.326,.064,.049),(-.297,.067,.051),(-.29,.059,.045)],ANTIQUE,None,GOLD,18)
    def ferrule(y,h,c,add=.005,m=GOLD):
        rows=[]
        for v,s in ((-1.,.0),(-.75,add),(.58,add*1.07),(.87,add),(1.,.0)):
            v=y+v*h*.5;x,z=radius(v)
            rows.append((v,x+s,z+s))
        g.lathe(rows,c,None,m,24,caps=False,paint=lambda b,h,t,i,j,p:b*(.68+h*.57+.083*cos(t*tau*4.)))
    # Structured front panel. Saddle stitches run along both turned edges.
    ys=[-.287,-.265,-.233,-.196,-.149,-.117,-.055,.0,.04,.097,.123,.145,.192,.212]
    rows=[[casepoint(y,a*.12,.0022) for a in range(-7,8)] for y in ys]
    g.rings(rows,'834528',None,LEATHER,False,False,paint=lambda b,y,t,i,j,q:b*(.77+.28*sin(t*pi)+.063*cos(y*pi*5)))
    for s in (-1.,1.):
        g.cord([casepoint(y,.84*s,.003) for y in ys],.0036,'e4a15c',None,LEATHER,5)
        for j in range(13):
            y=-.258+.03*j
            g.cord([casepoint(y,s*.714,.0033),casepoint(y+.016,s*.718,.0033)],.00195,'f7c77c',None,LACE,4)
        for k in (0,1):
            path=[(-.244,.03),(-.149,.32),(-.102,.29),(-.06,.12),(-.016,.12)] if k==0 else [(.014,.16),(.051,.39),(.083,.28),(.100,.16),(.121,.02)]
            g.cord([casepoint(y,a*s,.0046) for y,a in path],[.001,.0032,.003,.002,.001],GOLDEN,None,GOLD,5,2)
    for y in (-.337,-.303):ferrule(y,.013,GOLDEN,.01)
    for y in (-.221,.129):
        ferrule(y,.049,'3e2222',.008,LEATHER)
        ferrule(y-.019,.007,ANTIQUE,.011)
        ferrule(y+.019,.007,ANTIQUE,.011)
        for s in (-1.,1.):
            pin(g,casepoint(y,.46*s,.01),.0068,GOLDEN,None)
            ring=casepoint(y,s*1.8,.008)
            circle(g,ring,(.021,.018),.0048,GOLDEN,None,axis=Z,up=Y,n=12)
    ferrule(.183,.06,'125c57',.005,LEATHER)
    ferrule(.158,.011,GOLDEN,.008)
    for i in range(16):
        a=tau*i/16
        pts=[casepoint(.168+.029*(j%2),a+(j-1)*pi/16,.0061) for j in range(3)]
        g.cord(pts,.0026,GOLDEN,None,GOLD,4)
    # Rim is hollow all the way around.
    g.lathe([(.203,.105,.068),(.209,.114,.073),(.224,.115,.074),(.231,.113,.071),(.232,.098,.059),(.226,.094,.056),(.213,.094,.056)],GOLDEN,None,GOLD,26,caps=False)
    g.mark("clasp")
    c=casepoint(-.025,0.,.005)
    g.prism(c,(.043,.056,.014),ANTIQUE,None,GOLD,8)
    g.prism(c+.009*Z,(.034,.044,.014),'16443f',None,STONE,8)
    crest(g,c+.022*Z,.047,CHAMP,None,spikes=8,gem='5cfbe8')
    # Each shaft is actually inside the tube. Points narrow towards the foot.
    # Open leather keepers for the next shaft. They grip its outside edge,
    # leaving the other arrows undisturbed as the drawing hand pulls away.
    g.mark("keepers")
    for ypos in (.185,.022):
        x0=.146+.067*(ypos-.18)
        root=V([x0,ypos,.009])
        g.cord([casepoint(ypos,pi*.5,-.009),root-X*.012],[(.022,.025),(.019,.019)],OX,None,LEATHER,11,1,Z)
        for s in [-1,1]:
            r=V([(-.015,.0,.006*s),(-.007,.0,.012*s),(.004,.0,.012*s),(.009,.0,.0098*s)])
            g.cord(root+r,[(.015,.005),(.014,.005),(.014,.004),(.014,.002)],BROWN,None,LEATHER,9,2,Y)
            pin(g,root-.012*X+s*.013*Z,.0051,GOLDEN,None,s*Z,False)
    nocks=[]
    for i in range(7):
        a=tau*i/6+.136
        x,z=(cos(a),sin(a)) if i!=6 else (0.,0.)
        y=.491+.045*cos(i*2.83)
        end=(.089*x,y,.055*z)
        base=(.026*x,-.263,.014*z)
        g.mark("shaft"+str(i));shaft(g,end,base,False,'269f91' if i%2==0 else 'c05328',1,i*.31)
        nocks.append(end)
    g.meta['nocks']=nocks
    return g

def strap(g,arr,normals,r,pigment,w,scale=1.,nails=(),stitch=True):
    """Fold both edges inward. Support for curved body straps and keeper loops."""
    points=V(arr)
    sec=[]
    for i,(p,z) in enumerate(zip(points,normals)):
        d=unit(points[min(len(points)-1,i+1)]-points[max(0,i-1)])
        x=unit(cross(d,z))
        f=unit(cross(x,d))
        R=r if isinstance(r,(float,np.floating)) else r[i]
        sec.append([p+x*R*s+f*h*scale for s,h in ((-1,-.004),(-1,.001),(-.88,.0045),(.0,.005),(.88,.0045),(1,.001),(1,-.004))])
        if i in nails:pin(g,p+f*.005*scale,.007*scale,GOLDEN,w,f)
    g.rings(sec,pigment,w,LEATHER,False,False,
        paint=lambda b,h,t,i,j,p:b*(.68+.41*sin(t*pi)+.12*cos(7.*h)))
    for idx in (2,4):
        line=[row[idx] for row in sec]
        g.cord(line,.00225*scale,LIGHT,w,LEATHER,5)
        if stitch:
            for i in range(0,len(line)-1):
                a=V(line[i]);b=V(line[i+1]);n=int(.5+np.linalg.norm(b-a)/(.022*scale))
                for j in range(n):
                    g.cord([mix(a,b,(j+.19)/n),mix(a,b,(j+.78)/n)],.00254*scale,'d8af78',w,LACE,4)
def yoke(c,plate=False):
    """Fixed to Spine2 at the nape. Weight the front strap down the spine.
    Two saddles bear on top of the mantle and hold the quiver clear of cloth.
    """
    g=c.make();q=c.qs;k=c.k;P=(.027 if plate else .014)*k
    S='Spine2';H=c.shroud;B=c.ref[2]-c.back;ref=c.ref
    g.mark("shoulder")
    # Up around the right shoulder, following the crown of the trapezius.
    sx=c.ox-c.arm*.627
    mouth=c.qp(.0,.129,.0)
    foot=c.qp(.0,-.221,.0)
    rear=V((sx,H+.009*k,B+.029*k))
    arr=[rear];ns=[-Z]
    for i in range(9):
        a=pi*i/8
        y=H+k*(.009+.085*sin(a))
        v=mix(B+.061*k,c.neck[2]+c.d*.86+P,(1.-cos(a))*.5)
        arr.append(V((sx,y,v)));ns.append(-cos(a)*Z+sin(a)*Y)
    for i in range(15):
        t=i/14
        u=mix(c.u(H-.018*k),.32,t)
        a=mix(-.63,1.033,t)
        pad=P+k*(.01+.006*sin(pi*t))
        pt=c.section(u,a,pad)
        if i==0:pt[0]=sx
        arr.append(pt);ns.append(Z*cos(a)+X*sin(a))
    for i in range(1,17):
        t=i/16
        u=mix(.32,.366,t)
        a=mix(1.033,pi-.04,t)
        pt=c.section(u,a,P+.009*k)
        if t>.649:
            contact=c.qp(0.,-.221,-radius(-.221)[1]-.006)
            dest=contact.copy()
            dest[2]=B+.011*q
            dest[0]+=.009*q
            v=smooth((t-.649)/.351)
            pt=mix(pt,dest,v)
            pt[2]-=.019*k*sin(pi*v)
        arr.append(pt);ns.append(Z*cos(a)+X*sin(a))
    t0=len(arr)-1
    # Shoulder pad, tapered strap and pierced brass slide.
    def bearer(p):
        # As it turns the waist, gradually join the same rigid fixture. The
        # stitched end and its saddle share an anchor through every spine bend.
        far=smooth((c.ref[2]-p[2]-.034*k)/(.07*k))
        return wblend(c.weight(p),S,far)
    strap(g,arr,ns,[k*(.031-.009*smooth(i*.073)) for i in range(len(arr))],BROWN,bearer,k,(3,7,12,19,21,28))
    for idx in (13,15):
        d=unit(arr[idx+1]-arr[idx-1])
        f=unit(ns[idx])
        h=unit(cross(d,f))
        p=arr[idx]+f*.009*k
        g.cord([p-h*.03*k,p+h*.03*k],.0048*k,GOLDEN,c.weight,GOLD,6)
        if idx==13:
            for s in (-1,1):
                g.cord([arr[idx+i]+ns[idx+i]*.009*k+unit(cross(unit(arr[idx+i+1]-arr[idx+i-1]),ns[idx+i]))*.03*s*k for i in range(3)],.004*k,GOLDEN,c.weight,GOLD,6)
    g.mark("saddles")
    # A second pair of straps in the same rigid frame as the case. Keep
    # the lower strap outside the back plane even under full draw.
    for n,(y,p0) in enumerate(((.129,rear),(-.221,arr[t0]))):
        contact=c.qp(0.,y,-radius(y)[1]-.006)
        near=contact.copy();near[2]=B+.018*q
        near[0]=mix(near[0],p0[0],.21)
        g.cord([near+.020*Z*q,near,.5*(near+contact),contact-.014*q*Z],
            V([[.049,.029],[.047,.03],[.046,.026],[.048,.026]])*q,OX,S,LEATHER,10,axis=c.qr[:,0])
        if n:
            near+=.03*Y*q
        anchors=[p0,mix(p0,near,.35)-Z*.01*q,mix(p0,near,.76)-Z*.01*q,near-Z*.012*q]
        strap(g,anchors,[-Z]*len(anchors),.022*q,'5e331f',S,q,(1,),False)
        for s in (-1.,1.):
            v=c.qp(s*(radius(y)[0]+.008),y,-.009)
            mid=c.qp(s*(radius(y)[0]+.021),y,-.035)
            x=near-c.qr[:,0]*(-.039*s*q)
            g.cord([x,mid,v],[.011*q,.012*q,.008*q],BROWN,S,LEATHER,8,2)
            g.cord([x-.008*q*Z,mix(mid,v,.48)-.006*q*Z],.004*q,ANTIQUE,S,GOLD,5)
    return g

def longbow():
    """String and limb vertices share a boundary condition in loom.gdshader.
    Tip offsets in metres from the centre of the grip. The shot runs along -X.
    """
    g=Sculpt()
    g.mark("handle")
    g.cord([(0.,-.125,0.),(0.,-.077,0.),(.0,0.,0.),(0.,.083,0.),(0.,.141,0.)],
           [.034,.027,.028,.027,.036],'52251b',None,LEATHER,12,2,X)
    for i in range(9):
        y=-.091+i*.022
        pts=[(.029*cos(t),y+.012*sin(t),.029*sin(t)) for t in np.arange(11)*tau/11]
        g.roll(pts,.003,ANTIQUE if i%4==0 else '90572a',None,LEATHER if i%4 else GOLD,5)
    for s in [-1,1]:
        g.mark("limb")
        p=V([(.0,.107*s,.0),(-.011,.175*s,0.),(.016,.25*s,0.),(.064,.335*s,0.),(.132,.414*s,0.),(.191,.511*s,0.),(.208,.62*s,0.),(.177,.679*s,0.),(.134,.717*s,0.)])
        r=V([(.032,.031),(.038,.036),(.032,.028),(.023,.022),(.019,.02),(.016,.017),(.012,.012),(.011,.01),(.002,.002)])
        g.cord(p,r,BROWN,None,LEATHER,12,3,X,detail=3.)
        for side in (-1.,1.):
            g.cord(p+V([[0.,0.,rad*side] for rad in r[:,1]]),r[:,0]*.25,ANTIQUE,None,GOLD,6,3,X,detail=3.)
        g.cord(p-V([[rad,0.,0.] for rad in r[:,0]]),r[:,0]*.29,'1e393a',None,LEATHER,7,3,Z,detail=3.)
        for i in (0,1,5,6,7):
            pt=p[i];d=unit(p[i+1]-p[max(0,i-1)])
            x=max(r[i])+.005
            g.cord([pt-d*.016,pt-d*.01,pt+d*.016,pt+d*.021],[x*.92,x,x,x*.89],GOLDEN,None,GOLD,10,1,Z,detail=3.)
        for face in (-1,1):
            for j in range(3):
                mid=p[1]+Y*(j*.023*s)+Z*.037*face
                g.cord([mid+V((-.024,.017*s,0.)),mid,mid+V((.024,.017*s,0.))],[.001,.004,.001],CHAMP,None,GOLD,5,detail=3.)
        # Serving at either tip is rigid. The two bowstring segments meet at nock.
        g.cord([p[6],(.208,.092,.0)],.00335,LINEN,None,LACE,6,1,Z,detail=4.)
    # A small horn rest supports the shaft above the bow thumb.
    g.mark("rest")
    g.cord([(0.,.077,-.018),(.0,.079,-.037),(.0,.083,-.052)],
           [(.019,.012),(.013,.008),(.007,.004)],ANTIQUE,None,GOLD,9,2,X)
    return g
