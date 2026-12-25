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
mkdir -p "$D" "$A/Contents/MacOS" "$HOME/Library/LaunchAgents"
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
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign -s - --force "$A"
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
# SIGKILL skips the unmute-on-exit step, so the mic stays muted during the swap.
if launchctl print "gui/$(id -u)/com.local.ptt-mic" >/dev/null 2>&1; then
  launchctl kill SIGKILL "gui/$(id -u)/com.local.ptt-mic"
else
  launchctl bootstrap "gui/$(id -u)" "$P"
fi
