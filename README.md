# Mac apps

- `video-wallpaper`: plays videos as the desktop wallpaper. Open the app to pick them.
- `push-to-talk`: mic is live only while F5 is held. Menu bar mic opens settings.
- `text-widget`: your own words as a desktop widget.

## Set up another Mac

1. `xcode-select --install`. For the text widget also install Xcode, then `brew install xcodegen`.
2. Optional: `brew install ffmpeg` (resizes wallpaper videos, adds GIF support).
3. Clone this repo, then run `sh install.sh`.

## Update

`git pull && sh install.sh`

Videos, widget text and settings are not in the repo.
