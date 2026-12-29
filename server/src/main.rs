//! A tiny store for motivational texts, kept in one JSON file.
use std::{
    env, fs, io,
    path::PathBuf,
    sync::Arc,
    time::{SystemTime, UNIX_EPOCH},
};

use axum::{
    extract::State,
    http::{header::AUTHORIZATION, HeaderMap, StatusCode},
    routing::get,
    Json, Router,
};
use serde::{Deserialize, Serialize};
use tokio::sync::Mutex;

struct App {
    key: String,
    file: PathBuf,
    // Serialises writes so two posts cannot overwrite each other.
    lock: Mutex<()>,
}

#[derive(Deserialize)]
struct Body {
    text: String,
    // Who is adding it.
    by: Option<String>,
    // The text to replace, for an edit.
    old: Option<String>,
}

#[derive(Serialize)]
struct Word {
    text: String,
    // Seconds since 1970. Unknown for texts saved before this was recorded.
    added_at: Option<u64>,
    added_by: Option<String>,
}

// Older files hold bare strings.
#[derive(Deserialize)]
#[serde(untagged)]
enum Stored {
    Old(String),
    New { text: String, added_at: Option<u64>, added_by: Option<String> },
}

impl From<Stored> for Word {
    fn from(stored: Stored) -> Self {
        match stored {
            Stored::Old(text) => Word { text, added_at: None, added_by: None },
            Stored::New { text, added_at, added_by } => Word { text, added_at, added_by },
        }
    }
}

type Reply = Result<Json<Vec<Word>>, StatusCode>;

fn clean(text: &str) -> Result<String, StatusCode> {
    let text = text.trim();
    if text.is_empty() || text.len() > 1000 {
        return Err(StatusCode::BAD_REQUEST);
    }
    Ok(text.to_string())
}

impl App {
    fn authorise(&self, headers: &HeaderMap) -> Result<(), StatusCode> {
        let given = headers
            .get(AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .unwrap_or("");
        // Compare every byte so the response time does not reveal the key.
        let same = given.len() == self.key.len()
            && given.bytes().zip(self.key.bytes()).fold(0, |d, (a, b)| d | (a ^ b)) == 0;
        if same { Ok(()) } else { Err(StatusCode::UNAUTHORIZED) }
    }

    fn read(&self) -> Result<Vec<Word>, StatusCode> {
        match fs::read(&self.file) {
            Ok(bytes) => {
                let stored: Vec<Stored> = serde_json::from_slice(&bytes).map_err(fail)?;
                Ok(stored.into_iter().map(Word::from).collect())
            }
            Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(Vec::new()),
            Err(e) => Err(fail(e)),
        }
    }

    // Write beside the file, then rename, so a crash never leaves half a file.
    fn write(&self, texts: &[Word]) -> Result<(), StatusCode> {
        let temp = self.file.with_extension("tmp");
        let json = serde_json::to_vec_pretty(texts).map_err(fail)?;
        fs::write(&temp, json).and_then(|_| fs::rename(&temp, &self.file)).map_err(fail)
    }
}

fn fail(e: impl std::fmt::Display) -> StatusCode {
    eprintln!("daily-words: {e}");
    StatusCode::INTERNAL_SERVER_ERROR
}

async fn list(State(app): State<Arc<App>>, headers: HeaderMap) -> Reply {
    app.authorise(&headers)?;
    app.read().map(Json)
}

async fn add(State(app): State<Arc<App>>, headers: HeaderMap, Json(body): Json<Body>) -> Reply {
    app.authorise(&headers)?;
    let text = clean(&body.text)?;
    let _guard = app.lock.lock().await;
    let mut words = app.read()?;
    if !words.iter().any(|w| w.text == text) {
        let added_at = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).ok();
        let added_by = body.by.map(|n| n.trim().chars().take(100).collect()).filter(|n: &String| !n.is_empty());
        words.push(Word { text, added_at, added_by });
        app.write(&words)?;
    }
    Ok(Json(words))
}

// Replaces `old` where it is, keeping when and by whom it was added.
async fn edit(State(app): State<Arc<App>>, headers: HeaderMap, Json(body): Json<Body>) -> Reply {
    app.authorise(&headers)?;
    let text = clean(&body.text)?;
    let old = body.old.ok_or(StatusCode::BAD_REQUEST)?;
    let _guard = app.lock.lock().await;
    let mut words = app.read()?;
    let at = words.iter().position(|w| w.text == old.trim()).ok_or(StatusCode::NOT_FOUND)?;
    if words.iter().enumerate().any(|(i, w)| i != at && w.text == text) {
        words.remove(at);
    } else {
        words[at].text = text;
    }
    app.write(&words)?;
    Ok(Json(words))
}

async fn remove(State(app): State<Arc<App>>, headers: HeaderMap, Json(body): Json<Body>) -> Reply {
    app.authorise(&headers)?;
    let _guard = app.lock.lock().await;
    let mut words = app.read()?;
    words.retain(|w| w.text != body.text.trim());
    app.write(&words)?;
    Ok(Json(words))
}

#[tokio::main]
async fn main() {
    let key = env::var("WORDS_KEY").unwrap_or_default();
    if key.len() < 16 {
        eprintln!("Set WORDS_KEY to a secret of at least 16 characters.");
        std::process::exit(1);
    }
    let file = PathBuf::from(env::var("WORDS_FILE").unwrap_or_else(|_| "texts.json".into()));
    let port = env::var("PORT").unwrap_or_else(|_| "8787".into());
    let host = env::var("HOST").unwrap_or_else(|_| "0.0.0.0".into());
    let app = Arc::new(App { key, file, lock: Mutex::new(()) });
    let routes = Router::new()
        .route("/texts", get(list).post(add).put(edit).delete(remove))
        .route("/health", get(|| async { "ok" }))
        .with_state(app);
    let listener = tokio::net::TcpListener::bind(format!("{host}:{port}"))
        .await
        .expect("cannot listen");
    println!("daily-words listening on {host}:{port}");
    axum::serve(listener, routes)
        .with_graceful_shutdown(async { tokio::signal::ctrl_c().await.ok(); })
        .await
        .expect("server failed");
}
