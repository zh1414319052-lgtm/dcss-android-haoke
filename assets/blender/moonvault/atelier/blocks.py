"""Patterns measured in each character's actual bind pose, not the GLB's AABB."""
from sculpt import *
from measurements import lay_out,layout

ANTIQUE='ad6c32';GOLDEN='edb667';CHAMP='ffe4a2';RIM='73391e'
OX='50291f';BROWN='854626';LIGHT='bb7041';DARK='231b22';EBONY='181820';LINEN='eddebc'
WHITE='fcf8ec';EDGE='cddfef';STEEL='556577';NAVY='202d46';SILVER='98b1c7'
# Face, copper shadow, hair, accent thread, inner cloth, gem, lining.
palettes={
'dwarf':('d88e5b','944834','442526','b52724','243448','ff892d','6b1020'),
'minotaur':('86412d','472424','311c23','c23b1e','432326','ffb232','831c18'),
'elf':('dac0aa','995d61','ece5cc','764093','251947','ff9a37','412060'),
'human':('e3a778','a65a44','ce8436','127966','143938','41f5d3','0b4a48'),
'drac':('376fa2','1c3453','233f71','2775ad','1b2b4e','7aecff','183e6d'),
'tengu':('253659','17162d','182345','356ab4','13182c','60e9ff','19315e'),
'kobold_hero':('f6dcb3','b77451','fff1d7','287c85','262644','7afce3','592645')}
# Shoulder rotation clearance, rib girth, forearm, calf, grip, reference height.
dims={
'dwarf':(.221,.151,.077,.079,.066,1.495),
'minotaur':(.272,.167,.097,.096,.074,1.97),
'elf':(.141,.093,.043,.049,.047,1.706),
'human':(.153,.102,.047,.052,.048,1.710),
'drac':(.177,.116,.063,.068,.061,1.829),
'tengu':(.16,.098,.048,.055,.052,1.747),
'kobold_hero':(.122,.087,.041,.044,.045,1.382)}
def basic(key):
    return ('orc_hero' if key=='orc_hero' else 'elf' if key in ('spriggan','dryad') else 'human')

