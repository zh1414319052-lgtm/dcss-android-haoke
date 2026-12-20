"""Hero hair: continuous sculpted hairline, swept tresses with varied section,
individual wisps, tucked braid and clasp. Units follow the measured head.
"""
from blocks import *
from math import asin
def track(p,points,rad,dye,plane=Z,d=.59,n=12,k=3,accent=False):
    """Flatten a lock tangentially and keep the parting intact along bends."""
    path=spline(points,k)
    widths=spline(rad,k)
    lines=[]
    eye=plane
    rows=[]
    for i,(o,r) in enumerate(zip(path,widths)):
        t=i/(len(path)-1)
        a=unit(path[min(i+1,len(path)-1)]-path[max(i-1,0)])
        desired=unit(o-V((.0,.53,-.14)))
        eye=unit(eye*.82+desired*.18)
        b=unit(cross(a,eye))
        eye=unit(cross(b,a))
        row=[]
        for j in range(n):
            angle=tau*j/n
            height=cos(angle)+.09*cos(angle*3.+.66*sin(t*4.))
            v=o+r*(b*sin(angle)+d*eye*height)
            row.append(p.p(v))
        rows.append(row)
        lines.append(row[1])
    def tone(base,h,t,i,j,q):
        ridge=cos(t*tau)
        value=.673+.161*sin(h*2.72+.152)+.144*ridge+.059*cos(t*tau*3.+.52*sin(2.91*h))+.046*cos(t*tau*5.)
        return base*value
    p.g.rings(rows,dye,'Head',HAIR,False,True,False,paint=tone)
    if accent:
        # Fine edge strand follows the surface normal of the strand, never
        # point-sampled on the main surface (that causes stippled highlights).
        q=n-2
        tips=[]
        for j,row in enumerate(rows):
            v=row[q];o=p.p(path[j])
            tips.append(o+(v-o)*1.027)
        p.g.cord(tips,np.clip(.038*widths*float(p.unit),.000085,.00082),shade(dye,'ffe9ba',.23),'Head',HAIR,4,
                 paint=lambda b,y,t,i,j,v:b*(.603+.39*sin(y*3.25)))
def cap(p,c):
    g=p.g
    shape=[(-.447,.203,.352,-.591),(-.302,.558,.561,-.454),(-.1,.722,.793,-.285),
        (.106,.811,.845,-.179),(.314,.868,.971,-.113),(.59,.878,1.013,-.067),
        (.808,.88,1.031,-.037),(1.043,.854,.997,-.044),
        (1.192,.804,.949,-.058),(1.381,.702,.803,-.072),
        (1.552,.527,.547,-.093),(1.682,.281,.296,-.094),(1.726,.02,.039,-.08)]
    hp=spline(shape,6)
    rows=[]
    for t in np.linspace(0.,1.,24):
        row=[]
        for j in range(72):
            a=j*tau/72
            w=abs(a if a<pi else a-tau)
            line=np.interp(w,[.0,.19,.424,.691,.819,.952,1.027,1.147,1.246,1.305,1.528,1.668,1.774,2.103,pi],
                    [1.058,1.114,1.128,.989,.892,.872,.721,.445,.347,.522,.524,.382,.052,-.196,-.377])
            y=mix(line,1.724,t)
            r,d,z=[np.interp(y,hp[:,0],hp[:,q]) for q in (1,2,3)]
            a=a+.039*sin(4.*t+.4)*sin(a*2.3)*sin(t*pi)
            relief=(.011*sin(a*18.-2.1*t)+.012*sin(a*32.+t*3.11))*sin(t*pi)
            x=sin(a)*(r+relief)
            co=cos(a)
            front=.114*sin(2.*w)**2*max(.0,co)*smooth((1.53-y)/.311)
            row.append(p.p((x,y,z+co*(d+relief)+front)))
        rows.append(row)
    g.rings(rows,c,'Head',HAIR,False,True,False,paint=lambda b,h,t,i,j,v:
        b*(.69+.159*sin(h*3.49)+.062*cos(23.*tau*t+8.6*h)+.043*cos(t*53.*tau-1.28*h)))
