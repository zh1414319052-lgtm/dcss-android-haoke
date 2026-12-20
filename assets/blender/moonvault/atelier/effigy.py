"""Continuous cheek, jaw, brow, orbital, lip and nasal topology in the
head bind space. Albedo uses measured landmarks on each character's own
painted skin. The profile and the light response are carried by the mesh.
"""
from blocks import *
from scipy.interpolate import PchipInterpolator
from math import atan2

# Chin to crown: height, zygomatic width, facial plane, occiput, temporal sweep.
# Feature heights are common local sculpt landmarks, independent of texture.
SHAPE=[
(-.726,.036,.549,.467,.41),(-.693,.186,.719,.301,.381),
(-.632,.312,.799,.159,.378),(-.566,.388,.814,.008,.358),
(-.502,.46,.816,-.128,.331),(-.438,.517,.827,-.251,.346),
(-.36,.591,.834,-.381,.326),(-.233,.668,.861,-.541,.294),
(-.114,.723,.864,-.667,.259),(.012,.759,.861,-.761,.241),
(.168,.785,.866,-.842,.226),(.282,.791,.849,-.881,.216),
(.397,.792,.836,-.916,.189),(.538,.793,.882,-.939,.193),
(.672,.801,.909,-.944,.209),(.835,.804,.905,-.929,.232),
(1.031,.785,.859,-.89,.261),(1.224,.729,.761,-.808,.295),
(1.376,.627,.614,-.687,.334),(1.497,.503,.447,-.568,.383),
(1.59,.318,.261,-.413,.442),(1.654,.039,-.023,-.127,.48)]
BRIDGE=[(-.182,.003,.109),(-.131,.018,.094),(-.098,.066,.082),
(-.061,.153,.104),(-.019,.236,.12),(.027,.263,.13),(.083,.24,.123),
(.187,.178,.103),(.307,.108,.098),(.418,.074,.111),
(.529,.046,.134),(.621,.016,.137),(.721,.0,.182)]
def interpolator(points):
    a=V(points)
    return PchipInterpolator(a[:,0],a[:,1:])
def bell(t,mid,width):return np.exp(-((t-mid)/width)**2)
def face_profile(p):
    sk=V(SHAPE)
    if p.key=='elf':
        sk[:,1]*=.982-.069*np.exp(-((sk[:,0]+.463)/.261)**2)
        sk[:,2]+=.014
    if p.key=='dwarf':
        sk[:,1]*=1.191+.306*np.exp(-((sk[:,0]+.441)/.268)**2)
        sk[:,2]*=1.07
        sk[:,3]*=1.048
    curve=interpolator(sk)
    nose=interpolator(BRIDGE)
    def relief(x,y):
        # a single bridge, transition to the alar groove, nostril and philtrum
        x=np.abs(x)
        h,r=nose(np.clip(y,-.182,.721)).T
        h*=.823 if p.key=="human" else .858
        r*=.92
        if p.key=="dwarf":r*=1.642;h*=1.244
        z=h*np.exp(-np.power(x/r,2.2))
        z+=bell(x,.121,.054)*(.067*bell(y,-.034,.084)-.009*bell(y,-.077,.018))
        z-=bell(x,.086,.039)*bell(y,-.073,.024)*.027
        z+=bell(x,.046,.031)*bell(y,-.152,.059)*.015
        # convex lips including the bow and a slight rise at the corners
        v=y+.281-.027*(x/.255)**2
        mask=np.exp(-(x/.223)**4)
        z+=mask*(.052*bell(v,.038+.011*bell(x,.071,.061),.046)
            +.062*bell(v,-.048,.046)-.016*bell(v,0.,.014)-.015*bell(v,-.13,.051))
        z-=.013*bell(x,.249,.05)*bell(v,.0,.063)
        # supported cheeks, inset eyes, eyelid bulge, brow and temple
        z+=.047*bell(x,.457,.251)*bell(y,.102,.19)
        z-=.012*bell(x,.488,.188)*bell(y,-.241,.257)
        z-=.077*bell(x,.354,.252)*bell(y,.382,.18)
        z+=.065*bell(x,.347,.188)*bell(y,.366,.106)
        z+=.022*bell(x,.334,.223)*bell(y,.553,.107)
        z-=.025*bell(x,.652,.07)*bell(y,.548,.159)
        if p.key=='dwarf':
            z+=.11*bell(x,.186,.107)*bell(y,-.049,.094)
            z+=.074*bell(x,.354,.301)*bell(y,.517,.109)
            z-=.023*bell(x,.441,.317)*bell(y,.33,.102)
            z+=.045*bell(x,.606,.193)*bell(y,.163,.232)
        elif p.key=='elf':
            z+=.024*bell(x,.556,.182)*bell(y,.067,.187)
            z-=.014*bell(x,.343,.192)*bell(y,-.314,.181)
        return z
    def front(x,y):
        r,z,back,power=curve(np.clip(y,sk[0,0],sk[-1,0])).T
        u=np.minimum(.99999,(x/r)**2)
        return z+(z-back)*.5*((1.-u)**power-1.)+relief(x,y)
    return curve,relief,front

