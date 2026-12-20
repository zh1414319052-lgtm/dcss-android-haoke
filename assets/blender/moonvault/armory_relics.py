"""Hand tools, blades and shields. Geometry in Godot hand space, under armory.py."""
from math import atan2
pearl=(.92,.94,.968)
ice=(.602,.75,.819)
cold=(.309,.414,.535)
bronze=(.66,.344,.155)
ebony=(.166,.126,.122)
ruby=(.844,.15,.063)
goldleaf=(.99,.801,.411)
verdigris=(.069,.494,.481)
night=(.147,.206,.286)

def signed(m,points,shade,front=1):
    # Standardise the normal after reflection (right axe lip, shield reverse).
    area=sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(points,points[1:]+points[:1]))
    if area*front<0:points=points[::-1]
    m.face([p(*q) for q in points],shade)

def laminate(m,points,scale,inner,shade,facet,edgec,center=(0,0),front=.029,rear=-.032):
    # Sectioned shallow relief with a complete back and bevel around the rim.
    X,Y=center
    def row(f,d):
        return [(X+f*(x-X),Y+f*(y-Y),d) for x,y in points]
    a=row(scale,rear)
    b=row(scale,front-.013)
    c=row(inner,front)
    signed(m,a,shade,-1)
    for j in range(len(a)):
        i=(j+1)%len(a)
        m.face([p(*t) for t in (a[j],a[i],b[i],b[j])],shade)
        signed(m,[b[j],b[i],c[i],c[j]],col(edgec,1.13 if j%4==0 else .92))
        signed(m,[c[j],c[i],(X,Y,front+.005)],col(facet,1.+.064*cos(j*2.23)))
def rivet(m,x,y,z,r,c,depth=.009,n=6):
    line(m,(x,y,z),(x,y,z+depth),r,c,r*.87,n)
def lens(x,y,z,r,c,ratio=1.):
    for i in range(8):
        a=i*tau/8
        b=(i+1)*tau/8
        signed(blade,[(x,y,z+r*.52),(x+r*cos(a),y+r*ratio*sin(a),z),(x+r*cos(b),y+r*ratio*sin(b),z)],col(c,[1.22,1.46,1.06,.97,.83,.76,.59,.92][i]))

def axe_edge(side,y0,w,h,kind):
    # Profile follows the cutting edge to a fine point at the beard. The inlay
    # and the darker steel web also appear on the side facing away from camera.
    small=kind=="hand_axe"
    shape=[(.98,-.8),(1.06,-.46),(1.09,-.02),(1.02,.47),(.84,.89)] if small else [(.95,-1.18),(1.09,-.81),(1.18,-.31),(1.17,.22),(1.06,.67),(.81,1.)]
    colors=[ink,cold,steel,ice,pearl]
    def q(i,s,z):
        amount,yt=shape[i]
        compact=1.-(.48 if small else .83)*(1.-s)
        # small inward cut in lower edge of beard
        curve=(.34 if i==0 else .24 if i==1 else -.115 if i==len(shape)-1 else 0.)
        return (side*w*(.085+amount*s),y0+h*(compact*yt+4*s*(1.-s)*curve),z)
    for sign in [-1,1]:
        bands=[(.00,.045),(.286,.041),(.66,.036),(.768,.037),(.97,.004)]
        for j in range(len(bands)-1):
            a,r=bands[j]
            b,t=bands[j+1]
            for i in range(len(shape)-1):
                tint=colors[j] if j<3 else pearl
                signed(blade,[q(i,a,sign*r),q(i,b,sign*t),q(i+1,b,sign*t),q(i+1,a,sign*r)],col(tint,[.83,1.,1.2,1.08,.97][i]),sign)
        path(blade,[q(i,.666,sign*.038) for i in range(len(shape))],.0065,gold,5)
        path(blade,[q(i,.725,sign*.038) for i in range(len(shape))],.0029,night,4)
        for band in [-1.,1.]:
            path(blade,[(side*w*.147,y0+band*h*.103,sign*.048),(side*w*.388,y0+band*h*.28,sign*.045),(side*w*.435,y0+band*h*.19,sign*.044),(side*w*.637,y0+band*h*.33,sign*.041)],.0061,gold,4)
        signed(blade,[(side*w*.33,y0,sign*.049),(side*w*.47,y0+h*.138,sign*.047),(side*w*.624,y0,sign*.043),(side*w*.47,y0-h*.138,sign*.047)],goldleaf,sign)
    for i in [0,len(shape)-1]:
        for j in range(len(bands)-1):
            a,r=bands[j];b,t=bands[j+1]
            blade.face([p(*q(i,a,r)),p(*q(i,a,-r)),p(*q(i,b,-t)),p(*q(i,b,t))],col(cold,1.45 if i else .68))
    for i in range(len(shape)-1):
        blade.face([p(*q(i,.97,.004)),p(*q(i,.97,-.004)),p(*q(i+1,.97,-.004)),p(*q(i+1,.97,.004))],edge)