def wisps(p,shade0,elf=False):
    # Framing locks part off centre, break across temple and tuck behind ears.
    for s in (-1.,1.):
        for j in range(4):
            f=j/3.
            base=[(.581*s,.867+.304*f,.57-.14*f),(.729*s,.756+.41*f,.585-.21*f),
                ((.819+.024*f)*s,.711+.304*f,.364-.188*f),(.861*s,.682+.201*f,.108-.14*f),
                (.827*s,.649+.141*f,-.361-.103*f),(.622*s,.597+.275*f,-.69),(.068*s,.988,-1.003)]
            track(p,base,[.038,.109,.106,.121,.122,.114,.023],lit(shade0,.902+.063*j),unit(Z+X*.774*s),.584,10,3,j==1)
        # Exposed cheekbone beneath a soft curl. Uneven lengths and tips.
        v=1. if s>0 else 0.
        a=[(.57*s,1.03,.681),(.756*s,.733,.565),(.789*s,.478,.392),(.757*s,.223,.375),
            (.694*s,.028,.362),(.708*s,-.176+.067*v,.312),(.759*s,-.293+.046*v,.261)]
        track(p,a,[.066,.086,.074,.051,.039,.019,.001],lit(shade0,.984),unit(Z+X*s),.703,10,4,True)
        path=[(x+s*(.031+.039*sin(j*.856)),y+.046,z+.104-.056*sin(j*1.45)) for j,(x,y,z) in enumerate(a)]
        path[-1]=(.58*s,-.244+.19*v,.514)
        track(p,path,[.011,.023,.011,.012,.009,.006,.001],lit(shade0,1.087),Z,.832,6,3)
        # Lower layers behind the ear, swept upward to the clasp.
        for j in range(4):
            h=.124*j
            pts=[(.783*s,.491-h,-.036),(.839*s,.333-h,-.281),(.652*s,.188-h,-.703),
                 (.445*s,.284-h,-.962),(.229*s,.654-.122*j,-1.046),(.112*s,.989,-.934)]
            track(p,pts,[.096,.111,.161,.158,.143,.056],lit(shade0,.847-.038*j),unit(X*s-Z),.516,10,3,j==1)


def cresting(p,c):
    elf=p.key=='elf'
    # Each lock runs from the part to the nape. The crest follows the
    # curvature of the skull, with a looser fold toward the cheek.
    for s in (-1.,1.):
        count=8 if s<0 else 6
        for j in range(count):
            f=j/(count-1.)
            inward=cos(f*pi*.5)
            crest=sin(f*pi*.5)
            a=.196-.171*f if not elf else -.063+.116*f
            lift=.048*sin(3.67*j+s)
            r=.133+.019*sin(2.14*j+s)
            h=.972-lift+.192*f-(.14*(1.-f) if elf and s>0 else .0)
            flow=[(a+s*.013,h,.821), (a+s*.079,h+.074,.921-.084*f),
                 (a*.89+s*(.263*inward+.04),h+.119+.228*f+lift,.966-.246*f),
                 (a*.621+s*.527*inward,1.029+.536*crest+lift,.889-.358*crest),
                 (a*.29+s*.765*inward,.992+.703*crest+lift,.64-.443*crest),
                 (s*.864*inward,.919+.798*crest,.394-.543*crest),
                 (s*.887*inward,.824+.739*crest,.091-.616*crest),
                 (s*.821*inward,.814+.498*crest,-.428-.327*f),
                 (s*.51*inward,.905+.276*f,-.801-.197*f),(.101,1.111,-1.031)]
            if s<0:
                for i in (2,3,4,5):
                    x,y,z=flow[i]
                    flow[i]=(x,y-(.176 if not elf else .079)*inward**4,z+.024)
            if s>0 and j==count-1:continue
            for i in range(2,9):
                x,y,z=flow[i];wave=.035*sin(1.243*i+.471*f+s)
                flow[i]=(x+wave,y+.023*cos(i*2.13+f),z+.023*sin(i*1.627+s*.421))
            track(p,flow,[.025,.066,r*.709,r,r*1.135,r*1.217,r*1.22,r,r*.933,.017],
                  lit(c,(1.+.059*cos(1.46*j))*(.851+.092*crest)),Z,.542,12,3,j%3==0)
    # Escaped locks split into tapered ends rather than a flat fringe.
    if not elf:
        t=[(.052,1.119,.917),(-.191,1.064,1.037),(-.426,.968,.987),(-.639,.827,.839),
           (-.703,.589,.715),(-.683,.381,.581),(-.699,.193,.529)]
        track(p,t,[.033,.103,.081,.058,.032,.021,.002],lit(c,1.131),Z,.644,12,4,True)
        for i in range(4):
            path=[(x-.029*i+.05*sin(i*1.954+j*1.12),y+.046*cos(j*.682+i*2.56),z+.061-.017*i+.023*cos(j+i))
                  for j,(x,y,z) in enumerate(t)]
            path[-1]=(-.596-.043*i,.247+i*.107,.56+.02*i)
            track(p,path,[.019,.008,.018,.023,.014,.008,.001],lit(c,1.11+.029*i),Z,.663,7,3)
    for s in (-1,1):
        arc=[(.493*s,1.066,.852),(.673*s,.932,.764),(.759*s,.756,.571),(.724*s,.513,.51),
             (.682*s,.312,.525),(.66*s,.136,.552),(.723*s,-.129,.487),(.799*s,-.283,.271)]
        track(p,arc,[.031,.071,.067,.062,.053,.045,.032,.003],lit(c,1.097),Z,.583,12,4,True)
        thin=[(x-s*.04*cos(j*.814),y-.095,z+.079) for j,(x,y,z) in enumerate(arc)]
        track(p,thin,[.013,.017,.017,.014,.012,.01,.007,.001],lit(c,1.18),Z,.742,6,4)
