"""Short stereo boot contacts from the project's CC0 footwear recordings and additive synthesis.
Run offline to build the Ogg set. Audio and particle times share the same sole contact.
"""
from acoustics import *
for i in range(4):
    side='l' if i%2==0 else 'r'
    bias=.082*(-1 if side=='l' else 1)
    shoe=sample('step_stone_'+side+str(1+(i//2+i%2)%3))
    boot=sample('step_boot_heavy'+str(i%2+1))
    wet=sample('step_wet_'+str(i%2+1))
    t=np.arange(int(.285*sr))/sr
    a=rng.uniform(.926,1.047)
    def fit(y,rate=1):
        return np.interp(t*sr*rate,np.arange(len(y)),y,right=0)
    def ring(f,tau,start=.004):
        return np.sin(2*np.pi*f*a*(t-start))*env(t,start,tau,.0017)
    noise=rng.normal(0.,1.,len(t))
    heel=unit(bp(fit(boot,.954*a),82,2210)*env(t,0,.112,.001))
    grain=unit(bp(fit(shoe,.924*a),278,4660)*env(t,.001,.097,.001))
    warmth=unit(bp(noise,107,375)*env(t,0,.041,.003))
    tread=unit(bp(noise,810,5150)*env(t,.012,.052,.011))
    head=unit(np.sin(2*np.pi*(114*t+.95*(1-np.exp(-t*111.)))*a)*env(t,.0,.032)+.41*ring(282,.021))
    toe=.22*ring(240,.028,.035)+.16*ring(384,.015,.04)
    scrape=unit(bp(fit(shoe,.813*a),390,2480)*env(t,.038,.072,.012))
    body=.84*heel+.10*warmth+.057*head+.094*scrape
    rock=body+.312*grain+.073*tread+.22*toe+.027*ring(711,.043)
    save('slate'+str(i),space(rock,.30,bias),.81)
    if i<2:
        rug=bp(.54*body+.086*warmth+.076*grain,85,1300)+.062*tread
        save('velvet'+str(i),space(rug,.119,bias),.70)
        spray=unit(bp(fit(wet,.93*a),480,7000)*env(t,.008,.115))
        save('pool'+str(i),space(body*.77+spray*.50+tread*.073,.216,bias),.76)
        brass=.86*body+.26*grain+.12*toe+.075*ring(591,.051)+.041*ring(906,.034)+.036*ring(1794,.043)
        save('bronze'+str(i),space(brass,.264,bias),.80)
        mail=.54*heel+.3*warmth+.29*grain+.095*ring(1510,.044,.021)+.085*ring(1563,.050,.026)+.053*ring(2306,.029,.034)
        save('mail'+str(i),space(mail,.097,bias),.72)
# One restrained harmonic response when you cross the very centre.
t=np.arange(int(sr*1.44))/sr
bell=np.zeros(len(t))
for f,amp,decay,onset in [(440,.098,.210,.033),(659.26,.31,.319,.033),(879.9,.23,.255,.097),(1322,.19,.201,.018),(1790,.092,.12,.009),(2363,.031,.093,.056)]:
    bell+=amp*env(t,onset,decay,.012)*np.sin(2*np.pi*t*(f+.127*np.cos(6*t)))
save('resonance',space(bell,.51,.0,.595),.83)
