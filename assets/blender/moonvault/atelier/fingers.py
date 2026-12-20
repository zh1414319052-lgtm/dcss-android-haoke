"""Grip coordinates: +Y up the shaft, -X towards the edge, +Z towards
the palm side of the right fist. Wrist point is retained with every prop.
"""
from blocks import *

def grip(sign,style,gloved):
    g=Sculpt();s=sign
    relax=style=='rest'
    open_hand=style=='cast' or relax
    clenched=style in ('fist','nock','pinch')
    r=.013 if clenched else .0325
    main='653622' if gloved else 'ca8b61'
    shade0='351e21' if gloved else 'b9784c'
    mat=LEATHER if gloved else SKIN
    tint=0. if gloved else 1.
    def oval(p,dim,c=main,m=mat,n=10,h=5,rot=None):
        g.oval(p,dim,c,None,m,n,h,rot,detail=tint if m==mat else 0.)
    def digit(points,radii):
        g.cord(points,radii,main,None,mat,8,2,detail=tint,
            paint=lambda b,h,q,i,j,p:b*(.83+.136*cos(5.28*pi*h)+.08*sin(h*pi)))
    wrist=V((.081,-.012,-.026*s))
    g.meta['wrist']=wrist.tolist()
    # Thenar and hypothenar forms. No palm plane through the grip.
    g.mark("palm")
    g.cord([(.105,-.016,-.022*s),wrist,(.049,-.001,-.035*s),(.024,.0,-.046*s),(.0,.0,-.052*s),(-.018,.0,-.048*s)],
        [(.027,.024),(.033,.031),(.047,.026),(.048,.024),(.051,.018),(.041,.014)],shade0 if gloved else OX,None,LEATHER,14,2,Y)
    oval((.056,.014,.004*s),(.022,.034,.033),shade0 if gloved else OX,LEATHER,12,6,rz(-.146))
    # Reinforced palm and a thin wrap at the wrist. Bare finger pads remain
    # visible even with leather finger stalls. A mail gauntlet covers them.
    oval((.034,.0,-.055*s),(.046,.047,.016),BROWN,LEATHER,13,7)
    band=[V((.064,t,-s*sqrt(max(.0,1.-t*t/.002304))*.03-.03*s)) for t in np.linspace(-.041,.041,12)]
    g.cord(band,.0041,ANTIQUE,None,LEATHER,6,1)
    if not gloved:
        for offset in (-.024,.0,.024):
            seam=[V((.055,offset*.78,-.062*s)),V((.024,offset,-.07*s)),V((-.004,offset*1.24,-.061*s))]
            g.cord(seam,.00215,LIGHT,None,LEATHER,5,2)
        g.oval((.065,-.001,-.062*s),(.009,.009,.004),ANTIQUE,None,GOLD,9,5)
    for i in range(4):
        g.mark("digit"+str(i))
        t=.038-.026*i
        if relax:
            u=[.092,.102,.096,.075][i]
            curl=.027+.011*i
            pts=[(.012,t,-.055*s),(-u*.38,t*1.046,-.047*s),(-u*.896,t*1.088,-.023*s),(-u,t*1.148,(curl-.01)*s)]
        elif open_hand:
            u=[.117,.133,.117,.096][i]
            pts=[(.008,t,-.053*s),(-.035,t*1.19,-.047*s),(-u*.734,t*1.444,-.025*s),(-u,t*1.661,.006*s)]
        elif style=='pinch':
            pts=[(.013,t,-.046*s),(-.006,t,-.039*s),(-.017,t,-.021*s),(-.021,t,.001*s),(-.012,t,.019*s),(.008,t,.02*s)]
        elif clenched:
            if style=='nock':t+=.007 if i<2 else -.007
            widen=.017 if style=='nock' and i<2 else .0
            pts=[(.013,t,-.051*s),(-.021,t,-.041*s),(-.039-widen,t,-.017*s),(-.027-widen,t,.017*s),(-.001,t,.028*s),(.017,t,.021*s)]
        else:
            pts=[(.015,t,-.051*s),(-.018,t,-.048*s),(-.042,t,-.028*s),(-.049,t,.003*s),(-.035,t,.034*s),(-.004+.009*i,t,.048*s)]
        sizes=[.014,.012,.0107,.0074] if open_hand else [.0145,.014,.0127,.012,.011,.008]
        if gloved:sizes=[x*1.117 for x in sizes]
        digit(pts,sizes)
        if not gloved:
            g.cord(pts[:2],[sizes[0]*1.135,sizes[1]*1.11],BROWN,None,LEATHER,9,2)
        oval(pts[-1],(.009,.009,.009))
        if gloved:
            oval((-.005,t,-.064*s),(.021,.012,.011),SILVER,IRON,8,4)
        else:
            oval(pts[-1],(.0072,.0062,.008),shade(main,LINEN,.23),SKIN,7,4)
    g.mark("thumb")
    if style=='pinch':pts=[(.066,.018,-.026*s),(.057,.034,.011*s),(.036,.041,.029*s),(.009,.032,.041*s),(-.013,.027,.036*s)]
    elif relax:pts=[(.063,.014,-.019*s),(.042,.041,.002*s),(.018,.057,.026*s),(-.009,.053,.044*s)]
    elif open_hand:pts=[(.057,.019,-.014*s),(.031,.048,.011*s),(.021,.061,.046*s),(.006,.072,.068*s)]
    else:pts=[(.065,.026,-.022*s),(.054,.042,.017*s),(.031,.05,.043*s),(.003,.042,.059*s),(-.021,.03,.062*s)]
    digit(pts,[.022,.022,.018,.011] if open_hand else [.025,.023,.02,.018,.01])
    oval(pts[-1],(.011,.012,.012))
    if gloved:
        oval((.037,.0,-.061*s),(.042,.051,.013),STEEL,IRON,12,6)
        g.prism((.038,.0,-.072*s),(.022,.027,.006),GOLDEN,None,GOLD,6,rx(-s*pi*.5))
    return g

