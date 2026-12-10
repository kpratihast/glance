#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
mod features;
mod provider;
mod selection;
mod vault;

use provider::{Prompt, Provider};
use serde::Serialize;
use std::{
    collections::VecDeque,
    sync::Mutex,
    time::{Duration, Instant},
};
use tauri::{
    ipc::Channel,
    menu::{Menu, MenuItem},
    tray::TrayIconBuilder,
    Emitter, Manager, State,
};
use tauri_plugin_global_shortcut::{GlobalShortcutExt, ShortcutState};
use tokio_util::sync::CancellationToken;

#[derive(Default)]
struct Requests {
    active: Option<(String, CancellationToken)>,
    starts: VecDeque<Instant>,
}

#[tauri::command]
async fn generate(
    id: String,
    provider: Provider,
    prompt: Prompt,
    output: Channel<String>,
    state: State<'_, Mutex<Requests>>,
) -> Result<String, String> {
    let token = CancellationToken::new();
    {
        let now = Instant::now();
        let mut requests = state.lock().unwrap();
        requests
            .starts
            .retain(|t| now.duration_since(*t) < Duration::from_secs(3600));
        if requests.starts.len() >= 300
            || requests
                .starts
                .iter()
                .rev()
                .take_while(|t| now.duration_since(**t) < Duration::from_secs(60))
                .count()
                >= 12
        {
            return Err("Request limit reached. Please try again later.".into());
        }
        if let Some((_, old)) = requests.active.replace((id.clone(), token.clone())) {
            old.cancel();
        }
        requests.starts.push_back(now);
    }
    let mut complete = String::new();
    let result = tokio::select! {
        _ = token.cancelled() => Err("Stopped".into()),
        res = provider::stream(provider,prompt,|chunk| { complete.push_str(chunk); output.send(chunk.to_owned()).map_err(|_| "Card closed.".into()) }) => res,
    };
    let mut requests = state.lock().unwrap();
    if requests
        .active
        .as_ref()
        .is_some_and(|(active, _)| active == &id)
    {
        requests.active.take();
    }
    result.map(|()| complete)
}

#[tauri::command]
fn stop(id: String, state: State<'_, Mutex<Requests>>) {
    if let Some((active, token)) = &state.lock().unwrap().active {
        if active == &id {
            token.cancel();
        }
    }
}

#[tauri::command]
async fn selection_text(app: tauri::AppHandle) -> Result<Option<features::Highlight>, String> {
    capture(app, false).await
}

async fn capture(
    app: tauri::AppHandle,
    manual: bool,
) -> Result<Option<features::Highlight>, String> {
    tauri::async_runtime::spawn_blocking(move || {
        let state = app.state::<features::Runtime>();
        if !state.ready.load(std::sync::atomic::Ordering::Acquire) {
            return Ok(None);
        }
        let config = state.config.read().unwrap();
        selection::read(|name| config.permits(name, manual))
    })
    .await
    .map_err(|_| "Selection could not be read.")?
}

#[cfg(any(test, target_os = "macos"))]
fn temporary_launch(exe: &std::path::Path, downloads: Option<&std::path::Path>) -> bool {
    downloads.is_some_and(|dir| exe.starts_with(dir))
        || exe
            .components()
            .any(|part| part.as_os_str() == "AppTranslocation")
}

#[tauri::command]
fn check_access() -> bool {
    #[cfg(target_os = "macos")]
    {
        extern "C" {
            fn glance_has_access() -> i32;
        }
        unsafe { glance_has_access() != 0 }
    }
    #[cfg(not(target_os = "macos"))]
    false
}

#[derive(Serialize, Clone)]
#[serde(rename_all = "camelCase")]
struct Platform {
    temporary_launch: bool,
    os: &'static str,
    shortcut: bool,
}
#[tauri::command]
fn platform(state: State<'_, Platform>) -> Platform {
    state.inner().clone()
}

