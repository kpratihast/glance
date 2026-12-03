use serde::{Deserialize, Serialize};
use std::{collections::BTreeMap, sync::RwLock};
use tauri::{Emitter, Manager};
use tokio::sync::Mutex;

#[derive(Clone, Copy, Debug, Default, Deserialize, Serialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Mode {
    #[default]
    Automatic,
    Shortcut,
    Off,
}

#[derive(Clone, Default, Deserialize, Serialize)]
#[serde(default, rename_all = "camelCase")]
pub struct Features {
    pub per_app: bool,
    pub default_mode: Mode,
    pub rules: BTreeMap<String, Mode>,
    pub actions: bool,
    pub compare: bool,
    pub recall: bool,
    pub vault: String,
    pub browser: bool,
    pub pairing: String,
}

impl Features {
    pub fn permits(&self, app: &str, manual: bool) -> bool {
        if !self.per_app {
            return true;
        }
        let mode = self
            .rules
            .iter()
            .find(|(name, _)| name.trim().eq_ignore_ascii_case(app))
            .map_or(self.default_mode, |(_, mode)| *mode);
        mode == Mode::Automatic || (manual && mode == Mode::Shortcut)
    }
}

#[derive(Default)]
pub struct Runtime {
    pub ready: std::sync::atomic::AtomicBool,
    pub config: RwLock<Features>,
    listener: Mutex<Option<tauri::async_runtime::JoinHandle<()>>>,
}

#[derive(Clone, Serialize)]
pub struct Highlight {
    pub app: String,
    pub text: String,
}

#[tauri::command]
pub async fn set_features(
    app: tauri::AppHandle,
    config: Features,
    runtime: tauri::State<'_, Runtime>,
) -> Result<(), String> {
    if config.rules.len() > 200 {
        return Err("Use at most 200 app rules.".into());
    }
    if config.recall {
        crate::vault::root(&config.vault)?;
    }
    if config.browser && uuid::Uuid::parse_str(&config.pairing).is_err() {
        return Err("Invalid browser pairing code.".into());
    }
    let mut task = runtime.listener.lock().await;
    if config.browser && task.is_none() {
        let listener = tokio::net::TcpListener::bind(("127.0.0.1", 47831))
            .await
            .map_err(|_| "Cannot enable browser highlights: local port 47831 is already in use.")?;
        *task = Some(tauri::async_runtime::spawn(async move {
            use axum::{extract::DefaultBodyLimit, routing::post, Router};
            let router = Router::new()
                .route("/highlight", post(browser_highlight))
                .layer(DefaultBodyLimit::max(64_000))
                .with_state(app);
            let _ = axum::serve(listener, router).await;
        }));
    }
    let enabled = config.browser;
    *runtime.config.write().unwrap() = config;
    runtime
        .ready
        .store(true, std::sync::atomic::Ordering::Release);
    if !enabled {
        if let Some(old) = task.take() {
            old.abort();
            let _ = old.await;
        }
    }
    Ok(())
}

#[derive(Deserialize)]
struct BrowserHighlight {
    text: String,
    browser: String,
    host: String,
}

#[derive(Deserialize)]
struct Envelope {
    nonce: String,
    ciphertext: String,
}

fn decode(envelope: Envelope, pairing: &str) -> Option<BrowserHighlight> {
    use ring::aead::{Aad, LessSafeKey, Nonce, UnboundKey, AES_128_GCM};
    let pairing = uuid::Uuid::parse_str(pairing).ok()?;
    let key = LessSafeKey::new(UnboundKey::new(&AES_128_GCM, pairing.as_bytes()).ok()?);
    let nonce = Nonce::try_assume_unique_for_key(&hex::decode(envelope.nonce).ok()?).ok()?;
    let mut bytes = hex::decode(envelope.ciphertext).ok()?;
    let plaintext = key.open_in_place(nonce, Aad::empty(), &mut bytes).ok()?;
    serde_json::from_slice(plaintext).ok()
}

async fn browser_highlight(
    axum::extract::State(app): axum::extract::State<tauri::AppHandle>,
    axum::Json(envelope): axum::Json<Envelope>,
) -> axum::http::StatusCode {
    use axum::http::StatusCode;
    let runtime = app.state::<Runtime>();
    let config = runtime.config.read().unwrap();
    if !config.browser {
        return StatusCode::FORBIDDEN;
    }
    let Some(body) = decode(envelope, &config.pairing) else {
        return StatusCode::UNAUTHORIZED;
    };
    if !matches!(body.browser.as_str(), "Google Chrome" | "Microsoft Edge")
        || !config.permits(&body.browser, true)
    {
        return StatusCode::FORBIDDEN;
    }
    if body.text.trim().is_empty()
        || body.text.chars().count() > 2000
        || body.host.len() > 253
        || !body
            .host
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || b".:-[]".contains(&c))
    {
        return StatusCode::BAD_REQUEST;
    }
    let origin = if body.host.is_empty() {
        body.browser
    } else {
        format!("{} · {}", body.browser, body.host)
    };
    crate::show(&app, false);
    if app
        .emit_to(
            "main",
            "browser-highlight",
            Highlight {
                app: origin,
                text: body.text,
            },
        )
        .is_err()
    {
        return StatusCode::SERVICE_UNAVAILABLE;
    }
    StatusCode::NO_CONTENT
}

#[tauri::command]
pub fn extension_folder(app: tauri::AppHandle) -> Result<(), String> {
    let dir = app
        .path()
        .resource_dir()
        .map_err(|_| "Extension resources unavailable.")?
        .join("browser-extension");
    if !dir.join("manifest.json").is_file() {
        return Err("Load desktop/browser-extension from the checkout.".into());
    }
    open::that_detached(dir).map_err(|_| "Could not open the extension folder.".into())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn browser_payload_requires_the_paired_key() {
        // Fixture encrypted by Web Crypto using the extension's wire format.
        let packet = || {
            Envelope {
            nonce: "000000000000000000000000".into(),
            ciphertext: "eeb0a31004303a1611e156883c37cebaf22d5d2b4f02201ffbd5f752104e90775f43c451166c15dc2131e7a7bf54925799104d1f0652828ea5122b4220b7284b6efe73e27896bd264290566197cf88c830".into()
        }
        };
        assert_eq!(
            decode(packet(), "00000000-0000-0000-0000-000000000001")
                .unwrap()
                .text,
            "Example"
        );
        assert!(decode(packet(), "00000000-0000-0000-0000-000000000002").is_none());
    }
    #[test]
    fn modes_apply_to_automatic_and_explicit_capture() {
        let mut f = Features {
            per_app: true,
            default_mode: Mode::Off,
            ..Default::default()
        };
        f.rules.insert("Mail".into(), Mode::Shortcut);
        assert!(!f.permits("mail", false));
        assert!(f.permits("MAIL", true));
        assert!(!f.permits("Other", true));
        f.per_app = false;
        assert!(f.permits("Other", false));
    }
}
