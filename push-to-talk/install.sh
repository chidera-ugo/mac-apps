#!/bin/sh
# Build and install push-to-talk (background program) and its "Push to Talk" app.
set -e
cd "$(dirname "$0")"
D="$HOME/.local/share/ptt-mic"
A="$HOME/Applications/Push to Talk.app"
P="$HOME/Library/LaunchAgents/com.local.ptt-mic.plist"
tmp=$(mktemp -d)
swiftc -O main.swift -o "$tmp/ptt-mic"
swiftc -O open.swift -o "$tmp/open"
mkdir -p "$D" "$A/Contents/MacOS" "$A/Contents/Resources" "$HOME/Library/LaunchAgents"
cp AppIcon.icns "$A/Contents/Resources/"
codesign -s - --force "$tmp/ptt-mic"
mv "$tmp/ptt-mic" "$D/ptt-mic"
mv "$tmp/open" "$A/Contents/MacOS/open"
cat > "$A/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>open</string>
<key>CFBundleIdentifier</key><string>local.ptt-mic.open</string>
<key>CFBundleName</key><string>Push to Talk</string>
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
<key>Label</key><string>com.local.ptt-mic</string>
<key>ProgramArguments</key><array><string>$D/ptt-mic</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>StandardErrorPath</key><string>$D/ptt-mic.log</string>
</dict></plist>
PLIST
# macOS can refuse to start a swapped binary, so unregister and register again.
# SIGKILL first: it skips the unmute-on-exit step.
S="gui/$(id -u)"
launchctl kill SIGKILL "$S/com.local.ptt-mic" 2>/dev/null || true
launchctl bootout "$S/com.local.ptt-mic" 2>/dev/null || true
for i in 1 2 3 4 5; do sleep 2; launchctl bootstrap "$S" "$P" 2>/dev/null && break; done
sleep 12
pgrep -x ptt-mic >/dev/null || { echo "push-to-talk is not running"; exit 1; }
