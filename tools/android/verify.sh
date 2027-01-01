#!/usr/bin/env bash
# Testa exclusivamente um projeto descartável. Nunca exporta o jogo.
set -euo pipefail
umask 077
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"
work=$(mktemp -d "$DS_ANDROID_DIR/check.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
project="$work/project"
apk="$work/probe.apk"
# Usa a configuração instalada, mas isola preferências, logs e cache do teste.
mkdir -p "$project" "$work/data/godot" "$work/config/godot"
settings=godot/editor_settings-4.7.tres
sed '/^export\/android\/shutdown_adb_on_exit =/d' "$XDG_CONFIG_HOME/$settings" > "$work/config/$settings"
echo 'export/android/shutdown_adb_on_exit = false' >> "$work/config/$settings"
ln -s "$XDG_DATA_HOME/godot/export_templates" "$work/data/godot/export_templates"
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache"
echo '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><circle cx="64" cy="64" r="48" fill="#3466aa"/></svg>' > "$project/probe.svg"
cat > "$project/project.godot" <<'PROJECT'
config_version=5
[application]
config/name="Android Probe"
config/icon="res://probe.svg"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/handheld/orientation=0
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
PROJECT
cat > "$project/main.tscn" <<'SCENE'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Probe" type="Node2D"]
script = ExtResource("1")
SCENE
cat > "$project/main.gd" <<'SCRIPT'
extends Node2D

func _ready() -> void:
    await get_tree().process_frame
    var renderer = ProjectSettings.get_setting("rendering/renderer/rendering_method")
    var mobile = ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")
    var orientation = ProjectSettings.get_setting("display/window/handheld/orientation")
    if renderer != "gl_compatibility" or mobile != renderer or orientation != DisplayServer.SCREEN_LANDSCAPE:
        get_tree().quit(1)
        return
    print("PROBE_OK Node2D GDScript ", renderer, " Landscape")
    get_tree().quit(0)
SCRIPT
cat > "$project/export_presets.cfg" <<'PRESET'
[preset.0]
name="Android"
platform="Android"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""

[preset.0.options]
gradle_build/use_gradle_build=false
architectures/armeabi-v7a=true
architectures/arm64-v8a=true
package/unique_name="org.example.androidprobe"
package/signed=true
PRESET

run_godot() {
    local log="$work/$1.log"
    shift
    if ! timeout 180 godot --headless --path "$project" "$@" >"$log" 2>&1 ||
        grep -q 'ERROR:' "$log"; then
        grep -nE -C2 "ERROR:" "$log" >&2 || tail -15 "$log" >&2
        return 1
    fi
    grep -E 'Godot Engine|WARNING:|PROBE_OK' "$log" || true
}
run_godot import --import
run_godot runtime
grep -q '^PROBE_OK ' "$work/runtime.log"
run_godot export --export-debug Android "$apk"
test -s "$apk"
unzip -tq "$apk"
zipalign -c -P 16 4 "$apk"
echo "zipalign OK"
apksigner verify --verbose --print-certs "$apk" | tee "$work/signature"
grep -q '^Verified using v2 .*: true$' "$work/signature"
grep -q '^Verified using v3 .*: true$' "$work/signature"
cert=$(keytool -exportcert -keystore "$GODOT_DEBUG_KEYSTORE" -storepass android -alias androiddebugkey | sha256sum | cut -d' ' -f1)
grep -Fqx "Signer #1 certificate SHA-256 digest: $cert" "$work/signature"
aapt dump badging "$apk" > "$work/badging"
grep -E '^(package:|sdkVersion:|targetSdkVersion:|application-debuggable|launchable-activity:|native-code:)' "$work/badging"
grep -Fq "package: name='org.example.androidprobe'" "$work/badging"
grep -Fq "compileSdkVersion='36'" "$work/badging"
grep -Fxq "targetSdkVersion:'36'" "$work/badging"
grep -Fxq "application-debuggable" "$work/badging"
aapt dump xmltree "$apk" AndroidManifest.xml > "$work/manifest"
grep -E 'screenOrientation|debuggable' "$work/manifest"
grep -Eq 'android:screenOrientation.*=\(type 0x10\)0x0$' "$work/manifest"
unzip -Z1 "$apk" > "$work/files"
for file in AndroidManifest.xml classes.dex resources.arsc assets/project.binary assets/main.gdc \
    assets/main.tscn.remap lib/{arm64-v8a,armeabi-v7a}/libgodot_android.so; do
    grep -Fxq "$file" "$work/files" || { echo "Falta $file" >&2; exit 1; }
done
grep -E '^assets/.*-main\.scn$' "$work/files"
stat -c '%s bytes' "$apk"
sha256sum "$apk"
echo "APK debug validado"
