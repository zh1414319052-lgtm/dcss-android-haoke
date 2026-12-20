"""Original procedural foley for Ember. Synthesis, plus project CC0 soles and doors.
Run with Python 3 + numpy, scipy and soundfile. Use a group name to iterate.
Damped modes, filtered impulses, granular detail, and a stereo early field.
Names are independently seeded. Gains on disk are peak-relative, not LUFS.
"""
import os, math, zlib, sys, json
from pathlib import Path
os.environ["OPENBLAS_NUM_THREADS"]="1"
import numpy as np
import soundfile as sf
from scipy import signal as sg
out=Path(__file__).resolve().parents[2]/'godot-mobile/assets/ember/foley'
out.mkdir(exist_ok=True)
R=44100
tau=math.tau
completed=[]
def time(n):return np.arange(round(R*n),dtype=np.float64)/R
def decay(t,a,d):
    return (1.-np.exp(-t/max(1/R,a)))*np.exp(-t/d)
def compress(z,drive):
    y=np.tanh(z*drive)
    return y/(abs(y).max()+1e-8)
def band(x,lo,hi,n=2):
    return sg.sosfilt(sg.butter(n,[lo,hi],fs=R,btype='bandpass',output='sos'),x)
def wave(hz):
    return np.cumsum(hz)*(tau/R)
def near(x):
    return np.sqrt(np.mean(x*x)+1.e-12)
def note(p):return 440.*2**((p-69)/12.)
def smooth(t,a,b):
    v=np.clip((t-a)/(b-a),0,1)
    return v*v*(3-2*v)

