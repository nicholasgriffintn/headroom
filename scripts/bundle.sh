#!/bin/zsh
set -eu
cd "${0:A:h:h}"
swift build -c release
app="$PWD/dist/Headroom.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -X Info.plist "$app/Contents/Info.plist"
cp -X .build/release/Headroom "$app/Contents/MacOS/Headroom"
swift scripts/Icon.swift .build/Headroom.iconset
iconutil -c icns .build/Headroom.iconset -o "$app/Contents/Resources/Headroom.icns"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --verbose=2 "$app"
