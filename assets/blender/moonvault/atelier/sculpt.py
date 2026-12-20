"""Small skinned mesh workshop. Sculpt in metres, Y up, wearer faces +Z.
Each sewn piece has one indexed surface. Silhouette, relief and contact colour
are baked, motion and the finish on top of the pigments are left to Godot.
"""
from math import sin, cos, sqrt, atan2, acos, radians, pi, tau, hypot, floor, exp
from pathlib import Path
from functools import lru_cache
import numpy as np
import json

home=Path(__file__).parent
rigs=json.loads((home/'rigs.json').read_text(encoding='utf8'))
# Finish ids are shared with weave.gdshader.
FELT,SKIN,CLOTH,LEATHER,IRON,GOLD,HAIR,IRIS,STONE,SCALE,MAIL,PEARL,FUR,BEVEL,FEATHER,BRIGHT,LACE=range(17)
X=np.array([1.,0.,0.]); Y=np.array([0.,1.,0.]); Z=np.array([0.,0.,1.]); ZERO=0.*X
V=lambda p:np.asarray(p,dtype=float)
def dot(x,y):return float(np.dot(x,y))
def cross(x,y):
    return V((x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0]))
def unit(x):
    v=V(x)
    return v/max(1e-10,sqrt(dot(v,v)))
def clamp(x):return max(0.,min(1.,x))
def smooth(x):
    u=clamp(x);return u*u*(3.-2.*u)
def mix(a,b,t):return a*(1-t)+b*t
def rx(t):
    a=cos(t);b=sin(t);return np.array([[1.,0.,0.],[0.,a,-b],[0.,b,a]])
def ry(t):
    a=cos(t);b=sin(t);return np.array([[a,0.,b],[0.,1.,0.],[-b,0.,a]])
def rz(t):
    a=cos(t);b=sin(t);return np.array([[a,-b,0.],[b,a,0.],[0.,0.,1.]])
@lru_cache(512)
def tint(s):return np.array([int(s[i:i+2],16)/255. for i in (0,2,4)])
def rgb(c):return tint(c) if isinstance(c,str) else V(c)
def lit(c,x):return rgb(c)*x
def shade(c,d,t):return mix(rgb(c),rgb(d),t)
def wblend(a,b,t):
    if t<=0:return a
    if t>=1:return b
    if isinstance(a,str):a={a:1.}
    if isinstance(b,str):b={b:1.}
    r={k:v*(1.-t) for k,v in a.items()}
    for k,v in b.items():r[k]=r.get(k,0.)+v*t
    return r
def span(weights,x):
    """Ordered (position, joint) pairs, with clamped ends."""
    a,u=weights[0]
    if x<=a:return u
    for b,v in weights[1:]:
        if x<=b:return wblend(u,v,(x-a)/(b-a))
        a,u=b,v
    return u
def spline(seq,k=2):
    p=V(seq)
    if len(p)<3 or k==1:return p
    res=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(0,i-1)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for j in range(k):
            t=j/k
            res.append(.5*(2*b+t*((c-a)+t*((2*a-5*b+4*c-d)+t*(-a+3*b-3*c+d)))))
    return np.array(res+[p[-1]])
def aim(y,z=Z):
    y=unit(y)
    if abs(dot(y,z))>.99:z=X if abs(y[0])<.85 else Y
    x=unit(cross(y,z));z=cross(x,y)
    return np.column_stack([x,y,z])

