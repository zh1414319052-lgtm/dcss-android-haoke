"""Build the two DCSS shared libraries from this source tree, without device access.
Use an ASCII-only build directory if your NDK requires it. No signing is performed.
"""
from pathlib import Path
import os, shutil, sys, subprocess, argparse

base=Path(__file__).resolve().parent.parent
p=argparse.ArgumentParser()
p.add_argument("sdk",type=Path)
p.add_argument("work",type=Path)
p.add_argument("--source",type=Path,default=base/'crawl-ref/source')
p.add_argument("--jobs",type=int,default=2)
p.add_argument("--install",action='store_true')
p.add_argument("--abi",choices=['arm64-v8a','x86_64','both'],default='both')
args=p.parse_args()
cmake=args.sdk/'cmake/3.31.6/bin'
ndk=args.sdk/'ndk/27.0.12077973'
exe='.exe' if os.name=='nt' else ''
built=[]
for arch in ('arm64-v8a','x86_64'):
    if args.abi not in ('both',arch):continue
    work=args.work/arch
    work.mkdir(parents=True,exist_ok=True)
    subprocess.run([cmake/('cmake'+exe),'-S',args.source/'haoke_bridge','-B',work,'-G','Ninja',
        '-DCMAKE_MAKE_PROGRAM='+str(cmake/('ninja'+exe)),
        '-DCMAKE_TOOLCHAIN_FILE='+str(ndk/'build/cmake/android.toolchain.cmake'),
        '-DCMAKE_BUILD_TYPE=Release','-DANDROID_STL=c++_static','-DANDROID_ABI='+arch,
        '-DANDROID_PLATFORM=android-24','-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON'],check=True)
    subprocess.run([cmake/('cmake'+exe),'--build',work,'--parallel',str(max(1,args.jobs))],check=True)
    lib=work/'libdcss_core.so'
    host={'win32':'windows','linux':'linux','darwin':'darwin'}[sys.platform]
    llvm=ndk/'toolchains/llvm/prebuilt'/(host+'-x86_64')/'bin'
    dest=work/'stripped'/lib.name
    dest.parent.mkdir(exist_ok=True)
    subprocess.run([llvm/('llvm-strip'+exe),'--strip-unneeded','-o',dest,lib],check=True)
    b=dest.read_bytes()
    assert b.startswith(b'\x7fELF') and b'haoke_dcss_gdext_init' in b
    for local in (base,args.source,args.sdk,Path.home(),work):
        if local.as_posix().encode() in b: raise RuntimeError('Local path found in release library')
    built.append((dest,base/'godot-mobile/bin/android'/arch/lib.name))
    print('Verified',arch,len(b),flush=True)
if args.install:
    for src,dst in built:
        dst.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(src,dst)
