"""Bind launcher resources by resource table ID, including AGP-optimized filenames."""
from pathlib import Path
import os, re, shutil, subprocess, zipfile, hashlib

def prepare(godot, game, template, build):
    tools=Path(os.environ.get("ANDROID_HOME") or os.environ["ANDROID_SDK_ROOT"])/"build-tools"/"36.0.0"
    aapt=tools/("aapt2.exe" if os.name=="nt" else "aapt2")
    table=subprocess.check_output([aapt,'dump','resources',template]).decode('utf-8')
    cache=Path(build).resolve()/'build/generated/emberLauncher'
    cache.mkdir(exist_ok=True,parents=True)
    script=Path(__file__).resolve().with_name('launcher_icons.gd')
    subprocess.run([godot,'--headless','--path',game,'--script',script,'--',str(cache)],check=True,timeout=150)
    density={'':4,'mdpi':1,'hdpi':1.5,'xhdpi':2,'xxhdpi':3,'xxxhdpi':4}
    images={}
    counts={}
    key=''
    for line in table.splitlines():
        if re.match(r'^\s*(?:type |resource )',line):
            item=re.match(r'^\s*resource 0x[0-9a-f]+ (?:mipmap/(icon(?:_background|_foreground|_monochrome)?)|drawable/(splash_icon|splash_branding_image))\s*$',line)
            key=(item[1] or item[2]) if item else ''
        if not key:continue
        hit=re.match(r'\s*\(([^)]*)\) \(file\) (res/[\w./+-]+\.webp)',line)
        if not hit:continue
        name=hit[2]
        scale=density[hit[1]]
        size={'splash_icon':432,'splash_branding_image':8}.get(key,int((48 if key=='icon' else 108)*scale))
        data=(cache/f'{key}_{size}.webp').read_bytes()
        if not data.startswith(b'RIFF') or (name in images and images[name]!=data):raise ValueError(name)
        images[name]=data
        counts[key]=counts.get(key,0)+1
    assert all(counts.get(k,0)>=6 for k in ('icon','icon_foreground','icon_background','icon_monochrome')),counts
    assert counts.get('splash_icon'),counts
    branded=cache/'launcher-template.apk'
    with zipfile.ZipFile(template) as original,zipfile.ZipFile(branded,'w') as output:
        assert set(images)<=set(original.namelist())
        for item in original.infolist():
            content=images[item.filename] if item.filename in images else original.read(item)
            output.writestr(item,content,compresslevel=1 if item.compress_type==zipfile.ZIP_DEFLATED else None)
    print('Original app icon, all launcher entries:',counts,flush=True)
    return branded,{n:hashlib.sha256(b).hexdigest() for n,b in images.items()}
