# Bash. Carregue com "source tools/android/env.sh" em cada terminal.
export DS_ANDROID_DIR="${DS_ANDROID_DIR:-/workspace/scratch/demonsurvivors-android}"
export JAVA_HOME="$DS_ANDROID_DIR/jdk-21.0.13.1"
export ANDROID_HOME="$DS_ANDROID_DIR/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_USER_HOME="$DS_ANDROID_DIR/.android"
export XDG_CACHE_HOME="$DS_ANDROID_DIR/cache"
export XDG_DATA_HOME="$DS_ANDROID_DIR/data"
export XDG_CONFIG_HOME="$DS_ANDROID_DIR/config"
export GODOT_TEMPLATES="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
export GODOT_DEBUG_KEYSTORE="$XDG_DATA_HOME/godot/keystores/debug.keystore"
_android_path="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/24.0/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/build-tools/36.1.0"
if [[ $PATH != "$_android_path:"* ]]; then
    export PATH="$_android_path:$PATH"
fi
unset _android_path
