# Rebuilding the Android 3D edition

The files in this release build the Android 3D game. This guide uses PowerShell on Windows. Use a short checkout path to avoid older NDK and Ninja path length limits. Leave the templates, Gradle cache and build tree outside the Godot project.

## Toolchain

- Godot 4.7.2 stable, standard editor and matching Android export templates. Install the release templates with the Godot template manager. Configure Android SDK and JDK paths in the editor.
- Android SDK platform 36, Build Tools 36.0.0, CMake 3.31.6 and NDK 27.0.12077973. The JNI binaries target API 24. The public APK uses minSdk 28 and targetSdk 36.
- JDK 21, Gradle 8.11.1 (wrapper in Godot's Android template), Android Gradle Plugin 8.6.1, Kotlin 2.1.21 and Python 3.12. Gradle resolves the AndroidX dependencies declared in the original Godot template and the CC0 EdDSA-Java 0.3.0 dependency. Internet access is required on the first build if they are not cached.
- Use the matching [Godot source](https://github.com/godotengine/godot/tree/4.7.2-stable) and the upstream [Android template instructions](https://docs.godotengine.org/en/stable/contributing/development/compiling/compiling_for_android.html) for a source rebuild of the standard Godot runtime. The release uses the unmodified Godot AAR from the matching templates.

## From the repository root

Set `ANDROID_HOME`, `JAVA_HOME` and `GODOT` to your installed SDK, JDK and Godot console executable. The working folder below must be new or belong to this build.

```powershell
$src = (Get-Location).Path
$work = Join-Path $env:TEMP 'Ember3D-build-63'
$tpl = Join-Path $env:APPDATA 'Godot/export_templates/4.7.2.stable/android_source.zip'
python android-3d/compile_core.py $env:ANDROID_HOME "$work/core" --install
python android-3d/prepare.py $tpl "$work/template"
Push-Location "$work/template"
try {
    & ./gradlew.bat --no-daemon --max-workers=1 -Pperform_signing=false -Pexport_version_min_sdk=28 -Pexport_version_target_sdk=36 -Pexport_build_type=release -Pexport_edition=standard :assembleStandardRelease
    if ($LASTEXITCODE) { throw 'Android template build failed' }
} finally {
    Pop-Location
}
& $env:GODOT --headless --editor --path godot-mobile --import
python android-3d/export_release.py $env:GODOT "$work/template" "$work/ember-unsigned.apk"
```

The unsigned output contains the two DCSS shared libraries, the engine, the Godot assets, the local data archive, the Chinese and English launcher resources and the release manifest. The official distribution uses the developer's private signing identity. These credentials and the production certificate rotation file are not part of the source. Independent builds require your own Android signing key. If you have an existing game, use a clean test device or change the application ID for a personal build. An unrelated key cannot update the distributed app.

## What is included

- `crawl-ref/source/haoke_bridge` contains the core CMake target, native Godot entry point, loopback bridge, platform implementation and effect events. The full tile tables, parser sources, version and generated headers consumed by this target are checked in. The Android build resolves the vendored C sources directly, without requiring working Windows symlinks.
- `godot-mobile` includes the main and loading scenes, GDScript, shaders, fonts, graphics, sounds, meshes and import metadata. Editor caches and developer signing preferences are excluded. The Windows-specific missing-library warning during headless import is expected for an Android-only extension.
- `godot-mobile/assets/dcss_dat.zip` is the exact distributable data archive. The equivalent modifiable files live under `crawl-ref/source/dat/` and `crawl-ref/settings/`. The startup integrity constants are in `godot-mobile/scripts/dcss_payload.gd`. If changing data, keep the archive order, use standard non-Zip64 deflate with plain ASCII member paths and update these constants to match the rebuilt archive. The native save directory is outside the archive.
- `assets/blender/moonvault/` and `assets/ember/` include procedural model, surface and audio tools. Editing optional Blender sources requires Blender 5.2. Game-ready assets are included, so the build does not require Blender, an AI service, an online account or a connected handset.
- The signed notification code shares the legacy Android project's Java transport and UI. The 3D client is configured with `SIGNED_CHANNEL_BOUND=false`. It does not contact the incompatible non-3D feed. No credentials for the site or private notification keys are in the source.

## Bundled C dependencies

| Source directory | Snapshot |
|---|---|
| lua | 063543f83c30e4bd7ab10dd8221c73691b247e3a |
| pcre | 710ea426a54999192b21bab80b46f11aaaa4753e |
| sqlite | c8da44de4f27147a9d756863a6f3c89f536af93c |
| zlib | 1229e39b4db7cd6718ee0a5dc0c3c0454a42ada3 |

These are materialized files, not submodule pointers. See the license files in the component directories and `crawl-ref/docs/license/`. The primary license and contributor credits are in the root `LICENSE` and `crawl-ref/CREDITS.txt`. The asset catalog records production sources, including attribution for adapted meshes. Only the game-ready derivatives and the project's own authoring files are distributed here.
The export script uses the SDK's Build Tools 36.0.0 aapt2 and Godot to bind launcher and splash resources from `godot-mobile/icon.png`. Keep `launcher.py` and `launcher_icons.gd` alongside the export script. This also works when the release resource optimizer shortens drawable paths.
