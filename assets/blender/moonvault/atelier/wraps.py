"""Neck yokes share the first row of the hanging cloth analytically."""
from blocks import *

def collar(c,scarf=False):
    g=c.make();k=c.k;S='Spine2'
    # Sewn shoulder seam. Exact matching curve is used in vault_mantle.gd.
    def seam(u):
        return V((c.ox+u*c.hang,c.shroud-.023*k*u*u,c.seam_z+.047*k*u*u))
    def cloak_edge(u):
        s=seam(u)
        inner=V((c.neck[0]+u*.81*c.hang,c.neck[1]+.016*k-.03*k*u*u,c.neck[2]-.057*k+.041*k*u*u))
        pts=[s+V((0.,-.018*k,.002*k)),s+V((0.,-.012*k,-.012*k)),s+V((0.,.003,-.018*k)),
            mix(s,inner,.3)+Y*.028*k,mix(s,inner,.66)+Y*.036*k,inner]
        return pts
    if not scarf:
        g.mark("yoke")
        cols=[cloak_edge(i/18.) for i in range(-18,19)]
        g.rings(list(zip(*cols)),c.cloak,S,CLOTH,False,False,True,paint=
            lambda b,h,t,i,j,q:b*(.66+.38*sin(h*pi)+.087*cos(t*35)))
        for j,r,color in [(2,.008,ANTIQUE),(3,.003,CHAMP)]:
            g.cord([p[j] for p in cols],r*k,color,S,GOLD,6)
    g.mark("cowl")
    # A deep turned cowl with an asymmetric gathered fold.
    w=c.hang
    color='ac3024' if scarf else c.cloak
    for i in range(3):
        def arc(a):
            co=cos(a);si=sin(a)
            depth=(c.d*(1.32-.195*i)+.026*k) if co>0 else (c.d*(1.06-.212*i)+.019*k)
            return V((c.ox+si*w*(.947-i*.163),c.shoulder+.027*k+i*.025*k-.108*k*max(0.,co)**2+.014*k*sin(a+.78*i),
                c.neck[2]+depth*co+.016*k))
        pts=[arc(.113+tau*j/30) for j in range(30)]
        g.roll(pts,(.034-.005*i)*k,lit(color,.89+.085*i),S,CLOTH,9)
        if i==0:g.roll([p-.031*k*Y for p in pts],.0049*k,GOLDEN,S,GOLD,6)
    # A studded clasp pinned to the left shoulder. Opposite side carries the bow.
    p=c.section(.78,.58,.048*k)
    g.oval(p,V((.053,.051,.025))*k,OX,S,LEATHER,14,6)
    g.prism(p+.017*k*Z,V((.048,.05,.016))*k,GOLDEN,S,GOLD,10)
    g.prism(p+.027*k*Z,V((.041,.042,.009))*k,c.lining,S,STONE,10)
    crest(g,p+.036*k*Z,.053*k,CHAMP,S,spikes=8,gem=c.jewel)
    if scarf:
        for i in range(2):
            pts=[p,p+V((.037,-.07,-.014))*k,p+V((-.006,-.14,-.024))*k,p+V((-.034-.034*i,-.23+.05*i,-.031+.011*i))*k]
            g.cord(pts,V([(.028,.014),(.037,.015),(.03,.012),(.035,.005)])*k,lit(color,.97-i*.28),c.weight,CLOTH,8,2,X)
            g.cord([pts[-1]+X*.033*k,pts[-1]-X*.033*k],.004*k,GOLDEN,c.weight,LACE,5)
    g.meta.update(c.meta)
    return g

def build(c,emit):
    emit("collar",collar(c))
    emit("scarf",collar(c,True))
