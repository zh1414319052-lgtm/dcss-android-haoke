"""Two short casting sounds, generated without recorded material."""
from pathlib import Path
import wave
import numpy as np

R=32000
OUT=Path(__file__).resolve().parents[2]/'godot-mobile/assets/ember'
rng=np.random.default_rng(9767)
t=np.arange(int(R*.755))/R
tau=np.pi*2.

def hiss(n):
    v=np.convolve(rng.normal(size=len(t)),np.hanning(n),mode='same')
    return v/v.std()
def fall(u,d,a=.002):
    return (1.-np.exp(-u/a))*np.exp(-u/d)
def osc(freq):
    return np.sin(tau*np.cumsum(freq)/R)
def save(name,y):
    y=np.tanh(y*1.235)
    for sec,amount in ((.057,.133),(.138,.096),(.223,.061)):
        j=int(sec*R)
        y[j:]+=y[:-j]*amount
    y-=y.mean()
    y*=np.minimum(1.,np.minimum(t/.0006,(t[-1]-t)/.133))
    y*=.69/np.max(abs(y))
    print(name,len(y),round(10*np.log10(np.mean(y*y)),1),'dB rms')
    with wave.open(str(OUT/(name+'.wav')),'wb') as f:
        f.setparams((1,2,R,len(y),'NONE',''))
        f.writeframes((y*32767).round().astype('<i2').tobytes())

def storm():
    u=np.maximum(0,t-.041)
    v=hiss(13)
    y=(.22*v+.5*osc(380+22000*t))*np.sin(np.pi*np.clip(t/.047,0,1))**2
    y+=(.49*osc(89+352*np.exp(-u/.013))+.21*hiss(63))*fall(u,.102)
    y+=.33*osc(241+1100*np.exp(-u/.061)+80*hiss(45))*fall(u,.113)
    y+=.144*(osc(396+83*np.exp(-u/.024))+osc(785+369*np.exp(-u/.012)))*fall(u,.168)
    for i in (0,.012,.026,.052,.055,.088,.131,.198,.237):
        z=np.maximum(0,u-i)
        y+=(v*.57+.26*hiss(8))*fall(z,.008,.0008)*np.exp(-i*4.)
    save('current',y)
def flame():
    u=np.maximum(0,t-.057)
    y=(hiss(41)*.37+hiss(134)*.43+osc(88+180*np.exp(-u/.068))*.5)*fall(u,.125,.011)
    y+=.25*hiss(17)*fall(t,.137,.04)
    for at,pitch in ((0,481),(.105,645)):
        v=np.maximum(0,t-at)
        glide=pitch*(.38+.78*(1.-np.exp(-v/.029)))*np.exp(-v/.79)
        y+=(.29*osc(glide)+.124*osc(glide*2.004)+.06*osc(glide*3.99))*fall(v,.132,.022)
    for at in rng.uniform(.108,.44,12):
        u=np.maximum(0,t-at)
        y+=.132*(hiss(9)+osc(785+2135*np.exp(-u/.002)))*fall(u,.005,.0006)*np.exp(-at*2.)
    save('kindle',y)

if __name__=='__main__':
    storm()
    flame()
