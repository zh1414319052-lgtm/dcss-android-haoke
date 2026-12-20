"""Short stereo boot contacts from the project's CC0 footwear recordings and additive synthesis.
Run offline to build the Ogg set. Audio and particle times share the same sole contact.
"""
import numpy as np
from scipy.signal import sosfilt,butter,resample_poly,fftconvolve
import soundfile as sf
from pathlib import Path
src=Path(__file__).resolve().parents[3]/'godot-mobile'/'assets'
dest=src/'moonvault'/'soles'
dest.mkdir(exist_ok=True)
sr=44100
rng=np.random.default_rng(112903)
def bp(x,lo,hi,order=2):
    return sosfilt(butter(order,(lo,hi),fs=sr,btype='bandpass',output='sos'),x)
def unit(x):return x/(np.max(np.abs(x))+.00001)
def sample(name):
    x,r=sf.read(src/'audio'/(name+'.ogg'),always_2d=True)
    return resample_poly(x.mean(axis=1),sr,r)
def env(t,on,d,attack=.004):
    z=np.maximum(t-on,0)
    return np.exp(-z/d)*(1.-np.exp(-z/attack))
def space(x,room=.13,bias=0,length=.42):
    # Early stone reflections and a band-limited tail, different per ear.
    l=int(length*sr)
    outputs=[]
    for channel in (-1,1):
        reverb=bp(rng.normal(0,1,l),185,4600)
        reverb*=np.exp(-np.arange(l)*6.8/l)
        reverb[:int(.024*sr)]=0.
        reverb*=room/max(np.linalg.norm(reverb),.00001)
        for j,amp in [(.016,.71),(.030,-.55),(.043,.37),(.071,.27),(.995*length,.07)]:
            reverb[int((j+rng.uniform(-.001,.001))*sr)]+=amp*room
        reverb[0]=1+channel*bias
        outputs.append(fftconvolve(x,reverb))
    return np.stack(outputs,axis=-1)
def save(name,x,peak=.8):
    x=unit(x)*peak
    x[-250:]*=np.linspace(1,0,250).reshape(-1,1)
    sf.write(dest/(name+'.ogg'),x,sr,format='OGG',subtype='VORBIS',compression_level=.39)
    print(name,"duration",round(len(x)/sr,2),"rms100",round(10*np.log10(np.mean(x[:4410]**2)),1))