def bearded(key):
    begin(key)
    big=key=="greataxe"
    small=key=="hand_axe"
    h=.136 if small else (.246 if big else .213)
    w=.143 if small else (.254 if big else .235)
    y=.506 if small else (.853 if big else .64)
    r=.027 if small else .033
    bottom=-.241 if big else -.133
    color=leather if small else sea if not big else red
    tube(hilt,bottom,y+.084,r,wood if small else ebony,r*1.13,10)
    wrap(bottom+.035,.136,r+.003,8 if big else 6,color)
    wrap(y-.204,y-.103,r+.001,4,color)
    knob(bottom,r*1.45,bronze)
    for at in [bottom+.029,.13,.161,y-.206,y-.149,y-.07,y+.09]:
        hoop(at,r+.007,.018 if small else .024,bronze if at<0 else gold)
    for z in [-1,1]:
        line(blade,(0,.164,z*r),(0,y-.206,z*r*1.08),.0067,copper,n=5)
    if small:
        # A short working hatchet with flat bit, square poll, broad cheek,
        # light hickory and a looped strap, unlike the bearded war axe.
        pt=[(.04,y-.049),(-.08,y-.062),(-.23,y-.145),(-.224,y+.115),(-.086,y+.069),(.04,y+.072)]
        laminate(blade,pt,1.,.819,night,steel,pearl,(-.098,y+.014),.044,-.044)
        for z in (-1,1):
            rivet(blade,-.109,y+.032,z*.042,.023,copper,z*.009)
            path(blade,[(-.19,y-.117,z*.039),(-.196,y+.094,z*.039)],[.008,.009],edge,5)
        # Stow the wrist loop against the pommel. Its folded ends are
        # trapped under a brass ferrule on both sides of the haft.
        for side in [-1.,1.]:
            path(hilt,[(-.019,bottom+.029,.019*side),(-.032,bottom-.016,.016*side),
                (-.017,bottom-.055,.002*side),(.018,bottom-.054,.002*side),
                (.029,bottom-.013,.015*side),(.019,bottom+.029,.019*side)],
                [.008,.008,.009,.008,.008,.008],leather,7)
        hoop(bottom+.027,.041,.014,bronze)
        hoop(y-.126,.04,.048,ruby)
    else:
        axe_edge(-1,y,.272 if not big else w,.255 if not big else h,key)
    if big:
        axe_edge(1,y,w,h,key)
        lozenge(blade,[(y+.072,.032,.038),(y+.133,.057,.035),(y+.253,.002,.002)],steel,4)
    elif small:
        blade.block(.068,y,0.,.13,.112,.086,steel,.011)
        blade.block(.106,y,0.,.072,.132,.104,edge,.011)
    else:
        lozenge(blade,[(y-.063,.054,.03,.072),(y-.04,.073,.043,.078),(y+.054,.074,.04,.078),(y+.086,.038,.029,.071)],cold,7)
        blade.block(.137,y+.006,0,.038,.149,.094,bronze,.011)
        for j in [-1,0,1]:
            line(blade,(.142,y+j*.048,0),(.237-.052*abs(j),y+j*.064,0),.027,ice,.001,5)
        for side in (-1,1):
            path(blade,[(.048,y+.044*side,0),(-.023,y+.123*side,0),(-.134,y+.154*side,0)],[.021,.03,.001],gold,6)
    lozenge(blade,[(y-.117,r*1.1,.043),(y-.084,r*1.72,.058),(y,r*2.0,.068),(y+.07,r*1.75,.059),(y+.1,r*1.35,.05)],bronze,8)
    for i in [-1,1]:hoop(y+.077*i,r*1.94,.022,goldleaf,n=8)
    boss(0,y,.067,.041,ruby if big or small else jade)
    if not big:knob(y+.109,r*1.18,ice)
    finish()

