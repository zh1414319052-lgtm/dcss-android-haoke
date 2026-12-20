"""Individual silhouettes for DCSS weapons and floor loot. Executed by armory.py."""
knotwood("spiked",True)
trident("barbed",True)

# Recurve with two different horn tips, a gold braid inset on the back and a taut string.
begin("bow")
wrap(-.119,.118,.033,6,col(red,.73))
for side in (-1,1):
    profile=[(.00,.091,.033),(-.011,.16,.047),(-.039,.249,.048),(-.089,.348,.037),(-.157,.434,.03),(-.202,.526,.024),(-.215,.607,.02),(-.188,.693,.014),(-.139,.738,.006)]
    if side<0:profile=[(x*.96,y*.94,r) for x,y,r in profile]
    arcpts=[(x,y*side,0.) for x,y,r in profile]
    path(hilt,arcpts,[r for x,y,r in profile],wood,8)
    for i in [0,1,5,6,7]:
        line(blade,arcpts[i],arcpts[i+1],profile[i][2]*1.108, gold if i in [0,5,6] else copper,profile[i+1][2]*1.114,8)
    path(blade,[(x+r*.89,y*side,0.) for x,y,r in profile[1:7]],[.011,.009,.008,.008,.006,.004],ivory,5)
    for sign in [-1,1]:
        path(blade,[(x,y*side,r*.935*sign) for x,y,r in profile[1:6]],[.01,.008,.006,.004,.002],gold,5)
    boss(-.011,.156*side,.047,.021)
    hoop(side*.098,.038,.016,gold)
line(hilt,(-.215*.96,-.607*.94,0),(-.215,.607,0),.0049,ivory,n=5)
finish()

# A compact bundle worn over the archer's right shoulder. Local +Y follows the spine.
begin("quiver")
lozenge(hilt,[(-.337,.058,.052),(-.319,.074,.053),(.19,.116,.076),(.218,.118,.078)],leather,9)
for y,r in [(-.31,.071),(.157,.114),(.217,.123)]:
    lozenge(blade,[(y-.013,r,r*.68),(y+.013,r,r*.68)],copper if y==.157 else gold,9)
for x in [-.071,0.,.071]:
    path(blade,[(x*.6,-.286,.032),(x,.226,.061)],[.004,.009],copper,4)
boss(0.,.037,.067,.036)
for i in range(6):
    x,z=.082*cos(i*2.39),.049*sin(i*2.39)
    height=.476+.046*cos(3.73*i)
    a=(x,.189,z); b=(x*1.53,height,z*1.63)
    line(hilt,a,b,.009,oak,n=6)
    line(blade,b,(b[0],b[1]+.026,b[2]),.01,gold,n=5)
    for j in range(3):
        t=2.094*j+i*.38
        def feather(h,r):return p(b[0]+r*cos(t)-x*.22*(1.-h),height-.14+.139*h,b[2]+r*sin(t))
        points=[feather(0,0),feather(.34,.029),feather(1,.038),feather(.89,0)]
        color=ivory if i%2 else col(sea,1.62)
        hilt.face(points,color);hilt.face(points[::-1],col(color,.73))
finish()

# Sling. Twisted flax, tapered woven cradle and a small lead shot.
begin("sling")
wrap(-.102,.128,.029,6)
hoop(.119,.035,.02)
knob(-.102,.033,copper)
for i in (-1,1):
    path(hilt,[(.00,.114,.012*i),(.02,.26,.023*i),(.026+.013*i,.383,.026*i),(-.009+.053*i,.504,.019*i),(-.037+.08*i,.571,0)],[.012,.011,.009,.009,.009],ivory)
lozenge(hilt,[(.525,.038,.037,-.032),(.572,.101,.066,-.028),(.609,.085,.056,-.02)],wood,9)
lozenge(blade,[(.554,.04,.04,-.025),(.617,.063,.061,-.025),(.661,.029,.029,-.025)],steel,7)
finish()

# A reinforced hand cannon with a black, recessed muzzle. Y is downrange in the mount.
begin("handcannon")
path(hilt,[(-.031,-.142,0),(0,.056,0),(.039,.132,0),(.036,.374,0)],[.056,.042,.074,.043],burn,8)
tube(blade,.067,.477,.061,band,.079,x=.082,n=12)
for y,r in [(.106,.066),(.261,.076),(.448,.088)]:hoop(y,r,.034,brass,.082)
tube(blade,.467,.486,.085,edge,n=12,x=.082)
tube(hilt,.482,.489,.057,ink,n=12,x=.082)
blade.block(.15,.159,0.,.052,.029,.025,copper)
blade.block(.17,.413,0.,.03,.015,.016,copper)
blade.arc(.019,.028,.056,.012,gold,12,vert=True)
finish()

