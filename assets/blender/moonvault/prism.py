"""Parametric stained glass gobo for the stained-glass light in Blender and
in the GLES material. Generated from the rose tracery, no source photograph."""
import bpy, numpy as np
from pathlib import Path
out=Path(__file__).resolve().parents[3]/"godot-mobile/assets/moonvault"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
N=1024
y,x=np.mgrid[-1:1:N*1j,-1:1:N*1j]
r=np.hypot(x,y)
a=np.arctan2(y,x)
def unit(x):return np.clip(x,0,1)
def soft(x):return unit(x)**2*(3-2*unit(x))
def band(x,lo,hi,e=.011):return soft((x-lo)/e)*soft((hi-x)/e)
def fill(mask,c,f=1.):
    global rgb
    rgb+=np.expand_dims(mask*f,2)*np.array(c)
rgb=np.zeros((N,N,3))
inner=(a+np.pi/8)%(np.pi/4)-np.pi/8
u=r*np.cos(inner);v=abs(r*np.sin(inner))
# Borders, amber leadwork and tiny rubies. Narrow joints diffuse to dim lines.
grain=.78+.093*np.cos(x*31+y*9)+.054*np.sin(y*55-x*38)+.074*np.sin(x*92-y*12)
fill(soft((.87-r)/.58),(.039,.122,.235))
fill(band(r,0.,.135),(1.,.827,.379))
for rad,size,c in [(.163,.015,(1.,.64,.219)),(.24,.01,(.72,.98,.99)),(.487,.009,(1.,.564,.147)),(.771,.012,(.64,1.,1.)),(.861,.011,(.941,.61,.22)),(.911,.005,(.152,.75,.874))]:
    fill(band(r,rad-size-.008,rad+size+.008,.017),c)
fill(band(r,.19,.223)*soft((np.sin(a*24)-.12)/.2),(.164,.81,1.))
fill(band(r,.79,.835)*soft((.91-abs(np.sin(a*16)))/.18),(.092,.498,.914),grain)
fill(band(r,.79,.84)*soft((np.sin(a*8)-.9)/.03),(.91,.195,.109))
d=np.sqrt(((u-.481)/.257)**2+(v/.113)**2)
leaf=band(d,.07,.94,.06)
fill(leaf*soft((v-.01)/.013),(.067,.51,.948),grain)
fill(leaf*band(v,.003,.024),(.404,1.,.933))
fill(band(d,.983,1.092,.067),(.129,.98,.96),grain)
adj=np.pi/8-abs(inner)
w=r*np.cos(adj);z=r*np.sin(adj)
d1=np.sqrt(((w-.594)/.131)**2+(z/.095)**2)
fill(band(d1,.62,.984,.115),(.61,.219,.598),grain)
fill(band(d1,0.,.481,.083),(1.,.479,.179),grain)
d2=np.sqrt(((w-.37)/.106)**2+(z/.05)**2)
fill(band(d2,.038,.943,.14),(.937,.59,.178),grain)
fill(band(r,.882,1.,.028)*soft((np.cos(8*a)-.974)/.026),(.28,.834,1.))
# The penumbra is derived from the same glass, once at authoring time.
def diffuse(A,k):
    return .4*A+.15*(np.roll(A,k,0)+np.roll(A,-k,0)+np.roll(A,k,1)+np.roll(A,-k,1))
sharp=diffuse(diffuse(rgb,2),1);blur=sharp.copy()
for k in [3,4,7,9,12,17,20]:blur=diffuse(blur,k)
rgb=.69*sharp+.43*blur
rgba=np.concatenate([np.sqrt(unit(rgb)),np.ones((N,N,1))],axis=2)
image=bpy.data.images.new("Rose penumbra",N,N,alpha=False)
image.pixels.foreach_set(rgba.astype('float32').ravel())
image.file_format="PNG"
image.filepath_raw=str(out/"glasslight.png")
image.save()
print("GLASS",image.filepath_raw)
