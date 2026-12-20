"""Build one or more patterns. Run bake.gd on the resulting list once per batch."""
import argparse, time
from blocks import *
import baldric
names=list(rigs)
def build(folder,roles,parts):
    results=[];tris=0
    def emit(tag,g):
        nonlocal tris
        desc=g.save(folder,tag)
        if not desc:return
        results.append(tag)
        tris+=desc['tris']
    if 'bows' in parts:
        emit('recurve',baldric.longbow())
        emit('arrow',baldric.arrow())
    if 'back' in parts:
        emit('case',baldric.quiver())
        emit('arrow',baldric.arrow())
    if 'palms' in parts or 'hands' in parts:
        import fingers
        fingers.shared(emit)
    for role in roles:
        key=names[role] if isinstance(role,int) else role
        c=Cut(key)
        if 'back' in parts:
            for plate in (False,True):
                g=baldric.yoke(c,plate)
                g.meta.update(c.meta)
                emit(key+('_sling_hard' if plate else '_sling'),g)
        if 'coat' in parts:
            import doublet
            doublet.build(c,lambda tag,g:emit(key+'_'+tag,g))
        if 'face' in parts:
            import visages
            visages.build(c,lambda tag,g:emit(key+'_'+tag,g))
        if 'hands' in parts:
            import fingers
            fingers.build(c,lambda tag,g:emit(key+'_'+tag,g))
        if 'wrap' in parts:
            import wraps
            wraps.build(c,lambda tag,g:emit(key+'_'+tag,g))
    (folder/'list.txt').write_text('\n'.join(results),encoding='utf8')
    return len(results),tris
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder',type=Path)
    p.add_argument('--roles',default='0,1,2,3,4,5,6')
    p.add_argument('--parts',default='back,coat,face,hands,wrap')
    opts=p.parse_args();start=time.perf_counter()
    what=range(len(names)) if opts.roles=='all' else [int(k) for k in opts.roles.split(',')]
    count,num=build(opts.folder,what,opts.parts.split(','))
    print(count,'patterns',num,'triangles',round(time.perf_counter()-start,2),'s')
