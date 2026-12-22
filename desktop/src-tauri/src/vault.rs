use crate::features::Runtime;
use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeSet,
    fs,
    io::{Read, Write},
    path::{Path, PathBuf},
};
use tauri::{AppHandle, Manager};

pub fn root(raw: &str) -> Result<PathBuf, String> {
    let path = Path::new(raw.trim());
    if !path.is_absolute() || !path.join(".obsidian").is_dir() {
        return Err("Enter the absolute path of an existing Obsidian vault.".into());
    }
    path.canonicalize()
        .map_err(|_| "Could not access the vault.".into())
}

fn directory(vault: &Path, create: bool) -> Result<PathBuf, String> {
    let dir = vault.join("Glance");
    if create && !dir.exists() {
        match fs::create_dir(&dir) {
            Ok(()) => (),
            Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => (),
            Err(_) => return Err("Could not create the Glance folder in this vault.".into()),
        }
    }
    if let Ok(meta) = fs::symlink_metadata(&dir) {
        if !meta.is_dir()
            || meta.file_type().is_symlink()
            || dir.canonicalize().ok().as_ref() != Some(&dir)
        {
            return Err("Choose a vault with a regular Glance folder.".into());
        }
    }
    Ok(dir)
}

#[derive(Deserialize)]
pub struct Entry {
    source: String,
    highlight: String,
    explanation: String,
    outcome: String,
}

#[derive(Serialize)]
pub struct Match {
    id: String,
    title: String,
    outcome: String,
}

fn tokens(s: &str) -> BTreeSet<String> {
    s.split(|c: char| !c.is_alphanumeric())
        .filter(|s| s.len() >= 3)
        .map(str::to_lowercase)
        .filter(|s| {
            !matches!(
                s.as_str(),
                "the"
                    | "for"
                    | "this"
                    | "that"
                    | "with"
                    | "from"
                    | "and"
                    | "are"
                    | "can"
                    | "was"
                    | "have"
            )
        })
        .collect()
}

fn quoted(text: &str) -> String {
    text.lines()
        .map(|l| format!("> {l}"))
        .collect::<Vec<_>>()
        .join("\n")
}

fn section(body: &str, heading: &str) -> String {
    let mut lines = body.lines();
    if !lines.any(|line| line.strip_prefix("## ") == Some(heading)) {
        return String::new();
    }
    lines
        .skip_while(|line| line.is_empty())
        .map_while(|line| line.strip_prefix("> "))
        .collect::<Vec<_>>()
        .join("\n")
}

fn valid_note(id: &str) -> bool {
    id.strip_prefix("Glance-")
        .and_then(|s| uuid::Uuid::parse_str(s).ok())
        .is_some()
        && id.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'-')
}

fn related(vault: &Path, highlight: &str) -> Result<Vec<Match>, String> {
    let dir = directory(vault, false)?;
    if !dir.exists() {
        return Ok(vec![]);
    }
    let query = tokens(highlight);
    if query.is_empty() {
        return Ok(vec![]);
    }
    let mut ranked = Vec::new();
    for entry in fs::read_dir(dir)
        .map_err(|_| "Could not read Glance notes.")?
        .flatten()
    {
        let path = entry.path();
        let id = path
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or_default();
        if path.extension().and_then(|s| s.to_str()) != Some("md")
            || !valid_note(id)
            || !entry.file_type().is_ok_and(|t| t.is_file())
        {
            continue;
        }
        let Ok(file) = fs::File::open(&path) else {
            continue;
        };
        let mut body = String::new();
        if file.take(96_000).read_to_string(&mut body).is_err() {
            continue;
        }
        let passage = section(&body, "Highlight");
        let words = tokens(&passage);
        let hits = words.intersection(&query).count();
        if hits == 0 {
            continue;
        }
        let score = hits * 1000 / words.union(&query).count();
        if score < 120 {
            continue;
        }
        let title = body
            .lines()
            .next()
            .and_then(|s| s.strip_prefix("# "))
            .unwrap_or("Saved highlight")
            .to_string();
        ranked.push((
            score,
            Match {
                id: id.to_string(),
                title,
                outcome: section(&body, "Outcome"),
            },
        ));
    }
    ranked.sort_by(|(a, x), (b, y)| b.cmp(a).then_with(|| x.id.cmp(&y.id)));
    Ok(ranked.into_iter().take(3).map(|(_, note)| note).collect())
}