for key in ["axe","hand_axe","greataxe"]:bearded(key)

def shield(key):
    begin(key)
    shade=wood
    if key=="buckler":
        outline=[(.382*cos(k*tau/24),.382*sin(k*tau/24)) for k in range(24)]
        basec=wood
        r=.143
    elif key=="tower":
        outline=[(.29,-.538),(.34,-.439),(.34,.478),(.272,.545),(.095,.563),(0,.537),(-.095,.563),(-.272,.545),(-.34,.478),(-.34,-.439),(-.29,-.538)]
        basec=red
        r=.167
    else:
        outline=[(0,-.54),(.115,-.428),(.266,-.18),(.321,.127),(.331,.329),(.177,.385),(0,.471),(-.177,.385),(-.331,.329),(-.321,.127),(-.266,-.18),(-.115,-.428)]
        basec=blue
        r=.158
    laminate(hilt,outline,1.,.91,iron,wood,cold,front=.014)
    laminate(blade,outline,1.02,.945,cold,gold if key!="buckler" else steel,edge,front=.04,rear=-.013)
    laminate(hilt,outline,.891,.841,bronze,basec,brass,front=.054,rear=.039)
    for j,(x,y) in enumerate(outline):
        if key=="buckler" and j%2:continue
        rivet(blade,x*.937,y*.937,.038,.019,goldleaf,n=6)
    if key=="buckler":
        for x in [-.213,-.111,.094,.189]:
            length=sqrt(.307**2-x*x)
            line(hilt,(x,-length,.056),(x,length,.056),.0053,burn,n=4)
        for k in range(8):
            a=(k+.5)*tau/8
            x,y=cos(a),sin(a)
            u=.066 if k%2==0 else .036
            for d in [-1,1]:
                signed(blade,[(.134*x-d*u*y,.134*y+d*u*x,.061),(.267*x,.267*y,.063),(.121*x,.121*y,.092)],gold if d==1 else bronze)
    elif key=="kite":
        for sign in [-1,1]:
            for j in range(3):
                w=.204+j*.028
                x=sign
                path(blade,[(x*.03,.025-.058*j,.067),(x*w,.14-.064*j,.068),(x*(w+.021),.199-.06*j,.067)],[.019,.025,.002],gold,5)
            for d in [-1,1]:
                signed(blade,[(.063*d,.014,.06),(0,.374 if sign>0 else -.415,.067),(0,.016,.095)],goldleaf if d==sign else bronze)
    else:
        for q in [-1.,1.]:
            blade.block(q*.248,0,.05,.061,.913,.047,cold,.01)
            for y in [-.414,-.174,.176,.407]:rivet(blade,q*.247,y,.073,.018,gold)
            blade.block(0,.28*q,.063,.087,.39,.023,bronze,.006)
            for j in range(3):
                path(blade,[(-.147,q*(.16+j*.065),.083),(0,q*(.258+j*.065),.088),(.147,q*(.16+j*.065),.083)],.0134,goldleaf,6)
    line(blade,(0.,0.,.059),(0.,0.,.088),r,night,r*1.035,14)
    line(blade,(0.,0.,.088),(0.,0.,.112),r,goldleaf,r*.91,14)
    line(blade,(0.,0.,.112),(0.,0.,.156),r*.81,cold,r*.618,12)
    line(blade,(0.,0.,.156),(0.,0.,.177),r*.625,steel,r*.513,12)
    lens(0.,0.,.178,r*.39,jade if key=="buckler" else ruby if key=="kite" else gold)
    # Heavy handle tied to two back plates, modelled for both rotations.
    for y in [-.114,.114]:
        hilt.block(0,y,-.047,.174,.066,.048,ebony,.009)
        hilt.block(0,y,-.088,.071,.054,.064,bronze,.009)
    tube(hilt,-.115,.115,.029,leather,n=8,z=-.117)
    finish()

for key in ["buckler","kite","tower"]:shield(key)