class Sculpt:
    def __init__(self,rig=None,root=None):
        self.rig=rig;self.positions=[];self.colors=[];self.bones=[];self.weights=[]
        self.uv=[];self.finish=[];self.faces=[];self.meta={};self.root=root
        self.tags=[];self.current='';self.named={}
        self.weight_map={b:i for i,b in enumerate(rig['bones'])} if rig else {}
        self.local=np.eye(3);self.shift=ZERO
        if rig:
            m=V(rig['skeleton']).T
            self.local=np.linalg.inv(m[:,:3]);self.shift=m[:,3]
    def mark(self,tag):
        self.current=tag;self.tags.append((tag,len(self.positions)))
    def vertex(self,p,c,w,mat,uv=(0,0),detail=0.):
        idx=len(self.positions);self.positions.append(p);self.colors.append(c)
        self.uv.append(uv);self.finish.append((mat,detail))
        if self.rig:
            if callable(w):w=w(V(p))
            if isinstance(w,str):
                if w not in self.named:self.named[w]=([self.weight_map[w],0,0,0],[1.,0.,0.,0.])
                b,r=self.named[w]
            else:
                items=sorted([(v,self.weight_map[k]) for k,v in w.items() if v>1e-6],reverse=True)[:4]
                s=sum(v for v,k in items)
                assert s>=.001
                b=[k for v,k in items]+[0]*(4-len(items))
                r=[v/s for v,k in items]+[0.]*(4-len(items))
            self.bones.append(b);self.weights.append(r)
        return idx
    def bridge(self,a,b,loop=True,flip=False):
        n=len(a)
        for i in range(n if loop else n-1):
            j=(i+1)%n
            if flip:self.faces.extend([(a[i],b[j],a[j]),(a[i],b[i],b[j])])
            else:self.faces.extend([(a[i],a[j],b[j]),(a[i],b[j],b[i])])
    def cap(self,row,rev=False):
        # Separate normals along a rolled edge or at the end of a band.
        q=[]
        for j in row:
            i=len(self.positions)
            for l in (self.positions,self.colors,self.uv,self.finish):l.append(l[j])
            if self.rig:
                self.bones.append(self.bones[j]);self.weights.append(self.weights[j])
            q.append(i)
        if rev:q.reverse()
        for j in range(2,len(q)):self.faces.append((q[0],q[j-1],q[j]))
    def rings(self,rows,c,w,m=FELT,caps=True,loop=True,flip=False,paint=None,detail=0.):
        # rows rise along +Y; front to right as the angle increases.
        base=rgb(c);indices=[]
        N=len(rows)-1
        for i,pts in enumerate(rows):
            h=i/N;row=[]
            for j,p in enumerate(pts):
                t=j/(len(pts)-(0 if loop else 1))
                col=base if not paint else paint(base,h,t,i,j,p)
                row.append(self.vertex(p,col,w,m,(t,h),detail))
            if len(indices):self.bridge(indices[-1],row,loop,flip)
            indices.append(row)
        if caps and loop:
            self.cap(indices[0],not flip);self.cap(indices[-1],flip)
        return indices
    def oval(self,p,r,c,w,m=FELT,n=12,h=7,rot=None,detail=0.,paint=None):
        # Pole points use a tiny fillet, avoiding degenerate triangles.
        p=V(p);r=V(r);rows=[]
        for i in range(h+1):
            a=(i/h-.5)*(pi-.036);sy=sin(a);sc=cos(a)
            row=[V((sc*sin(j*tau/n),sy,sc*cos(j*tau/n)))*r for j in range(n)]
            rows.append(p+(row if rot is None else np.asarray(row)@rot.T))
        def sunlight(b,y,t,i,j,pt):return b*(.76+.28*sin(.42+2.*y))
        self.rings(rows,c,w,m,False,paint=paint or sunlight,detail=detail)
    def lathe(self,prof,c,w,m=FELT,n=20,origin=ZERO,rot=None,paint=None,warp=None,k=1,caps=True,detail=0.,phase=.0):
        # Entry order: y, half-width, half-depth, x, z, axial rotation.
        rows=[];p=V(origin)
        for i,u in enumerate(spline([list(r)+[0.]*(6-len(r)) for r in prof],k)):
            y,r,s,x,z,t=u;pts=[]
            r=max(r,.00015);s=max(s,.00015)
            for j in range(n):
                a=j*tau/n+phase+t
                v=V((x+r*sin(a),y,z+s*cos(a)))
                if warp:v=warp(v,a,i)
                pts.append(p+(rot@v if rot is not None else v))
            rows.append(pts)
        return self.rings(rows,c,w,m,caps,paint=paint,detail=detail)
    def cord(self,path,r,c,w,m=FELT,n=7,k=1,axis=None,paint=None,caps=True,detail=0.,phase=0.):
        # Sweep in a parallel-transport frame, also for tapered locks of hair.
        pts=spline(path,k)
        radii=np.array(r,dtype=float)
        if radii.ndim==0:radii=np.repeat(radii,len(path))
        if radii.ndim==1:radii=np.column_stack([radii,radii])
        assert len(path)==len(radii),(path,r)
        sizes=spline(radii,k);prev=axis;rows=[]
        for i,p in enumerate(pts):
            d=unit(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)])
            if prev is None or abs(dot(prev,d))>.997:prev=X if abs(d[0])<.85 else Z
            b=unit(cross(prev,d));a=cross(d,b);prev=a
            ra,rb=sizes[i]
            a*=max(.00016,ra);b*=max(.00016,rb)
            rows.append([p+a*sin(tau*j/n+phase)+b*cos(tau*j/n+phase) for j in range(n)])
            prev=unit(a)
        return self.rings(rows,c,w,m,caps,paint=paint,detail=detail)
    def roll(self,path,r,c,w,m=GOLD,n=6,k=1):
        p=list(path)
        self.cord(p+[p[0],p[1]],r,c,w,m,n,k,caps=False)
    def ribbon(self,a,b,c,w,m=LEATHER,flip=False,paint=None):
        return self.rings(list(zip(a,b)),c,w,m,False,False,flip,paint)
    def prism(self,p,r,c,w,m=STONE,n=6,rot=None):
        rot=rx(pi*.5) if rot is None else rot
        x,y,z=r
        self.lathe([(-.39*z,.82*x,.82*y),(0,x,y),(.47*z,.86*x,.86*y),(.97*z,.47*x,.47*y)],c,w,m,n,p,rot,
            paint=lambda b,h,t,i,j,v:lit(b,(.5,.76,1.07,1.16)[i]*(1.+.13*cos(t*tau))),phase=pi/n)
    def save(self,folder,name):
        if not self.positions:return
        folder=Path(folder);folder.mkdir(parents=True,exist_ok=True)
        f=np.asarray(self.faces,dtype=np.int32)
        p=(np.array(self.positions)-self.shift)@self.local.T
        a,b,c=p[f[:,0]],p[f[:,1]],p[f[:,2]]
        n=np.cross(b-a,c-a);size=np.linalg.norm(n,axis=1)
        ok=size>1.e-12
        f=f[ok];n=n[ok]/np.sqrt(size[ok])[:,None]
        norms=np.zeros_like(p)
        for axis in range(3):np.add.at(norms,f[:,axis],n)
        l=np.linalg.norm(norms,axis=1)
        norms[l<1e-11]=Y
        norms/=np.linalg.norm(norms,axis=1)[:,None]
        pigment=np.clip(np.asarray(self.colors),0.,1.)
        assert len(p)==len(pigment)==len(self.uv)==len(self.finish)
        out=[p,norms,np.column_stack([pigment,np.ones(len(p))]),self.uv,self.finish,self.bones,self.weights,f[:,::-1]]
        # Split only the UV seam, after averaging its normals. Never
        # interpolate the very last column through the middle of a swatch.
        idx=out[-1].copy()
        u=V(self.uv)[:,0][idx];material=V(self.finish)[:,0][idx[:,0]]
        boundary=(np.ptp(u,axis=1)>.7)&(material!=17)
        if np.any(boundary):
            fi,fj=np.where(boundary[:,None]&(u<.25))
            dup,q=np.unique(idx[fi,fj],return_inverse=True)
            idx[fi,fj]=q+len(p)
            # Keep the first index in the original group so triangle -> garment
            # lookups remain correct even when a seam vertex was duplicated.
            for _ in range(2):
                rotate=idx[:,0]>=len(p)
                idx[rotate]=np.roll(idx[rotate],-1,axis=1)
            for k in range(7):
                arr=np.asarray(out[k])
                if len(arr):out[k]=np.concatenate((arr,arr[dup]))
            out[3][len(p):,0]+=1.
            out[-1]=idx
        stream=folder/(name+'.bin')
        with stream.open('wb') as g:
            for q,s in zip(out,'fffffifi'):
                buf=np.asarray(q,dtype='<'+s)
                assert np.isfinite(buf).all()
                g.write(buf.tobytes())
        desc=dict(n=len(out[0]),tris=len(f),skin=bool(self.rig),meta=self.meta,tags=self.tags)
        (folder/(name+'.json')).write_text(json.dumps(desc,separators=(',',':')),encoding='utf8')
        return desc