def skin(p,uv_fn):
    g=p.g;g.mark('sculpt')
    curve,relief,front=face_profile(p)
    p.depth=front
    # Fine loops at lip contact, canthus, nostril and eyelid. Coarser coverage
    # on the cranium. No intersecting lip or nostril primitives.
    heights=np.unique(np.r_[V(SHAPE)[:,0],np.arange(-.61,-.414,.047),
        np.arange(-.4,-.156,.017),np.arange(-.145,.144,.017),
        np.arange(.157,.623,.021),np.arange(.681,1.434,.087)])
    theta=np.r_[np.linspace(-pi,-1.259,15,endpoint=False),np.linspace(-1.259,-.267,20,endpoint=False),
        np.linspace(-.267,.267,23),np.linspace(.267,1.259,21)[1:],np.linspace(1.259,pi,16)[1:-1]]
    last=None
    for i,y in enumerate(heights):
        r,z,back,power=curve(y)
        co=np.cos(theta);si=np.sin(theta)
        x=r*si
        # transition to side skull before reaching a vertical tangent
        a=np.maximum(.0,co)
        z0=.5*(z+back)
        remap=np.clip((a-.16)/.22,0.,1.)
        remap=remap*remap*(3.-2.*remap)
        side=co*1.45/(1.+.45*co*co)
        b=side*(1.-remap)+remap*np.power(a,power*2.)
        depth=z0+b*(z-z0)+relief(x,np.full_like(x,y))*remap
        row=[]
        for angle,x0,z1 in zip(theta,x,depth):
            ux,uy,paint=uv_fn(x0,y,angle,z1)
            shade0=rgb(p.skin)*(.85+.17*clamp(z1+.19))
            row.append(g.vertex(p.p((x0,y,z1)),shade0,'Head',17,(ux,uy),paint))
        if last is None:g.cap(row,True)
        else:g.bridge(last,row)
        last=row
    g.cap(last)


def ranger(x,y,angle,z):
    # unit measurements in hunter pigment, normalized per pixel centre
    t=abs(x)
    yref=np.interp(y,[-.727,-.644,-.48,-.335,-.281,-.171,-.077,.019,.186,.366,.516,.601,.831,1.126],
                     [1147.,1119.,1037.,957.,911.,851.,786.,740.,631.,513.,435.,398.,281.,129.])
    lift=.046*bell(abs(x),.19,.129)*bell(y,.535,.073)
    yref+=lift*549.
    yref+=.008*bell(t,.338,.189)*bell(y,.466,.163)*549.
    xscale=np.interp(y,[-.62,-.281,-.127,.021,.189,.356,.487,.617,.866,1.067],
                     [556.,596.,583.,572.,536.,525.,534.,521.,502.,462.])
    xscale-=29.*bell(y,.378,.166)+24.*bell(y,-.045,.085)
    xscale+=21.*bell(y,-.264,.122)
    ux=(627.+x*(xscale-146.*smooth((t-.591)/.283)))/1254.
    fade=smooth((1.34-abs(angle))/.31)*smooth((y+.731)/.131)*smooth((1.132-y)/.171)
    yref+=14.*bell(y,.535,.146)
    fade*=smooth((width_at(y)-t)/.102)
    return ux,yref/1254.,fade

def width_at(y):
    return np.interp(y,[-.719,-.642,-.533,-.423,-.242,-.108,.123,.42,.726,.99],
                      [.237,.293,.403,.481,.536,.578,.655,.688,.667,.552])