# Six distinct blade profiles. Vertex row is height, centre, half breadth and spine.
def sharpen(rows,middle=ice,gutter=cold,edgec=pearl):
    for side in [1,-1]:
        for k in range(1,len(rows)):
            def section(data):
                y,x,w,d=data
                return [(x-w,y,0),(x-w*.76,y,side*d*.62),(x-.2*w,y,side*d),(x+w*.10,y,side*d*1.05),(x+w*.74,y,side*d*.63),(x+w,y,0.)]
            a,b=section(rows[k-1]),section(rows[k])
            for j,t in enumerate([edgec,middle,gutter,col(middle,.77),edgec]):
                signed(blade,[a[j],a[j+1],b[j+1],b[j]],col(t,1.-(k%2)*.03),side)
def grip(min_y,max_y,r,c,gemc):
    wrap(min_y,max_y,r,5 if max_y-min_y<.25 else 9,c)
    hoop(min_y,r*1.16,.018,bronze)
    hoop(max_y,r*1.16,.025,goldleaf)
    knob(min_y-.043,r*1.39,gold)
    boss(0,min_y-.04,r*1.27,r*.67,gemc)
def quillon(y,h,sweep=0.,color=gold):
    for sign in [-1,1]:
        path(blade,[(0.,y,0),(sign*h*.37,y+.006,0),(sign*h*.86,y+sweep*.72,0),(sign*h,y+sweep,0)],[.032,.022,.016,.019],color,7)
        for d in [-1,1]:
            rivet(blade,sign*h*.816,y+sweep*.61,d*.015,.009,cold,depth=d*.007,n=5)
begin("dagger")
grip(-.071,.089,.023,leather,ruby)
quillon(.106,.12,.021,steel)
sharpen([(.111,0,.037,.019),(.185,.0,.05,.023),(.332,0,.037,.015),(.463,0,.002,.002)])
boss(0,.119,.029,.025,gold)
finish()
begin("jdagger")
grip(-.073,.099,.024,sea,jade)
# Forked sunset-coloured guard, with a narrow upswept blade.
for q in [-1,1]:
    path(blade,[(q*.009,.113,0),(q*.05,.146,0),(q*.105,.141,0),(q*.118,.197,0)],[.023,.019,.013,.001],gold,6)
    path(blade,[(0,.097,0),(q*.089,.112,0),(q*.121,.068,0)],[.024,.018,.003],bronze,7)
sharpen([(.114,0,.041,.016),(.184,.008,.039,.018),(.265,.018,.034,.016),(.313,.012,.044,.017),(.388,-.017,.025,.012),(.48,-.077,.001,.001)],(.71,.668,.944),(.323,.283,.541))
boss(0,.133,.027,.037,jade)
finish()
begin("rapier")
grip(-.094,.09,.023,ink,jade)
lozenge(blade,[(.039,.048,.051),(.082,.106,.101),(.12,.113,.109),(.137,.041,.042)],cold,12,tints=[.68,1.19])
hoop(.113,.117,.012,gold, n=14)
quillon(.135,.144,.008)
path(blade,[(-.118,.13,0),(-.1,-.041,0),(-.062,-.105,0),(0.,-.131,0)],[.016,.011,.009,.011],gold,6)
for z in [-1,1]:
    path(blade,[(.091,.118,0),(.131,.051,.053*z),(.067,.014,.098*z),(0.,.094,.114*z)],.0095,bronze,6)
sharpen([(.135,0,.031,.018),(.277,0,.026,.017),(.844,.0,.011,.011),(.961,0,.001,.001)])
finish()
begin("sword")
grip(-.114,.117,.027,red,blue)
quillon(.14,.183,-.063)
sharpen([(.141,0,.062,.022),(.24,0,.053,.024),(.312,0,.06,.024),(.731,0,.048,.019),(.83,0,.036,.016),(.962,0,.001,.001)])
for sign in [-1,1]:
    path(blade,[(.146*sign,.087,0.),(.052*sign,.164,0.),(0,.212,0.)],[.016,.028,.014],bronze)
    path(blade,[(0,.33,.026*sign),(0,.463,.024*sign),(0,.71,.02*sign)],[.009,.005,.001],goldleaf,5)
