"""Export unsigned release without persisting local SDK paths or signing secrets.

Usage: python export_release.py GODOT TEMPLATE_BUILD_DIRECTORY NEW_OUTPUT.apk
The export template is the standard Release asset created by prepare.py + Gradle.
"""
import hashlib, json, subprocess, sys, zipfile
from pathlib import Path
import launcher

root = Path(__file__).resolve().parent.parent
game = root / 'godot-mobile'
godot, build, dst = sys.argv[1:]
apk = Path(dst).resolve()
assert not apk.exists() and apk.suffix == '.apk' and not apk.is_relative_to(game)
tpl, = (Path(build) / 'build/outputs/apk/standard/release').glob('*.apk')
tpl, launcher_assets = launcher.prepare(godot, game, tpl, build)
preset = game / 'export_presets.cfg'
raw = preset.read_bytes()
assert raw.count(b'package/signed=true') == 1
assert raw.count(b'custom_template/use_custom_build=false') == 1
assert b'custom_features=""' in raw and b'command_line/extra_args=""' in raw

def digest():
    inputs = {}
    for f in sorted([*game.glob('scripts/*.gd'), *game.glob('shaders/*.gdshader'),
                     *game.glob('scenes/*.tscn'), game/'project.godot', preset,
                     game/'assets/moonvault/credits.txt', game/'dcss_bridge.gdextension',game/'icon.png']):
        data = f.read_bytes()
        inputs[f.relative_to(game).as_posix()] = hashlib.sha256(data).hexdigest()
    return inputs

before = digest()
block = ('custom_template/release="' + tpl.resolve().as_posix() + '"').encode()
temporary = raw.replace(b'custom_template/use_custom_build=false', block).replace(
    b'package/signed=true', b'package/signed=false')
try:
    preset.write_bytes(temporary)
    command = [godot, '--headless', '--path', str(game), '--log-file', str(apk.with_suffix('.log')),
               '--export-release','Android',str(apk)]
    run = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=360)
    log = run.stdout.decode('utf-8','replace')
    problems = [line for line in log.splitlines() if any(t in line for t in
                ('SCRIPT ERROR','SHADER ERROR','Export Error','[FAILED]'))]
    if problems or run.returncode != 0 or not apk.exists():
        print('\n'.join((problems or log.splitlines()[-8:])[:14]))
        raise SystemExit(1)
finally:
    if preset.read_bytes() == temporary:
        preset.write_bytes(raw)
    if digest() != before:
        raise RuntimeError('Source or export preset changed during build.')
with zipfile.ZipFile(apk) as z, zipfile.ZipFile(tpl) as ref:
    for filename, sha in launcher_assets.items():
        assert hashlib.sha256(z.read(filename)).hexdigest()==sha, 'Launcher icon mismatch: '+filename
    apk.with_suffix('.launcher.json').write_text(json.dumps(launcher_assets,indent=2),encoding='utf8')
    code = [n for n in ref.namelist() if n.endswith('.dex')]
    assert code and all(z.read(n)==ref.read(n) for n in code), 'Missing Android template'
    assert any(b'ExpeditionUpdates' in z.read(n) for n in code)
    for arch in ('arm64-v8a','x86_64'):
        lib = arch+'/libdcss_core.so'
        assert z.read('lib/'+lib) == (game/'bin/android'/lib).read_bytes()
    assert z.read('assets/assets/dcss_dat.zip') == (game/'assets/dcss_dat.zip').read_bytes()
    assert z.read('assets/assets/moonvault/credits.txt') == (game/'assets/moonvault/credits.txt').read_bytes()
    assert not any(n.lower().endswith(('.cs','.p12','.jks','.keystore','.exe','.env')) for n in z.namelist())
apk.with_suffix('.inputs.json').write_text(json.dumps(before,indent=2),encoding='utf8')
print('Release export OK',len(before),'inputs,',apk.stat().st_size,'bytes')
