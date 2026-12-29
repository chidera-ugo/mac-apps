#!/bin/sh
# Install or update all three apps:  git pull && sh install.sh
cd "$(dirname "$0")"
command -v swiftc >/dev/null && xcode-select -p >/dev/null 2>&1 || { echo "Run 'xcode-select --install' first."; exit 1; }
failed=""
sh video-wallpaper/install.sh || failed="$failed video-wallpaper"
sh push-to-talk/install.sh || failed="$failed push-to-talk"
if command -v xcodegen >/dev/null && xcodebuild -version >/dev/null 2>&1; then
  sh daily-words/client/install.sh || failed="$failed daily-words"
else
  failed="$failed daily-words(needs-Xcode-and-xcodegen)"
fi
[ -z "$failed" ] && echo "All three installed." || { echo "Not installed:$failed"; exit 1; }