def braid(p,c):
    # Compact pinned plait on the left keeps the quiver throat clear.
    o=V((.204,1.188,-1.042))
    p.oval(o,(.402,.389,.368),lit(c,.57),HAIR,18,11)
    for i in range(3):
        a=[];r=[]
        for j in range(54):
            h=j/53.
            t=tau*(1.18*h+.186)
            f=5.*t+i*tau/3.
            x=.333+.058*cos(f)
            a.append(o+V((sin(t)*x,.976*cos(t)*x,-.216+.099*sin(f)+.082*cos(t+.871))))
            r.append(.057+.063*sin(h*pi)**.584)
        track(p,a,r,lit(c,.928+.103*i),-Z,.89,9,1,True)
    for i in range(8):
        t=i*tau/8
        path=[]
        for f in np.linspace(.0,1.,7):
            v=.226+.247*sin(f*pi)
            u=t+1.27*f
            path.append(o+V((v*sin(u),v*cos(u),.361-.634*f)))
        track(p,path,[.101,.123,.152,.167,.127,.076,.039],lit(c,1.018-.136*sin(i*1.237)**2),unit(X*sin(t)+Y*cos(t)),.656,10,3)
    for z in (.127,.204):p.ring(o+Z*z,.465,.021,GOLDEN)
    p.ring(o+Z*.165,.467,.043,'19716a')
    for t in np.linspace(.0,tau,10,endpoint=False):
        pt=o+V((.498*cos(t),.496*sin(t),.165))
        p.oval(pt,(.026,.026,.031),GOLDEN,GOLD,7,5)
    p.ring(o-Z*.377,.147,.023,GOLDEN)
    p.gem(o-Z*.387,(.113,.147,.081),'24977f')
def tiara(p,c):
    for s in (-1.,1.):
        p.cord([(.0,.789,.937),(s*.241,.836,.913),(s*.512,.873,.778),(s*.754,.916,.597),
                (s*.88,.846,.348),(s*.931,.782,.083)],[.012,.024,.023,.046,.022,.01],CHAMP,GOLD,7,3)
        p.cord([(.0,.837,.941),(s*.11,.867,.927),(s*.166,.983,.926)],[.014,.023,.008],GOLDEN,GOLD,7,3)
        for j in range(4):
            h=j*.154
            track(p,[(.584*s,.633,-.524),(.81*s,.339,-.634+h),(.897*s,.032,-.441+h*.81),
               (.97*s,-.289,-.37+h),(.832*s,-.578,-.48+h),(.731*s,-.747,-.684+h)],
                [.135,.197,.209,.147,.086,.006],lit(c,1.02-.037*j),unit(-Z+X*s),.523,11,3,j%2==0)
    p.gem((0.,.791,.965),(.067,.093,.043),'e44a24')
def make(p):
    p.g.mark('crown')
    if p.key=='dwarf':
        iron(p)
        return
    c='b97b3c' if p.key=='human' else 'eee1d7'
    cap(p,c)
    wisps(p,c)
    cresting(p,c)
    if p.key=='human':braid(p,c);goldleaf(p,c)
    else:tiara(p,c)