# Hammer family. Longitudinal forged flanges on the mace. Spikes on the star.
def grip(head=.52):
    tube(hilt,-.125,head,.036,burn,.029,9)
    wrap(-.112,.211,.039,8,leather)
    knob(-.134,.048,band)
    for y in [-.087,.184,head-.056]:hoop(y,.043,.024,copper)
    tube(blade,.22,head,.029,steel,n=9)
def spines(cx,cy,cz,b):
    rows=[(-.68,5,.123),(0.,7,.528),(.68,5,.232)]
    for h,count,phi in rows:
        for i in range(count):
            a=tau*i/count+phi
            def pt(k):return cx+cos(a)*k*b*(1.-h*h)**.5,cy+h*k*b,cz+sin(a)*k*b*(1.-h*h)**.5
            line(blade,pt(.79),pt(1.5),.228*b,steel,0.,5)
begin("mace")
grip()
lozenge(blade,[(.487,.041,.041),(.545,.083,.083),(.724,.088,.088),(.804,.054,.054)],band,10)
for i in range(8):
    a=i*tau/8
    for j,(y,r,sy,sr) in enumerate([(.514,.048,.65,.138),(.65,.138,.747,.143),(.747,.143,.819,.056)]):
        def vertex(h,v,e):return p(v*cos(a)-sin(a)*e,h,v*sin(a)+cos(a)*e)
        for sign in [-1,1]:
            pts=[vertex(y,.044,.021*sign),vertex(y,r,.006*sign),vertex(sy,sr,.006*sign),vertex(sy,.044,.021*sign)]
            blade.face(pts[::sign],col(steel,.71 if sign==1 else 1.12),[.45,.98,1.,.58])
        blade.face([vertex(y,r,.006),vertex(y,r,-.006),vertex(sy,sr,-.006),vertex(sy,sr,.006)],edge)
hoop(.497,.051,.029,gold)
knob(.812,.053,brass)
finish()
begin("star")
grip(.586)
lozenge(blade,[(.516,.058,.058),(.585,.125,.125),(.679,.132,.132),(.766,.093,.093),(.79,.04,.04)],band,10)
hoop(.534,.066,.033,copper)
spines(0.,.651,0.,.137)
line(blade,(0,.77,0),(0,.887,0),.034,edge,0.)
finish()

# A short chain slung over its haft. Rigid in the carry pose, no extra bones or CPU simulation.
begin("flail")
grip(.506)
knob(.491,.041,copper)
for i,(x,y) in enumerate([(0.,.535),(-.029,.586),(-.078,.622),(-.143,.62),(-.203,.588),(-.246,.541)]):
    a=.548*i-.115
    pts=[]
    for j in range(11):
        l=.05*sin(tau*j/10)
        b=.034*cos(tau*j/10)
        r=b*(.87 if i%2 else .29)
        pts.append((x+r*cos(a)-l*sin(a),y+l*cos(a)+r*sin(a),b*(.48 if i%2 else .96)))
    path(blade,pts,.011,steel,5)
lozenge(blade,[(.239,.047,.047,-.274),(.299,.108,.108,-.274),(.403,.124,.124,-.274),(.481,.065,.065,-.274),(.516,.032,.032,-.274)],band,9)
spines(-.274,.371,0.,.12)
hoop(.484,.066,.033,brass,-.274)
finish()

# A coiled, braided lash. A conspicuous red curve is readable even at normal gameplay zoom.
begin("whip")
wrap(-.116,.231,.032,9,col(red,.57))
for y in [-.106,.112,.202]:hoop(y,.04,.032)
knob(-.134,.042,copper)
raw=[(0.,.219,0.),(.009,.39,.007),(-.005,.54,-.006),(-.082,.691,-.011),(-.186,.761,-.006),(-.305,.777,0),(-.395,.701,.004),(-.403,.584,.009),(-.326,.491,.02),(-.231,.417,.03),(-.17,.308,.02),(-.124,.173,.033),(-.164,.06,.028),(-.27,.013,.03),(-.398,.027,.027)]
for i in range(1,len(raw)):
    a,b=raw[i-1],raw[i]
    r=.026-.00134*i
    line(hilt,a,b,r,red,r*.96,7)
    to=tuple(u*.81+v*.19 for u,v in zip(a,b))
    line(hilt,a,to,r*1.038,burn,r*1.025)
for i in [-1,0,1]:line(hilt,raw[-1],(-.53,.063+i*.054,i*.034),.009,silk,.00035,5)
finish()


