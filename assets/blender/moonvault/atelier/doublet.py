"""Seven travelling outfits, cut over a common skeleton convention.
Skin the body that is visible. No pre-existing plate cuirass, tabard, helmet
or gauntlet is layered underneath a tunic.
"""
from blocks import *
from baldric import strap

BASE,ROBE,LEATHER_COAT,RING,SCALES,CHAIN,PLATE,HIDE,DRAGON=range(9)
keys=['shift','robe','leather','ring','scales','chain','plate','hide','wyrm']
def palette(c,t):
    return [
        (c.base,CLOTH,c.cloak),
        (c.cloak,CLOTH,c.base),
        ('874128' if c.key!='kobold_hero' else '753222',LEATHER,c.base),
        ('566678',MAIL,'562d28'),
        ('445571',IRON,c.lining),
        ('6d7786',MAIL,c.lining),
        ('526478',IRON,NAVY),
        ('6c3521',LEATHER,'4a2721'),
        ('28556c',SCALE,'17304e')][t]

def volume(t):
    return [.0,.004,.011,.014,.017,.017,.028,.009,.015][t]

def cut_band(g,c,h,height,dye,pad,kind=LEATHER,n=28,bead=0.,dip=.0,start=-pi,end=pi,weight=None):
    rows=[]
    angles=np.linspace(start,end,n+1)
    for off,expand in ((-.5,.0),(-.381,.003),(.31,.003),(.5,.0)):
        row=[]
        for a in angles:
            u=h+off*height-dip*max(0.,cos(a))**4
            row.append(c.section(u,a,pad+expand*c.k))
        rows.append(row)
    g.rings(rows,dye,weight or c.weight,kind,False,False,
        paint=lambda b,y,a,i,j,p:b*(.77+.36*y+.05*cos(a*tau*6.)))
    if bead>0:
        for row in [rows[1],rows[-2]]:g.cord(row,bead,GOLDEN,c.weight,GOLD,5,1,caps=False)
    return rows

def gorget(g,c,t,pad):
    k=c.k;w=c.weight
    # Skin extends inside both the neckline and the jaw.
    shoulder=c.j['Neck'];head=c.j['Head']
    r=c.a*(1.27 if c.beast else 1.064)
    p=mix(c.ref,shoulder,.44)
    span0=[(c.shoulder-.057*k,'Spine2'),(shoulder[1]+.003*k,'Neck'),(head[1]+.01*k,'Head')]
    g.cord([p,shoulder-.033*Y*k,shoulder,mix(shoulder,head,.71),head+.043*Y*k],
        [r*1.56,r*1.14,r,r*1.02,r*1.15],c.skin,lambda v:span(span0,v[1]),SKIN if not c.beast else FUR,17,2,axis=X,
        paint=lambda b,y,a,i,j,p:b*(.66+.24*sin(y*pi)+.083*cos(a*tau)))
    if t==HIDE and c.key=='minotaur':return
    color=c.base if t in (BASE,ROBE) else c.lining
    cut_band(g,c,.946,.116,color,pad+.004*k,CLOTH,30,.0,.076)
    cut_band(g,c,.997,.042,c.cloak,pad+.009*k,CLOTH,34,.0031*k,.088)
    if t in (LEATHER_COAT,BASE,ROBE,HIDE) and c.key in ('human','elf','kobold_hero'):
        # Turned standing collar and asymmetric lining, underneath a real cloak.
        rows=[]
        for j in range(4):
            row=[]
            for i in range(29):
                a=mix(.28,2*pi-.32,i/28);s=sin(a);co=cos(a)
                u=c.neck.copy()
                u[0]+=s*c.w*(.79-.043*j)
                u[1]+=k*(-.056+.039*j-.047*max(0.,co)**2-.026*s)
                u[2]+=c.d*(.985-.071*j)*co-.016*k
                row.append(u)
            rows.append(row)
        g.rings(rows,c.cloak,'Spine2',CLOTH,False,False,
            paint=lambda b,y,a,i,j,p:b*(.63+.39*y+.124*sin(5.*a*pi)))
        g.cord(rows[-1],.005*k,GOLDEN,'Spine2',GOLD,5,caps=False)
        g.cord(rows[1],.008*k,c.lining,'Spine2',CLOTH,6,caps=False)