#[tauri::command]
fn request_access(app: tauri::AppHandle) {
    #[cfg(target_os = "macos")]
    let _ = app.run_on_main_thread(|| {
        extern "C" {
            fn glance_request_access();
        }
        unsafe { glance_request_access() }
    });
    #[cfg(not(target_os = "macos"))]
    let _ = app;
}

fn show(app: &tauri::AppHandle, focus: bool) {
    if let Some(card) = app.get_webview_window("main") {
        if !card.is_visible().unwrap_or(false) {
            let _ = card.show();
        }
        if focus {
            let _ = card.set_focus();
        }
    }
}

fn main() {
    tauri::Builder::default()
        .plugin(
            tauri_plugin_window_state::Builder::default()
                .with_state_flags(
                    tauri_plugin_window_state::StateFlags::POSITION
                        | tauri_plugin_window_state::StateFlags::SIZE,
                )
                .build(),
        )
        .manage(Mutex::new(Requests::default()))
        .manage(features::Runtime::default())
        .setup(|app| {
            let show_card = MenuItem::with_id(app, "show", "Show Glance", true, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "Quit Glance Desktop", true, None::<&str>)?;
            let menu = Menu::with_items(app, &[&show_card, &quit])?;
            TrayIconBuilder::new()
                .icon(app.default_window_icon().unwrap().clone())
                .menu(&menu)
                .tooltip("Glance Desktop")
                .on_menu_event(|app, e| match e.id.as_ref() {
                    "show" => show(app, true),
                    "quit" => app.exit(0),
                    _ => {}
                })
                .build(app)?;
            let plugin = tauri_plugin_global_shortcut::Builder::new()
                .with_handler(|app, _, event| {
                    if event.state == ShortcutState::Pressed {
                        let app = app.clone();
                        tauri::async_runtime::spawn(async move {
                            let selection = capture(app.clone(), true).await;
                            if matches!(selection, Ok(None)) {
                                return;
                            }
                            show(&app, false);
                            let _ = app.emit_to("main", "ask-selection", selection);
                        });
                    }
                })
                .build();
            let shortcut = cfg!(any(target_os = "macos", windows))
                && app.handle().plugin(plugin).is_ok()
                && app.global_shortcut().register("Ctrl+Alt+Shift+G").is_ok();
            app.manage(Platform {
                #[cfg(target_os = "macos")]
                temporary_launch: std::env::current_exe().is_ok_and(|exe| {
                    temporary_launch(&exe, app.path().download_dir().ok().as_deref())
                }),
                #[cfg(not(target_os = "macos"))]
                temporary_launch: false,
                os: std::env::consts::OS,
                shortcut,
            });
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            generate,
            stop,
            provider::configure,
            features::set_features,
            features::extension_folder,
            vault::related_notes,
            vault::save_note,
            vault::open_note,
            selection_text,
            check_access,
            request_access,
            platform
        ])
        .run(tauri::generate_context!())
        .expect("Could not start Glance Desktop");
}

#[cfg(test)]
mod installation_tests {
    use super::temporary_launch;
    use std::path::Path;

    #[test]
    fn recognizes_downloads_and_translocation_without_matching_similar_names() {
        let downloads = Some(Path::new("/Users/me/Downloads"));
        for path in [
            "/Users/me/Downloads/Glance Desktop.app/Contents/MacOS/glance-desktop",
            "/Users/me/Downloads/extracted/Glance.app",
        ] {
            assert!(temporary_launch(Path::new(path), downloads));
        }
        assert!(temporary_launch(
            Path::new("/private/var/folders/tmp/AppTranslocation/uuid/d/Glance.app"),
            None
        ));
        for path in [
            "/Applications/Glance Desktop.app",
            "/Users/me/Applications/Glance Desktop.app",
            "/Users/me/Downloads-old/Glance.app",
            "/project/target/debug/glance-desktop",
        ] {
            assert!(!temporary_launch(Path::new(path), downloads));
        }
    }
}