def goldleaf(p,c):
    for s in (-1.,1.):
        if s>0:
            # tightly plaited temple lock. Brass cuff at the end.
            knots=[(.681,.912,.715),(.824,.857,.584),(.907,.832,.261),
                  (.948,.846,-.094),(.847,.87,-.492),(.638,.96,-.806),(.419,1.086,-.977)]
            axis=spline(knots,8)
            for i in range(3):
                path=[]
                for j,q in enumerate(axis):
                    v=j/(len(axis)-1.)
                    a=6.31*pi*v+tau*i/3.
                    path.append(q+Y*.05*sin(a)+unit(q*V((1.,.0,1.)))*.04*cos(a))
                track(p,path,[.048]*len(path),lit(c,1.04+.076*i),X,.782,7,1)
            o=V((.928,.818,.172))
            p.cord([o+.044*Z,o+.024*Z,o-.033*Z,o-.049*Z],[.089,.105,.098,.093],GOLDEN,GOLD,12,1,Y)
            p.gem(o+X*.099,(.045,.059,.024),'2a9275',ry(pi*.5))
        for i in range(2):
            a=[(.849*s,.886,.306),(.881*s,.721,.251),(.838*s,.337,.206),
               (.796*s,.239,.239),(.727*s,.053,.318),(.71*s,-.104,.291),(.781*s,-.236,.206)]
            arc=[(x+s*i*.04,y+.047*sin(i*1.32+j*.631),z+.021*j) for j,(x,y,z) in enumerate(a)]
            track(p,arc,[.064,.084,.071,.046,.028,.014,.002],lit(c,.936+.106*i),X*s,.716,8,3)
def iron(p):
    c='43211b'
    p.oval((0.,.843,-.206),(.993,.893,1.03),lit(c,.861),HAIR,29,16)
    p.oval((0.,.314,-.528),(.962,.863,.74),lit(c,.764),HAIR,27,13)
    for j in range(17):
        a=(j-8)/8
        z=abs(a)
        phase=sin(j*5.171)
        b=sin(j*1.803)
        x=a*.867
        h=.948+.089*cos(3.47*a)+.039*phase
        path=[(x*.97,h-.219*z,.738-.257*z),
              (x+.02*b,h+.173-.191*z*z,.893-.383*z*z),
              (x*1.021+.107+.018*phase,1.382+.042*b-.427*z*z,.779-.302*z*z),
              (x*1.12+.131,1.631-.425*z*z+.04*phase,.42-.063*z),
              (x*1.185+.056,1.713-.537*z*z,-.168-.066*z),
              (x*1.202-.067,1.469-.384*z*z,-.761+.167*z*z),
              (x*1.094+.077,1.084-.361*z,-1.084+.277*z),
              (x*.977,.668,-1.203+.231*z),(x*.794,.427,-1.205+.319*z),(.607*a,.11,-1.107+.218*z)]
        w=1.+.131*sin(3.62*j+.4)
        track(p,path,V([.042,.102,.136,.15,.172,.172,.161,.134,.163,.116])*w,
            shade(c,'956147',.118+.343*sin(j*1.429)**2),Z,.697,10,4,j%2==0)
    for s in [-1.,1.]:
        for i in range(8):
            v=i/7.
            path=[(.727*s,.723+.299*v,.683),(.876*s,.781+.292*v,.537),
                  (1.011*s,.671+.385*v,.238),(1.041*s,.556+.468*v,-.103),
                  (1.051*s,.502+.407*v,-.416),(.921*s,.304+.378*v,-.744),
                  (.77*s,.217+.206*v,-.982),(.631*s,-.168,-.897)]
            track(p,path,[.018,.117,.136,.126,.156,.128,.136,.017],shade(c,'bea886',.092+.484*sin((i+1)*.447)**4),X*s,.597,9,3,i in (1,4))
        for j in range(4):
            w=.128*j
            track(p,[(.861*s,.827,.376-w),(1.014*s,.902-w,.011-w),
                  (1.052*s,.747-w,-.361-w),(.991*s,.481-w,-.71-w*.47),
                  (.932*s,.211-w,-.871),(.867*s,-.131-w,-.784)],
                  [.071,.116,.162,.167,.134,.003],lit(c,1.13+.28*j),X*s,.776,10,3,True)
            track(p,[(.54*s,.946,.615),(.694*s,.937-w*.32,.673),
                 (.819*s,.766-w*.156,.562),(.929*s,.636-w*.13,.474),
                 (.979*s,.429,.391)], [.023,.037,.04,.031,.002],shade(c,'c7aea8',.219+.175*j),Z,.52,8,2)
