"""Fitted leggings, layered greaves and articulated leather soles."""
from blocks import *
from jerkin import seam,deep,saddle,oak,sienna,thread,bronze,brass
def build(g,c,armoured):
    k=c.k
    human=c.key in ('human','elf')
    short=c.key in ('dwarf','kobold_hero')
    for s,side in [(-1,'Right'),(1,'Left')]:
        A=side+'UpLeg';B=side+'Leg';D=side+'Foot';E=side+'ToeBase'
        a,b,d,e=(c.j[n] for n in (A,B,D,E))
        g.mark("leg_"+side)
        R=c.calf
        thigh=min(c.pelvis*.957,R*1.857)
        steps=20
        angles=np.linspace(0.,tau,steps+1)[:-1]
        def weight(p):
            return span([(d[1],D),(d[1]+.076*k,B),(b[1]-.062*k,B),(b[1]+.062*k,A),
                         (a[1]-.084*k,A),(a[1]+.04*k,'Hips')],p[1])
        leg=[]
        # (fraction of bone, left-right width, depth, offset to front)
        spec=[(-.154,.831,.78,.01),(-.051,.974,.987,-.064),(.072,1.008,1.13,-.017),
               (.171,.991,1.143,.033),(.29,.941,1.135,.123),(.43,.879,1.035,.146),
               (.551,.828,.961,.151),(.651,.732,.868,.112),(.714,.678,.796,.091),
               (.748,.654,.743,.109),(.793,.673,.761,.106),(.833,.625,.694,.068),
               (.87,.612,.673,.066),(.926,.59,.66,.061),(.984,.567,.653,.068),
               (1.034,.566,.659,.051),(1.083,.543,.63,.026),(1.139,.529,.631,-.062),
               (1.222,.56,.682,-.105),(1.297,.594,.703,-.123),
               (1.439,.567,.642,-.129),(1.52,.53,.602,-.143),(1.685,.447,.522,-.122),
               (1.731,.406,.493,-.09),(1.932,.363,.426,.0),(2.051,.349,.358,.0)]
        for h,wide,deepth,shift in spec:
            p=mix(a,b,h) if h<=1. else mix(b,d,h-1.)
            top=1. if armoured else (.784 if not short else .68)
            shrink=smooth((h-2.+top+.004)/.101)
            wide*=1.-.31*shrink
            deepth*=1.-.337*shrink
            shift*=1.-.55*shrink
            def lo(theta):
                r=1.+.024*sin(theta*5.+h*6.)+.022*sin(theta*2.+h*13.)
                extra=max(0.,cos(theta))**5*exp(-((h-.987)/.073)**2)
                return p+V(((wide*r*sin(theta)+s*(.034*cos(6.*h+.4)))*thigh,
                         R*.086*sin(theta+.43)*sin(pi*h),
                         thigh*(deepth*cos(theta)*r+shift+.041*extra)))
            leg.append([lo(t) for t in angles])
        color={'elf':'392746','human':'382b32','dwarf':'463135','tengu':'29223a',
                'drac':'203151','kobold_hero':'433243'}[c.key]
        g.rings(leg[::-1],color,weight,CLOTH,paint=lambda b,y,t,i,j,p:
            b*(.882+.174*cos(t*tau)*sin(y*3.11)+.078*sin(i*1.858+sin(t*11.))+.06*sin(t*4.*pi)))
        outer=steps//4*s
        seam(g,[row[outer] for row in leg[1:16]],'251e26',weight,.00261*k,CLOTH)
        seam(g,[row[outer+1] for row in leg[1:16]],'75452f',weight,.00184*k,LACE)
        # Above the knee only one leg carries a tied strap with a brass buckle.
        if s<0:
            tags=[]
            for h in [.542,.555,.616,.624]:
                rows=[]
                for t in angles:
                    y=h+.031*sin(t)
                    p=mix(a,b,y)
                    w=.868-.892*(y-.542)
                    rows.append(p+thigh*V((w*sin(t)+.027,0.,(w+.16)*cos(t)+.127)))
                tags.append(rows)
            g.rings(tags[::-1],saddle,A,LEATHER,False)
            seam(g,tags[1]+tags[1][:1],sienna,A,.0024*k)
            pin(g,mix(tags[1][-2],tags[2][-2],.5),.007*k,ANTIQUE,A,unit(Z-X),False)
        g.mark('foot_'+side)
        def ankleweight(p):
            return span([(d[1]-.019*k,D),(d[1]+.071*k,B)],p[1])
        def soleweight(p):
            return wblend(D,E,smooth((p[2]-e[2]+.031*k)/(.087*k)))
        sh=1. if armoured else (.784 if not short else .68)
        base=shade(STEEL,NAVY,.22) if armoured else (saddle if human else OX)
        surf=IRON if armoured else LEATHER
        border=GOLDEN if armoured else oak
        def greave(t,scale=1.):
            q=t*sh
            r=R*scale*np.interp(q,[-.14,.062,.173,.296,.478,.641,.709,.81,.973,1.041],
                            [.87,.882,.807,.879,1.05,1.214,1.234,1.192,1.14,1.11])
            r*=1.+.101*armoured
            pts=[]
            for u in angles:
                co=cos(u);si=sin(u)
                fold=.044*sin(q*58.+2.*si-1.284*co)*exp(-((q-.165)/.171)**2)
                bend=q+.041*t**3*max(.0,co)**3-.02*si
                center=mix(d,b,bend)
                w=.986*si*(1.+fold)+.032*s
                z=co*(1.191+fold)-.138*sin(q*2.78)
                pts.append(center+V((w*r,.0,r*z)))
            return pts
        rows=[greave(t,off) for t,off in [(-.123,.986),(-.058,.966),(.021,.995),(.106,1.012),
              (.159,1.),(.215,1.032),(.246,.978),(.322,1.),(.43,1.),(.597,1.),(.747,1.),
              (.849,.991),(.901,1.002),(.977,1.),(1.,1.046)]]
        g.rings(rows,base,ankleweight,surf,False,paint=lambda b,u,t,i,j,p:
            b*(.789+.242*sin(pi*u)+.07*cos(t*tau)+.08*sin(14.*t+1.684*i)))
        under=greave(.873,1.08)
        welt=[greave(h,r) for h,r in [(.858,1.084),(.877,1.103),(.913,1.088),
                (.98,1.074),(1.,1.082),(1.016,1.083),(1.019,.94)]]
        g.rings(welt,border,ankleweight,surf,False)
        for i in [1,5]:seam(g,welt[i]+welt[i][:1],ANTIQUE if i==5 else deep,ankleweight,.003*k,GOLD if i==5 else LEATHER)
        # Hand-stitched central tongue, with independent buckle straps.
        tongue=[[row[j] for j in (-3,-2,-1,0,1,2,3)] for row in [greave(t,1.045) for t in np.linspace(.033,.924,15)]]
        g.rings(tongue,STEEL if armoured else oak,ankleweight,surf,False,False)
        for j in [-1,0]:
            seam(g,[row[j] for row in tongue],ANTIQUE if armoured else deep,ankleweight,.0031*k,surf)
        for t in (.213,.763):
            band=[greave(t+h,1.101) for h in (-.031,.0,.029)]
            g.rings(band,deep if not armoured else STEEL,ankleweight,LEATHER,False)
            axis=unit(X*s*.791+Z*.692)
            p=band[1][3*s]+.002*axis
            circle(g,p,(.012*k,.01*k),.003*k,brass,ankleweight,axis=unit(cross(Y,axis)),n=9)
        if armoured:
            p=mix(d,b,.96)+R*Z*1.244
            g.oval(p,(R*1.127,R*1.303,R*.465),SILVER,ankleweight,IRON,14,7)
            crest(g,p+.423*R*Z,.72*R,GOLDEN,ankleweight,spikes=4,gem=c.jewel)
        # Heel, waist under the arch, vamp and round toe are lofted across
        # transverse sections. Toe roll belongs to the toe joint only.
        w=R*(1.068 if human else 1.09)
        foot=max(.102,e[2]-d[2])
        floor=.005*k
        spec=[(-.464,.33,.72),(-.391,.694,1.032),(-.286,.832,1.206),(-.12,.901,1.319),
           (.064,.916,1.283),(.227,.886,1.143),(.38,.857,.941),(.57,.939,.751),
           (.746,1.018,.606),(.921,1.038,.564),(1.105,.951,.521),
           (1.214,.864,.481),(1.308,.671,.411),(1.375,.347,.32),(1.401,.073,.231)]
        out=[];instep=[]
        across=np.linspace(-1.,1.,15)
        for i,(z,width,height) in enumerate(spec):
            x=d[0]-s*w*.112*max(0.,z-.523)
            start=floor+k*(.009*max(.0,z-1.)*3.61+.011*exp(-((z-.414)/.247)**2))
            lip=start+k*.024
            back=d[2]+z*foot
            sole=[]
            for sign,off,h in [(-1,.994,.0),(-1,1.052,.29),(-1,1.046,.78),(-1,1.003,1.),
                 (1,1.003,1.),(1,1.046,.78),(1,1.052,.29),(1,.994,.0)]:
                sole.append(V((x+sign*w*width*off,mix(start,lip,h),back)))
            out.append(sole)
            row=[]
            for t in across:
                u=sin(t*pi*.5)
                y=lip+height*d[1]*max(0.,cos(t*pi*.5))**.786
                row.append(V((x+u*w*width,y,back)))
            instep.append(row)
        g.rings(out,deep,soleweight,LEATHER,True,flip=True,
            paint=lambda b,h,t,i,j,p:b*(.623+.754*(j==2 or j==5)))
        g.rings(instep,base,soleweight,surf,False,False,True,
            paint=lambda b,h,t,i,j,p:b*(.631+.45*sin(pi*t)+.119*sin(pi*h)+.087*cos(h*14.2+1.44*t)))
        for j in (0,-1):seam(g,[row[j] for row in instep],bronze,soleweight,.0032*k)
        for i in (0,-1):
            end=instep[i]
            wall=[V((p[0],out[i][3][1],p[2])) for p in end]
            g.rings([wall,end],base,soleweight,surf,False,False,flip=i==0)
        seam(g,instep[9],brass if armoured else deep,soleweight,.0045*k,surf)
        if armoured:seam(g,instep[11],ANTIQUE,soleweight,.0039*k,GOLD)
        else:seam(g,instep[8],sienna,soleweight,.0028*k)
