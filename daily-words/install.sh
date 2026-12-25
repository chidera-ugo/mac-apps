#!/bin/sh
# Rebuild Daily Words and install it in ~/Applications
set -e
cd "$(dirname "$0")"
# Server address and key stay out of the repo.
WORDS_URL=""; WORDS_KEY=""
C="$HOME/.config/mac-apps/words.env"
[ -f "$C" ] && . "$C"
xcodegen -q
xcodebuild -project DailyWords.xcodeproj -scheme DailyWords -configuration Release -derivedDataPath build build -quiet WORDS_URL="$WORDS_URL" WORDS_KEY="$WORDS_KEY"
LS=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
pkill -x DailyWordsWidget || true
rm -rf "$HOME/Applications/Daily Words.app"
ditto "build/Build/Products/Release/Daily Words.app" "$HOME/Applications/Daily Words.app"
$LS -u "$PWD/build/Build/Products/Release/Daily Words.app"
rm -rf build
$LS -f "$HOME/Applications/Daily Words.app"
pluginkit -a "$HOME/Applications/Daily Words.app/Contents/PlugIns/DailyWordsWidget.appex"
# Open it quietly at login so the widget fetches fresh words
P="$HOME/Library/LaunchAgents/local.dailywords.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$P" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>local.dailywords</string>
<key>ProgramArguments</key><array><string>/usr/bin/open</string><string>-g</string><string>-j</string><string>$HOME/Applications/Daily Words.app</string><string>--args</string><string>--background</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
# Running the app once makes macOS refresh the widget
open -g "$HOME/Applications/Daily Words.app"; sleep 10
osascript -e 'quit app "Daily Words"'