def gauntlets(c,dressed):
    g=c.make()
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'ForeArm';B=side+'Hand'
        a=c.j[A];b=c.j[B]
        g.mark(side)
        if dressed:
            prof=[(.177,1.061),(.194,1.143),(.271,1.142),(.403,1.064),(.721,.823),(.846,.701),(.905,.672),(.957,.604)]
        else:
            prof=[(.422,.979),(.49,1.019),(.702,.839),(.856,.644),(.924,.616)]
        # Bottom of a sleeve overlaps the top of the articulated wrist.
        phase=[mix(a,b,t) for t,r in prof]
        g.cord(phase,[r*c.a for t,r in prof],STEEL if dressed else OX,A,IRON if dressed else LEATHER,13,1,X if abs(unit(a-b)[0])<.8 else Y)
        for u,r in [prof[1],prof[-2]]:
            g.cord([mix(a,b,u-.035),mix(a,b,u+.035)],(r+.039)*c.a,CHAMP if dressed else LIGHT,A,GOLD if dressed else LEATHER,13)
        if dressed:
            for k in (-1.,0.,1.):
                path=[p+Y*r*c.a*.937+k*c.a*.349*Z for p,(u,r) in zip(phase,prof)]
                g.cord(path,.0047*c.k,GOLDEN,A,GOLD,5)
        else:
            g.cord([mix(a,b,.558),mix(a,b,.641)],[.99*c.a,.967*c.a],BROWN,A,LEATHER,12)
    return g

def build(c,emit):
    for b in [False,True]:emit('gauntlets' if b else 'cuffs',gauntlets(c,b))

def shared(emit):
    for sign in [1,-1]:
        for style in ['hold','fist','cast','nock','rest','pinch']:
            for glove in [False,True]:
                emit(('right_' if sign==1 else 'left_')+style+('_mail' if glove else ''),grip(sign,style,glove))
