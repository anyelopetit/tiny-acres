#!/bin/sh
# Compila el APK de depuración con los avisos de cosecha (android/Harvest.java).
#   GODOT=/ruta/a/Godot tools/android.sh [build/tiny.apk]
# Necesita las plantillas de Godot 4.5.1, un JDK 17 y el SDK de Android configurados en el editor.
set -eu
cd "$(dirname "$0")/.."
out=${1:-build/tiny.apk}
mkdir -p "$(dirname "$out")"
# android/build es la plantilla de Gradle de Godot y no se versiona. Lo nuestro es Harvest.java.
"$GODOT" --headless --import >/dev/null 2>&1 || true
if [ ! -d android/build ]; then
  case $(uname) in
    Darwin) templates="$HOME/Library/Application Support/Godot/export_templates" ;;
    *) templates="$HOME/.local/share/godot/export_templates" ;;
  esac
  mkdir -p android/build
  unzip -q "$templates/4.5.1.stable/android_source.zip" -d android/build
  touch android/build/.gdignore
  echo 4.5.1.stable >android/.build_version
fi
mkdir -p android/build/src/com/anyelopetit/tinyacres
cp android/Harvest.java android/build/src/com/anyelopetit/tinyacres/
grep -q tinyacres.Harvest android/build/AndroidManifest.xml || perl -0pi -e 's|(\s*</application>)|\n        <receiver android:name="com.anyelopetit.tinyacres.Harvest" android:exported="false" />$1|' android/build/AndroidManifest.xml
grep -q tinyacres.Harvest android/build/AndroidManifest.xml
"$GODOT" --headless --export-debug Android "$out"
test -s "$out"