boss(0,.167,.031,.035,blue)
finish()
begin("greatsword")
grip(-.236,.131,.030,ebony,ruby)
# A heavy two-handed blade with broad steps, a fan guard and a
# split blue fuller. Keep the pivot and reach used by the combat grip.
quillon(.155,.283,.034,steel)
sharpen([(.145,0,.078,.034),(.277,0,.068,.037),(.304,0,.116,.04),(.379,0,.139,.046),(.449,0,.119,.045),(.947,0,.109,.036),(1.034,0,.099,.032),(1.217,0,.002,.002)],ice,night,pearl)
for sign in [-1,1]:
    path(blade,[(0.,.142,0),(sign*.142,.084,0),(sign*.247,.121,0),(sign*.293,.222,0)],[.044,.039,.042,.009],cold,7)
    path(blade,[(sign*.064,.296,0),(sign*.151,.313,0),(sign*.191,.406,0)],[.03,.034,.002],bronze)
    lozenge(blade,[(.079,.009,.007,.14*sign),(.153,.045,.043,.16*sign),(.2,.027,.028,.216*sign),(.241,.001,.001,.24*sign)],gold,6)
    for z in [1,-1]:
        path(blade,[(.016*sign,.144,.04*z),(.136*sign,.105,.038*z),(.24*sign,.132,.041*z),(.288*sign,.213,.012*z)],[.016,.01,.012,.002],gold,6)
        path(blade,[(sign*.097,.379,.033*z),(sign*.03,.454,.045*z),(sign*.022,.804,.04*z),(0,1.047,.032*z)],[.015,.012,.008,.002],gold,5)
        path(blade,[(sign*.029,.506,.045*z),(0,.411,.054*z),(.119*sign,.353,.022*z)],[.004,.018,.001],bronze,6)
boss(0,.41,.051,.032,blue)
knob(.158,.056,edge)
boss(0,.159,.062,.061,ruby)
finish()
begin("falchion")
grip(-.097,.11,.031,night,sea)
quillon(.138,.131,.003,bronze)
path(blade,[(-.129,.128,0),(-.137,-.036,0),(-.035,-.151,0),(0.,-.139,0)],[.014,.014,.017,.012],gold,7)
sharpen([(.137,0,.044,.025),(.275,.012,.05,.022),(.504,.007,.057,.019),(.649,-.012,.081,.021),(.742,-.038,.077,.015),(.847,-.099,.05,.012),(.921,-.176,.001,.001)],ice,cold)
for sign in [-1,1]:
    path(blade,[(.032,.2,.024*sign),(.042,.47,.016*sign),(.031,.63,.015*sign),(-.06,.814,.012*sign)],[.009,.007,.005,.001],gold,5)
boss(0,.136,.032,.032,sea)
finish()

def stave(lower,upper,c,r=.026):
    tube(hilt,lower,upper,r,c,n=10)
    wrap(-.118,.145,r*1.191,7,leather)
    for y in [lower+.045,-.115,.141,upper-.05]:hoop(y,r*1.314,.022,gold)
    knob(lower,r*1.37,bronze)
begin("spear")
stave(-.506,.728,oak)
tube(blade,.659,.746,.035,cold,.039,n=7)
sharpen([(.73,0,.021,.019),(.818,0,.079,.028),(.983,0,.031,.018),(1.099,0,.001,.001)],steel,night)
hoop(.735,.048,.036,goldleaf)
# Two close folded tails attached below the spearhead.
for side in [-1,1]:
    path(hilt,[(-.02,.659,side*.024),(-.082,.574,.04*side),(-.061,.487,.056*side),(-.093,.423,.061*side)],[.018,.031,.018,.001],red,5)
finish()
begin("halberd")
stave(-.633,.891,night,.032)
axe_edge(-1,.784,.177,.18,"halberd")
path(blade,[(.0,.776,0),(.102,.793,0),(.188,.697,0)],[.053,.043,.001],cold,5)
sharpen([(.815,0,.056,.029),(.932,0,.078,.032),(1.18,0,.002,.002)])
for y in [.624,.793,.879]:hoop(y,.054,.024,bronze)
boss(0,.778,.049,.041,ruby)
finish()
begin("qstaff")
# Reinforced hand wrapped ends, centre hand grip.
stave(-.777,.864,wood,.029)
for sign in [-1.,1.]:
    wrap(min(.41*sign,.628*sign),max(.41*sign,.628*sign),.041,6,col(red,.79))
    for y in [.41,.623,.648,.706]:hoop(y*sign,.043,.018,copper)
    tube(blade,sign*.711,(.861 if sign==1 else -.76),.043,steel,.041,n=8)
