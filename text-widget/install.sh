#!/bin/sh
# Rebuild the widget and install it in ~/Applications
set -e
cd "$(dirname "$0")"
xcodegen -q
xcodebuild -project TextWidget.xcodeproj -scheme TextWidget -configuration Release -derivedDataPath build build -quiet
LS=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
pkill -x TextWidgetExtension || true
rm -rf "$HOME/Applications/Text Widget.app"
ditto "build/Build/Products/Release/Text Widget.app" "$HOME/Applications/Text Widget.app"
$LS -u "$PWD/build/Build/Products/Release/Text Widget.app"
rm -rf build
$LS -f "$HOME/Applications/Text Widget.app"
pluginkit -a "$HOME/Applications/Text Widget.app/Contents/PlugIns/TextWidgetExtension.appex"
# Running the app once makes macOS refresh the widget
open -g "$HOME/Applications/Text Widget.app"; sleep 10
osascript -e 'quit app "Text Widget"'