def body(g,c,t):
    if c.key in ('human','elf') and t in (ROBE,LEATHER_COAT,BASE,HIDE):
        import jerkin
        jerkin.sew(g,c,t)
        return
    k=c.k;w=c.weight
    base,finish,line=palette(c,t)
    pad=volume(t)*k
    heavy=t in (PLATE,CHAIN,SCALES,RING,DRAGON)
    skin=t==HIDE and c.key=='minotaur'
    g.mark("chest")
    skirt=t in (ROBE,HIDE,LEATHER_COAT,PLATE,SCALES)
    rows=[]
    for idx,p in enumerate(c.rows):
        h=p[0];row=[]
        if skirt and h<.04:h=.042+h*.153
        for j in range(33):
            a=j*tau/32
            width=pad
            if t in (PLATE,DRAGON):
                width+=.01*k*max(.0,cos(2*a))*max(0.,sin((h-.41)*pi*1.6))
            if t in (BASE,HIDE,ROBE):
                width+=.004*k*(.8+.42*sin(h*11.+a))*cos(9*a+.45*sin(h*7.))
            row.append(c.section(h,a,width))
        rows.append(row)
    def volume_color(b,y,a,i,j,p):
        u=a*tau
        r=.993-.13*abs(sin(u))**4+.061*cos(u*3.)**8
        return b*r*c.rows[i][4]
    g.rings(rows,c.skin if skin else base,w,FUR if skin else finish,False,False,paint=volume_color,detail=1. if t==DRAGON else 0.)
    # Close the seat and shoulder line. No open back under the collar.
    g.cap(list(range(len(rows[0])-1)),True)
    g.cap(list(range(len(rows[0])*(len(rows)-1),len(rows[0])*len(rows)-1)))
    gorget(g,c,t,pad)
    waist=.132
    if not skirt:cut_band(g,c,-.116,.066,line,pad+.009*k,CLOTH,28,.0036*k,.0)
    # Anatomical front seams, stitched leather guards and plated courses.
    g.mark("front")
    if t in (BASE,ROBE):
        for s in (-1,1):
            path=[];stripe=[]
            for i in range(17):
                h=.141+i*.047
                a=s*(.063+.355*smooth((h-.52)*2.25))
                path.append(c.section(h,a,pad+.008*k));stripe.append(c.section(h,a+s*.119,pad+.009*k))
            g.ribbon(path,stripe,c.lining if t==ROBE else c.cloak,w,CLOTH,flip=s<0)
            g.cord(stripe,.0031*k,GOLDEN,w,GOLD,5)
        if t==ROBE:
            p=c.section(.663,.0,pad+.012*k)
            circle(g,p,.034*k,.004*k,GOLDEN,w)
            crest(g,p+.006*k*Z,.054*k,CHAMP,w,spikes=6 if c.key=='elf' else 4,gem=c.jewel)
        else:
            for j in range(4):
                u=.647+j*.057
                g.cord([c.section(u,-.185,.013*k),c.section(u,.0,.019*k),c.section(u+.05,.185,.012*k)],.004*k,LIGHT,w,LEATHER,6)
    elif t in (LEATHER_COAT,HIDE):
        if not skin:
            for s in (-1,1):
                for j in range(3):
                    pts=[]
                    for i in range(13):
                        a=s*(.103+1.379*i/12)
                        h=.327+.125*j+.119*sin(abs(a))
                        pts.append(c.section(h,a,pad+.005*k))
                    g.cord(pts,.0058*k,'52201c',w,LEATHER,6)
                    g.cord([p+Y*.006*k for p in pts],.002*k,LIGHT,w,LEATHER,4)
                    for i in [1,7]:
                        pin(g,pts[i]-.011*k*Y,.0048*k,GOLDEN,w)
            for s in (-1,1):
                path=[c.section(h,s*(.21+.562*h*h),pad+.003*k) for h in np.linspace(.19,.852,14)]
                g.cord(path,.006*k,LIGHT,w,LEATHER,6)
            cut_band(g,c,.783,.17,c.cloak,pad+.004*k,CLOTH,22,.0041*k,.083,-1.4,1.4)
        else:
            for s in (-1,1):
                path=[c.section(u,s*(u-.33)*1.69,pad+.009*k) for u in np.linspace(.27,.902,15)]
                normals=[Z*cos(a)+s*X*sin(a) for a in np.linspace(.0,1.,15)]
                strap(g,path,normals,.029*k,OX,w,k,(3,7,10))
            p=c.section(.33,0.,.033*k)
            circle(g,p,.036*k,.008*k,GOLDEN,w)
    elif t in (SCALES,DRAGON):
        # Individual overlapping scallops. Their roots follow the same three
        # spine joints as the lining, so they flex up the body in a lunge.
        for j in range(5):
            N=16 if c.wide else 13
            for l in range(N):
                a=(l+.5*(j%2))*tau/N
                h=.285+.126*j
                points=[]
                for y,r,d in [(-.075,.045,.012),(-.034,.39,.015),(.011,.508,.012),(.074,.485,.007),(.1,.408,.002)]:
                    points.append([c.section(h+y,a+t0*r*tau/N,pad+(d+.005*(1.-t0*t0))*k) for t0 in (-1.,-.51,0.,.51,1.)])
                dye='667c9b' if t==SCALES else '448795'
                g.rings(points,lit(dye,1.+.153*cos(l*4.3+j*.71)),w,IRON if t==SCALES else SCALE,False,False,detail=1. if t==DRAGON else 0.,
                    paint=lambda b,u,v,i,j,p:b*(1.22-.59*u+.132*sin(pi*v)))
                if cos(a)>.04 and j in (0,2,4):
                    pin(g,points[2][2],.0057*k,GOLDEN,w,Z*cos(a)+X*sin(a),False)
        cut_band(g,c,.859,.096,STEEL,pad+.012*k,IRON,28,.0053*k,.029)
    elif t==PLATE:
        for i in range(3):
            cut_band(g,c,.31+.093*i,.102,'63728a',pad+.005*k,IRON,26,.0036*k,.037)
        cut_band(g,c,.75,.309,'657896',pad+.009*k,IRON,36,.005*k,.073)
        for s in (-1,1):
            for j in (0,1):
                pts=[c.section(.493+.35*i/12,s*(.040+j*.174+.64*(i/12)**2),pad+.017*k) for i in range(13)]
                g.cord(pts,.0046*k,SILVER if j else GOLDEN,w,GOLD if not j else IRON,6)
        p=c.section(.69,0.,pad+.021*k)
        crest(g,p,.061*k,GOLDEN,w,spikes=8,gem=c.jewel)
    elif t in (RING,CHAIN):
        cut_band(g,c,.815,.174,line,pad+.004*k,LEATHER,28,.0036*k,.072)
        for i in range(16):
            a=tau*i/16
            pin(g,c.section(.81-.069*max(.0,cos(a))**4,a,pad+.009*k),.009*k,SILVER,w,X*sin(a)+Z*cos(a),False)
    # Leather belt, inset slide, loop, rivets and individual flapped pouch.
    g.mark("belt")
    outer=pad+.022*k
    cut_band(g,c,.149,.189,c.lining,pad+.012*k,CLOTH,32,.0)
    cut_band(g,c,waist,.128,OX,outer,LEATHER,32,.0032*k)
    for a in (-1.15,-.61,.55,1.28,2.37,-2.58):
        pts=[c.section(h,a,outer+.006*k) for h in (.053,.091,.153,.217)]
        g.cord(pts,[(.011*k,.0057*k)]*4,BROWN,w,LEATHER,7,1,unit(X*cos(a)-Z*sin(a)))
        pin(g,pts[1],.0059*k,ANTIQUE,w,X*sin(a)+Z*cos(a),False)
    p=c.section(waist,.0,outer+.006*k)
    g.prism(p,V((.048,.04,.019))*k,GOLDEN,w,GOLD,8)
    g.prism(p+.013*k*Z,V((.038,.029,.014))*k,DARK,w,STONE,8)
    crest(g,p+.026*k*Z,.033*k,CHAMP,w,spikes=4,gem=c.jewel)
    a=.992
    p=c.section(.018,a,outer+.013*k)
    rot=ry(a)
    g.lathe([(-.057,.038,.017),(-.047,.052,.028),(.012,.056,.024),(.058,.05,.018)],BROWN,w,LEATHER,10,p,rot)
    g.oval(p+rot@V((0,.021,.019)),(.055,.035,.016),LIGHT,w,LEATHER,10,5,rot)
    pin(g,p+rot@V((0,.014,.031)),.009,GOLDEN,w,rot@Z)
    import livery
    if skirt:livery.faulds(g,c,t,base,line,pad)
    livery.extra(g,c,t,pad)
    sleeves(g,c,t,base,line)

