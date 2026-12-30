#!/bin/sh
# Prueba en un emulador de Android: entra como invitado, riega, acepta los avisos, sale del juego
# y espera la notificación. Deja capturas en build/emulador.
set -eu
apk=$1
out=build/emulador
mkdir -p "$out"
bin=$ANDROID_HOME/cmdline-tools/latest/bin
image="system-images;android-34;google_apis;x86_64"
yes | "$bin/sdkmanager" --install "$image" emulator platform-tools >/dev/null
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
echo no | "$bin/avdmanager" create avd -n finca -k "$image" --force >/dev/null
PATH=$ANDROID_HOME/platform-tools:$PATH
"$ANDROID_HOME/emulator/emulator" -avd finca -no-window -no-audio -no-boot-anim -no-snapshot -gpu swangle_indirect -skin 1080x1920 >"$out/emulator.log" 2>&1 &
trap 'timeout 20 adb logcat -d >"$out/logcat.txt" 2>/dev/null || true; timeout 20 adb emu kill >/dev/null 2>&1 || true' EXIT
timeout 300 adb wait-for-device
timeout 300 adb shell 'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 2; done'
app=com.anyelopetit.tinyacres
adb shell settings put secure immersive_mode_confirmations confirmed
adb install "$apk"
# Recién arrancado, Android todavía recrea las actividades.
sleep 20
shot() { adb exec-out screencap -p >"$out/$1.png"; }
# Coordenadas del lienzo de 960 × 540 en una pantalla de 1920 × 1080.
tap() { adb shell input tap $(($1 * 2)) $(($2 * 2)); sleep "${3:-3}"; }
adb shell monkey -p $app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 25
shot 1-inicio
adb shell pidof $app >/dev/null || { echo "FALLA: el juego no arranca"; exit 1; }
tap 478 404
shot 2-intro
tap 892 39
shot 3-acceso
tap 477 377 6
shot 4-tutorial
# Los tres brotes del tutorial.
tap 440 255 4
shot 5-regar
timeout 30 adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || true
adb shell cat /sdcard/ui.xml >"$out/ui.xml" || true
spot=$(grep -o 'permission_allow_button"[^>]*bounds="[^"]*"' "$out/ui.xml" | grep -o '\[[0-9,]*\]' | tr -d '[]' | tr ',\n' '  ' || true)
echo "permiso: ${spot:-no apareció}"
[ -n "$spot" ] && { set -- $spot; adb shell input tap $((($1 + $3) / 2)) $((($2 + $4) / 2)); sleep 2; }
shot 6-permiso
adb shell input keyevent KEYCODE_HOME
sleep 3
echo "alarmas: $(adb shell dumpsys alarm | grep -c "$app/.Harvest" || true)"
for i in $(seq 1 40); do
  if adb shell dumpsys notification --noredact | grep "cosechar" >"$out/aviso.txt"; then
    cat "$out/aviso.txt"
    adb shell cmd statusbar expand-notifications; sleep 2; shot 7-aviso
    echo "PASS: aviso de cosecha con el juego cerrado"
    exit
  fi
  sleep 5
done
echo "FALLA: no llegó el aviso"
exit 1
