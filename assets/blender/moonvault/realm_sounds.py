"""Shoe, cloak and near-field environmental details. No source music or speech."""
from acoustics import *
rng=np.random.default_rng(827642)
def noise(t,f,g):return unit(bp(rng.normal(0,1,len(t)),f,g))
def tone(t,f,t0,decay,depth=0.,tau=.015,attack=.004):
    a=np.maximum(.0,t-t0)
    return np.sin(2*np.pi*f*(a+tau*depth*(1.-np.exp(-a/tau))))*env(t,t0,decay,attack)
def time(seconds):return np.arange(round(seconds*sr))/sr
for i in range(2):
    t=time(.38)
    shoe=sample('step_stone_'+('lr'[i])+'2')
    shoe=unit(bp(np.pad(shoe,(0,len(t)))[:len(t)],96,1270))*np.exp(-t*8.6)
    heel=.54*shoe+.66*env(t,.001,.035)*noise(t,93,449)+tone(t,94+6*i,.012,.036,.62)*.15
    twig=noise(t,1323,5561)*env(t,.014,.062,.017)*.51
    for j in range(17):
        on=rng.uniform(.006,.139)
        twig+=noise(t,1711,5147)*env(t,on,rng.uniform(.003,.021),.0004)*rng.uniform(.087,.308)
    side=-.079 if i==0 else .079
    save('moss'+str(i),space(.78*heel+twig,.096,side,.28),.73)
    slag=.37*noise(t,771,3427)*env(t,.061,.057)
    for j in range(7):
        on=rng.uniform(.00,.153)
        slag+=tone(t,rng.uniform(1676,4629),on,.010,.089,.01,.0003)*.109
    save('cinder'+str(i),space(heel+slag,.161,side,.33),.74)
    save('marble'+str(i),space(.75*heel+.19*tone(t,286+i*17,.041,.089,-.119)+.109*noise(t,1355,4603)*env(t,.0,.078),.33,side,.63),.69)
    weave=.313*noise(t,390,1308)*env(t,.035,.093,.052)+.607*noise(t,1515,3909)*env(t,.049,.064,.023)
    save('weave'+str(i),space(weave,.108,side,.27),.523)
# Distinctive arrivals. A single short stereo sound can be alive at a time.
t=time(1.57)
wing=np.zeros_like(t)
for j in range(9):
    start=.072+j*.139+rng.uniform(-.02,.015)
    wing+=noise(t,416+j*54,1675+j*87)*env(t,start,.046,.018)*(1.-j*.093)
    wing+=noise(t,1866,3911)*env(t,start+.023,.033,.011)*.36
save('plume',space(wing,.161,-.063,.53),.69)
t=time(3.03)
wind=noise(t,288,1711)*env(t,.04,.71,.19)*.142
for j in range(4):
    start=[.0,.232,1.16,1.419][j]
    a=np.maximum(0,t-start)
    hz=[1648,2124,1811,2002][j]
    phase=hz*a-196.*a**2-(264+42*j)*.032*(1.-np.exp(-a/.032))
    wind+=np.sin(2*np.pi*phase)*env(t,start,.083,.034)*(.224-.029*j)
save('glade',space(wind,.25,-.08,.51),.52)
t=time(2.47)
fire=(noise(t,76,291)+.38*noise(t,300,1671))*env(t,.012,1.05,.118)
for i in range(41):
    on=rng.uniform(.02,2.32)
    fire+=rng.uniform(.046,.29)*noise(t,rng.uniform(530,2680),6825)*env(t,on,rng.uniform(.004,.035),.0012)*(1.-on*.23)
save('furnace',space(fire,.21,.039,.53),.672)
t=time(2.86)
ghost=noise(t,228,775)*env(t,.011,.51,.159)*.34
for j,h in enumerate([183.,274.49,370.,732.2]):
    ghost+=tone(t,h,.23*j,.61,.039,.42,.18)*[.18,.19,.08,.052][j]
save('vaulted',space(ghost,.41,.05,.81),.57)
t=time(2.84)
spray=(noise(t,572,2061)+.45*noise(t,2281,6481))*env(t,.012,1.14,.086)
for j in range(39):
    on=rng.uniform(.01,2.24)
    spray+=tone(t,rng.uniform(511,1836),on,.017,-.41,.016,.001)*rng.uniform(.034,.176)*(1.-on*.21)
save('spring',space(spray,.232,-.079,.61),.63)
t=time(1.891)
gear=noise(t,104,451)*env(t,.009,.52,.034)*.336
for j in range(7):
    start=.04+j*.21
    gear+=noise(t,1274,3179)*env(t,start,.016,.0009)*.63*(1.-j*.096)
    gear+=tone(t,710+160*(j%2),start+.013,.029,.03,.018,.001)*.093
for h in [523.,1051.3,2684.8]:
    gear+=tone(t,h,.117,.24,.01,.03,.002)*.049
save('ratchet',space(gear,.25,.05,.51),.613)
