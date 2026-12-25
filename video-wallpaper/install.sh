#!/bin/sh
# Build and install Video Wallpaper, and start it at login.
set -e
cd "$(dirname "$0")"
A="$HOME/Applications/VideoWallpaper.app"
P="$HOME/Library/LaunchAgents/local.videowallpaper.plist"
tmp=$(mktemp -d)
swiftc -O main.swift -o "$tmp/VideoWallpaper"
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" "$HOME/Library/LaunchAgents" "$HOME/Movies/Wallpapers"
pkill -x VideoWallpaper || true
mv "$tmp/VideoWallpaper" "$A/Contents/MacOS/VideoWallpaper"
cp AppIcon.icns "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>VideoWallpaper</string>
<key>CFBundleIdentifier</key><string>local.videowallpaper</string>
<key>CFBundleName</key><string>VideoWallpaper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign -s - --force "$A"
# Make macOS re-read the app, so a changed icon shows up
touch "$A"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$A"
cat > "$P" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>local.videowallpaper</string>
<key>ProgramArguments</key><array><string>/usr/bin/open</string><string>$A</string><string>--args</string><string>--background</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
open "$A" --args --background
command -v ffmpeg >/dev/null || echo "Tip: 'brew install ffmpeg' lets the wallpaper resize videos and play GIFs."
