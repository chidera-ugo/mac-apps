# daily-words

A tiny Rust server for motivational texts, stored in one JSON file.

| Request | Body | Result |
|---|---|---|
| `GET /texts` | | all texts, each `{"text", "added_at", "added_by"}` |
| `POST /texts` | `{"text": "Keep going.", "by": "Ada"}` | adds it, returns all texts |
| `PUT /texts` | `{"old": "Keep going.", "text": "Keep on."}` | edits it in place, returns all texts |
| `DELETE /texts` | `{"text": "Keep going."}` | removes it, returns all texts |
| `GET /health` | | `ok`, no key needed |

Every `/texts` request needs `Authorization: Bearer $WORDS_KEY`.

## Settings

- `WORDS_KEY` (required, 16+ characters): make one with `openssl rand -hex 24`
- `WORDS_FILE` (default `texts.json`): keep this on a persistent disk
- `PORT` (default `8787`), `HOST` (default `0.0.0.0`)

Put it behind HTTPS. Run locally from this folder with `WORDS_KEY=... cargo run`. To deploy, build with
`docker build -t app daily-words/server` from the repo root.
