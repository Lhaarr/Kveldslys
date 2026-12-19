#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift build -c release
app=.build/Kveldslys.app
mkdir -p "$app/Contents/MacOS"
cp .build/release/Kveldslys "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Kveldslys</string>
<key>CFBundleIdentifier</key><string>no.haarr.Kveldslys</string>
<key>CFBundleName</key><string>Kveldslys</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