def sleeves(g,c,t,base,line):
    g.mark("sleeves")
    k=c.k;R=c.a
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'Arm';B=side+'ForeArm';D=side+'Hand'
        a,b,d=(c.j[n] for n in (A,B,D))
        upper=unit(b-a)
        # Skin on the inside of the elbow is continuous with the forearm.
        path=[];radius=[]
        for h,r in [(-.15,.46),(-.096,1.026),(.01,1.19),(.17,1.24),(.349,1.16),(.525,1.13),(.703,1.018),(.87,.893),(.955,.89),(1.,.915),(1.059,.93),(1.182,.949),(1.35,.92),(1.5,.829),(1.71,.733),(1.9,.623),(2.,.603),(2.06,.54)]:
            path.append(mix(a,b,h) if h<1. else mix(b,d,h-1.))
            radius.append((r*R,r*R*(.948 if h<1. else 1.)))
        def weight(p):
            h=dot(p-a,upper)/np.linalg.norm(b-a)
            return span([(-.23,'Spine2'),(-.04,wblend(A,'Spine2',.38)),(.154,A),(.818,A),(1.17,B),(1.829,B),(2.021,D)],h)
        naked=c.key in ['minotaur','drac'] and t in (BASE,HIDE)
        import livery
        if naked and c.key=='minotaur':
            livery.power(g,c,side,s,a,b,d,weight)
            continue
        color=c.skin if naked else line if t!=ROBE else c.base
        g.cord(path,radius,color,weight,SCALE if naked and c.key=='drac' else SKIN if naked else CLOTH,14,1,Z,
            paint=lambda b,u,v,i,j,p:b*(.74+.293*sin(pi*u)+.147*sin(v*5.+.47)-.167*(i in (0,5,7,10,16))),detail=1. if naked and c.key=='drac' else .0)
        if naked:
            if c.key=='drac':
                for i in range(3):
                    p=mix(a,b,.25+i*.243)
                    g.cord([p+R*Y*.77,p+R*(1.389*Y-.23*Z-.24*upper),p+R*(1.76*Y-.71*Z-.619*upper)],
                        [.027,.019,.001],c.skin,A,SCALE,8)
            continue
        if t==ROBE:
            # Bell-shaped outer sleeve with an open lining at the elbow.
            prof=[(.04,1.26),(.24,1.33),(.48,1.31),(.828,1.39),(1.028,1.65)]
        elif t in (PLATE,DRAGON,SCALES):
            prof=[(-.23,.81),(-.102,1.29),(.102,1.66),(.273,1.72),(.379,1.686),(.408,1.517),(.435,1.586),(.56,1.44),(.63,1.379)]
        else:prof=[(-.106,.954),(.03,1.36),(.19,1.429),(.327,1.393),(.407,1.324),(.44,1.21)]
        points=[mix(a,b,h) for h,r in prof];rad=[r*R for h,r in prof]
        kind=palette(c,t)[1]
        if t==LEATHER_COAT and side=='Left':
            # A smaller pad on the bow arm gives space for the string.
            rad=[r*.928 for r in rad]
        g.cord(points,rad,base,A,kind,16,1,Z,caps=False,detail=1. if t==DRAGON else .0)
        for i in (-2,-1):
            offset=.009 if i==-2 else .006
            near=points[i]
            g.cord([near-upper*offset*k,near+upper*offset*k],[rad[i]+.002*k,rad[i]+.005*k],
                line if i==-2 else GOLDEN,A,LEATHER if i==-2 else GOLD,16,1,Z)
        if t==ROBE and c.key=='tengu':livery.wing(g,c,s,side,t)
        if t in (PLATE,SCALES,RING,CHAIN) and c.key=='dwarf':
            livery.scaled(g,c,s,side)
        if t in (PLATE,SCALES,LEATHER_COAT):
            p=mix(a,b,.255)
            for count in range(7):
                th=(count-3)*.521
                n=unit(Y*cos(th)+Z*sin(th))
                pin(g,p+n*rad[2],.0073*k,CHAMP,A,n,False)
            if t!=LEATHER_COAT:
                g.cord([mix(a,b,.619),mix(a,b,.752)],[1.334*R,1.25*R],STEEL,A,IRON,13,1,Z)