# Broad short blade and guard. Not the rapier used by the old fallback.
begin("shortsword")
wrap(-.084,.114,.028,7)
knob(-.108,.044,gold)
lozenge(blade,[(.08,.037,.033),(.138,.05,.045),(.186,.047,.039)],copper,8)
for s in [-1,1]:
    path(blade,[(0,.132,0),(.096*s,.129,0),(.155*s,.161,0)],[.027,.018,.011],gold,7)
boss(0,.134,.047,.026,red)
lozenge(blade,[(.148,.042,.022),(.181,.069,.021),(.533,.049,.014),(.7,.0005,.0005)],steel,4,tints=[1.4,.96,1.53,.83])
for s in [-1,1]:line(blade,(0,.179,s*.02),(0,.642,s*.004),.008,deep,.001,4)
finish()

# Pole knife with a hooked steel edge.
begin("glaive")
tube(hilt,-.596,.829,.027,wood,n=9)
wrap(-.189,.129,.033,8,burn)
for y in [-.566,-.196,.144,.607,.679,.744]:hoop(y,.036,.026,gold)
tube(blade,-.551,-.693,.037,copper,.002)
lozenge(blade,[(.689,.028,.033),(.786,.067,.036,-.018),(.972,.104,.029,-.072),(1.126,.078,.022,-.088),(1.309,.002,.002,-.046)],steel,4,tints=[1.37,.85,1.16,1.52])
line(blade,(0,.844,0),(.116,.69,0),.043,copper,.0005)
for i in [-1,1]:path(blade,[(-.012,.749,.035*i),(-.085,.964,.028*i),(-.083,1.103,.022*i),(-.046,1.275,.006*i)],[.015,.009,.006,.001],ivory)
finish()

# Missiles have their own shapes. All are centred and lie flat when placed.
begin("stones")
for i,(x,y,k) in enumerate([(-.142,-.08,.132),(.078,-.111,.116),(-.009,.094,.158),(.208,.088,.082)]):
    lozenge(hilt,[(y-k*.89,k*.46,k*.59,x), (y-k*.182,k,k*.824,x-k*.083,0.,.168),
               (y+k*.595,k*.823,k*.902,x+k*.11,0.,.224),(y+k*.87,k*.32,k*.45,x-k*.02)],col(edge,.545+i*.072),7,tints=[.69,.972,1.13,.78,1.,.91,.79])
finish()
begin("darts")
for x,y in [(-.137,.0),(0,.056),(.131,.02)]:
    line(hilt,(x,-.302+y,0),(x,.188+y,0),.016,oak)
    line(blade,(x,.118+y,0),(x,.347+y,0),.039,steel,.0003,5)
    hoop(.118+y,.03,.03,brass,x)
    for s in [-1,1]:
        points=[p(x,-.308+y,0),p(x+.054*s,-.327+y,0),p(x+.041*s,-.212+y,.009),p(x,-.148+y,0)]
        hilt.face(points,silk);hilt.face(points[::-1],col(red,1.26))
finish()
begin("javelin")
# A tied bundle for the floor and inspection stand (like the darts).
# Projectile flight uses its own single-shot mesh.
for s in [-1,0,1]:
    x=s*.141
    y=.307-(.039 if s else 0.)
    line(hilt,(-s*.026,-.631+.03*abs(s),0),(x,y+.048,0),.023,wood,n=8)
    hoop(y,.035,.042,copper,x)
    lozenge(blade,[(y+.019,.024,.023,x),(y+.052,.071,.03,x),(y+.27,.001,.001,x+s*.043)],steel,4,tints=[1.6,.76,1.22,1.48])
    path(hilt,[(x,y-.004,0),(x-.055,y-.057,.02),(x-.077,y-.092,.018),(x-.099,y-.146,.038)],[.017,.03,.019,.003],silk,5)
    hoop(y-.049,.032,.028,red,x)
    line(blade,(-s*.022,-.589+.03*abs(s),0),(-s*.038,-.697+.03*abs(s),0),.031,brass,.006,6)
for y in (-.249,-.216,-.175):
    lozenge(hilt,[(y-.013,.084,.04),(y+.015,.084,.042)],col(silk,1.26),8)
lozenge(hilt,[(-.479,.045,.042),(-.444,.049,.044)],leather,7)
finish()
begin("boomerang")
for s in [-1,1]:
    path(hilt,[(0.,.198,0),(.107*s,.141,0),(.252*s,-.058,0),(.389*s,-.156,0)],[.071,.073,.058,.037],oak)
    path(blade,[(.18*s,.042,.002),(.199*s,.012,.002)],[.071,.069],copper)
    path(blade,[(.32*s,-.107,.002),(.397*s,-.169,.002)],[.056,.039],gold)