knob(.86,.046,brass)
finish()
begin("astaff")
# Deep set garnet in a crescent crown.
stave(-.472,.687,col(blue,.72),.029)
lozenge(blade,[(.537,.037,.037),(.611,.069,.069),(.735,.043,.043)],bronze,8)
for sign in [-1,1]:
    path(blade,[(0,.637,0),(.103*sign,.685,0),(.151*sign,.781,0),(.144*sign,.914,0),(.096*sign,.962,0)],[.024,.021,.026,.011,.001],gold,6)
    path(blade,[(.145*sign,.777,0),(.199*sign,.887,0),(.201*sign,.948,0)],[.017,.013,.001],bronze)
    path(blade,[(0.,.646,.04*sign),(0.,.728,.095*sign),(0.,.789,.097*sign)],[.021,.016,.002],goldleaf,6)
lozenge(blade,[(.672,.023,.018),(.761,.105,.098),(.867,.074,.07),(1.014,.004,.003)],(.653,.301,.849),6,tints=[1.4,1.14,.7,.46,.79,1.04])
boss(0,.602,.064,.035,jade)
finish()
begin("dstaff")
stave(-.51,.481,leather)
path(hilt,[(0,.433,.0),(-.067,.567,.003),(.018,.743,.006),(.121,.812,.018),(.167,.909,.066)],[.031,.056,.052,.036,.006],wood,9)
path(hilt,[(.0,.51,0),(.152,.627,-.037),(.186,.761,-.046),(.128,.796,.014)],[.041,.03,.021,.004],oak)
path(hilt,[(-.047,.53,.0),(-.157,.667,.003),(-.169,.828,.014),(-.102,.958,.026),(.028,1.017,.036)],[.039,.029,.021,.017,.003],oak)
lozenge(blade,[(.689,.012,.026),(.843,.112,.071),(.927,.077,.053),(1.05,.002,.003)],jade,7,tints=[.79,1.25,1.15,1.,.8,.69,.73])
for j in range(5):
    x=(-1)**j*.061
    y=.471+j*.057
    blade.gem(x,y,.051,.044,.075,sea if j%2 else verdigris,.019)
finish()
begin("crossbow")
hilt.block(0,.042,0,.12,.691,.082,wood,.028)
hilt.block(0,-.21,0,.136,.155,.112,burn,.028)
blade.block(0,.16,.046,.061,.432,.022,night,.003)
for sign in [-1,1]:
    path(blade,[(0.,.293,0.),(.172*sign,.298,.004),(.322*sign,.253,.007),(.414*sign,.168,.041)],[.039,.031,.019,.011],cold,8)
    path(blade,[(0.,.327,0.),(.172*sign,.33,.004),(.34*sign,.267,.007),(.422*sign,.168,.041)],[.01,.009,.008,.005],gold)
    line(hilt,(.414*sign,.168,.041),(.0,-.048,.076),.0049,ivory,n=5)
    blade.block(.064*sign,-.019,0,.014,.124,.074,gold,.005)
line(hilt,(0,-.095,.084),(0,.361,.084),.014,oak,n=6)
line(blade,(0,.312,.084),(0.,.479,.084),.041,ice,.001,4)
blade.block(0,.294,0,.133,.063,.121,bronze,.009)
boss(0,-.186,.055,.032,ruby)
finish()

begin("wand")
grip(-.074,.101,.021,wood,jade)
tube(hilt,.094,.385,.022,oak,.034)
for step in range(2):
    co=[]
    for t in range(21):
        a=step*pi+t*.582
        r=.021+t*.0007
        co.append((r*cos(a),.118+.013*t,r*sin(a)))
    path(blade,co,.0054,copper,5)
lozenge(blade,[(.333,.017,.016),(.414,.065,.067),(.458,.047,.048),(.501,.005,.006)],jade,6,tints=[1.13,.7,.97])
for side in [-1,1]:path(blade,[(0,.314,0),(.063*side,.401,0),(.049*side,.438,0)],[.019,.009,.002],gold)
finish()

