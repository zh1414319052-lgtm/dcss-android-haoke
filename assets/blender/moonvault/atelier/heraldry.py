"""Animal portrait pieces and the flexible draconian tail, in character bind space."""
from blocks import *

def eye(p,s,pos,r,pupil,angle=.47,blink=.67,light='f9f1ab',slot=False):
    # Recess, iris, vertical pupil, catch-light and the shadow of the lid.
    axis=ry(s*angle)@rz(.211*s)
    center=V(pos)
    for scale,z,shade0,finish in [(1.13,.0,'1b111a',FELT),(.945,.19,pupil,IRIS),(.684,.33,light,BRIGHT)]:
        p.oval(center+axis[:,2]*r*z,(r*scale,r*blink*scale,r*.341*scale),shade0,finish,14,6,axis)
    p.oval(center+axis@V((-.131*s,-.067,.522))*r,(r*(.117 if slot else .292),r*blink*.731,.011),'131529',FELT,10,6,axis)
    p.oval(center+axis@V((-.212*s,.173,.619))*r,(r*.144,r*.12,.012),'fff9d9',BRIGHT,7,4,axis)

def horn(p,pts,radii,light=LINEN,base='6d3723',rings=(.13,.26),axis=Z):
    p.cord(pts,radii,light,PEARL,14,4,axis,
        paint=lambda b,h,u,i,j,v:shade(base,b,.234+.763*smooth(h*1.467))*(.85+.13*cos(u*7.0)+.046*cos(u*31.41)))
    path=spline(pts,12);r=spline(radii,12)
    for f in rings:
        i=max(1,min(len(path)-2,int(f*(len(path)-1))))
        a=path[i];d=unit(path[i+1]-path[i-1]);w=r[i]
        p.cord([a-.032*d,a-.016*d,a+.013*d,a+.03*d],[w*1.063,w*1.097,w*1.084,w*1.038],
            ANTIQUE if f<.2 else GOLDEN,GOLD,14,1,axis)
