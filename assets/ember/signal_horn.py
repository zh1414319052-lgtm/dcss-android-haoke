"""A short brass upward call and a stone-hall tail, synthesized from scratch."""
import wave
from pathlib import Path
import numpy as np
rate=32000
t=np.arange(int(1.33*rate),dtype=float)/rate
rng=np.random.default_rng(1055)
ramp=lambda a,b:.5-.5*np.cos(np.pi*np.clip((t-a)/(b-a),0,1))
freq=143.-27.*np.exp(-78.*t)+39.*ramp(.062,.156)-7.*ramp(.23,.43)+1.1*np.sin(34.*t)
v=2*np.pi*np.cumsum(freq)/rate
mouth=ramp(0,.046)*(1.-ramp(.285,.539))
air=np.convolve(rng.standard_normal(len(t)),np.hanning(11)/7.,mode='same')
a=.055*air*ramp(0,.036)*(1.-ramp(.088,.38))
for n,w in enumerate([1.,.9,.65,.46,.24,.115,.065,.035,.018],1):
    a+=w*mouth**(1.+n*.26)*np.sin(n*v+.33*n+.24*n*np.exp(-51.*t))
a=np.tanh(.88*a)
y=a.copy()
for delay,factor in ((.019,.20),(.048,.223),(.095,.119),(.195,.14),(.311,.089),(.504,.064),(.659,.027)):
    j=round(delay*rate)
    y[j:]+=factor*a[:-j]
y*=.75*(1.-ramp(.95,1.33))/np.max(np.abs(y))
dest=Path(__file__).resolve().parents[2]/'godot-mobile/assets/ember/signal_horn.wav'
with wave.open(str(dest),'wb') as f:
    f.setparams((1,2,rate,len(y),'NONE',''))
    f.writeframes(np.rint(y*32767.).astype('<i2').tobytes())
print('signal_horn.wav',len(y)/rate,round(20*np.log10(np.mean(y*y)**.5),1),'dB RMS')
