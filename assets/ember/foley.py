"""Original physical layers for weighted rope and the start of rage."""
from pathlib import Path
import wave
import numpy as np
R=32000
OUT=Path(__file__).resolve().parents[2]/'godot-mobile/assets/ember'
rng=np.random.default_rng(710215)
def noise(t,n):
    z=np.convolve(rng.standard_normal(len(t)),np.hanning(n),mode='same')
    return z/(np.std(z)+1e-9)
def turn(hz):return np.cumsum(hz)*np.pi*2/R
def env(x,a,d):
    x=np.maximum(0,x)
    return (1-np.exp(-x/a))*np.exp(-x/d)
def save(tag,t,x,tail):
    x-=np.mean(x)
    x=np.tanh(x)
    for sec,gain in tail:
        i=int(R*sec)
        x[i:]+=x[:-i]*gain
    x*=np.minimum(1,np.minimum(t/.0008,(t[-1]-t)/.103))
    x*=.75/np.max(np.abs(x))
    peak=np.max(np.abs(x))
    print(tag,len(t),len(t)/R,'peak',round(peak,2),'rms dB',round(10*np.log10(np.mean(x*x)),1))
    with wave.open(str(OUT/(tag+'.wav')),'wb') as audio:
        audio.setparams((1,2,R,len(t),'NONE',''))
        audio.writeframes((x*32767).round().astype('<i2').tobytes())
def castnet():
    t=np.arange(int(R*.612))/R
    # A short rope tug, then a widening swish and three clumps of weights.
    u=np.maximum(t-.018,0)
    silk=noise(t,15)*.41+noise(t,40)*.59
    flutter=.65+.24*np.sin(turn(68-30*np.minimum(t,.4)))+.12*noise(t,132)
    x=.68*silk*flutter*np.exp(-((u-.112)/.077)**2)
    x+=.39*noise(t,6)*env(u,.001,.013)+.66*np.sin(turn(84+430*np.exp(-u/.012)))*env(u,.0018,.045)
    x+=.25*noise(t,54)*env(t-.126,.031,.063)
    for start in [.024,.084,.174]:
        for i in range(5):
            z=np.maximum(0,t-start-rng.uniform(0,.032))
            tone=rng.uniform(744,1530)
            sh=.5*np.sin(z*tone*6.283)+.4*np.sin(z*tone*10.172)+.29*np.sin(z*tone*19.44)
            x+=.183*(sh+.26*noise(t,4))*env(z,.00032,rng.uniform(.006,.026))
    save('castnet',t,x,[(.035,.118),(.098,.067)])
def warcry():
    t=np.arange(int(R*1.195))/R
    x=.24*noise(t,48)*np.exp(-((t-.104)/.066)**2)
    # Resonance of a horn with slow uneven pitch, over a down-stroked drum.
    z=np.maximum(0,t-.073)
    hz=74+43*np.exp(-z/.041)+19*np.sin(np.minimum(z*7,3.85))+1.7*np.sin(2*np.pi*z*13.1)+1.4*noise(t,603)
    ph=turn(hz)
    brass=np.zeros_like(z)
    for i,amp in enumerate([.26,.37,.28,.21,.17,.124,.081,.057,.040,.033,.024,.016],start=1):
        brass+=amp*np.sin(i*ph+.042*i*np.sin(ph*2)+i*.11)*np.exp(-z*i*.086)
    breath=.29*noise(t,101)+.11*noise(t,25)
    x+=(brass+breath)*env(z,.055,.32)*(1+.117*noise(t,310))*.93
    for start,power in ((.086,1),(.274,.29)):
        v=np.maximum(t-start,0)
        x+=power*(1.04*np.sin(turn(56+153*np.exp(-v/.029)))+.49*noise(t,148))*env(v,.0022,.117)
        x+=power*(.21*noise(t,8)+.44*noise(t,27))*env(v,.001,.041)
    x+=.087*noise(t,18)*env(t-.24,.035,.21)
    save('warcry',t,x,[(.046,.18),(.115,.099),(.28,.052)])
if __name__=='__main__':
    castnet()
    warcry()
