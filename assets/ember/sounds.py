"""Ember cues: deterministic modal synthesis. No samples, vocals or music beds."""
import wave
from pathlib import Path
import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2]/"godot-mobile/assets/ember"
rng = np.random.default_rng(196510)

def cue(key, seconds, notes):
    t=np.arange(int(seconds*RATE),dtype=np.float64)/RATE
    y=np.zeros_like(t)
    for at,midi,amp,life,metal in notes:
        u=np.maximum(t-at,0.)
        f=440*2.**((midi-69)/12)
        start=1-np.exp(-u/(.006 if metal else .017))
        for h,amount in enumerate((1,.45,.22,.16,.088,.057,.025)):
            ratio=(h+1)*(1+.00085*h**2) if not metal else (1.,2.003,2.84,4.26,5.78,7.01,9.93)[h]
            if f*ratio>=RATE*.45:continue
            ph=2*np.pi*f*ratio*(u+.000018*np.sin(2*np.pi*3*u))
            wave0=np.sin(ph+rng.random())+.24*np.sin(ph*1.0031)
            y+=amp*amount*wave0*start*np.exp(-u*(1+h*.33)/life)
        tap=rng.normal(0,1,len(t))
        tap=np.convolve(tap,np.hanning(9)/4,mode='same')
        y+=amp*.11*tap*start*np.exp(-u/.017)
    for seconds0,amount in ((.054,.12),(.117,.085),(.207,.065),(.314,.048)):
        off=int(RATE*seconds0)
        y[off:]+=amount*y[:-off]
    y*=np.clip((seconds-t)/.14,0,1)
    y*=.79/np.max(abs(y))
    with wave.open(str(OUT/(key+'.wav')),'wb') as out:
        out.setparams((1,2,RATE,len(y),'NONE',''))
        out.writeframes((y*32767).round().astype('<i2').tobytes())
    print(key,round(len(y)/RATE,2),"s",round(20*np.log10(np.mean(y*y)**.5),1),"dB RMS")

cue("arrival",2.06,[(0,41,.66,.31,0),(.065,48,.49,.46,0),(.164,60,.34,.34,1),(.27,67,.29,.33,1),(.5,69,.28,.44,0)])
cue("found",1.04,[(0,69,.73,.17,1),(.082,76,.47,.19,1),(.169,81,.32,.22,1)])
cue("fasten",.74,[(0,51,.54,.067,1),(.063,57,.64,.09,1),(.101,64,.3,.18,0)])
cue("crest",1.59,[(0,57,.57,.27,0),(.1,64,.42,.35,1),(.18,69,.44,.41,1),(.38,73,.32,.28,1)])
cue("farewell",3.06,[(0,45,.57,.57,0),(.038,52,.33,.42,0),(.249,60,.47,.37,0),(.52,59,.38,.45,1),(.94,52,.51,.62,0),(1.23,57,.23,.53,1)])
cue("returning",2.77,[(0,50,.62,.48,0),(.065,57,.56,.39,0),(.18,66,.39,.41,1),(.39,69,.55,.52,1),(.61,74,.35,.5,1),(.89,81,.24,.6,1)])