def minotaur(p):
    g=p.g;g.mark("bull")
    # A broad bovine forehead, deep cheeks and a lower plane for the muzzle.
    p.oval((0.,.219,-.097),(1.011,1.093,.91),p.skin,FUR,26,14)
    p.oval((0.,.047,.483),(.727,.91,.586),lit(p.skin,.95),FUR,19,12)
    p.oval((0.,-.432,.801),(.646,.603,.522),p.shadow,FUR,17,12,rx(-.336))
    for s in (-1.,1.):
        p.oval((s*.698,-.113,.413),(.361,.586,.386),p.skin,FUR,15,9,rz(.283*s))
        p.oval((s*.725,.292,.564),(.276,.181,.254),p.shadow,FUR,13,8)
        eye(p,s,(s*.704,.221,.791),.201,'ff7923',angle=.738,light='ffdd67')
        p.locks([(s*.248,.478,1.03),(s*.551,.486,.981),(s*.813,.604,.786),(s*1.04,.687,.466)],
            [.085,.183,.159,.011],lit(p.hair,1.266),Y,True,3,FUR)
        p.locks([(s*.297,.076,1.02),(s*.584,-.006,.918),(s*.878,-.012,.684),(s*1.07,.159,.434)],
            [.023,.099,.158,.014],p.skin,Y,False)
        # Long tufted ears hanging below the horn root.
        p.cord([(s*.784,.36,-.19),(s*1.254,.382,-.193),(s*1.669,.081,-.284)],
            [(.136,.069),(.224,.115),(.031,.014)],p.skin,FUR,11,3,Y)
        p.cord([(s*.973,.337,-.106),(s*1.254,.353,-.104),(s*1.557,.155,-.213)],
            [(.028,.023),(.13,.04),(.01,.009)],'b26443',SKIN,10,3,Y)
        g.mark('horn_'+str(int(s)))
        horn(p,[(s*.681,.704,-.13),(s*1.056,.833,-.112),(s*1.585,1.089,-.094),(s*1.885,1.467,.047),
            (s*1.94,1.863,.294),(s*1.79,2.198,.554)],[.341,.297,.221,.149,.085,.006],
            'ffe1a0','594037',(.17,.252,.34),Y)
        p.ring((s*1.328,.174,-.076),(.071,.113),.023,GOLDEN)
        for j in range(6):
            t=j/6
            z=.56-.232*j
            p.locks([(s*.66,.52,z),(s*.874,.051,z-.062),(s*1.041,-.417,z-.164),(s*(.94+.31*t),-.936-.11*sin(j*3.8),z-.232)],
                [.146,.207,.222,.016],lit(p.hair,1.+.33*sin(j*1.771)**2),Z,j%2==1,2,FUR,.859)
    g.mark("muzzle")
    p.oval((0.,-.711,1.188),(.606,.298,.358),'371f23',SKIN,18,9)
    p.oval((0.,-.517,1.278),(.694,.327,.344),'945440',SKIN,21,11)
    p.oval((0.,-.43,1.429),(.544,.243,.246),'54302d',SKIN,19,10)
    for s in (-1,1):
        p.oval((s*.287,-.412,1.631),(.166,.083,.063),'160f18',FELT,13,6,ry(.454*s)@rz(s*.25))
        p.cord([(s*.14,-.317,1.626),(s*.341,-.293,1.581),(s*.49,-.391,1.485)],[.024,.052,.011],'ad6449',SKIN,7,3)
    p.ring((.0,-.71,1.646),(.201,.23),.041,CHAMP)
    p.cord([(0.,-.959,1.65),(.0,-1.098,1.62)],[.059,.037],ANTIQUE,GOLD,10)
    # Clumped auburn forelock, shoulder tufts and a two-pronged beard.
    for j in range(9):
        a=2*j/8-1
        pts=[(a*.31,1.126,-.746),(a*.52,1.62-.194*a*a,-.58),(a*.779,1.458-.276*a*a,.147),
            (a*.68,1.019-.184*a*a,.751),(a*.43,.541+.233*abs(a),1.118-.136*abs(a))]
        p.locks(pts,[.213,.202,.191,.16,.019],lit(p.hair,1.102+.391*sin(j*2.32)**2),X,j%3==0,2,FUR,.751)
    for s in (-1,1):
        p.locks([(s*.21,-.743,1.219),(s*.224,-.929,1.213),(s*.175,-1.177,1.113),(s*.117,-1.392,1.218)],
            [.15,.169,.096,.01],p.hair,X,False)
        # One pale notch on the temple.
    p.cord([(-.548,.955,.59),(-.496,.696,.846),(-.431,.544,1.035)],[.017,.021,.006],'dc9366',SKIN,6,2)

