#!/usr/bin/env bash
# Instalação local para o Cloud Linux x86_64, sem alterações em /usr ou no HOME.
set -euo pipefail
umask 077
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"
[[ $(uname -sm) == "Linux x86_64" && $DS_ANDROID_DIR == /* ]] || {
    echo "Use Linux x86_64 e um diretório absoluto." >&2
    exit 1
}
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME/godot" "$XDG_DATA_HOME/godot/keystores" "$ANDROID_USER_HOME"
version=$(godot --version)
[[ $version == 4.7.2.stable.* ]] || { echo "Godot incompatível: $version" >&2; exit 1; }
echo "Godot $version"
work=$(mktemp -d "$DS_ANDROID_DIR/install.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# Aceita também um diretório local com os arquivos originais para uso offline.
fetch() {
    local url=$1 checksum=$2 file=${1##*/} algorithm=sha256sum
    if [[ ${#checksum} == 128 ]]; then algorithm=sha512sum; fi
    if [[ -n ${DS_ARCHIVES:-} && -f "$DS_ARCHIVES/$file" ]]; then
        ln -s "$(realpath "$DS_ARCHIVES/$file")" "$work/$file"
    else
        curl --fail --silent --show-error --location --retry 3 --proto '=https' \
            --connect-timeout 30 --max-time 1200 "$url" -o "$work/$file"
    fi
    (cd "$work" && echo "$checksum  $file" | "$algorithm" --check)
}

if [[ ! -x $JAVA_HOME/bin/javac ]]; then
    jdk=OpenJDK21U-jdk_x64_linux_hotspot_21.0.13.1_2.tar.gz
    fetch "https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/$jdk" \
        bb8a93f9ae6e7a693b2b721e85dbeff26ae1a77447985a8d7afcdd9c7cf6222e
    tar -xzf "$work/$jdk" -C "$work"
    mv -T "$work/jdk-21.0.13.1+2" "$JAVA_HOME"
fi

install_sdk() {
    local archive=$1 checksum=$2 folder=$3 dest="$ANDROID_HOME/$4"
    if [[ -f $dest/source.properties ]]; then return; fi
    fetch "https://dl.google.com/android/repository/$archive" "$checksum"
    unzip -q "$work/$archive" -d "$work"
    mkdir -p "$(dirname "$dest")"
    mv -T "$work/$folder" "$dest"
}
install_sdk commandlinetools-linux-17093898_latest.zip c71a5ad028f8cd0ed744b0876beb0007f93d082a7ba3e215685bb2b6420da9d3 cmdline-tools cmdline-tools/24.0
install_sdk platform-tools_r37.0.3-linux.zip 214548146cadb2ca3508143d8a1d4be4c59de5bb837253e3ede89ed74cf450d1 platform-tools platform-tools
install_sdk platform-36_r02.zip 37607369a28c5b640b3a7998868d45898ebcb777565a0e85f9acf36f29631d2e android-36 platforms/android-36
install_sdk build-tools_r36.1_linux.zip a7b5889e4a79fcf3b0976bef40d401f4240fb1eed891d9d91169da1111e11d78 android-16 build-tools/36.1.0

templates=Godot_v4.7.2-stable_export_templates.tpz
for file in android_debug.apk android_release.apk android_source.zip version.txt; do
    if [[ ! -s $GODOT_TEMPLATES/$file ]]; then
        fetch "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/$templates" \
            ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079
        mkdir -p "$GODOT_TEMPLATES"
        unzip -qjo "$work/$templates" 'templates/android_*' templates/version.txt -d "$GODOT_TEMPLATES"
        break
    fi
done
grep -qx '4\.7\.2\.stable' "$GODOT_TEMPLATES/version.txt"
grep -qx 'AndroidVersion.ApiLevel=36' "$ANDROID_HOME/platforms/android-36/source.properties"
grep -qx 'Pkg.Revision=36.1.0' "$ANDROID_HOME/build-tools/36.1.0/source.properties"
test -s "$ANDROID_HOME/platforms/android-36/android.jar"
grep -qx 'Pkg.Revision=37.0.3' "$ANDROID_HOME/platform-tools/source.properties"
grep -qx 'Pkg.Revision=24.0' "$ANDROID_HOME/cmdline-tools/24.0/source.properties"
"$JAVA_HOME/bin/javac" -version
"$ANDROID_HOME/platform-tools/adb" version
"$ANDROID_HOME/build-tools/36.1.0/aapt2" version
"$ANDROID_HOME/build-tools/36.1.0/apksigner" version

if [[ ! -f $GODOT_DEBUG_KEYSTORE ]]; then
    keytool -genkeypair -keystore "$GODOT_DEBUG_KEYSTORE" -storepass android \
        -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 \
        -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi
keytool -list -keystore "$GODOT_DEBUG_KEYSTORE" -storepass android -alias androiddebugkey >/dev/null

# Preserva as demais preferências do editor neste perfil dedicado.
python3 - <<'PY'
import json, os, re
from pathlib import Path
path = Path(os.environ["XDG_CONFIG_HOME"]) / "godot/editor_settings-4.7.tres"
data = path.read_text() if path.exists() else '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
for setting, variable in (("java_sdk_path", "JAVA_HOME"), ("android_sdk_path", "ANDROID_HOME"),
                          ("debug_keystore", "GODOT_DEBUG_KEYSTORE")):
    key = "export/android/" + setting
    data = re.sub("^" + re.escape(key) + r" *=.*\n?", "", data, flags=re.M)
    data = data.rstrip() + "\n" + key + " = " + json.dumps(os.environ[variable]) + "\n"
path.write_text(data)
PY
echo "Perfil configurado em $DS_ANDROID_DIR"
