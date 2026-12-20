"""The animated GLBs supply timing and joint angles, not fixed outfit sizes.
All metrics are in metres and relative to the calibrated origin of each rig.
Generate skin, hand sockets, shoulder pack and clothes from one pattern.
"""
from sculpt import *
from copy import deepcopy

# (pelvis height, lower/upper spine, shoulder height, throat, base of skull,
#  half shoulder distance, humerus, radius, hip half-spacing, thigh, knee)
sizes={
    "human":(.902,1.004,1.135,1.256,1.422,1.478,1.574,.171,.299,.246,.096,.873,.483),
    "elf":(.893,1.011,1.132,1.263,1.405,1.466,1.558,.161,.291,.248,.092,.862,.474),
    "dwarf":(.707,.794,.904,1.014,1.171,1.219,1.291,.231,.272,.235,.114,.666,.387),
    "minotaur":(.887,.997,1.126,1.245,1.475,1.559,1.721,.286,.334,.275,.135,.831,.473),
    "drac":(.906,1.021,1.143,1.268,1.458,1.533,1.638,.193,.311,.282,.103,.867,.487),
    "tengu":(.909,1.027,1.146,1.267,1.42,1.489,1.568,.18,.274,.259,.092,.875,.493),
    "kobold_hero":(.634,.737,.818,.913,1.033,1.106,1.184,.131,.209,.191,.072,.611,.336)}
units={"human":.0945,"elf":.093,"dwarf":.127,"minotaur":.145,"drac":.121,"tengu":.121,"kobold_hero":.122}
def lay_out(key,rig):
    if key not in sizes:return rig
    g=deepcopy(rig)
    j={k:V(a) for k,a in rig["joints"].items()}
    hip,s1,s2,s3,at,neck,chin,half,arm,fore,dx,top,knee=sizes[key]
    base=V(j["Hips"])
    # Preserve the stride centre of the original root skeleton.
    x0,z0=base[0],base[2]
    k=chin/1.57
    def joint(b,x,y,z):
        if b in j:j[b]=V((x0+x,y,z0+z))
    for b,y,z in [('Hips',hip,.0),('Spine',s1,.003),('Spine1',s2,-.012),
          ('Spine2',s3,-.026),('Neck',neck,-.016),('Head',chin,.007)]:
        joint(b,.0,y,z*k)
    for sign,word in ((-1.,'Right'),(1.,'Left')):
        def place(n,x,y,z):joint(word+n,sign*x,y,z)
        foot=j[word+'Foot'][1]
        w=dx*(1.113 if key=='minotaur' else 1.021)
        place('UpLeg',dx,top,.0)
        place('Leg',dx*.997,knee,.008*k)
        foot_z=-.021*k
        forefoot=.142*k
        if key in ('dwarf','minotaur'):forefoot=.151
        place('Foot',w,foot,foot_z)
        place('ToeBase',w,j[word+'ToeBase'][1],foot_z+forefoot)
        place('Shoulder',half*.312,at+.019*k,-.016*k)
        place('Arm',half,at,-.025*k)
        place('ForeArm',half+arm,at-.012*k,-.037*k)
        place('Hand',half+arm+fore,at-.019*k,-.028*k)
    if 'Tail' in j:
        for b in ('Tail','Tail1','Tail2'):
            if b in j:j[b]=j[b]+V((0.,hip-base[1],.0))
        # The tail emerges below the girdle from the sacrum.
        if key=="drac":
            j['Tail']=V((x0,hip-.041,z0-.083))
            j['Tail1']-=Y*.056
    g['joints']={n:v.tolist() for n,v in j.items()}
    return g

def layout(key):
    base=rigs[key];after=lay_out(key,base)
    if base is after:return None
    return {n:(V(after['joints'][n])-V(b)).round(7).tolist() for n,b in base['joints'].items()}