def dragon(p):
    g=p.g;g.mark("head")
    p.oval((0.,.337,-.02),(.877,1.067,.936),p.skin,SCALE,20,12,detail=1.)
    # Long angled snout, hinged lower jaw and contrasting throat scutes.
    p.cord([(0.,.272,.124),(.0,.24,.602),(.0,.169,1.084),(.0,.17,1.473),(.0,.173,1.619)],
        [(.638,.643),(.737,.483),(.566,.283),(.474,.217),(.379,.116)],p.skin,SCALE,17,2,X,detail=1.)
    p.cord([(0.,-.473,.071),(0.,-.357,.654),(.0,-.181,1.125),(.0,-.103,1.548)],
        [(.591,.361),(.657,.248),(.49,.126),(.371,.081)],'81b4c3',SCALE,16,2,X)
    for s in (-1,1):
        p.oval((s*.623,.465,.569),(.271,.246,.222),'142643',FELT,13,7)
        eye(p,s,(s*.672,.452,.713),.212,'44e3e5',angle=.873,light='b8ffec',slot=True)
        p.locks([(s*.34,.689,.924),(s*.609,.71,.863),(s*.906,.854,.462),(s*1.146,1.158,-.011)],
            [.042,.137,.166,.01],lit(p.skin,1.26),Y,True,2,SCALE)
        p.cord([(s*.51,.121,.906),(s*.666,.211,.581),(s*.965,.516,.083),(s*1.176,.707,-.603)],
            [.069,.134,.168,.015],shade(p.skin,p.hair,.671),SCALE,10,2)
        p.oval((s*.251,.277,1.578),(.092,.049,.053),'132138',FELT,10,5,ry(.43*s))
        # Teeth sit in the dark oral line, no alpha-tested cards.
        points=[(s*.22,.014,1.595),(s*.462,-.016,1.455),(s*.571,-.051,1.066),(s*.667,-.072,.683)]
        p.cord(points,[.024,.043,.046,.016],'162239',FELT,8,2)
        for j in range(4):
            x=.39+.072*j;z=1.518-.194*j
            p.cord([(s*x,.029-.019*j,z),(s*x+.014*s,-.097-.016*j,z-.046)],[.035,.004],LINEN,PEARL,7)
        g.mark('crest_'+str(int(s)))
        # Royal swept horns. Swept in towards the crown rather than the quiver.
        horn(p,[(s*.566,.879,.041),(s*.74,1.259,-.457),(s*.94,1.499,-.878),(s*.989,1.669,-1.169),(s*.936,1.923,-1.324)],
            [.248,.198,.137,.074,.006],'fff5cf','8d704f',(.092,.182),X)
        frill=[]
        for i in range(7):
            t=i/6
            a=(s*(.712-.244*t),.587-1.07*t,-.289)
            v=(s*(1.297-.273*t),1.135-1.776*t,-.954+.161*t+.131*cos(i*pi))
            frill.append([p.p(a),p.p(mix(V(a),V(v),.54)+X*s*.12),p.p(v)])
            if i%2==0:p.cord([a,v],(.071,.006),'68b5db',SCALE,7)
        g.rings(frill,'4659b3','Head',SCALE,False,False,s<0,paint=lambda b,h,t,i,j,q:b*(.62+.56*t))
    for j in range(6):
        v=j/5
        p.cord([(0.,.842+.48*sin(v*pi),.723-1.516*v),(.0,1.158+.57*sin(v*pi),.449-1.52*v)],
            [(.147,.193),(.002,.005)],'324369',SCALE,9,2,X)
    for j in range(4):
        p.oval((.0,.471+.159*j,1.047-.101*j),(.113+.051*j,.09,.049),'659acc',SCALE,9,5,rx(-.58))
    p.gem((0.,.881,.851),(.097,.16,.047),'6efbff')
    g.mark("tail")
    # Live three-bone curve, tapering from the waist to a swept fin.
    c=p.c;a,b,d=[c.j[n] for n in ("Tail","Tail1","Tail2")]
    path=[a+.061*Z-.046*Y,a,b,d,d+V((.127,-.087,-.096)),d+V((.256,-.134,-.167)),d+V((.368,-.082,-.208))]
    def weight(v):
        if v[0]>d[0]:return "Tail2"
        return span([(d[1],"Tail2"),(b[1],"Tail1"),(a[1],"Tail")],v[1])
    g.cord(path,[.061,.099,.083,.062,.046,.032,.006],c.skin,weight,SCALE,12,3,X,detail=1.,
        paint=lambda b,h,t,i,j,v:b*(.83+.163*cos(t*tau)+.103*cos(i*2.96)))
    for i in range(1,6):
        point=V(path[i])
        d0=unit(V(path[i+1])-V(path[i-1]))
        up=unit(cross(X,d0)) if i<3 else Y
        if i<3:up=-up
        p0=point+.043*up
        g.cord([p0,point+up*(.164-.015*i)+d0*.059],[.035,.002],c.shadow,weight,SCALE,8)
    