def ears(p):
    g=p.g;g.mark("auricle")
    elf=p.key=='elf'
    for s in (-1,1):
        if elf:
            outline=[(.731,.473,.117),(.96,.609,.038),(1.211,.707,-.121),(1.407,.842,-.216),
               (1.23,.544,-.108),(1.079,.221,-.013),(.936,.037,.016),(.818,-.021,.051),(.746,.062,.087),(.731,.473,.117)]
            o=V((.916,.301,-.044))
        else:
            outline=[(.699,.465,.132),(.771,.535,.123),(.874,.566,.099),(.942,.499,.027),(.93,.291,.026),
                     (.883,.131,.058),(.803,.011,.104),(.733,-.016,.148),(.708,.023,.17),(.699,.465,.132)]
            o=V((.803,.249,.021))
        rows=[]
        for scale,tune in ((.025,.011),(.34,.036),(.55,.046),(.723,.042),(.872,.061),(.943,.044),(1.,.006),(.887,-.05),(.426,-.084),(.012,-.111)):
            row=[]
            for v in spline(outline,3)[:-1]:
                x,y,z=mix(o,v,scale)
                row.append(p.p((x*s,y,z+tune)))
            rows.append(row)
        g.rings(rows,p.skin,'Head',SKIN,True,True,s<0,paint=lambda b,u,t,i,j,v:
                  shade(p.shadow,b,.372+.67*smooth((u+.01)/.36))*(.932+.126*cos(t*tau)))
        p.cord([(s*.762,.072,.142),(s*.818,.179,.126),(s*.808,.309,.128),
                (s*.864,.421,.117),(s*(1.067 if elf else .869),.494,.066)],
               [.009,.024,.023,.017,.005],shade(p.skin,'ffe2c8',.18),SKIN,8,3)
        loc=V((s*(.824 if elf else .767),.056,.142))
        p.ring(loc,(.059,.085),.012,GOLDEN,unit(V((.678,0.,-.735*s))),Y)
        p.oval(loc+V((s*.011,.019,.029)),(.032,.032,.025),CHAMP,GOLD,10,6)
        jewel=loc+V((s*.037,-.147,.002))
        p.cord([loc+V((0.,-.073,.0)),jewel],[.012,.023],GOLDEN,GOLD,7)
        p.gem(jewel,(.032,.069,.031),p.c.jewel)
def sculpt(p):
    if p.key=="dwarf":
        skin(p,brann);captain(p);return
    p.skin='eaae83' if p.key=='human' else 'f7caba'
    p.shadow='b56650' if p.key=='human' else 'be756d'
    skin(p,ranger if p.key=='human' else aurelia)
    ears(p)


def aurelia(x,y,angle,z):
    t=abs(x)
    yref=np.interp(y,[-.727,-.644,-.48,-.335,-.281,-.171,-.077,.019,.186,.366,.516,.601,.831,1.126],
                  [1172.,1139.,1051.,975.,923.,871.,787.,746.,652.,532.,436.,399.,312.,138.])
    xscale=np.interp(y,[-.62,-.281,-.127,.021,.189,.356,.487,.617,.866,1.067],
                     [527.,581.,596.,597.,541.,508.,532.,541.,531.,497.])
    ux=(627.+x*(xscale-86.*smooth((t-.607)/.26)))/1254.
    yref+=21.*bell(t,.231,.16)*bell(y,.574,.073)+18.*(t-.285)*bell(y,.354,.138)*3.7
    fade=smooth((1.331-abs(angle))/.312)*smooth((y+.711)/.133)*smooth((1.093-y)/.247)*smooth((width_at(y)-t+.017)/.109)
    return ux,yref/1254.,fade


def brann(x,y,angle,z):
    yref=np.interp(y,[-.726,-.409,-.281,-.195,-.063,.0,.198,.362,.541,.667,.886,1.157],
                 [1008.,869.,763.,721.,619.,574.,488.,417.,348.,296.,172.,48.])
    sx=np.interp(y,[-.626,-.278,-.061,.066,.151,.29,.452,.617,.821,1.19],
                 [424.,433.,516.,504.,454.,414.,397.,414.,429.,415.])
    fade=smooth((1.42-abs(angle))/.293)*smooth((1.101-y)/.167)
    return (627.+x*sx)/1254.,yref/1254.,fade

