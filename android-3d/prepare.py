"""Prepare a local Android template for the Godot 4.7.2 standard release.
The template contains no signing configuration, local user data or private keys.
Use an empty, dedicated output directory outside godot-mobile.
"""
from pathlib import Path
from zipfile import ZipFile
import re, sys

here = Path(__file__).resolve().parent
shared = here.parent / 'crawl-ref/source/android-project/app/src/main'
updates = shared / 'java/org/develz/crawl/updates'
template, out = map(lambda s: Path(s).resolve(), sys.argv[1:3])
marker = out / '.ember-build'
if out.exists() and (not marker.is_file() or marker.read_text() != '4.7.2'):
    raise SystemExit('Use a new dedicated output directory.')
if out.is_relative_to(here.parent / 'godot-mobile'):
    raise SystemExit('Use a separate build folder.')
out.mkdir(parents=True, exist_ok=True)
marker.write_text('4.7.2')
with ZipFile(template) as z:
    for n in z.namelist():
        if n.startswith(('libs/debug/', 'libs/instrumented/')): continue
        assert (out / n).resolve().is_relative_to(out)
        z.extract(n, out)

def read(p):
    return p.read_text(encoding='utf-8-sig')
def write(p, data):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(data, encoding='utf-8', newline='\n')
def patch(p, *pairs):
    old = read(p)
    for a,b in pairs:
        if a not in old: raise RuntimeError(f'Template mismatch: {p.name}, {a[:36]}')
        old = old.replace(a,b)
    write(p,old)

# No passwords are passed to Gradle. The isolated signing step is deliberately external.
patch(out/'config.gradle',("'36.1.0'","'36.0.0'"),("armeabi-v7a|arm64-v8a|x86|x86_64|","arm64-v8a|x86_64|"))
patch(out/'gradle.properties',('org.gradle.jvmargs=-Xmx4536m',
    'org.gradle.jvmargs=-Xmx720m -Xms64m -XX:MaxMetaspaceSize=256m -XX:+UseSerialGC -XX:CompressedClassSpaceSize=48m -XX:ReservedCodeCacheSize=64m -Dfile.encoding=UTF-8\norg.gradle.workers.max=1\nandroid.suppressUnsupportedCompileSdk=36\nandroid.enableJetifier=false'))
patch(out/'build.gradle',("    implementation \"androidx.fragment:fragment:",
    "    implementation 'net.i2p.crypto:eddsa:0.3.0'\n    implementation \"androidx.fragment:fragment:"))
src = out / 'src/main'
manifest = src / 'AndroidManifest.xml'
patch(manifest, ('@string/godot_project_name_string','@string/expedition_label'),
    ('<application','<uses-permission android:name="android.permission.INTERNET" />\n    <application'),
    ('<profileable','<meta-data android:name="org.godotengine.plugin.v2.ExpeditionUpdates" android:value="org.develz.crawl.updates.ExpeditionUpdates" />\n        <profileable'),
    ('android:shell="true"', 'android:shell="false"'),
    ('android:enabled="true"', 'android:enabled="false"'))
for qualifier,label in [('values','Dungeon Crawl Stone Soup 3D'),('values-zh','地牢爬行石汤3D')]:
    root = src / 'res' / qualifier
    write(root/'expedition.xml', f'<resources><string name="expedition_label">{label}</string></resources>\n')
    write(root/'updates.xml', read(shared/'res'/qualifier/'updates.xml'))
dest = src / 'java/org/develz/crawl/updates'
for name in ['HaokeUpdateService','ForegroundRetryPolicy','HaokeUpdateUi','HaokeUpdateController']:
    f = name + '.java'
    write(dest/f,read(updates/f))
patch(dest/'HaokeUpdateUi.java',
    ('import androidx.appcompat.app.AlertDialog;', 'import android.app.AlertDialog;'),
    ('import org.develz.crawl.LocaleHelper;', 'import java.util.Locale;'),
    ('import org.develz.crawl.R;', 'import com.godot.game.R;'),
    ('LocaleHelper.LANG_ZH.equals(LocaleHelper.resolveSystemLanguage())','"zh".equals(Locale.getDefault().getLanguage())'),
    ('R.string.ok','android.R.string.ok'))
patch(dest/'HaokeUpdateController.java',
    ('haoke_signed_updates_v1','haoke_signed_updates_v2'),
    ('/api/client-updates/v1/','/api/client-updates/v2/Android/'))
for f in (here/'src').glob('*.java'):
    write(dest/f.name, read(f))
print('Prepared the standard release template with the isolated 3D channel.')