def raven(p):
    g=p.g;g.mark("raven")
    p.oval((.0,.231,-.058),(.947,1.162,.937),p.hair,FEATHER,24,14)
    for j in range(13):
        t=(j-6)/6
        pts=[(t*.47,.71,-.518),(t*.793,1.079-.18*t*t,-.433),
            (t*.996,1.527-.551*t*t,-.522),(t*1.23,1.994-.659*t*t+.141*cos(2.98*j),-.914)]
        p.locks(pts,[.147,.221,.194,.013],shade('112141','304679',.59+.381*sin(j*5.1)),X,j%3==0,2,FEATHER)
    for s in (-1,1):
        for i in range(7):
            z=.294-.158*i
            p.locks([(s*.649,.668,z),(s*.87,.197,z-.027),(s*1.08,-.349,z-.163),(s*(1.33-.057*i),-.992+.222*sin(2.37*i),z-.298)],
                [.171,.218,.211,.009],shade('1a253d','3a6a9a',.095+.29*sin(i*3.68)**2),Z,i%2==0,2,FEATHER)
        eye(p,s,(s*.527,.292,.794),.243,'11c5fb',angle=.478,light='a7fdff',slot=True)
        for j in range(3):
            p.locks([(s*.117,.453,.922),(s*.382,.574,.942),(s*.793,.758,.714),(s*(1.12+j*.176),1.063+j*.176,.11)],
                [.102,.197,.164,.01],shade('142342','3c65a8',.175*j),Y,False,2,FEATHER)
        p.cord([(s*.184,.181,.973),(s*.508,.087,.856),(s*.813,.251,.64),(s*.991,.61,.319)],
            [.059,.116,.112,.02],'253674',FEATHER,9,2)
    # Hooked black beak under the carved ivory faceplate.
    p.cord([(.0,.297,.533),(.0,.129,.979),(.0,-.083,1.232),(.0,-.392,1.426),(.0,-.742,1.453)],
        [(.441,.352),(.372,.325),(.283,.26),(.149,.173),(.019,.012)],'334052',IRON,12,3,X)
    p.cord([(.0,-.229,.676),(.0,-.331,1.087),(.0,-.617,1.373)],[(.251,.219),(.166,.091),(.011,.006)],'1c1c2e',IRON,12,2,X)
    rows=[]
    for y,z,r,h in [(-.665,1.466,.016,.026),(-.362,1.544,.136,.043),(-.113,1.472,.241,.095),(.234,1.261,.243,.138),
        (.473,1.098,.257,.157),(.713,.973,.486,.176),(.942,.758,.609,.229),(1.192,.471,.497,.28),(1.462,.137,.017,.06)]:
        rows.append([p.p((r*t,y+abs(t)*.133,z-h*t*t)) for t in np.linspace(-1.,1.,11)])
    g.rings(rows,'e2c18b','Head',PEARL,False,False,
        paint=lambda b,y,t,i,j,v:b*(.781+.242*(1.-abs(t-.5)*2.)))
    for s in (-1,1):
        g.cord([v[-1 if s>0 else 0] for v in rows],.0071,GOLDEN,'Head',GOLD,6)
        p.cord([(s*.161,.538,1.083),(s*.489,.671,.927),(s*.879,.841,.614),(s*1.165,1.268,.123)],
            [.053,.073,.058,.003],CHAMP,GOLD,8,2)
        p.cord([(s*.176,.176,1.156),(s*.327,.046,1.036),(s*.658,.083,.814),(s*.859,.269,.662)],
            [.042,.037,.027,.005],GOLDEN,GOLD,6,2)
        p.cord([(.0,.739,1.016),(s*.197,.872,.839),(s*.427,1.218,.461)],[.021,.036,.002],ANTIQUE,GOLD,6,3)
    g.cord([v[5]+Z*.002 for v in rows],.004,ANTIQUE,'Head',GOLD,6)
    p.gem((.0,.719,1.012),(.108,.164,.059),'56e1ff')