fn save(vault: &Path, entry: Entry) -> Result<String, String> {
    if entry.highlight.trim().is_empty()
        || entry.highlight.chars().count() > 2000
        || entry.outcome.chars().count() > 2000
        || entry.explanation.chars().count() > 8000
        || entry.source.chars().count() > 400
    {
        return Err("This highlight or outcome is too long to save.".into());
    }
    let dir = directory(vault, true)?;
    let matches = related(vault, &entry.highlight)?;
    let title = entry
        .highlight
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .chars()
        .take(72)
        .collect::<String>();
    let mut body=format!("# {title}\n\n## Source\n\n{}\n\n## Highlight\n\n{}\n\n## Explanation\n\n{}\n\n## Outcome\n\n{}\n",quoted(&entry.source),quoted(&entry.highlight),quoted(&entry.explanation),quoted(&entry.outcome));
    if !matches.is_empty() {
        body.push_str("\n## Related\n");
        for note in matches {
            body.push_str(&format!("\n- [[Glance/{}]]", note.id));
        }
        body.push('\n');
    }
    let id = format!("Glance-{}", uuid::Uuid::new_v4());
    let temp = dir.join(format!(".{id}.tmp"));
    let mut file = fs::File::create_new(&temp).map_err(|_| "Could not create the note.")?;
    let written = file
        .write_all(body.as_bytes())
        .and_then(|_| file.sync_all());
    drop(file);
    if written
        .and_then(|_| fs::rename(&temp, dir.join(format!("{id}.md"))))
        .is_err()
    {
        let _ = fs::remove_file(temp);
        return Err("Could not finish writing the note.".into());
    }
    Ok(id)
}

fn selected_vault(app: &AppHandle) -> Result<PathBuf, String> {
    let state = app.state::<Runtime>();
    let cfg = state.config.read().unwrap();
    if !cfg.recall {
        return Err("Obsidian recall is off.".into());
    }
    root(&cfg.vault)
}

#[tauri::command]
pub async fn save_note(app: AppHandle, entry: Entry) -> Result<String, String> {
    tauri::async_runtime::spawn_blocking(move || save(&selected_vault(&app)?, entry))
        .await
        .map_err(|_| "Save interrupted.")?
}
#[tauri::command]
pub async fn related_notes(app: AppHandle, highlight: String) -> Result<Vec<Match>, String> {
    tauri::async_runtime::spawn_blocking(move || related(&selected_vault(&app)?, &highlight))
        .await
        .map_err(|_| "Recall interrupted.")?
}
#[tauri::command]
pub fn open_note(app: AppHandle, id: String) -> Result<(), String> {
    if !valid_note(&id) {
        return Err("Invalid note.".into());
    }
    let path = directory(&selected_vault(&app)?, false)?.join(format!("{id}.md"));
    if !fs::symlink_metadata(&path).is_ok_and(|m| m.is_file()) {
        return Err("The note is no longer in this vault.".into());
    }
    let mut uri = url::Url::parse("obsidian://open").unwrap();
    uri.query_pairs_mut()
        .append_pair("path", &path.to_string_lossy());
    open::that_detached(uri.as_str()).map_err(|_| "Could not open Obsidian.".into())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn reads_sections_after_windows_line_ending_conversion() {
        let note =
            "# Title\r\n\r\n## Highlight\r\n\r\n> One\r\n> Two\r\n\r\n## Outcome\r\n\r\n> Done\r\n";
        assert_eq!(section(note, "Highlight"), "One\nTwo");
        assert_eq!(section(note, "Outcome"), "Done");
    }
    #[test]
    fn saves_outcomes_recalls_related_notes_and_links_them() {
        let dir = std::env::temp_dir().join(uuid::Uuid::new_v4().to_string());
        fs::create_dir_all(dir.join(".obsidian")).unwrap();
        let vault = root(dir.to_str().unwrap()).unwrap();
        let entry = || Entry {
            source: "TextEdit".into(),
            highlight: "EADDRINUSE port 3000".into(),
            outcome: "Restarted the dev server".into(),
            explanation: "Port occupied".into(),
        };
        let id = save(&vault, entry()).unwrap();
        let notes = related(&vault, "EADDRINUSE port 8000").unwrap();
        assert_eq!(notes[0].id, id);
        assert_eq!(notes[0].outcome, "Restarted the dev server");
        assert!(related(&vault, "unrelated meeting").unwrap().is_empty());
        let second = save(&vault, entry()).unwrap();
        let body = fs::read_to_string(vault.join("Glance").join(format!("{second}.md"))).unwrap();
        assert!(body.contains(&format!("[[Glance/{id}]]")));
        assert!(!valid_note("../elsewhere"));
        fs::remove_dir_all(dir).unwrap();
    }
}
