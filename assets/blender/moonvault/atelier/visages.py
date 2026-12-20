"""Portrait miniatures. Fixed to the game's existing Head bone. Facial features,
braids, beaks, horns, feathers and catches remain readable when backlit."""
from blocks import *
from measurements import units

class Portrait:
    def __init__(self,c,g):
        self.c=c;self.g=g
        self.key=c.key
        self.brow=c.hair
        self.skin=c.skin;self.shadow=c.shadow
        self.hair=c.hair;self.k=c.k
        self.unit=units.get(c.key,.121*c.k)
        self.origin=c.focus.copy()
        self.origin+=Z*(.027 if self.key=='dwarf' else .015 if self.key in ("human","elf") else 0.)
        self.bone='Head'
    def p(self,p):return self.origin+V(p)*self.unit
    def oval(self,p,r,color,m=FELT,n=12,h=6,rot=None,**opts):
        self.g.oval(self.p(p),V(r)*self.unit,color,self.bone,m,n,h,rot,**opts)
    def cord(self,pts,r,color,m=FELT,n=7,k=1,axis=None,**opts):
        self.g.cord([self.p(p) for p in pts],V(r)*self.unit,color,self.bone,m,n,k,axis,**opts)
    def ring(self,p,r,rad,color=GOLDEN,axis=X,up=Y):
        circle(self.g,self.p(p),V(r)*self.unit if isinstance(r,(int,float)) else tuple(V(r)*self.unit),rad*self.unit,color,self.bone,axis=axis,up=up)
    def gem(self,p,r,color,rot=None):
        self.g.prism(self.p(p),V(r)*self.unit,color,self.bone,IRIS,6,rot)
    def locks(self,points,width,color=None,axis=X,glint=True,k=2,m=HAIR,thick=.63):
        # Organic taper, dark roots and one broken ridge of reflected light.
        pigment=self.hair if color is None else color
        r=np.array(width,dtype=float)
        if r.ndim==0:r=np.array([width*(.72+sin(i/(len(points)-1)*pi)*.31) if i<len(points)-1 else width*.026 for i in range(len(points))])
        def gradient(b,u,t,i,j,p):
            return b*(.671+.443*sin(.31+u*2.82)+.072*cos(t*tau*3.17+.37)*sin(u*pi))
        self.cord(points,np.column_stack([r,thick*r]),pigment,m,9 if glint else 7,k,axis,paint=gradient)
        if glint:
            p=V(points);span=[]
            for i,o in enumerate(p):
                q=unit(p[min(len(p)-1,i+1)]-p[max(0,i-1)])
                side=unit(cross(axis,q))
                outward=o-V((0.,.55,.0))
                if dot(side,outward)<0:side=-side
                span.append(o+side*r[i]*thick*.945+axis*r[i]*(.147+.32*sin(i*2.8)))
            self.cord(span,np.maximum(r*.116,.001),shade(pigment,'fff2ce',.334),m,5,k,paint=gradient)

def build(c,emit):
    g=c.make();p=Portrait(c,g)
    g.meta['offsets']=layout(c.key)
    g.meta['face_unit']=p.unit
    if c.key in ('human','elf','dwarf'):
        import effigy,coiffure
        effigy.sculpt(p)
        emit("face",g)
        g=c.make();p=Portrait(c,g)
        coiffure.make(p)
        emit("hair",g)
    else:
        import heraldry
        heraldry.portrait(p)
        emit("face",g)