begin("ring")
# A cast ring with the shoulders rising into an octagonal setting.
for j in range(24):
    def point(j,r,d):
        a=tau*j/24
        return p(r*cos(a),r*sin(a),d*(1.+.43*max(sin(a),0.)))
    def ridge_ring(r,d,R,D,c):
        blade.face([point(j,r,d),point(j+1,r,d),point(j+1,R,D),point(j,R,D)],c)
    ridge_ring(.12,-.027,.12,.027,gold)
    ridge_ring(.12,.027,.11,.032,goldleaf)
    ridge_ring(.11,.032,.094,.031,copper)
    ridge_ring(.094,.031,.094,-.031,gold)
    ridge_ring(.094,-.031,.11,-.032,bronze)
    ridge_ring(.11,-.032,.12,-.027,brass)
lozenge(blade,[(.102,.048,.048),(.127,.075,.065),(.141,.073,.065)],gold,8)
lozenge(blade,[(.124,.047,.041),(.145,.064,.056),(.182,.039,.036)],ruby,8,tints=[1.41,.89,.65,.75,.91,.83,1.1,.98])
for side in [-1,1]:
    path(blade,[(side*.102,.042,0.),(side*.091,.106,0.),(side*.041,.141,.036)],[.015,.024,.008],brass,6)
    lens(side*.087,.091,.022,.015,pearl)
finish()

begin("amulet")
for side in [-1,1]:
    route=[(0.,.031,-.011),(.106*side,.084,-.028),(.147*side,.123,-.017),(.156*side,.164,.008),(.093*side,.197,.024),(.0,.213,.011)]
    path(blade,route,.005,gold,5)
    for j in range(len(route)-1):
        for k in [.16,.51,.85]:
            x,y,z=[a+(b-a)*k for a,b in zip(route[j],route[j+1])]
            tube(blade,y-.007,y+.007,.0085,goldleaf,.006,6,x,z)
outline=[(.084,-.081),(.067,-.021),(0.,.046),(-.067,-.021),(-.084,-.081),(-.051,-.142),(0.,-.179),(.051,-.142)]
laminate(blade,outline,1.,.73,bronze,gold,goldleaf,(0,-.069),.017,-.017)
lens(0,-.069,.024,.053,(.134,.431,.884),1.49)
for side in [-1,1]:
    rivet(blade,.062*side,-.081,.017,.009,ice)
line(blade,(0.,-.147,0.),(0.,-.199,0.),.008,gold,n=5)
lens(0,-.194,0.,.018,pearl)
finish()

begin("warhammer")
grip(-.099,.147,.033,red,iron)
tube(hilt,.11,.643,.034,wood,.048)
blade.block(0,.591,0.,.356,.187,.144,cold,.024)
for side in [-1,1]:
    blade.block(.181*side,.591,0.,.075,.206,.192,bronze,.016)
    blade.block(.211*side,.591,0.,.047,.235,.201,steel,.015)
for q in [-1,1]:
    hoop(.591+q*.116,.075,.03,gold)
boss(0.,.591,.074,.062,ruby)
finish()

begin("maul")
stave(-.352,.796,ebony,.039)
lozenge(blade,[(.619,.191,.113),(.652,.206,.127),(.862,.211,.115),(.9,.186,.107)],band,8)
for sign in [-1,1]:
    blade.block(.17*sign,.757,0.,.045,.271,.215,steel,.009)
    blade.block(.231*sign,.757,0.,.083,.247,.194,cold,.014)
    for y in [.688,.811]:rivet(blade,.093*sign,y,.113,.02,goldleaf,n=5)
blade.block(0.,.758,0.,.084,.291,.281,copper,.01)
boss(0,.756,.141,.032,steel)
finish()

begin("warpick")
grip(-.108,.097,.031,sea,bronze)
tube(hilt,.068,.683,.032,wood)
path(blade,[(-.286,.468,0.),(-.215,.608,.0),(-.126,.672,.0),(-.024,.697,0.),(.117,.68,0.)],[.001,.028,.045,.061,.044],steel,6)
for side in [-1,1]:
    path(blade,[(-.232,.594,.021*side),(-.128,.673,.041*side),(.007,.69,.059*side)],[.001,.008,.022],brass,5)
blade.block(.13,.675,0.,.046,.124,.12,gold,.009)
blade.block(0,.676,0,.118,.16,.143,bronze,.015)
boss(0,.673,.075,.035,jade)
finish()