def leggings(g,c):
    k=c.k
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'UpLeg';B=side+'Leg';D=side+'Foot'
        a,b,d=(c.j[n] for n in (A,B,D))
        g.mark("leg_"+side)
        r=min(c.pelvis*.90,c.calf*1.404)
        rows=[]
        for h,wide,deep in [(-.111,.543,.536),(-.045,.707,.672),(.054,.853,.792),(.178,.866,.932),(.37,.876,.951),(.602,.819,.92),(.834,.722,.802),(.983,.688,.79),(1.122,.703,.774),(1.271,.718,.821),(1.455,.681,.786),(1.73,.494,.592),(1.93,.432,.491),(2.,.419,.431)]:
            p=mix(a,b,h) if h<=1. else mix(b,d,h-1.)
            rows.append([p+V((wide*r*sin(t),0.,deep*r*cos(t))) for t in np.arange(14)*tau/14.])
        def weight(p):
            return span([(d[1]-.01,D),(d[1]+.066*k,B),(b[1]-.066*k,B),(b[1]+.072*k,A),(a[1]-.085*k,A),(a[1]+.033*k,'Hips')],p[1])
        color='302736' if c.key in ('elf','tengu') else '403036' if not c.beast else c.shadow
        g.rings(rows[::-1],color,weight,CLOTH if not c.beast else FUR,paint=lambda b,y,t,i,j,p:b*(.8+.226*cos(t*tau)*sin(y*pi)+.106*cos(y*47.)))
        p=mix(a,b,.54);axis=unit(a-b)
        g.cord([p-axis*.019*k,p+axis*.016*k],r*.999,OX,A,LEATHER,13,1,X)
        pin(g,p+Z*r,.0074*k,ANTIQUE,A,Z)

