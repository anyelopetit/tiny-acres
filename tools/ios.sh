#!/bin/sh
# Compila los avisos de iPhone y exporta el proyecto de Xcode a build/ios.
#   GODOT=/ruta/a/Godot tools/ios.sh
# Después: abrir build/ios/TinyAcres.xcodeproj, elegir el equipo en Signing y ejecutar en el iPhone.
set -eu
cd "$(dirname "$0")/.."
src=ios/plugins/harvest
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for sdk in iphoneos iphonesimulator; do
  mkdir "$tmp/$sdk"
  [ $sdk = iphoneos ] && target=arm64-apple-ios15.0 || target=arm64-apple-ios15.0-simulator
  xcrun -sdk $sdk clang++ -target $target -isysroot "$(xcrun --sdk $sdk --show-sdk-path)" -fobjc-arc -O2 -c $src/Harvest.mm -o "$tmp/$sdk/h.o"
  xcrun libtool -static -o "$tmp/$sdk/libHarvest.a" "$tmp/$sdk/h.o"
done
rm -rf $src/Harvest.xcframework
xcodebuild -create-xcframework -library "$tmp/iphoneos/libHarvest.a" -library "$tmp/iphonesimulator/libHarvest.a" -output $src/Harvest.xcframework >/dev/null
mkdir -p build/ios
"$GODOT" --headless --export-debug iOS build/ios/TinyAcres.xcodeproj
