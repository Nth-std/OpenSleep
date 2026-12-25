#!/bin/sh
set -e
cd "$(dirname "$0")"
pkill -x OpenSleep 2>/dev/null || true
rm -rf OpenSleep.app
mkdir -p OpenSleep.app/Contents/MacOS OpenSleep.app/Contents/Resources
cp Info.plist OpenSleep.app/Contents/
cp menubar_moon.png OpenSleep.app/Contents/Resources/
cp AppIcon.icns OpenSleep.app/Contents/Resources/
swiftc -O -parse-as-library -target arm64-apple-macos11.0 main.swift Brightness.swift -o /tmp/opensleep_arm64
swiftc -O -parse-as-library -target x86_64-apple-macos11.0 main.swift Brightness.swift -o /tmp/opensleep_x64
lipo -create /tmp/opensleep_arm64 /tmp/opensleep_x64 -output OpenSleep.app/Contents/MacOS/OpenSleep
rm -f /tmp/opensleep_arm64 /tmp/opensleep_x64
for l in ru en es; do mkdir -p "OpenSleep.app/Contents/Resources/$l.lproj"; cp "$l.lproj/Localizable.strings" "OpenSleep.app/Contents/Resources/$l.lproj/"; done
codesign --force -s - OpenSleep.app
open OpenSleep.app