class Cut:
    def __init__(self,key):
        self.key=key
        self.rig=lay_out(key,rigs[key])
        self.j={k:V(p) for k,p in self.rig['joints'].items()}
        self.ox,self.hips,self.oz=self.j['Hips']
        self.h=self.j['Neck'][1]-self.hips
        self.shoulder=self.j['RightArm'][1]
        self.arm=abs(self.j['RightArm'][0]-self.ox)
        self.pelvis=abs(self.j['RightUpLeg'][0]-self.ox)
        self.ref=self.j['Spine2']
        self.wide=key in ('dwarf','minotaur','barbarian','orc_hero','ghoul_hero','forge_knight')
        self.beast=key in ('kobold_hero','minotaur','drac','tengu')
        self.skin,self.shadow,self.hair,self.cloak,self.base,self.jewel,self.lining=palettes.get(key,palettes['human'])
        self.w,self.d,self.a,self.calf,self.hand,self.size=dims.get(key,
            (self.arm*.974,.064*self.hips+.30*self.arm,.31*self.arm,.36*self.arm,.32*self.arm,self.hips*2.12))
        self.k=self.size/1.7
        self.muscle=self.a/.055
        self.cuff=self.a*.78
        self.s2=self.ref[1]
        self.neck=self.j['Neck']
        self.focus=self.j['Head']
        self.spine=[(self.j[b][1],b) for b in ('Hips','Spine','Spine1','Spine2')]
        self.back=self.d*1.155+.037*self.k
        self.collar=self.shoulder+.031*self.k
        self.hang=min(self.w*1.02,self.arm*.96)
        self.shroud=self.shoulder-.014*self.k
        self.seam_z=self.ref[2]-self.back+.035*self.k
        # Waist length and shoulder socket keep both ends of the quiver on the yoke.
        self.qs=min(1.16,max(.61,(self.collar-self.hips)*1.86))
        self.qa=radians({'human':40,'elf':39,'minotaur':41,'tengu':43,'drac':42,'kobold_hero':42}.get(key,36 if not self.wide else 39))
        self.qt=-.033
        self.qr=rz(self.qa)@rx(self.qt)@ry(pi)
        self.qo=self.ref+V(((.119-.335*sin(self.qa))*self.qs,self.collar-self.s2-.17*self.qs,-self.back-.081*self.qs))
        self.meta=dict(chest=self.w,back=self.back,hand=self.hand,shoulder=self.arm,
            grip=self.cuff,sc=self.k,raise_y=self.shroud-self.s2,seam_z=self.seam_z-self.ref[2],
            half=self.hang,drop=self.shroud-self.hips,hip_y=self.hips,ref=self.ref.tolist(),
            quiver_origin=(self.qo-self.ref).tolist(),quiver_scale=self.qs,quiver_angle=self.qa,quiver_cant=self.qt)
        self.rows=V([
        # Height, width, back, front, and colour occlusion. The waist is at .16.
            [-.153,1.006,.977,1.011,.72],[-.120,1.052,1.,1.036,.92],
            [-.045,1.061,1.034,1.042,.99],[.053,1.003,1.015,1.019,.85],
            [.151,.922,.976,1.023,.78],[.237,.866,.954,1.002,.88],
            [.33,.857,.912,.979,.94],[.404,.883,.922,1.015,1.],
            [.481,.924,.967,1.074,.99],[.55,.979,1.015,1.142,.96],
            [.622,1.031,1.047,1.188,1.02],[.698,1.06,1.066,1.186,1.08],
            [.767,1.07,1.062,1.106,1.03],[.826,1.074,1.051,1.003,.93],
            [.897,1.058,.991,.943,.88],[.932,.916,.864,.850,.86],
            [.976,.638,.718,.707,.84],[1.006,.451,.556,.616,.77]])
        if self.wide:
            self.rows[:,1]*=.94
            self.rows[:,1]+=np.interp(self.rows[:,0],[0.,.47,.8,1.],[.06,.03,.09,.064])
            if self.key=='minotaur':
                self.rows[:,1]*=np.interp(self.rows[:,0],[-.13,.21,.36,.505,.706,.83,1.],[.974,.889,.884,.964,1.024,1.047,.99])
                self.rows[:,3]*=np.interp(self.rows[:,0],[-.08,.216,.34,.512,.693,.827,1.],[.941,.952,.993,1.051,1.113,1.02,.87])
            else:
                self.rows[:,1]*=np.interp(self.rows[:,0],[0.,.27,.59,.81,1.],[.984,.962,1.022,1.036,.945])
        elif self.key in ('human','elf'):
            # Hip overhang, iliac crest, natural waist, lower rib, breast-
            # plate, clavicles and trapezius. Width and back/front depth
            # vary independently. Garment relief and straps reuse this table.
            self.rows=V([
                [-.148,1.101,.986,.95,.743],[-.087,1.138,1.086,.996,.798],
                [-.015,1.079,1.098,1.009,.884],[.057,.988,.98,.956,.866],
                [.103,.924,.919,.913,.797],[.157,.854,.842,.892,.762],
                [.222,.781,.795,.881,.927],[.288,.749,.781,.843,.971],
                [.346,.757,.799,.877,.94],[.411,.797,.858,.929,.96],
                [.462,.849,.916,.968,.953],[.525,.879,.973,1.032,.876],
                [.588,.914,1.008,1.106,.914],[.643,.941,1.034,1.197,.993],
                [.692,.948,1.046,1.218,1.045],[.737,.934,1.018,1.147,1.03],
                [.787,.936,.979,1.026,.971],[.841,.977,.905,.898,.93],
                [.884,1.021,.837,.806,.96],[.911,.984,.778,.752,.979],
                [.938,.811,.718,.669,.899],[.969,.628,.65,.573,.801],
                [.996,.423,.501,.474,.697],[1.021,.311,.434,.407,.711]])
            if self.key=='elf':
                self.rows[:,1]*=1.034
                self.rows[:,3]*=.967
            self.qs=min(.953,self.qs)
            self.qo=self.ref+V(((.119-.335*sin(self.qa))*self.qs,self.collar-self.s2-.17*self.qs,-self.back-.071*self.qs))
            self.meta.update(quiver_origin=(self.qo-self.ref).tolist(),quiver_scale=self.qs)
    def y(self,h):return self.hips+self.h*h
    def u(self,y):return (y-self.hips)/self.h
    def weight(self,p):return span(self.spine,p[1])
    def axis(self,y):
        for k in range(1,len(self.spine)):
            y1,b1=self.spine[k];y0,b0=self.spine[k-1]
            if y<=y1:return mix(self.j[b0],self.j[b1],clamp((y-y0)/(y1-y0)))
        return mix(self.ref,self.neck,clamp(.53*(y-self.s2)/(self.neck[1]-self.s2)))
    def section(self,h,a,pad=.0):
        # A fitted seam is defined by its angle on the original body, so the
        # hem, diagonal harness and shaped armour share the exact skin weights.
        t=self.rows
        co=cos(a);si=sin(a)
        f=np.interp(h,t[:,0],t[:,1])*self.w
        r=np.interp(h,t[:,0],t[:,3 if co>=0 else 2])*self.d
        if self.key in ('elf','human') and co>.0:
            r+=.013*self.k*exp(-((h-.665)/.121)**2)*sin(a*3.18)**2
        if self.key=='minotaur' and co>.0:
            # Raised breast, lower ribs and obliques share a continuous skin.
            r+=.027*self.k*exp(-((h-.705)/.162)**2)*sin(3.*a)**2
            r+=.009*self.k*sin(a*4.7)**2*(.5+.5*cos((h-.51)*46.))*exp(-((h-.416)/.179)**2)
        y=self.y(h)
        return V((self.ox+si*(f+pad),y,self.axis(y)[2]+co*(r+pad)))
    def make(self):return Sculpt(self.rig)
    def qp(self,x,y,z):return self.qo+self.qr@(V((x,y,z))*self.qs)