def captain(p):
    from coiffure import track
    g=p.g;g.mark('whiskers')
    h='4f261a'
    for s in [-1,1]:
        p.oval((s*.971,.122,-.013),(.177,.233,.112),'c37e54',SKIN,15,8,rz(-s*.34))
        p.oval((s*1.01,.136,.051),(.1,.156,.063),'864129',SKIN,13,6,rz(-s*.34))
        p.ring((s*1.044,-.075,.063),(.078,.115),.024,CHAMP)
        # Sideburns in staggered clumps, breaking to individual tapered wisps.
        for i in range(4):
            u=i/3.
            track(p,[(s*.887,.694,.184-.13*u),(s*.934,.392,.361-.178*u),
                  (s*.909,.192,.373-.189*u),(s*.917,-.062,.477-.154*u),
                  (s*.946,-.339,.653-.172*u),(s*.882,-.635,.719-.133*u),
                  (s*.664,-.976-.046*u,.81-.164*u)],
                [.092,.096,.148,.174,.153,.133,.015],shade(h,'b09278',.365*(1.-u)),unit(X*s+Z),.702,10,3)
        for i in range(9):
            u=i/8.
            co=cos(u*1.47);si=sin(u*1.47)
            x=si*s
            rise=.278*u
            z=co*.738+.263
            base=[(x*.774,-.287+rise,z-.131),(x*.783,-.343+rise,z+.02),
                  (x*.87,-.489+.217*u,z+.137),(x*.926,-.687+.165*u,z+.231),
                  (x*.84,-.936+.118*u,z+.331),(x*.619,-1.197+.138*u,.625*co+.726),
                  (x*.572,-1.354+.181*u,.542*co+.917)]
            if i==0 and s<0:continue
            base=[(x+s*.036*cos(2.389*j+.472*i),y+.018*sin(i*2.39),z+.043*cos(1.662*j+.422*i)) for j,(x,y,z) in enumerate(base)]
            track(p,base,[.084,.144,.161,.164,.146,.141,.009],shade(h,'aa6140',.183+.292*sin(i*1.617)**2),
                unit(X*x+Z*co),.822,12,4,i%3==0)
        for j in range(4):
            u=j/3.
            t=[(s*.055,-.147,1.117),(s*.173,-.198,1.111),(s*.354,-.266-.077*u,1.147),
               (s*.569,-.309-.161*u,1.078),(s*.782,-.284-.165*u,.921),
               (s*.871,-.179-.223*u,.849),(s*(.934+.079*u),-.251-.123*u,.796)]
            track(p,t,[.043,.124,.126,.124,.095,.056,.003],shade(h,'b6602d',.583-.126*j),Z,.931,11,3,j==1)
        # Raised outer brow, kept just off the upper lid.
        for j in range(3):
            a=[(s*.153,.493+.011*j,.982),(s*.241,.507+.024*j,1.033),
               (s*.416,.583+.026*j,.993),(s*.644,.627+.021*j,.908),(s*.795,.611+.01*j,.76)]
            track(p,a,[.004,.019,.031,.039,.003],shade('431d16','bb8d69',.13*j),Z,.431,8,2)
        for j in range(14):
            u=(j+.51)/14.
            f=sin(1.163*j)
            x=.872*s*sin(u*1.637)
            z=.79*cos(1.416*u)
            path=[(.867*x,-.249+.123*u,z+.24),(.951*x,-.394+.15*u,z+.39),
                  (x,-.571+.139*u,z+.498+.026*f),(.88*x,-.877+.139*u,z+.579),
                  (.76*x,-1.169+.11*u,z+.682),(.687*x,-1.302+.12*u,z+.703)]
            track(p,path,[.013,.031,.033,.024,.018,.002],shade(h,'deb598',.137+.206*f*f),Z,.72,7,3)
    g.mark("beard_rings")
    for s in (-1,0,1):
        y1=1.412-.194*abs(s)
        for j in range(3):
            points=[]
            for i in range(15):
                t=i/14.;a=t*3.06*pi+tau*j/3.
                points.append((.53*s+.088*sin(a)-.097*s*t,-.557-(y1-.557)*t,
                    1.201-.145*abs(s)+.294*t+.059*cos(a)))
            p.cord(points,.064,shade(h,'bc7841',.253*j),HAIR,8,2)
        o=V((s*.44,-y1+.076,1.473-.149*abs(s)))
        v=unit(Y-.294*Z)
        p.cord([o+.074*v,o-.076*v],.156,ANTIQUE,GOLD,12,1,X)
        for y in (-.068,.052):
            p.cord([o+y*v,o+(y+.018)*v],.171,CHAMP,GOLD,12,1,X)
        p.gem(o+Z*.146,(.046,.063,.031),'f07b22')
        p.cord([o-.074*v,o-.162*v,o-.263*v],[.14,.101,.009],lit(h,1.14),HAIR,10,3)
