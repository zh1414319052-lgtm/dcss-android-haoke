"""Shared mesh primitives for the DCSS Godot environment kits."""
from math import sin, cos, pi, tau, sqrt
from pathlib import Path
from random import Random
import bpy
from mathutils import Vector

base = Path(__file__).resolve().parent
out = base.parents[2] / "godot-mobile" / "assets" / "moonvault"
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
rng = Random(19017)
stone = (0.46,0.50,0.55)
edge = (0.66,0.68,0.66)
deep = (0.21,0.25,0.31)
blue = (0.20,0.29,0.35)
brass = (0.82,0.565,0.275)
gilt = (1.0,0.786,0.35)
iron = (0.27,0.245,0.213)
silk = (0.65,0.08,0.105)
leaf = (0.24,0.42,0.22)
frost = (0.36,0.84,0.85)
def col(c,t): return tuple(min(1,max(0,k*t)) for k in c)
def p(x,h,d): return Vector((x,-d,h))
def xyz(a): return Vector(a)
mat=bpy.data.materials.new("Pigmented Limestone")
mat.use_nodes=True
nt=mat.node_tree
vc=nt.nodes.new("ShaderNodeVertexColor")
vc.layer_name="Pigment"
nt.links.new(vc.outputs[0],nt.nodes.get("Principled BSDF").inputs["Base Color"])
nt.nodes.get("Principled BSDF").inputs["Roughness"].default_value=0.56

class Module:
    def __init__(self, name):
        self.name=name
        self.v=[]; self.f=[]; self.c=[]
    def face(self,vs,c,shades=None):
        i=len(self.v); self.v.extend(vs); self.f.append(tuple(range(i,i+len(vs))))
        self.c.extend(col(c,a) for a in (shades or [1]*len(vs)))
    def block(self,x,h,d,w,height,depth,c,bevel=.014,angle=0,chip=0.0):
        # Octagonal cross section and geometric chamfers on both ledges.
        a,b=w/2,depth/2
        bevel=min(bevel,w*.28,height*.35,depth*.26)
        u=bevel
        v=[(-a+u,b),(a-u,b),(a,b-u),(a,-b+u),(a-u,-b),(-a+u,-b),(-a,-b+u),(-a,b-u)]
        drift=[(rng.uniform(-chip,chip),rng.uniform(-chip,chip)) if chip else (0,0) for _ in range(8)]
        rings=[]
        for y,shrink in [(-height/2,u),(-height/2+u,0),(height/2-u,0),(height/2,u)]:
            ring=[]
            for k,(i,j) in enumerate(v):
                i=i*(1-shrink/a)+drift[k][0]; j=j*(1-shrink/b)+drift[k][1]
                ring.append(p(x+i*cos(angle)-j*sin(angle),h+y,d+i*sin(angle)+j*cos(angle)))
            rings.append(ring)
        self.face(rings[3],c)
        self.face(rings[0][::-1],col(c,.54))
        for k in range(3):
            for j in range(8):
                t=(j+1)%8
                self.face((rings[k][j],rings[k][t],rings[k+1][t],rings[k+1][j]),col(c,[.60,.9,1.14][k]),[.86,.86,1,1])
    def rib(self,A,B,width,depth,c,tip=1,n=5):
        A=Vector(A); B=Vector(B); vec=(B-A).normalized()
        u=vec.orthogonal().normalized(); v=vec.cross(u).normalized()
        r=[width*cos(i*tau/n)*u+depth*sin(i*tau/n)*v for i in range(n)]
        self.face([A+a for a in r][::-1],col(c,.7));self.face([B+a*tip for a in r],c)
        for i in range(n):
            j=(i+1)%n
            self.face([A+r[i],A+r[j],B+r[j]*tip,B+r[i]*tip],c,[.83,.83,1,1])
    def arc(self, cx,h,rad,minor,c,steps=24,start=0,end=tau,vert=False,depth=0):
        def q(i,r,y):
            t=start+(end-start)*i/steps
            return p(cx+r*cos(t),h+(r*sin(t) if vert else y),depth+(y if vert else r*sin(t)))
        for i in range(steps):
            self.face([q(i,rad-minor,0),q(i,rad,minor*.62),q(i+1,rad,minor*.62),q(i+1,rad-minor,0)],c)
            self.face([q(i,rad,minor*.62),q(i,rad+minor,0),q(i+1,rad+minor,0),q(i+1,rad,minor*.62)],col(c,.8))
    def gem(self,x,h,d,w,height,c,b=.035):
        vs=[p(x,h+height,d),p(x-w,h,d),p(x,h-height,d),p(x+w,h,d)]
        for i in range(4):
            self.face([vs[i],vs[(i+1)%4],p(x,h,d+b)],col(c,[1.08,.73,.66,.95][i]))
    def build(self):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        mesh.update()
        attr=mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
        for dst,src in zip(attr.data,self.c): dst.color_srgb=(*src,1)
        mesh.color_attributes.active_color_index=0
        mesh.color_attributes.render_color_index=0
        mesh.materials.append(mat)
        obj=bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        print("BUILT", self.name, len(mesh.polygons))
        return obj