def kobold(p):
    g=p.g;g.mark("tinker")
    p.oval((0.,.316,-.06),(.99,1.013,.903),p.skin,FUR,24,13)
    p.oval((0.,.123,.331),(.802,.772,.65),p.hair,FUR,17,10)
    for s in (-1,1):
        # Fur-lined ears tipped with russet. The open bowls face forwards.
        rim=[]
        path=[(.49,.667,.029),(.644,1.21,-.023),(1.471,1.848,-.193),(1.694,1.972,-.201),(1.678,1.634,-.107),(1.58,.849,.007),(1.22,.487,.075),(.904,.374,.092),(.49,.667,.029)]
        for x,y,z in spline(path,3):rim.append(V((s*x,y,z)))
        o=V((s*1.197,1.104,-.25))
        rows=[[p.p(mix(o,v,t)+V((0.,0.,extra))) for v in rim[:-1]] for t,extra in [(0.006,.053),(.356,.064),(.678,.058),(.85,.147),(.95,.12),(1.,.034),(.912,-.128),(.41,-.17),(.009,-.043)]]
        g.rings(rows,'ec9476','Head',FUR,True,True,s>0,
            paint=lambda b,u,t,i,j,v:shade('70372c','ffb299',.2+u*2.3) if i<3 else shade('fff2d0','d26c36',.16+.8*smooth((v[1]-p.origin[1])/p.unit-1.)))
        for i in range(3):
            p.locks([(s*.941,.721,.092),(s*1.184,.773,.087),(s*(1.29+.134*i),1.311-.154*i,.137)],[.131,.202,.004],WHITE,X,False,2,FUR)
        p.oval((s*.478,.008,.446),(.614,.527,.481),p.skin,FUR,17,9)
        for i in range(5):
            t=i/4.
            p.locks([(s*.441,.291,.646),(s*.725,.283-.384*t,.59),(s*.954,.264-.382*t,.542),(s*(1.374-.32*t),.391-.918*t,.386)],
                [.166,.202,.159,.004],shade('edb277','fff2de',t),Y,i==3,2,FUR)
        p.locks([(s*.345,.262,.723),(s*.628,.291,.714),(s*.81,.29,.617),(s*1.036,.424,.398)],[.132,.21,.174,.009],'733524',Y,False,2,FUR)
        eye(p,s,(s*.48,.293,.804),.222,'ed7014',angle=.497,blink=.595,light='ffbf39',slot=True)
        p.cord([(s*.218,.46,.96),(s*.434,.504,.884),(s*.627,.565,.75),(s*.91,.613,.43)],[.036,.061,.061,.005],'67332d',FUR,8,2)
        p.cord([(s*.161,.498,.948),(s*.423,.616,.853),(s*.768,.692,.639)],[.049,.084,.007],WHITE,FUR,8,2)
    p.oval((0.,-.321,.677),(.473,.318,.46),'49222b',FELT,13,7)
    p.oval((0.,-.407,.62),(.439,.238,.474),WHITE,FUR,14,7)
    p.oval((0.,-.239,.789),(.514,.233,.411),'2f1820',FELT,14,8)
    for s in (-1,1):
        p.oval((s*.186,-.109,.884),(.304,.216,.365),WHITE,FUR,15,8)
        p.cord([(s*.324,-.179,1.096),(s*.286,-.252,1.113),(s*.24,-.352,1.129)],[.065,.049,.008],LINEN,PEARL,8)
        p.ring((s*1.442,.693,.061),(.095,.118),.023,CHAMP)
    p.oval((0.,.017,1.194),(.202,.126,.124),DARK,LEATHER,15,8)
    p.oval((-.034,.069,1.281),(.064,.021,.036),'ab7875',PEARL,9,4)
    for j in range(6):
        s=1 if j<4 else -1
        p.locks([(.034,.853,.407),(.077*s,1.236,.386),(.14*s,1.367,.182),(s*(.371+.118*sin(j*2.)),1.651-.132*cos(j*2.247),-.422+.151*j)],
            [.113,.211,.168,.006],shade('c5815e','fff6d9',.284+.7*(j/5.)),X,True,3,FUR)
    g.mark("brass")
    # Paired loupe, rivets and leather headband.
    for border in (-1,1):
        p.cord([(1.021*sin(t),.789+.091*border+cos(t)*.114,.798*cos(t)-.068) for t in np.linspace(-pi,pi,28)],.082,OX,LEATHER,7)
    p.cord([(-.528,.968,.81),(0.,.891,.936),(.528,.968,.81)],.068,ANTIQUE,GOLD,8)
    for s in (-1,1):
        axes=ry(.457*s)@rx(-.445)
        n=axes[:,2];v=V((s*.442,.984,.679))
        p.cord([v-.13*n,v+.024*n,v+.151*n],[.383,.367,.369],BROWN,LEATHER,18,1,axes[:,0])
        p.ring(v+.182*n,.348,.043,GOLDEN,axes[:,0],axes[:,1])
        p.ring(v+.158*n,.313,.035,EBONY,axes[:,0],axes[:,1])
        p.oval(v+.157*n,(.302,.302,.113),'176469',IRON,19,7,axes)
        p.oval(v+.185*n+axes@V((-.085,.096,.069)),(.097,.053,.022),'87ebcb',IRIS,13,6,axes@rz(.34))
        for t in np.linspace(0.,tau,8,endpoint=False):
            p.oval(v+axes@V((.349*cos(t),.349*sin(t),.219)),(.022,.022,.024),CHAMP,GOLD,6,4)
def portrait(p):
    {'minotaur':minotaur,'drac':dragon,'tengu':raven,'kobold_hero':kobold}[p.key](p)