knob(.185,.076,copper)
finish()
begin("net")
for i in range(7):
    a=i*.11-.33

    line(hilt,(a,-.348,.007), (a,.352,.0),.008 if i not in [0,6] else .018,oak,n=5)
    line(hilt,(-.344,a,-.005),(.358,a,-.005),.008 if i not in [0,6] else .018,ivory,n=5)
for sign in [-1,1]:
    for q in [-1,1]:
        line(blade,(.322*sign,.301*q,0),(.357*sign,.372*q,0),.048,band,.039)
finish()

# Wearables arranged as if laid out by an armourer. The flanks are deliberately
# narrow so they can coexist with the actor and threshold markings.
def chest(body,cloth=False):
    lozenge(hilt if cloth else blade,[(-.357,.234,.104),(-.284,.237,.118),(-.126,.196,.114),
        (.073,.263,.153),(.245,.271,.118),(.338,.141,.068)],body,12)
    for side in [-1,1]:
        line(hilt if cloth else blade,(side*.224,.219,0),(side*.391,.052,0),.124,body,.088,8)
        line(blade,(.36*side,.095,0),(.39*side,.052,0),.106,copper,.099,8)
    lozenge(hilt,[(-.265,.249,.128),(-.188,.226,.132)],burn,12)
    blade.block(0.,-.225,.123,.091,.083,.046,gold,.015)
    lozenge(blade,[(.289,.179,.092),(.349,.151,.085)],gold,12)
    lozenge(hilt,[(.328,.149,.086),(.358,.127,.074)],ink,12)
begin("leather")
chest(wood,True)
for s in [-1,1]:
    line(hilt,(.188*s,.27,.083),(.08*s,-.171,.119),.032,leather,n=5)
    for i in range(4):
        y=.248-i*.124
        line(blade,((.19-i*.03)*s,y,.103),((.19-i*.03)*s,y,.151),.013,gold,n=5)
path(hilt,[(-.007,.261,.137),(-.04,.0,.143),(.013,-.168,.12)],[.006,.008,.005],burn,5)
finish()
begin("scale")
chest(col(steel,.66))
for side in [-1,1]:
    line(blade,(.19*side,.277,.081),(.259*side,.087,.047),.045,brass,.026)
for k in range(6):
    y=-.127+k*.074
    for i in range(6-(k%2)):
        x=(i-2.5+(k%2)*.5)*.069
        z=.161-(x*x*1.38)-abs(.075-y)*.19
        blade.gem(x,y,z,.045,.055,col(steel,1.+.15*sin(i*2.2+k*6.58)),.029)
finish()
begin("plate")
chest(col(blue,1.11))
for side in [-1,1]:
    for i in range(3):
        path(blade,[(0.,-.115+.065*i,.121),(.093*side,-.036+.065*i,.146),(.247*side,.016+.078*i,.049)],[.017,.02,.022],steel)
    line(blade,(side*.272,.31,.071),(side*.398,.135,.045),.099,steel,.067)
    line(blade,(side*.38,.179,.063),(side*.403,.149,.045),.072,brass,.067)
boss(0.,.159,.15,.054,gold)
finish()
begin("robe")
lozenge(hilt,[(-.44,.328,.113),(-.334,.293,.111),(-.015,.182,.111),(.282,.201,.14),(.395,.157,.101)],(.37,.163,.598),9)
for side in [-1,1]:
    line(hilt,(.174*side,.294,0),(.371*side,.015,.023),.079,(.397,.196,.512),.115)
    line(blade,(.351*side,.043,.026),(.372*side,.014,.023),.115,gold,.113)
    line(blade,(0,.0,.116),(.102*side,.378,.116),.017,gold)
lozenge(blade,[(-.399,.318,.124),(-.353,.315,.119)],brass,10)
lozenge(hilt,[(-.068,.214,.12),(-.008,.206,.128)],oak,10)
boss(0.,.016,.126,.043)
finish()
begin("helm")
lozenge(blade,[(-.195,.291,.241),(.121,.293,.258),(.26,.192,.177),(.312,.062,.04)],steel,12)
for side in [-1,1]:
    blade.block(.212*side,-.175,.101,.119,.328,.188,band,.026)
    hilt.block(.108*side,-.087,.236,.193,.187,.05,ink,.026)
    line(blade,(.011*side,.036,.274),(.241*side,.076,.165),.027,brass,.034)