def circle(g,p,r,rad,c,w,m=GOLD,axis=X,up=Y,n=16,z=.0):
    o=V(p)+unit(cross(axis,up))*z
    if isinstance(r,(tuple,list)):x,y=r
    else:x=y=r
    g.roll([o+axis*(x*sin(i*tau/n))+up*(y*cos(i*tau/n)) for i in range(n)],rad,c,w,m,6)
def pin(g,p,r,c,w,side=Z,bright=True):
    rot=aim(side,Y)
    g.oval(p,(r,r*.466,r),lit(c,.84),w,GOLD,8,4,rot)
    if bright:g.oval(p+.29*r*side,(r*.57,r*.24,r*.57),lit(c,1.25),w,GOLD,7,3,rot)
def crest(g,p,r,c,w,axis=X,up=Y,spikes=6,offset=0.,gem=None):
    # Raised compass with a separate bevel and reflected centre.
    o=V(p);f=unit(cross(axis,up))
    count=spikes*2
    points=[]
    for i in range(count):
        a=offset+i*tau/count;v=.33 if i%2 else (1. if i%(count//2)==0 else .76)
        points.append((axis*sin(a)+up*cos(a))*r*v)
    rows=[[o+s*k+f*h*r for k in points] for s,h in ((.07,-.047),(.89,-.03),(1.,.0),(.82,.098),(.14,.247))]
    g.rings(rows,c,w,GOLD,False,flip=True,paint=lambda b,y,t,i,j,p:b*(.67+.42*y+.09*cos(j*pi)))
    if gem:g.prism(o+f*r*.242,V((.23,.28,.116))*r,gem,w,IRIS,6,aim(f,up))