def boot(g,c,equipped):
    if c.key in ('human','elf','tengu','kobold_hero','drac','dwarf'):
        import chausses
        chausses.build(g,c,equipped)
        return
    k=c.k
    leggings(g,c)
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'Leg';B=side+'Foot';D=side+'ToeBase'
        a,b,d=(c.j[n] for n in (A,B,D))
        r=c.calf
        bot=max(.056*k,b[1])
        sx=float(np.linalg.norm((d-b)[[0,2]]))
        g.mark('foot_'+side)
        leather=BROWN if not equipped else STEEL
        hard=equipped
        if c.key=='minotaur' and not hard:
            for t in (-1,1):
                p=mix(b,d,.61)+t*X*.039*k
                g.lathe([(.009,.036,.088),(.019,.039,.091),(.049,.037,.087),(.094,.025,.059),(.134,.019,.039)],'2a1c22',B,LEATHER,10,(p[0],0.,p[2]))
            g.cord([b-Y*.075,b,b+.085*k*Y],[.062,.059,.068],c.shadow,A,FUR,12)
            continue
        # Plain travelling shoes. Equipped boots add high wrapped gaiters,
        # a steel shin, sabaton and extra sole instead of repainting shoes.
        width=r*(1.107 if hard else 1.012)
        e=sx*.58
        prof=[(.006,.94,1.14,e),(.021,1.,1.188,e),(.043,.99,1.178,e),(.058,.984,1.154,e),(.078,.942,1.12,e),(.091,.829,.911,e*.72),(bot+.024*k,.83,.742,e*.29),(bot+.051*k,.846,.672,0.)]
        zdist=max(sx*.79,.093*k)
        rows=[(y,x*width,z*zdist,0.,pz) for y,x,z,pz in prof]
        g.lathe(rows,OX if not hard else STEEL,B,LEATHER if not hard else IRON,14,(b[0],0.,b[2]),
            paint=lambda v,y,t,i,j,p:v*(.79+.27*sin(y*2.)+.066*cos(5*t)))
        for h in [0,.012*k] if hard else [0]:
            g.lathe([(.005+h,.938*width,1.153*zdist,0.,e),(.013+h,1.03*width,1.231*zdist,0.,e),(.028+h,1.017*width,1.223*zdist,0.,e)],
                ANTIQUE if h else DARK,B,LEATHER if not h else GOLD,14,(b[0],0.,b[2]),caps=False)
        axis=unit(a-b)
        h=.934 if hard else .487 if c.key in ('human','elf','dwarf') else .292
        heights=[(-.037,.833),(.068,.851),(.17,.901),(.42,.944),(.603,1.012),(.911,1.112),(.934,1.191),(1.,1.166)]
        g.cord([mix(b,a,z*h) for z,v in heights],[r*v for z,v in heights],leather,A,IRON if hard else LEATHER,14,1,X)
        for z,v in [(.87,1.14),(.93,1.205),(.26,.976)]:
            p=mix(b,a,h*z)
            g.cord([p-.007*k*axis,p+.007*k*axis],r*v,GOLDEN if hard and z>.92 else OX,A,GOLD if hard and z>.92 else LEATHER,14,1,X)
        if hard:
            p=mix(b,a,.862)+Z*r
            g.prism(p,V((r*.85,.078*k,.023*k)),SILVER,A,IRON)
            crest(g,p+.026*k*Z,.045*k,GOLDEN,A,spikes=4)
        else:
            pin(g,mix(a,b,1.-h*.9)+Z*r*1.19,.0086*k,ANTIQUE,A,Z,False)

def build(c,emit):
    for t,name in enumerate(keys):
        if c.key=='drac' and t!=BASE:continue
        g=c.make()
        body(g,c,t)
        g.meta.update(c.meta)
        emit(name,g)
    for flag in (False,True):
        g=c.make()
        boot(g,c,flag)
        emit('boots' if flag else 'shoes',g)