line(blade,(0,-.211,.287),(0,.058,.283),.034,gold,.062)
line(blade,(0,.06,.287),(0,.303,.078),.061,gold,.012)
finish()


begin("hat")
lozenge(hilt,[(-.142,.335,.177),(-.086,.393,.221),(-.062,.269,.189),(.155,.217,.16,.018),
              (.291,.16,.136,.089),(.348,.083,.061,.239),(.319,.017,.017,.338)],(.572,.075,.125),10)
lozenge(blade,[(-.062,.276,.198),(.01,.261,.193)],brass)
boss(0.,-.026,.193,.051,jade)
finish()
begin("boots")
for x in [-.134,.134]:
    lozenge(hilt,[(-.289,.133,.097,x),(-.183,.116,.111,x),(.19,.099,.123,x),(.291,.129,.131,x)],leather,9)
    lozenge(hilt,[(-.321,.106,.091,x+.057,-.034),(-.254,.139,.142,x+.06),(-.142,.109,.119,x)],wood,8)
    for y in [-.141,.178]:
        lozenge(blade,[(y-.027,.119,.13,x),(y+.027,.121,.127,x)],copper,8)
        blade.block(x+.034,y,.137,.087,.068,.025,gold)
finish()
begin("gloves")
for x in [-.148,.148]:
    lozenge(hilt,[(-.273,.116,.102,x),(-.177,.083,.072,x),(.013,.105,.046,x),(.089,.093,.05,x)],burn,8)
    for i in range(4):
        r=x+(i-1.5)*.048
        top=.228-.016*abs(i-1)
        line(blade,(r,.046,0.),(r+.011,top,.023),.029,steel,.019,7)
        line(blade,(r,.127,.014),(r+.002,.155,.016),.031,gold,n=7)
    side=-1 if x<0 else 1
    line(blade,(x+side*.056,-.117,0.),(x+side*.151,.028,.034),.044,steel,.028)
    lozenge(blade,[(-.237,.114,.114,x),(-.206,.114,.117,x)],gold)
    boss(x,-.069,.069,.047,gold)
finish()
begin("mantle")
for i in range(7):
    x=(i-3)/3
    u=1.03-.27*x*x+.031*cos(i)
    line(hilt,(x*.129,.25,0.),(x*.289,-.418*u,.052*sin(i*4.2)),.064,col(sea,1.08+.042*cos(i)),.079,n=6)
    line(blade,(x*.282,-.372*u,.047*sin(i*4.2)),(x*.291,-.403*u,.053*sin(i*4.2)),.086,brass,.086,n=6)
lozenge(hilt,[(.166,.235,.137),(.298,.163,.122),(.387,.017,.028)],col(sea,.811),10)
for s in [-1,1]:line(blade,(0,.104,.073),(s*.16,.228,.078),.016,brass)
boss(0,.109,.082,.052,gold)
finish()
begin("focus")
lozenge(hilt,[(-.253,.094,.094),(-.13,.232,.232),(.0,.267,.267),(.162,.208,.208),(.244,.117,.117),(.268,.035,.035)],(.272,.512,.846),12,tints=[.776,.871,1.24,.95,1.13])
for s in [-1,1]:
    path(blade,[(0,-.304,0.),(.213*s,-.201,.085),(.271*s,-.037,.079),(.258*s,.089,0.)],[.064,.039,.017,.002],gold)
knob(-.293,.077,copper)
finish()

# Low, open cowl. The opening leaves the face and forelock visible.
begin("hood")
rings=[]
for j,(width,zradius,y,back,aperture) in enumerate([(.211,.183,-.079,-.036,1.09),(.203,.189,.079,-.026,.807),(.213,.193,.197,-.02,.654),(.19,.212,.264,-.024,.329),(.118,.159,.302,-.038,.211),(.021,.026,.324,-.058,0.)]):
    ring=[]
    for n in range(15):
        a=aperture+(tau-2*aperture)*n/14
        q=.952+.048*cos(7*a)
        ring.append(p(width*sin(a)*q,y+.014*cos(2*a),back+zradius*cos(a)*q))
    rings.append(ring)
for j in range(len(rings)-1):
    for i in range(14):
        pts=[rings[j][i],rings[j+1][i],rings[j+1][i+1],rings[j][i+1]]
        hilt.face(pts,col(sea,.86+.15*cos(i*2.92)),[.8,.8,1.,1.])
        hilt.face(pts[::-1],col(sea,.36))
    for i in [0,14]:
        blade.rib(rings[j][i],rings[j+1][i],.011,.009,brass,1.,5)
for i in range(14):
    blade.rib(rings[0][i],rings[0][i+1],.012,.012,copper,1.,5)
finish()