class Layer:
    def __init__(self,tag,dur):
        self.tag=tag
        self.x=np.zeros((2,round(R*dur)))
        self.r=np.random.default_rng((zlib.crc32(tag.encode('ascii'))+34710922)&0xffffffff)
        self.u=self.r.uniform
    def noise(self,t,lo,hi):
        a=band(self.r.standard_normal(len(t)),lo,hi)
        return a/near(a)
    def add(self,x,at=0,amp=1,pan=0):
        k=round(R*at)
        if k>=self.x.shape[1]:return
        if k<0:x=x[-k:];k=0
        n=min(len(x),self.x.shape[1]-k)
        # Equal power. Centre is unity in both channels, never phase-reversed.
        pan=np.clip(pan,-1.,1.)
        self.x[0,k:k+n]+=amp*x[:n]*np.sqrt(1.-pan)
        self.x[1,k:k+n]+=amp*x[:n]*np.sqrt(1.+pan)
    def hiss(self,at,amp,lo,hi,d,a=.0004,pan=0,grit=0):
        t=time(max(.01,d*6.3+a))
        env=decay(t,a,d)
        if grit:
            grains=self.r.uniform(.09,1.,max(3,int(t[-1]*grit)))
            env*=np.interp(t,np.linspace(0.,t[-1],len(grains)),grains)**1.42
        self.add(self.noise(t,lo,hi)*env,at,amp,pan)
    def tone(self,at,amp,hz,d,a=.001,pan=0,bend=0,stop=.026,vib=0,phase=0):
        t=time(max(.009,d*6.8+a))
        f=hz*(1.+bend*np.exp(-t/stop)+vib*np.sin(36.*t))
        self.add(np.sin(wave(f)+phase)*decay(t,a,d),at,amp,pan)
    def mode(self,at,amp,hz,d,ratios=(1.,1.57,2.81,3.29,4.7),a=.00044,pan=0,det=.008,roll=.86):
        for i,k in enumerate(ratios):
            h=k*hz*self.u(1.-det,1.+det)
            if h>14400.:continue
            self.tone(at+self.u(0,.00077),amp/(k**roll),h,d/(k**.385)*self.u(.9,1.08),a,np.clip(pan+self.u(-.13,.13),-1,1),self.u(0.,.012),.008,phase=self.u(0,1.91))
    def gliss(self,at,amp,start,end,len_s,pan=0,curve=1.,kind=0,rough=0.):
        t=time(len_s)
        v=t/len_s
        f=start*(end/start)**(v**curve)
        env=(np.maximum(0,np.sin(v*np.pi))**(1.77 if kind else .86))
        if kind==1:
            y=np.sin(wave(f)+self.noise(t,30,166)*rough)
        else:
            y=np.zeros(len(t))
            # A sliding filter bank produces a noise sweep with no tonal whistle.
            for q in np.geomspace(min(start,end)*.58,max(start,end)*1.42,9):
                y+=np.exp(-np.log(f/q)**2/.163)*self.noise(t,max(66,q*.73),min(18540,q*1.39))
            y/=near(y)
            if rough:y*=1.+rough*self.noise(t,15,79)
        if isinstance(pan,tuple):
            p=pan[0]+(pan[1]-pan[0])*smooth(v,.02,.98)
            # moving mono source, with a stable mid signal
            k=round(at*R)
            n=min(len(t),self.x.shape[1]-k)
            if n>0:
                self.x[0,k:k+n]+=amp*(env*y*np.sqrt(1-p))[:n]
                self.x[1,k:k+n]+=amp*(env*y*np.sqrt(1+p))[:n]
        else:self.add(y*env,at,amp,pan)
    def bell(self,at,amp,hz,d=.18,pan=0):
        self.tone(at,amp,hz,d,.0017,pan,.0056,.015,.00068)
        self.tone(at+.0018,amp*.31,hz*1.004,d*.67,.0035,-pan,phase=1.17)
        self.tone(at,amp*.27,hz*2.015,d*.493,.00091,pan)
        self.tone(at,amp*.178,hz*3.037,d*.32,.00067,-pan)
        self.tone(at,amp*.23,hz*4.178,d*.249,.0013,pan)
        self.hiss(at,amp*.36,2200,8070,.008,.00027,pan)
    def crack(self,at,amp,base=202.,pan=0,power=1.):
        self.hiss(at,amp*.78,732,3810,.008*power,.00033,pan)
        self.hiss(at+.002,amp*.41,3520,10430,.014*power,.00051,pan)
        self.hiss(at+.004,amp*.72,base*.88,base*3.93,.026*power,.0017,pan)
        self.tone(at+.002,amp*.93,base,.032*power,.002,pan,1.34,.005)
        self.tone(at+.006,amp*.78,base*.573,.045*power,.0033,pan,1.04,.016)
    def grains(self,at,amp,n,span,low=1110,high=9900,dec=.006,area=.44):
        for k in range(n):
            u=self.u(0,1)
            p=self.u(-area,area)
            f=self.u(low,high*.8)
            v=amp*(1.-u*.84)*self.u(.16,1.2)
            j=at+u*span
            self.hiss(j,v,f,high,self.u(.29,1.41)*dec,.00028,p)
            if k%3==0:self.tone(j,.61*v,f*.763,self.u(.8,2.1)*dec,.0003,p,.33,.002)
    def room(self,amt,rt):
        if not amt:return
        t=time(rt)
        mono=np.mean(self.x,axis=0)
        for side in range(2):
            ir=band(self.r.standard_normal(len(t)),310,6590)*smooth(t,.011,.027)*np.exp(-t*(6.9/rt))
            ir/=(np.sqrt(np.sum(ir*ir))+1e-9)
            for i,(delay,g) in enumerate([(.011,.48),(.018,.49),(.037,.31),(.061,.21),(.086,.13)]):
                p=round((delay+self.u(-.0021,.0021))*R)
                if p<len(ir):ir[p]+=g*(-1. if (i+side)%3==2 else 1.)
            self.x[side]+=sg.fftconvolve(mono,ir,mode='full')[:len(mono)]*amt
    def save(self,amb=.13,rt=.45,mono=False,peak=.81,cut=85,hi=14950,loop=False,drive=1.86):
        self.room(amb,rt)
        y=np.array([band(ch,cut,hi) for ch in self.x])
        if mono:y=np.mean(y,axis=0,keepdims=True)
        if loop:
            # Wrap the last half second under a constant-power seam.
            k=int(R*.5)
            a=np.linspace(0.,np.pi/2,k)
            y[:,:k]=y[:,-k:]*np.cos(a)+y[:,:k]*np.sin(a)
            y=y[:,:-k]
        else:
            j=min(int(R*.029),len(y[0])//5)
            y[:,-j:]*=np.linspace(1.,0.,j)**1.34
            y[:,:8]*=np.linspace(0.,1.,8)
        y=compress(y/(abs(y).max()+1.e-8),drive)*peak
        assert np.isfinite(y).all() and near(y)>.002, self.tag
        path=out/(self.tag+('.ogg' if loop else '.wav'))
        sf.write(path,y.T,R,subtype='VORBIS' if loop else 'PCM_16')
        completed.append(path.name)

def clinks(s,at,vol,number,span,hz,tail,p=0):
    for i in range(number):
        pan=p+s.u(-.373,.373)
        freq=hz*s.u(.76,1.28)
        a=at+s.u(0,span)
        amp=s.u(.46,1.)*vol
        s.hiss(a,.83*amp,1780,8970,.0044,.0003,pan)
        s.mode(a,amp,freq,tail*s.u(.67,1.36),(1,1.37,1.61,2.48,3.54),.00017,pan,det=.023,roll=.67)

def foley(s,key,amp,at=0.,lo=95.,hi=11700.,pitch=1.,pan=0,extent=1.,attack=.004):
    # Only the already staged CC0 sources listed in docs/game/ASSETS.csv.
    raw,r=sf.read(out.parents[1]/'audio'/(key+'.ogg'),always_2d=True)
    raw=raw.mean(axis=1)
    k=np.flatnonzero(abs(raw)>abs(raw).max()*.038)
    raw=raw[max(0,k[0]-int(.0015*r)):]
    t=time(min(extent,len(raw)/(r*pitch)))
    y=np.interp(t*pitch*r,np.arange(len(raw)),raw)
    y=band(y,lo,hi)
    y*=smooth(t,0,attack)*(1.-smooth(t,t[-1]*.7,t[-1]))
    s.add(y/(abs(y).max()+1e-8),at,amp,pan)
def steps():
    # Footfall -> sole settling -> surface grit / water / light cloth aftertouch.
    for surface in ['slate','velvet','pool','bronze','mail','moss','cinder','marble','weave']:
        for i in range(6 if surface=='slate' else (2 if surface in ['weave','mail'] else 4)):
            s=Layer(surface+str(i),.331 if surface not in ['pool','bronze'] else .416)
            v=s.u(.93,1.05)*(1.028 if i%2 else .97)
            delay=s.u(.024,.046)
            if surface=='mail':
                clinks(s,.001,.12,8,.074,2820,.026)
                s.hiss(.016,.084,1150,6700,.05,.004,grit=202)
                s.hiss(.027,.137,430,1840,.028,.001)
                s.save(mono=True,peak=.65,drive=1.51)
                continue
            if surface=='weave':
                s.hiss(.001,.209,520,3660,.042,.011,grit=160)
                s.hiss(.006,.102,2740,6860,.051,.011,grit=112)
                s.hiss(.025,.093,380,937,.031,.016)
                s.save(mono=True,peak=.56)
                continue
            mat=surface in ['velvet','moss','pool']
            body={'marble':213,'slate':183,'bronze':179,'velvet':152,'moss':163,'pool':138,'cinder':205}[surface]*v
            # A tight boot has a broad kick plus short, inharmonic resonances.
            s.hiss(.0,.36,body,880,.022,.00068)
            s.tone(.001,.49,body,.023,.00086,bend=.843,stop=.005)
            s.tone(.003,.31,body*.65,.034,.0017,bend=.723,stop=.008)
            s.hiss(.002,.071 if mat else .269,1070,5050,.011,.00037)
            s.hiss(.0,.057 if mat else .229,3250,9330,.007,.00021)
            s.hiss(delay,.242,261,1290,.022,.0014)
            s.hiss(delay+.003,.125 if mat else .165,1620,6580,.021,.0015,grit=134)
            s.tone(delay,.161,248*v,.017,.0008,bend=.62,stop=.003)
            if surface=='slate':
                s.hiss(delay,.174,1150,3840,.005,.00046)
                s.mode(.002,.119,686*v,.012,(1.,1.44,2.61,3.88))
                s.grains(.013,.132,11,.081,1380,7660,.0051)
            if surface=='marble':
                s.mode(.0,.224,606*v,.018,(1,2.533,3.275,5.128))
                s.mode(delay,.143,1104*v,.009)
                s.hiss(.004,.105,2180,8470,.018,.00033)
            if surface=='bronze':
                s.mode(.0,.33,463*v,.051,(1,1.41,2.03,3.631,4.84,6.68),roll=.715)
                s.mode(delay,.172,1416*v,.044,(1,1.51,2.47,3.79))
                s.hiss(.001,.168,1400,7418,.014)
            if surface=='moss':
                s.grains(.0,.165,16,.079,827,4620,.013)
                s.hiss(.007,.207,1290,5900,.049,.006,grit=172)
                s.hiss(.0,.12,331,3800,.031,.004,grit=83)
            if surface=='velvet':
                s.hiss(.0,.177,447,2260,.053,.0058,grit=147)
                s.hiss(.009,.151,1830,5310,.044,.014,grit=82)
            if surface=='cinder':
                s.grains(.001,.254,21,.123,521,9140,.0061)
                s.hiss(.006,.267,1350,4110,.045,.004,grit=152)
            if surface=='pool':
                s.hiss(.0,.42,1320,6880,.041,.003,grit=132)
                s.hiss(.007,.236,574,2280,.042,.009)
                s.hiss(.003,.153,4780,11600,.054,.008)
                for k in range(22):
                    hz=s.u(420,4130)
                    at=s.u(.011,.193)
                    s.tone(at,s.u(.033,.167)*(1.-at*4.),hz,.01,.00064,bend=-.61,stop=.009)
            s.x*=.107 if mat else .169
            l=0 if i%2==0 else 1
            hh=s.u(.867,1.064)
            dry='step_stone_'+('l' if not l else 'r')+str(i//2+1)
            loose='step_wet_'+str(l+1)
            heel='step_boot_heavy'+str(l+1)
            foley(s,heel,.611 if mat else .602,.002,158,2358,hh*1.223,extent=.163,attack=.0027)
            if surface=='pool':
                foley(s,loose,.563,.006,411,8350,hh*.932,extent=.304,attack=.00095)
                s.hiss(.003,.123,615,3883,.044,.0032,grit=125)
            elif surface=='velvet':
                foley(s,dry,.283,.002,350,2800,hh*.95,extent=.173,attack=.018)
                s.hiss(.02,.116,1240,4900,.045,.0075,grit=116)
            elif surface=='moss':
                foley(s,loose,.272,.012,418,4660,hh*.86,extent=.169,attack=.009)
                foley(s,dry,.311,.004,260,4760,hh*.8,extent=.146,attack=.0044)
            else:
                foley(s,dry,.357 if surface!='cinder' else .565,s.u(.002,.019),298,5720 if surface!='cinder' else 7290,hh,extent=s.u(.109,.193),attack=.0077)
                if surface=='bronze':
                    s.mode(.003,.09,491*v,.043,(1.,1.43,2.81,4.9),roll=.63)
            s.save(mono=True,amb=.123 if surface!='marble' else .194,rt=.315,peak=.768,drive=1.464)
    s=Layer('seal',1.55)
    for i,hz in enumerate([587.33,880.,1318.51,2349.32]):
        s.bell(i*.057,.4-i*.067,hz,.34,-.25+i*.19)
    s.save(.25,1.33)
    s=Layer('fall',.516)
    s.hiss(0,.36,388,2680,.041)
    s.hiss(.009,.184,1640,4980,.047,.008,grit=195)
    s.tone(0,.64,123,.059,.002,bend=.66,stop=.023)
    s.tone(.065,.335,142,.043,.002,bend=.8,stop=.009)
    s.grains(.003,.097,29,.161,850,5464,.013)
    s.save(.19,.5,mono=True)
    s=Layer('cloth_drop',.41)
    s.hiss(.0,.52,410,1840,.046,.0016)
    s.hiss(.007,.46,1910,6580,.046,.004,grit=96)
    s.tone(.002,.29,183,.047,.0018,bend=1.5,stop=.021)
    s.save(mono=True)

def combat():
    for i in range(3):
        s=Layer('swing'+str(i),.36)
        p=-.36 if i==1 else .34
        delay=[.002,.015,.009][i]
        s.gliss(0,.267,489,149,.16+delay,(p,-p),.997,rough=.21)
        s.gliss(.002,.245,2176,461,.161+delay,(p,-p),.707,rough=.145)
        s.gliss(.009,.107,6260,1740,.121+delay,(p,-p),1.245,rough=.19)
        s.gliss(.013,.043,2360,1160,.119+delay,(p,-p),.735,kind=1,rough=.86)
        s.hiss(.03,.082,1910,7840,.045,.013,-p,grit=101)
        s.hiss(.059,.18,607,1460,.029,.0028,-p)
        s.hiss(.068,.102,925,3890,.042,.006,p,grit=107)
        s.save(.167,.411,peak=.719,drive=1.437)
    for k,b in [('blade',239),('axe',185),('heavy',156),('stab',287),('fist',206),('guard',328),('block',398),('graze',491)]:
        s=Layer(k,.714 if k in ['heavy','guard','block'] else .49)
        bounce={'axe':.018,'fist':.038,'heavy':.028,'block':.042}.get(k,.012)
        if k not in ['guard','block','graze']:
            s.crack(0,1.03,b,-.081,1.23 if b<200 else .819)
            s.hiss(.0,.41,2380,6850,.015,.00027,-.054)
            s.hiss(.002,.25,4160,10800,.026,.0042,.085,grit=235)
            s.hiss(bounce,.41,377,2013,.034,.0034,.12,grit=166)
            s.tone(bounce,.768,227,.029,.001,.042,1.023,.007)
            s.tone(bounce+.001,.497,127,.053,.0031,-.19,1.01,.013)
            s.grains(.015,.3,12,.119,619,7900,.0063)
        if k=='blade':
            s.gliss(0,.576,3596,1365,.105,(-.32,.33),1.45,rough=.27)
            s.mode(.0,.65,1047,.131,(1.,1.37,1.955,2.84,4.28),roll=.61)
            s.mode(.004,.394,2313,.064,(1.,1.63,1.81,3.15))
            s.tone(.008,.361,1287,.099,.00063,.22,.223,.018,.006)
            clinks(s,.025,.127,4,.055,2901,.023)
        elif k=='axe':
            foley(s,'hit_chop',1.268,.004,179,6810,.863,extent=.229,attack=.00057)
            s.mode(.003,.49,842,.061,(1.,1.67,2.7,4.38),pan=-.13)
            s.mode(.012,.412,1792,.052,(1.,1.22,2.09,2.76))
            s.hiss(.02,.479,1290,4120,.033,.00046,grit=238)
            s.hiss(.033,.392,297,771,.029)
            s.grains(.003,.38,17,.094,710,6400,.008)
            s.gliss(.013,.217,1760,514,.107,(.2,-.32),.713,rough=.41)
        elif k=='heavy':
            foley(s,'hit_chop',1.17,.011,147,5850,.708,extent=.305,attack=.00057)
            s.crack(.021,.811,165,.15,1.336)
            s.mode(.002,.72,669,.096,(1.,1.66,2.86,3.41,5.46),roll=.58)
            s.mode(.014,.53,1353,.061,(1.,1.41,2.12,4.42),roll=.68)
            s.tone(.022,1.025,101,.086,.0024,bend=.508,stop=.028)
            s.hiss(.008,.314,1480,5050,.069,.002,.264,grit=168)
            s.hiss(.021,.365,293,1260,.051,.003,-.243)
            s.gliss(.015,.274,3150,120,.189,(.215,-.243),.7,rough=.253)
            s.grains(.021,.427,28,.232,430,5700,.011)
            clinks(s,.026,.154,6,.103,1870,.045)
        elif k=='stab':
            s.gliss(.0,.486,5230,2440,.059,(-.38,.332),.825,rough=.151)
            s.mode(.001,.75,1263,.065,(1.,1.61,2.291,3.309),roll=.63)
            s.mode(.006,.39,2552,.04)
            s.hiss(.021,.35,1630,5640,.026,.001)
        elif k=='fist':
            s.tone(.0,.86,177,.047,.002,bend=1.23,stop=.011)
            s.hiss(.0,.533,940,4850,.023,.0017)
            s.hiss(.002,.293,325,866,.033,.0033)
        else:
            front=[1.,1.48,2.39,3.33,4.53,6.87]
            s.crack(0,.615 if k!='graze' else .32,b)
            s.mode(.0,.753,b*2,.111 if k!='graze' else .046,front,roll=.64)
            s.mode(.002,.369,b*4.77,.083,(1.,1.34,1.727,2.587,3.26),pan=.113)
            s.tone(.002,.219,b*3.069,.116,.0005,-.206,.028,.021,.0024)
            s.hiss(.002,.68,2618,10763,.027,.00043,.12)
            if k=='block':
                s.tone(.012,.431,248,.078,.002,0,.317,.012)
                s.mode(.022,.428,761,.099,pan=.192)
            if k=='guard':
                clinks(s,.019,.219,9,.091,2032,.047)
            if k=='graze':
                s.gliss(.003,.29,4880,1270,.111,(-.24,.495),.894,rough=.21)
        s.save(amb=.22 if k in ['block','heavy'] else .171,rt=.64,drive=2.07)
    for k in ['bow','bolt','throw','arrow','stone','miss','net']:
        s=Layer(k,.655 if k in ['bow','bolt'] else .426)
        if k in ['bow','bolt']:
            # Excite a plucked, slightly inharmonic string with a wooden bridge.
            f=143.24 if k=='bow' else 182.
            s.hiss(.0,.687,1010,4670,.012,.00013)
            s.hiss(.0,.387,3850,11560,.009,.00037)
            s.tone(.0,.427,186,.021,.00083,0,.486,.0037)
            s.hiss(.001,.489,258,1169,.019,.00081)
            s.mode(.001,.217,548,.024,(1,1.46,2.21,3.71))
            # String modes damp out in a few oscillations. Suppress the low
            # fundamental, let bridge and fletching carry the articulation.
            for i in range(2,24):
                amp=.169/(1.+abs(i-4)*.343)*(.81+.37*math.sin(.83*i))
                s.tone(.0026,amp,f*i*(1+.000381*i*i),.17/i**.366,.00036,s.u(-.2,.2),.073,.023,.009,s.u(0,tau))
            s.tone(.006,.162,f*3.011,.099,.00069,-.106,.134,.022,.003)
            s.tone(.019,.091,619,.084,.002,.109,.076,.011,.007)
            s.hiss(.012,.237,1130,4900,.023,.0014,-.1,grit=221)
            s.gliss(.013,.263,2394,679,.191,(-.193,.292),.976,rough=.267)
            s.gliss(.013,.174,6950,1850,.124,(-.251,.335),.976,rough=.187)
            s.gliss(.042,.127,1897,962,.151,(-.206,.441),1.08,1,.51)
            s.hiss(.024,.12,2114,5646,.039,.013,.17,grit=222)
            if k=='bolt':
                s.crack(.0,.579,305)
                clinks(s,.001,.186,6,.037,1572,.039)
        elif k=='throw':
            s.gliss(.0,.74,2390,279,.134,(-.446,.233),.65,rough=.383)
            s.gliss(.0,.28,5730,1520,.086,(-.19,.372))
            s.hiss(.016,.184,1283,4580,.021,.003)
        elif k=='net':
            s.gliss(.003,.62,1320,513,.162,(.366,-.256),.73,rough=.417)
            s.grains(.002,.34,22,.123,813,6180,.014)
            clinks(s,0,.29,9,.163,1476,.027)
        elif k=='arrow':
            s.crack(0,.911,183,power=.963)
            foley(s,"hit_chop",.718,.011,257,7610,1.27,extent=.152,attack=.00038)
            s.hiss(.005,.231,1680,7683,.019,.00042)
            s.hiss(.015,.407,445,3359,.026,.00093,grit=192)
            s.mode(.001,.392,724,.031,(1.,1.47,2.17,3.27,5.13))
            s.tone(.011,.187,506,.047,.0018,.067,.15,.024,.022)
            s.mode(.023,.114,1267,.047,(1.,1.32,1.911),pan=.204)
            s.hiss(.045,.226,319,2187,.032,.002,grit=154)
            s.grains(.022,.181,8,.085,1483,6165,.005)
        elif k=='stone':
            s.crack(0,.855,247)
            s.mode(.011,.334,910,.02)
            s.grains(.005,.373,14,.12,723,6476,.0069)
        else:
            s.gliss(.0,.47,3390,779,.115,(.3,-.6),1.167,rough=.128)
            s.gliss(.004,.209,2470,1290,.103,(.284,-.48),1.,1,.346)
            s.hiss(.024,.135,2770,7880,.041,.007,-.437)
        s.save(.15,.512,drive=1.885)

def chimes(s,notes,d=.17,amp=.25):
    for at,key,gain in notes:
        s.bell(at,amp*gain,note(key),d,s.u(-.33,.33))
def ice(s,t,amp):
    # Brittle fractures are crowded at first, then fan out in pitch and space.
    for i in range(44):
        progress=i/43
        delay=.41*progress**2+s.u(0,.015)
        p=s.u(-.65,.65)
        f=s.u(1060,5090)
        v=amp*(.9-progress*.56)*s.u(.29,1.08)
        s.mode(t+delay,v,f,s.u(.012,.083),(1,1.414,1.75,2.811),.00022,p,.012,.64)
        s.hiss(t+delay,v*.92,3440,11600,.0063,.00039,p)
def refract(s,t,amp,start,end,dur,n,pan=0):
    r=s.u
    for i in range(n):
        h=math.exp(math.log(start)*float(1.-i/n)+math.log(end)*float(i/n))
        x=t+dur*(i/n)**.84
        p=pan+r(-.544,.544)
        s.tone(x,amp*r(.61,1.05),h*r(.977,1.023),.056,.0017,p,.067,.012,.004)
        s.mode(x,amp*.78,h*2,.024,(1,1.33,1.97),.00067,p)
        s.hiss(x,amp*.392,h*.65,min(12871,h*4),.015,.0027,p)
def wands():
    s=Layer('invoke_frost',.698)
    s.hiss(0,.198,1280,8490,.032,.0004)
    s.mode(0,.215,1623,.093,roll=.89)
    s.crack(.013,.181,338)
    s.gliss(.001,.148,920,7230,.202,(-.19,.32),.852,rough=.18)
    s.gliss(.014,.105,673,1760,.19,(.22,-.17),.659,1,.136)
    s.gliss(.04,.214,1420,318,.253,(.06,-.22),.653,rough=.181)
    s.gliss(.098,.183,4992,1052,.205,(-.28,.266),1.26,rough=.262)
    refract(s,.027,.112,1242,2779,.156,8)
    chimes(s,[(.003,78,.94),(.061,83,.496),(.129,90,.479)],.147,.199)
    s.grains(.055,.064,29,.232,2300,13000,.011)
    s.save(.228,.716,peak=.804,drive=1.631)
    s=Layer('shatter',1.375)
    s.crack(.0,.969,179,power=1.24)
    s.hiss(.0,.366,2331,7700,.026)
    s.tone(.003,.939,106,.09,.0013,0,1.06,.027)
    s.tone(.009,.693,177,.078,.0032,-.12,.886,.021)
    s.hiss(.01,.53,279,927,.076,.002)
    s.hiss(.006,.571,765,4380,.097,.0018,.108,grit=155)
    s.gliss(.014,.392,3660,588,.167,(-.23,.288),.77,rough=.46)
    s.gliss(.038,.226,941,7560,.167,(.255,-.235),.917,rough=.184)
    ice(s,.002,.344)
    s.mode(.011,.496,587,.186,(1,1.49,1.997,2.816),pan=-.136,det=.002)
    clinks(s,.026,.226,12,.172,1768,.056)
    s.grains(.0,.245,53,.462,1253,11700,.015)
    s.grains(.183,.185,29,.569,1324,6948,.0071)
    for i in range(12):
        a=.156+s.u(0,.493)
        freq=s.u(2110,6040)
        pan=s.u(-.67,.67)
        s.tone(a,s.u(.059,.144)*(1.25-a),freq,.036,.00096,pan,.092,.003)
        s.tone(a+.039,.066*(1.2-a),freq*1.016,.033,.00034,pan)
    chimes(s,[(.091,86,.83),(.208,93,.7),(.302,95,.68),(.51,98,.39)],.165,.148)
    s.save(.274,.911,peak=.893,drive=2.324,cut=75)
    s=Layer('invoke_fire',.517)
    s.hiss(.002,.296,540,2210,.032,.0014)
    s.hiss(.003,.314,1970,9790,.017,.00033)
    s.tone(.004,.397,192,.061,.0013,0,1.03,.035)
    s.gliss(.002,.247,229,995,.156,(-.33,.46),.724,rough=.286)
    s.gliss(.013,.251,2980,449,.218,(.067,-.34),1.584,rough=.217)
    s.gliss(.044,.135,7300,1950,.169,(-.24,.26),1.338,rough=.423)
    s.gliss(.016,.085,482,1302,.153,(.076,-.176),.79,1,.57)
    s.hiss(.045,.113,1260,7340,.085,.003,.09,grit=231)
    s.grains(.003,.162,39,.363,1754,9846,.009)
    s.save(.147,.5,peak=.818)
    s=Layer('combust',1.126)
    s.crack(.0,1.16,153,power=1.258)
    s.crack(.019,.54,178,-.27)
    s.hiss(.002,.457,800,4980,.032,.00073)
    s.hiss(.001,.438,188,828,.104,.002)
    s.hiss(.019,.571,600,2380,.083,.0029,.104,grit=125)
    s.hiss(.008,.48,1650,6580,.183,.006,-.107,grit=72)
    s.hiss(.012,.393,95,437,.143,.019,-.127,grit=145)
    s.tone(.001,1.113,117,.119,.0012,0,1.107,.039,.013)
    s.tone(.026,.644,164,.082,.0037,.165,.625,.023)
    s.hiss(.093,.272,296,2260,.113,.018,.27,grit=136)
    s.gliss(.027,.366,1692,234,.277,(-.37,.464),.683,rough=.241)
    s.gliss(.106,.183,377,2274,.241,(.387,-.376),.912,rough=.381)
    s.gliss(.118,.091,785,349,.21,(-.116,.455),.762,1,.474)
    s.grains(.013,.428,42,.486,2330,10818,.009)
    s.grains(.166,.273,44,.609,682,4930,.007)
    for i in range(15):
        p=s.u(-.639,.639)
        h=s.u(.048,.797)
        s.crack(h,.139*(1.-h),s.u(540,1960),p,.263)
    s.save(.202,.748,peak=.875,drive=2.146,cut=68)
    s=Layer('invoke_rose',.768)
    s.gliss(.0,.123,830,4700,.219,(.08,-.261),.91,rough=.174)
    s.gliss(.01,.062,1180,443,.284,(-.34,.338),1.3,rough=.24)
    s.gliss(.08,.117,455,1280,.173,(.24,-.19),.732,1,.085)
    s.gliss(.092,.047,683,1892,.176,(.29,-.07),.996,1,.063)
    s.hiss(.0,.166,2120,6420,.014,.00045)
    s.tone(0,.142,316,.046,.001,bend=.412,stop=.009)
    chimes(s,[(.002,74,.827),(.065,78,.536),(.115,81,.546),(.177,86,.618)],.125,.202)
    refract(s,.061,.033,2059,4163,.19,9)
    s.save(.286,.819,peak=.723,drive=1.618)
    s=Layer('entrance',1.341)
    # Success opens a D add9 arpeggio and a displaced octave answer. First beat
    # is short enough for a second cast to remain distinct.
    s.crack(0,.216,266,power=1.026)
    s.hiss(.001,.102,1470,8720,.055,.003)
    s.gliss(.006,.073,799,5880,.183,(.33,-.35),.763,rough=.135)
    s.gliss(.044,.067,2360,749,.349,(-.38,.368),.825,rough=.113)
    s.tone(.009,.247,140,.064,.004,bend=.683,stop=.049)
    s.tone(.134,.123,147,.067,.007,bend=.247,stop=.027)
    chimes(s,[(.003,74,1.),(.033,81,.648),(.076,86,.697),(.168,90,.463),(.289,93,.32),(.461,95,.288),(.546,102,.127)],.226,.215)
    for i,f in enumerate([62,69,76,78,81]):
        s.tone(.016+i*.021,.078,note(f),.257,.037,s.u(-.318,.318),-.024,.028,.0037)
        s.tone(.022+i*.022,.024,note(f)*2.013,.236,.035,s.u(-.4,.4),-.02,.034,.0041)
    refract(s,.118,.028,3287,1208,.334,11)
    s.grains(.033,.039,38,.67,3360,10883,.009)
    s.save(.254,.919,peak=.761,drive=1.594)
    s=Layer('resist',.607)
    s.mode(.0,.52,733,.043,(1,1.313,2.17,4.11),pan=-.153)
    s.mode(.045,.362,599,.064,(1,1.46,1.997,4.77),pan=.16)
    s.hiss(.0,.459,1848,7770,.018,.00024)
    s.hiss(.014,.231,677,2580,.041,.006)
    s.gliss(.029,.191,3527,619,.121,(.13,-.236),.585,rough=.32)
    s.grains(.039,.184,17,.115,1387,6927,.007)
    s.save(.18,.517)

def splash(s,at,amp,dur,n=47):
    for i in range(n):
        u=s.u(0,1)
        p=s.u(-.66,.66)
        a=at+u*dur
        f=s.u(462,2810)
        gain=amp*s.u(.48,1.36)*(1.-.748*u)
        s.tone(a,gain,f,s.u(.006,.021),.00046,p,-s.u(.256,.737),s.u(.002,.016))
        s.hiss(a,gain*.687,f*.68,f*3.04,.009,.0011,p)

def snarl(s,at,amp,d,base,h=1.):
    # Synthetic voiced airflow through resonators. The unpitched component
    # is shared between formants, not a stock animal recording.
    t=time(d)
    n=t/d
    f=base*(1.19-.47*n+.26*np.exp(-((n-.24)/.18)**2)+.186*np.sin(t*161.)+.095*s.noise(t,13,167))
    a=wave(f)
    v=np.tanh(np.sin(a)*(3.1+np.sin(a*.5))+.56*np.sin(2*a))+.53*np.sin(.5*a)
    v+=.207*s.r.standard_normal(len(t))
    e=np.sin(np.pi*n)**.62
    v*=.86+.21*np.sin(a*.57)+.17*s.noise(t,35,131)
    x=.75*band(v,285*h,663*h)+1.13*band(v,818*h,1350*h)+.729*band(v,1840*h,2663*h)
    s.add(x*e,at,amp)
    s.hiss(at,.164*amp,2050,5570,d*.356,d*.11,grit=103)

def field():
    for i in range(2):
        s=Layer('door'+str(i),.786)
        foley(s,'door_open_'+str(i+1),1.,.008,98,6330,.99,extent=.719,attack=.0012)
        s.mode(.0,.181,518,.056,pan=.119)
        s.hiss(.0,.194,769,4475,.016)
        clinks(s,.006,.092,4,.049,1738,.039)
        s.save(.16,.611)
        s=Layer('finish'+str(i),.724)
        s.hiss(.0,.179,1130,7622,.028,.001)
        s.gliss(.0,.196,1610,357,.149,(-.146,.287),.57,rough=.44)
        s.hiss(.026,.248,348,1661,.055,.002,-.12,grit=128)
        s.grains(.0,.122,16,.159,1143,7370,.008)
        if i:
            snarl(s,.009,.43,.341,80.,.929)
            s.mode(.046,.186,583,.129,(1.,1.51,2.,3.08))
        else:
            s.tone(.023,.21,177,.057,.004,.18,1.361,.017)
            s.mode(.061,.093,1170,.069,(1.,1.216,2.186))
            s.hiss(.134,.112,286,969,.031,.004)
        s.save(.19,.766)
    for key in ['beast','bite','brute','ooze','rage','orders']:
        s=Layer(key,.932)
        if key=='orders':
            for d,m,v in [(0,62,.921),(.145,69,.776)]:
                for i,g in enumerate([.75,.6,.41,.29,.109,.036,.025]):
                    s.tone(d,v*g,note(m)*(i+1),.126,.013,s.u(-.25,.25),-.076,.015,.0028)
                s.hiss(d,.173,1180,4930,.039,.0027)
        elif key=='rage':
            snarl(s,.013,.51,.528,113,.912)
            s.crack(.0,.472,178)
            s.crack(.113,.337,186,.238)
            s.gliss(.003,.168,449,3112,.252,(-.32,.33),.896,rough=.38)
            s.tone(.05,.26,125,.131,.009,bend=.757,stop=.042)
            s.mode(.082,.246,812,.157,pan=-.1)
            s.grains(.0,.141,28,.369)
        else:
            s.crack(.0,.79,198 if key!='brute' else 144)
            if key=='brute':
                s.crack(.032,.46,142,.16,1.343)
                s.tone(.02,.76,92,.091,.009,bend=.73,stop=.022)
                snarl(s,.0,.976,.378,95,.821)
                s.grains(.019,.366,21,.191,437,7326,.011)
            elif key=='ooze':
                splash(s,.0,.452,.175,37)
                s.hiss(.0,.477,818,6480,.053,.0021,grit=230)
                s.gliss(.025,.387,1956,316,.153,(-.26,.38),.793,rough=.54)
            elif key=='bite':
                s.mode(.0,.361,1237,.012)
                s.hiss(.029,.499,1030,4780,.025,.0006,grit=182)
                s.grains(.008,.433,16,.117,769,6911,.0079)
                snarl(s,.013,.488,.157,146,1.241)
            else:
                s.gliss(.006,.293,2344,586,.139,(.19,-.242),.708,rough=.527)
                s.hiss(.018,.353,1017,3888,.046,.0024,grit=228)
                snarl(s,.004,.684,.184,107,1.114)
        s.save(.175,.69,cut=76 if key in ['rage','brute'] else 103)
    s=Layer('tap',.148)
    s.mode(.0,.371,1073,.011,(1.,1.33,2.157,3.49),a=.00029)
    s.mode(.007,.185,1739,.012,(1,1.83,2.514))
    s.tone(.0,.314,406,.014,.00032,bend=.573,stop=.0053)
    s.hiss(.0,.32,1318,6200,.0034,.00016)
    s.hiss(.005,.227,571,3217,.008,.00039)
    s.save(.064,.189,True,.684,cut=203,drive=1.47)
    s=Layer('arm',.309)
    s.hiss(.0,.355,941,6970,.009,.00017)
    s.mode(.0,.31,979,.035)
    s.tone(.004,.196,473,.021,.00042,bend=.65,stop=.008)
    chimes(s,[(.011,83,1.),(.046,90,.61)],.061,.166)
    s.save(.113,.279,True,peak=.66)
    for key in ['coins','drink','gear','paper','equip','new','potion','scroll']:
        s=Layer(key,.727)
        if key=='coins':
            for j,a in enumerate([0,.041,.089,.157]):
                hz=[1397,2061,2640,2930][j]
                v=[.425,.36,.262,.178][j]
                s.mode(a,v,hz,.077,(1.,1.29,1.76,2.624),pan=s.u(-.296,.296))
                s.hiss(a,v*.853,2020,10880,.009,.00062)
            clinks(s,.054,.114,5,.159,3513,.025)
        elif key in ['gear','equip']:
            s.crack(.0,.441,333,power=.641)
            s.mode(.001,.281,702,.046)
            s.hiss(.026,.141,1366,7423,.041,.003,grit=263)
            clinks(s,.012,.139,7,.139,2346,.036)
            if key=='equip':
                s.gliss(.033,.197,673,3921,.159,(-.228,.151),.917,rough=.201)
                s.crack(.154,.561,269,power=.729)
                s.mode(.154,.358,812,.101,(1,1.5,2.13,3.441))
                s.mode(.177,.191,1466,.074,pan=-.16)
        elif key in ['paper','scroll']:
            for i in range(3 if key=='paper' else 6):
                at=i*.043
                s.hiss(at,s.u(.15,.28),1490,8850,.032,.0018,s.u(-.347,.337),grit=232)
                s.hiss(at,s.u(.136,.203),411,2216,.027,.004,grit=157)
            s.gliss(.0,.126,2633,808,.118,(-.33,.347),.593,rough=.46)
            s.grains(.0,.091,18,.116,1920,9971,.0043)
            if key=='scroll':
                s.mode(.002,.124,1169,.09)
                s.gliss(.017,.097,753,4859,.152,(.16,-.18),.96,rough=.188)
        elif key in ['drink','potion']:
            s.mode(.0,.52,1468,.072,(1.,1.793,2.431,3.73))
            s.mode(.014,.244,2206,.094)
            s.hiss(.0,.241,1447,6262,.009)
            splash(s,.014,.113,.177,15)
            if key=='potion':
                s.tone(.018,.443,437,.044,.001,bend=-.48,stop=.011)
                s.tone(.077,.507,607,.043,.00068,bend=-.597,stop=.016)
                s.hiss(.026,.21,195,831,.046,.007)
                splash(s,.025,.149,.216,24)
        else:
            s.hiss(.0,.189,2070,8411,.028,.0015)
            chimes(s,[(.0,78,1.),(.061,81,.84),(.125,90,.588)],.13,.269)
            s.gliss(.006,.054,1937,6176,.156,(.13,-.2),.86)
        s.save(.171,.592,peak=.726,drive=1.67)

def places():
    # The slow bed and the nearer flames loop independently. Discrete
    # incidents use different lengths so the room does not pulse every step.
    s=Layer('hollow',20.5)
    t=time(20.5)
    for i,side in enumerate([-.676,.566]):
        z=1.+.253*np.sin(t*.78+i)+.161*np.sin(t*1.462+.54)
        s.add(.044*s.noise(t,144,528)*z+.013*s.noise(t,594,1607)*(2.-z)+.007*s.noise(t,1978,6380)*z,0,1.,side)
        s.add(s.noise(t,69,166)*(.82+.24*np.cos(t*.48-i)),0,.026,side)
    for j,f in enumerate([146.83,220.,293.66,659.26,440.,880.,587.33]):
        w=(.51+.49*np.sin(t*(.471+.022*j)+j*2.21))**2
        a=wave(f*(1+.0011*np.sin(t*.973+j)+.0008*np.sin(t*2.78)))
        s.add(np.sin(a)*w,0,[.047,.029,.027,.014,.017,.008,.018][j],s.u(-.618,.654))
    for i,a in enumerate([2.33,8.64,8.88,14.27,18.14]):
        f=s.u(720,1090)
        pan=s.u(-.52,.52)
        s.tone(a,.167,f,.038,.001,pan,-.54,.014)
        s.tone(a+.166,.039,f,.081,.003,-pan,-.54,.015)
        s.hiss(a,.051,1161,5590,.044,.004,pan)
        s.tone(a+.038,.027,f*1.52,.177,.002,pan)
    s.save(.41,1.911,peak=.483,cut=82,hi=9720,loop=True,drive=1.183)
    s=Layer('flame_loop',7.5)
    t=time(7.5)
    s.add(.112*s.noise(t,207,819)+.028*s.noise(t,1213,6586)+.096*s.noise(t,96,337),0,.51)
    for i in range(137):
        a=s.u(0,7.13)
        v=s.u(.018,.235)
        freq=s.u(490,3097)
        s.hiss(a,v,freq,8691,.006,.00009)
        s.hiss(a+.003,v*.832,256,freq,.011,.00031)
        s.tone(a+.001,v*.513,freq*.43,.005,.00026,bend=.995,stop=.003)
    s.save(.055,.21,True,.685,103,11900,True,1.425)
    for k in ['plume','glade','furnace','vaulted','spring','ratchet']:
        s=Layer(k,2.67)
        if k=='plume':
            for i in range(4):
                s.hiss(i*.132,.141,463,2168,.072,.016,-.38+i*.14,grit=77)
                s.gliss(i*.132,.063,1760,290,.19,(-.22,.347),.9,rough=.263)
            s.bell(.482,.059,1175,.35,.394)
        elif k=='glade':
            for i in range(5):
                a=i*.25
                s.gliss(a,.083,640,2740,.62,(-.34,.37),1.36,rough=.372)
                s.hiss(a,.107,2419,6629,.166,.041,s.u(-.42,.42),grit=142)
            for i in range(3):
                s.gliss(.22+.151*i,.051,2883,3997,.111,.35,.5,1,.144)
        elif k=='furnace':
            s.gliss(.0,.077,324,1250,1.1,(.38,-.36),.88,rough=.247)
            s.hiss(.005,.125,218,671,.48,.06)
            s.hiss(.147,.13,519,6116,.314,.097,-.289,grit=118)
            s.grains(.093,.171,83,1.386,477,8325,.006)
        elif k=='vaulted':
            for i,f in enumerate([293.66,440.,659.26,880.]):
                s.tone(i*.163,.182/(1.+i*.3),f,.417,.058,s.u(-.42,.42),.005,.068,.0012)
                s.mode(i*.163,.056,f*2,.268,pan=.18,det=.002)
            s.gliss(.0,.059,358,2430,.803,(.34,-.38))
        elif k=='spring':
            for a in [.0,.52,.61,1.12]:
                f=s.u(630,1390)
                s.tone(a,.315,f,.05,.002,s.u(-.54,.54),-.535,.016)
                s.tone(a+.036,.089,f*1.531,.064,.002,-.33,-.419,.021)
                splash(s,a,.049,.094,18)
            s.hiss(0,.063,1370,5866,.62,.091)
        else:
            for i in range(5):
                a=i*.213
                s.mode(a,.134,386+i*68,.09,(1.,1.415,2.31,3.58),pan=.23-i*.1)
                s.hiss(a,.148,784,3656,.018,.0022)
                clinks(s,a+.048,.087,3,.074,1511,.044)
            s.bell(1.094,.066,1175,.33,.23)
        s.save(.39,1.59,peak=.722,cut=119)
def rewards():
    # D / A / E is shared by arrival, the vault and the ascending motif.
    for k,hits in {
        'arrival':[(0,62),(.1,69),(.24,76),(.442,78)],
        'level':[(0,69),(.064,74),(.139,78),(.216,81),(.347,86),(.393,90)],
        'farewell':[(0,66),(.211,64),(.451,57),(.68,62)],
        'win':[(0,62),(.076,69),(.197,74),(.28,76),(.349,81),(.581,86),(.903,90)],
    }.items():
        s=Layer(k,2.52 if k in ['win','farewell'] else 1.719)
        if k in ['arrival','farewell']:
            s.hiss(.002,.048,366,3470,.21,.038,-.242,grit=81)
            s.tone(.006,.114,note(50 if k=='arrival' else 47),.42,.06,.17,.022,.077,.0021)
            s.gliss(.0,.031,883,3172,.392,(.26,-.31),1.34,rough=.12)
        else:
            s.crack(.0,.142,265,power=.867)
            s.gliss(.002,.066,742,6627,.273,(-.35,.23),.986,rough=.18)
            s.grains(.042,.031,22,.538,2918,10450,.014)
            refract(s,.044,.037,1213,3200,.206,8)
        for i,(at,m) in enumerate(hits):
            if k=='farewell':
                s.mode(at,.217,note(m),.246,(1.,2.012,3.03,5.17),.004,pan=.36*math.sin(i*3.8),det=.0009)
                s.bell(at+.017,.067,note(m+12),.36,.25*math.cos(i*3.6))
            else:
                s.bell(at,.169,note(m),.264 if i<len(hits)-1 else .342,.28*math.sin(i*3.74))
            s.tone(at,.114,note(m-12),.224,.014,s.u(-.24,.24),-.021,.028,.0031)
            s.tone(at+.056,.056,note(m+7),.256,.065,s.u(-.413,.413),-.003,.03,.0021)
        s.save(.31,1.244,peak=.766,drive=1.591)

def arcs(s,a,d,amp):
    # Irregular high-voltage arc. Quasi-periodic only over a short interval.
    t=time(d)
    hz=(166+111*np.sin(17*t)+89*s.noise(t,23,233))
    y=np.sin(wave(hz))
    e=np.tanh(y*11)*(.78+.34*s.noise(t,9,73))
    vocal=band(np.diff(e,prepend=0.),1140,12900)
    s.add((vocal+.066*e)*np.exp(-t/d*2),a,amp)
    for i in range(11):
        p=s.u(-.38,.38)
        at=a+s.u(.0,d*.78)
        s.hiss(at,.138*amp,2176,9379,.008,.00033,p)
        s.gliss(at,.107*amp,s.u(1493,3384),s.u(311,701),s.u(.018,.046),p,.588,1,.284)

def powers():
    for name in ['surge','spark','flare','flare_hit','flash','current','blast','storm','holy','mercury','whisper','hex','pool_cast','spray','flood','venom','shrink','seal_burst','bind','quake','vine','gravity','shift','echo','sunrise','ward','dread','forge','swarm','mend','cloak','clarity','horn']:
        s=Layer(name,1.048 if name not in ['surge','spark','current','flare','flare_hit','flash','whisper','pool_cast','hex'] else .641)
        if name=='surge':
            s.mode(.0,.151,920,.051)
            s.tone(.0,.246,296,.061,.001,bend=.61)
            s.gliss(.0,.173,416,2430,.204,(-.34,.346),1.151,rough=.216)
            s.gliss(.0,.085,2411,6866,.143,(.173,-.261),.971,rough=.117)
            s.gliss(.009,.068,584,1191,.129,.116,.815,1,.213)
            s.grains(.01,.158,24,.24,1826,9220,.007)
            s.bell(.023,.098,1318,.079,.16)
        elif name=='spark':
            s.crack(.0,.676,236,power=.947)
            s.mode(.006,.327,788,.08,(1,1.59,2.69,4.54))
            s.mode(.022,.176,2051,.061)
            s.gliss(.004,.276,2963,364,.169,(-.23,.26),.787,rough=.178)
            s.gliss(.019,.147,1831,618,.113,.227,.791,1,.271)
            s.grains(.013,.213,21,.243,2409,11600,.011)
        elif name in ['flare','flare_hit']:
            if name=='flare_hit':
                s.crack(.0,.78,192)
                s.hiss(.021,.359,224,974,.08,.007,grit=78)
                s.hiss(.042,.274,562,4630,.063,.0038,grit=221)
                s.tone(.01,.61,126,.066,.002,bend=1.456,stop=.026)
                s.gliss(.019,.276,3170,378,.199,(-.31,.313),.741,rough=.288)
            else:
                for i in range(2):
                    p=.36 if i else -.36
                    a=i*.074
                    s.crack(a,.313,336,p,.579)
                    s.gliss(a,.198,555,2789,.147,(.0,p),1.26,rough=.319)
                    s.gliss(a+.026,.142,2630,441,.203,(p,-p),.712,rough=.212)
                    s.gliss(a+.024,.073,833,1639,.091,p,.799,1,.236)
            s.grains(.0,.215,37,.374,1257,11730,.014)
        elif name in ['flash','current','storm']:
            s.hiss(.0,.293,1628,8633,.018)
            arcs(s,.002,.222,1.19)
            if name=='current':
                s.gliss(.017,.174,602,4481,.151,(-.213,.31),.654,.0,.17)
                s.gliss(.0,.103,2165,447,.104,.04,.741,1,.241)
                s.tone(.0,.23,370,.068,.002,bend=.74,stop=.012)
            else:
                s.crack(.0,.654,198)
                s.crack(.031,.378,177,-.248)
                s.gliss(.007,.198,3679,326,.177,(-.281,.363),.773,rough=.234)
                if name=='storm':
                    for i in range(3):
                        a=.042+.059*i
                        s.hiss(a,.32,109,676,.084,.006,s.u(-.29,.29),grit=79)
                        s.tone(a,.44,87+27*(2-i),.127,.003,s.u(-.22,.22),.86,.012)
                        arcs(s,a,.143,.539)
                        s.crack(a,.328,178,.239-i*.17)
                    s.grains(.137,.218,41,.451,1100,8062,.022)
        elif name in ['holy','mercury','clarity','sunrise']:
            bright=name in ['holy','mercury']
            s.crack(.0,.433 if bright else .167,281)
            s.gliss(.0,.174,963,6321,.19,(-.27,.446),.74,rough=.099)
            s.gliss(.016,.127,3412,685,.234,(.262,-.42),1.44,rough=.151)
            s.mode(.006,.178,896,.096,(1.,1.5,2.002,3.19))
            if name=='mercury':
                refract(s,.01,.187,3314,788,.171,12)
                s.gliss(.0,.163,3090,612,.206,(-.261,.441),1.3,1,.163)
            elif name=='holy':
                chimes(s,[(0,69,1.),(.003,76,.748),(.046,86,.776),(.124,93,.514)],.168,.267)
                s.tone(.01,.18,220,.107,.009,bend=.396)
            elif name=='sunrise':
                chimes(s,[(0,71,1.),(.054,78,.88),(.125,81,.761),(.187,86,.66),(.291,95,.38)],.142,.154)
                s.tone(.073,.129,369.99,.158,.028)
            else:
                chimes(s,[(.0,78,.88),(.018,81,.798),(.076,90,.457)],.237,.259)
                refract(s,.104,.046,1811,3107,.227,9)
        elif name in ['whisper','hex','dread','echo']:
            s.gliss(.0,.155,2374,379,.249,(-.31,.341),.738,rough=.43)
            s.gliss(.0,.112,598,2643,.207,(.24,-.48),1.33,rough=.359)
            s.gliss(.007,.08,1126,298,.261,.066,.9,1,.291)
            s.mode(.0,.122,817,.107,(1.,1.053,1.413,2.66))
            s.hiss(.002,.135,1066,6320,.055,.001,grit=92)
            if name=='hex':
                s.crack(0,.527,223)
                refract(s,.0,.106,2869,605,.132,9)
            if name=='echo':
                for i in range(4):
                    a=i*.092
                    s.mode(a,.296/(1.+.59*i),625-i*67,.098,(1,1.44,2.03,2.344),pan=.34*math.cos(i*3.))
                    s.tone(a,.247/(1.+.71*i),176-.13*i,.114,.001,bend=.67,stop=.026)
            if name=='dread':
                snarl(s,.041,.242,.311,117,.953)
                s.tone(.007,.242,123,.19,.005,bend=1.129,stop=.054)
                s.hiss(.097,.108,1560,4930,.137,.041,grit=78)
        elif name in ['pool_cast','spray','flood','venom','shrink']:
            s.hiss(.002,.348,765,6236,.066,.003,grit=87)
            s.hiss(.022,.094,3368,12049,.106,.014)
            splash(s,.008,.192,.269)
            if name=='pool_cast':
                s.gliss(.0,.218,416,3349,.149,(-.21,.28),.762,rough=.333)
                s.gliss(.017,.154,2411,434,.168,.12,1.01,rough=.188)
            elif name=='shrink':
                s.mode(.0,.211,917,.083)
                s.gliss(.008,.132,313,1547,.131,(-.26,.26),1.286,1,.19)
                s.gliss(.128,.089,1493,663,.169,(.22,-.34),.788,1,.16)
                chimes(s,[(.126,83,.78),(.236,78,.39)],.145,.159)
            else:
                s.crack(.0,.473,171)
                if name=='flood':
                    s.hiss(.013,.288,177,836,.193,.014,-.131,grit=131)
                    s.hiss(.062,.192,921,5960,.169,.018,.14,grit=263)
                    s.gliss(.0,.234,385,3272,.362,(.4,-.45),.613,rough=.187)
                    splash(s,.129,.162,.603,91)
                else:
                    s.hiss(.016,.236,1128,5234,.125,.022,.16,grit=134)
                    s.gliss(.0,.139,2347,469,.143,(-.4,.34),.754,rough=.182)
                    if name=='venom':
                        s.grains(.082,.246,35,.487,2211,13009,.019)
                        splash(s,.112,.17,.452,29)
        elif name in ['seal_burst','ward','forge']:
            s.crack(.0,.434,327)
            s.mode(.0,.484,712,.122,(1.,1.5,1.932,2.43,3.77))
            s.mode(.052,.233,1423,.089,pan=.238)
            clinks(s,.032,.186,7,.138,2509,.057)
            if name=='seal_burst':
                s.mode(.082,.255,607,.074,(1,1.271,1.927),pan=-.16)
                arcs(s,.013,.174,.641)
            if name=='forge':
                s.gliss(.0,.223,419,3880,.163,(-.18,.13),.848,rough=.283)
                s.crack(.154,.635,261)
                s.mode(.155,.459,889,.143,(1,1.5,2.036,3.106),pan=-.078)
                s.grains(.163,.257,28,.304)
            if name=='ward':
                chimes(s,[(.0,62,.89),(.086,81,1.),(.179,86,.827)],.182,.263)
                s.gliss(.012,.169,1274,4581,.318,(-.316,.334),.897)

        elif name in ['bind','quake','vine','blast']:
            s.crack(.0,.767,149,power=1.281)
            s.hiss(.003,.561,357,1083,.061,.001)
            s.hiss(.016,.478,983,6370,.092,.007,grit=177)
            s.grains(.009,.482,39,.213,573,9919,.011)
            s.grains(.083,.283,41,.406,884,8180,.009)
            if name in ('bind','vine'):
                for i in range(4):
                    a=.066*i
                    s.mode(a,.297,442+i*137,.022,(1,1.54,2.43,4.943))
                    s.hiss(a,.289,576,1860,.049,.007,s.u(-.51,.51),grit=103)
                    s.gliss(a,.197,254,1142,.102,(.31,-.31),.97,rough=.586)
                if name=='vine':
                    s.gliss(.0,.17,1533,6867,.303,(.35,-.43),.82,rough=.25)
                    s.grains(.126,.224,34,.39,3572,10316,.015)
            else:
                s.tone(.013,.768,97,.156,.003,bend=1.039,stop=.039)
                s.gliss(.008,.341,1851,124,.224,(-.34,.36),.71,rough=.334)
                if name=='quake':
                    s.crack(.091,.66,153,.27)
                    s.crack(.164,.51,166,-.233)
                    s.hiss(.123,.44,263,717,.101,.017,grit=117)
                else:
                    s.mode(.014,.427,763,.125,(1.,1.35,2.6,3.79))
                    refract(s,.0,.143,867,3118,.237,12)
        elif name in ['shift','gravity','cloak']:
            s.gliss(.0,.242,3291,246,.198,(-.46,.43),.95,rough=.172)
            s.gliss(.0,.121,1729,296,.207,(.297,-.294),.6,1,.164)
            s.gliss(.046,.154,337,5911,.225,(.28,-.32),.734,rough=.208)
            s.mode(.002,.264,935,.088,(1,1.466,2.133,3.54))
            s.tone(.011,.413,117,.078,.003,bend=1.12,stop=.029)
            if name=='shift':
                s.crack(.122,.533,278)
                refract(s,.153,.121,2423,967,.216,8)
            elif name=='gravity':
                s.tone(.081,.416,154,.164,.011,bend=-.49,stop=.137)
                s.hiss(.014,.217,123,570,.135,.048)
                s.crack(.196,.821,161)
                s.grains(.157,.219,31,.237)
            else:
                s.gliss(.123,.168,4617,663,.312,(.39,-.27),.752,rough=.181)
                s.tone(.134,.094,882,.183,.016,.147,-.076,.056,.005)
        elif name=='swarm':
            s.hiss(0,.199,927,3450,.017,.003)
            for i in range(11):
                a=i*.045
                p=.611*math.cos(3.39*i)
                s.hiss(a,.148,461,2883,.033,.011,p,grit=281)
                s.gliss(a,.138,2707,1134,.082,(p,p*.46),1.121,rough=.351)
                s.bell(a,.058,note([81,86,88,93,95][i%5]),.064,p)
        elif name=='mend':
            chimes(s,[(0,74,1.),(.097,81,.774),(.174,90,.536)],.199,.225)
            s.tone(.013,.189,293.66,.162,.039,0,-.061,.049,.003)
            s.tone(.077,.12,440.,.163,.046,.26,.011,.038,.005)
            s.gliss(.0,.063,680,4127,.364,(-.27,.33),1.168)
            splash(s,.002,.053,.28,26)
        elif name=='horn':
            snarl(s,.0,.32,.387,84.,.915)
            for i,q in enumerate([1.,.74,.581,.248,.157,.088,.035]):
                s.tone(.023,q*.26,146.83*(i+1),.286,.037,s.u(-.26,.22),-.17,.051,.0083)
            s.hiss(.0,.148,581,2240,.162,.028)
        else:raise KeyError(name)
        s.save(.211,.772,peak=.811,drive=1.896)

if __name__=='__main__':
    # libvorbis on Windows needs more stack than Python's main thread on
    # some installations. Keep serialization single-threaded on a large stack.
    import threading, concurrent.futures
    groups=dict(steps=steps,combat=combat,wands=wands,field=field,places=places,rewards=rewards,powers=powers)
    threading.stack_size(16*1024**2)
    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as work:
        for group in sys.argv[1:] or groups:
            work.submit(groups[group]).result()
    print(f"Rendered {len(completed)} clips in {out}")
