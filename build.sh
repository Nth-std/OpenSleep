#!/bin/sh
set -e
cd "$(dirname "$0")"
pkill -x OpenSleep 2>/dev/null || true
rm -rf OpenSleep.app
mkdir -p OpenSleep.app/Contents/MacOS OpenSleep.app/Contents/Resources
cp Info.plist OpenSleep.app/Contents/
cp menubar_moon.png OpenSleep.app/Contents/Resources/
cp AppIcon.icns OpenSleep.app/Contents/Resources/
for l in ru en es; do mkdir -p "OpenSleep.app/Contents/Resources/$l.lproj"; cp "$l.lproj/Localizable.strings" "OpenSleep.app/Contents/Resources/$l.lproj/"; done
swiftc -O -parse-as-library main.swift -o OpenSleep.app/Contents/MacOS/OpenSleep
codesign --force -s - OpenSleep.app
open OpenSleep.app
