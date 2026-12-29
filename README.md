# Mac apps

- `video-wallpaper`: plays videos as the desktop wallpaper. Open the app to pick them.
- `push-to-talk`: mic is live only while F5 is held. Menu bar mic opens settings.
- `daily-words`: your own words as a desktop widget.
- `server`: shares those words between Macs. The top-level `Dockerfile` builds only this.

## Set up another Mac

1. `xcode-select --install`. For Daily Words also install Xcode, then `brew install xcodegen`.
2. Optional: `brew install ffmpeg` (resizes wallpaper videos, adds GIF support).
3. Clone this repo, then run `sh install.sh`.

## Update

`git pull && sh install.sh`

Videos, widget text and settings are not in the repo.

## Daily Words server

To share texts between Macs, run your own copy of [`server`](server) (the key is any secret of 16+ characters: `openssl rand -hex 24`) and put this in `~/.config/mac-apps/words.env` on each Mac, then run `sh install.sh`:

```
WORDS_URL=https://your-server.example
WORDS_KEY=your-secret
```
