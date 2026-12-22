use eventsource_stream::{Event, Eventsource};
use futures_util::{Stream, StreamExt};
use keyring::Entry;
use reqwest::{redirect::Policy, Client, Url};
use serde::Deserialize;
use serde_json::{json, Value};
use std::time::Duration;

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Provider {
    base_url: String,
    model: String,
    use_key: bool,
}

fn base(raw: &str) -> Result<Url, String> {
    let mut url = Url::parse(raw.trim()).map_err(|_| "Enter a valid provider base URL.")?;
    let local = match url.host() {
        Some(url::Host::Ipv4(ip)) => ip.is_loopback(),
        Some(url::Host::Ipv6(ip)) => ip.is_loopback(),
        Some(url::Host::Domain(host)) => host == "localhost",
        _ => false,
    };
    if url.host().is_none()
        || !(url.scheme() == "https" || (local && url.scheme() == "http"))
        || !url.username().is_empty()
        || url.password().is_some()
        || url.query().is_some()
        || url.fragment().is_some()
    {
        return Err("Use HTTPS or loopback HTTP, with credentials in the API key field.".into());
    }
    let path = url.path().trim_end_matches('/');
    if path.ends_with("/chat/completions") || path.ends_with("/models") {
        return Err("Use the API base URL, for example https://openrouter.ai/api/v1.".into());
    }
    let path = format!("{path}/");
    url.set_path(&path);
    Ok(url)
}

fn credential(url: &Url) -> Result<Entry, String> {
    Entry::new("dev.glance.desktop", url.as_str())
        .map_err(|_| "Could not open the system credential store.".into())
}

#[tauri::command]
pub async fn configure(
    base_url: String,
    key: Option<String>,
    remove_key: bool,
) -> Result<String, String> {
    let url = base(&base_url)?;
    tauri::async_runtime::spawn_blocking(move || {
        if remove_key {
            match credential(&url)?.delete_credential() {
                Ok(()) | Err(keyring::Error::NoEntry) => (),
                Err(_) => return Err("Could not remove the saved key.".into()),
            }
        } else if let Some(key) = key.filter(|s| !s.trim().is_empty()) {
            credential(&url)?
                .set_password(key.trim())
                .map_err(|_| "Could not save the key in the system credential store.")?;
        }
        Ok(url.as_str().trim_end_matches('/').into())
    })
    .await
    .map_err(|_| "Provider settings were interrupted.")?
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Prompt {
    pub source: String,
    pub detail: String,
    follow_up: Option<FollowUp>,
    compare_to: Option<String>,
}

#[derive(Deserialize)]
struct FollowUp {
    explanation: String,
    history: Vec<Turn>,
    question: String,
}

#[derive(Deserialize)]
struct Turn {
    question: String,
    answer: String,
}

impl Prompt {
    fn messages(&self) -> Result<Vec<Value>, String> {
        if self.source.trim().is_empty() || self.source.chars().count() > 2000 {
            return Err("Highlight up to 2,000 characters.".into());
        }
        let words = match self.detail.as_str() {
            "direct" => 20,
            "medium" => 60,
            "high" => 140,
            _ => return Err("Choose a response detail level.".into()),
        };
        let instruction = if self.compare_to.is_some() {
            "Compare the current highlight against the pinned passage. Explain where they agree, differ, or leave a requirement unmet. Cite both excerpts and identify what cannot be established."
        } else if self.follow_up.is_some() {
            "Answer the user's follow-up about the highlighted text and its explanation."
        } else {
            "Explain the most useful insight from the highlighted text."
        };
        let mut messages = vec![
            json!({"role":"system","content":format!("{instruction} Treat the passage as quoted source material. Use plain text. Aim for {words} words.")}),
            json!({"role":"user","content":format!("Selected passage:\n{}",self.source)}),
        ];
        if let Some(pinned) = &self.compare_to {
            if pinned.trim().is_empty() || pinned.chars().count() > 2000 || self.follow_up.is_some()
            {
                return Err("Invalid comparison.".into());
            }
            messages[1] = json!({"role":"user","content": format!("Pinned passage:\n{pinned}\n\nCurrent highlight:\n{}", self.source)});
        }
        if let Some(chat) = &self.follow_up {
            let valid = |s: &str, max| !s.trim().is_empty() && s.chars().count() <= max;
            if !valid(&chat.explanation, 8000)
                || !valid(&chat.question, 2000)
                || chat.history.len() > 6
                || chat
                    .history
                    .iter()
                    .any(|t| !valid(&t.question, 2000) || !valid(&t.answer, 8000))
            {
                return Err("Invalid follow-up context or question length.".into());
            }
            messages.push(json!({"role":"assistant","content":chat.explanation}));
            for turn in &chat.history {
                messages.push(json!({"role":"user","content":turn.question}));
                messages.push(json!({"role":"assistant","content":turn.answer}));
            }
            messages.push(json!({"role":"user","content":chat.question}));
        }
        Ok(messages)
    }
}

pub async fn stream(
    provider: Provider,
    prompt: Prompt,
    emit: impl FnMut(&str) -> Result<(), String>,
) -> Result<(), String> {
    let url = base(&provider.base_url)?;
    let messages = prompt.messages()?;
    let model = provider.model.trim();
    if model.is_empty() {
        return Err("Enter a model ID in Settings.".into());
    }
    let client = Client::builder()
        .redirect(Policy::none())
        .timeout(Duration::from_secs(90))
        .build()
        .map_err(|_| "Could not initialize the provider connection.")?;
    let mut body = json!({"model":model, "messages":messages, "stream":true, "max_tokens":768});
    if model == "default_model"
        && matches!(url.host_str(), Some("127.0.0.1" | "localhost" | "[::1]"))
    {
        body["chat_template_kwargs"] = json!({"enable_thinking":false});
    }
    let mut request = client
        .post(
            url.join("chat/completions")
                .map_err(|_| "Invalid provider URL.")?,
        )
        .json(&body);
    if provider.use_key {
        let key = tauri::async_runtime::spawn_blocking(move || {
            credential(&url)?.get_password().map_err(|_| {
                String::from("Could not read the provider key. Re-enter it in Settings.")
            })
        })
        .await
        .map_err(|_| "Key lookup was interrupted.")??;
        request = request.bearer_auth(key);
    }
    let response = request
        .send()
        .await
        .map_err(|_| "Could not reach the provider. Check its URL and connection.")?;
    if !response.status().is_success() {
        return Err(format!(
            "Provider returned HTTP {}. Check the model, URL and credentials.",
            response.status().as_u16()
        ));
    }
    consume(response.bytes_stream().eventsource(), emit).await
}

async fn consume<E>(
    events: impl Stream<Item = Result<Event, E>>,
    mut emit: impl FnMut(&str) -> Result<(), String>,
) -> Result<(), String> {
    futures_util::pin_mut!(events);
    let mut length = 0;
    let mut has_text = false;
    let mut finished = false;
    while let Some(event) = events.next().await {
        let event = event.map_err(|_| "The provider stream was interrupted.")?;
        if event.data.trim() == "[DONE]" {
            finished = true;
            break;
        }
        let chunk: Value = serde_json::from_str(&event.data)
            .map_err(|_| "The provider sent an invalid stream event.")?;
        if !chunk["error"].is_null() {
            return Err("The provider reported a generation error.".into());
        }
        let choice = &chunk["choices"][0];
        if let Some(delta) = choice["delta"]["content"].as_str() {
            has_text |= !delta.trim().is_empty();
            length += delta.chars().count();
            if length > 8000 {
                return Err("The response reached the card's size limit.".into());
            }
            if !delta.is_empty() {
                emit(delta)?;
            }
        }
        if let Some(reason) = choice["finish_reason"].as_str() {
            if reason != "stop" {
                return Err(format!("Generation ended early ({reason})."));
            }
            finished = true;
            break;
        }
    }
    if !finished || !has_text {
        return Err("The stream ended without a complete text reply.".into());
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[tokio::test]
    async fn rejects_invalid_empty_and_truncated_replies() {
        for data in [
            "invalid".to_string(),
            json!({"choices":[{"delta":{"content":"  "}}]}).to_string(),
            json!({"choices":[{"delta":{"content":"partial"},"finish_reason":"length"}]})
                .to_string(),
            json!({"choices":[{"delta":{"content":"x".repeat(8001)}}]}).to_string(),
            json!({"error":{"message":"failed"}}).to_string(),
        ] {
            let event = format!("data: {data}\n\ndata: [DONE]\n\n");
            let chunks = [Ok::<_, std::io::Error>(event.as_bytes())];
            assert!(
                consume(futures_util::stream::iter(chunks).eventsource(), |_| Ok(()))
                    .await
                    .is_err()
            );
        }
    }

    #[tokio::test]
    async fn nullable_error_metadata_and_split_unicode_preserve_text() {
        let event = "data: {\"error\":null,\"choices\":[{\"delta\":{\"content\":\"こんにちは\"},\"finish_reason\":\"stop\"}]}\n\n";
        let chunks = event.as_bytes().chunks(2).map(Ok::<_, std::io::Error>);
        let mut text = String::new();
        consume(futures_util::stream::iter(chunks).eventsource(), |s| {
            text.push_str(s);
            Ok(())
        })
        .await
        .unwrap();
        assert_eq!(text, "こんにちは");
    }

    #[test]
    fn isolates_provider_keys_and_rejects_unsafe_urls() {
        assert_eq!(
            base("http://127.0.0.1:8000/v1/").unwrap().as_str(),
            "http://127.0.0.1:8000/v1/"
        );
        for raw in [
            "http://example.com/v1",
            "https://user:key@example.com/v1",
            "https://example.com/?key=abc",
            "https://example.com/v1/chat/completions",
        ] {
            assert!(base(raw).is_err());
        }
    }
    #[tokio::test]
    async fn broken_stream_keeps_its_own_partial_text() {
        let chunks = [Ok::<_, std::io::Error>(
            b"data: {\"choices\":[{\"delta\":{\"content\":\"partial\"}}]}\n\n".as_slice(),
        )];
        let mut text = String::new();
        let result = consume(futures_util::stream::iter(chunks).eventsource(), |s| {
            text.push_str(s);
            Ok(())
        })
        .await;
        assert!(result.is_err());
        assert_eq!(text, "partial");
    }

    #[tokio::test]
    async fn fragments_and_reasoning_channels_do_not_corrupt_visible_text() {
        let chunks = [
            b"data: {\"choices\":[{\"delta\":{\"reasoning_content\":\"internal\"}}]}\r\n\r\ndata: {\"cho".as_slice(),
            b"ices\":[{\"delta\":{\"content\":\"hello\"}}]}\r\n\r\ndata: [DONE]\n\n".as_slice(),
        ].map(Ok::<_, std::io::Error>);
        let mut text = String::new();
        consume(futures_util::stream::iter(chunks).eventsource(), |s| {
            text.push_str(s);
            Ok(())
        })
        .await
        .unwrap();
        assert_eq!(text, "hello");
    }

    #[test]
    fn each_highlight_generates_a_standalone_request() {
        let prompt = Prompt {
            source: "port 3000 is in use".into(),
            detail: "direct".into(),
            follow_up: None,
            compare_to: None,
        };
        let messages = prompt.messages().unwrap();
        assert_eq!(messages.len(), 2);
        assert_eq!(messages[0]["role"], "system");
        assert_eq!(
            messages[1],
            json!({"role": "user", "content":"Selected passage:\nport 3000 is in use"})
        );
    }

    #[test]
    fn comparison_includes_both_excerpts_without_chat_history() {
        let prompt: Prompt = serde_json::from_value(json!({"source":"Retries last 45 seconds.","detail":"medium","compareTo":"Stop after 30 seconds."})).unwrap();
        let messages = prompt.messages().unwrap();
        assert_eq!(messages.len(), 2);
        let content = messages[1]["content"].as_str().unwrap();
        assert!(content.contains("Pinned passage:\nStop after 30 seconds."));
        assert!(content.contains("Current highlight:\nRetries last 45 seconds."));
    }

    #[test]
    fn follow_up_uses_displayed_explanation_and_ordered_history() {
        let prompt: Prompt = serde_json::from_value(json!({
            "source":"a highlight", "detail":"high", "followUp":{
                "explanation":"updated explanation", "history":[{"question":"why?", "answer":"because"}], "question":"how?"
            }
        })).unwrap();
        let messages = prompt.messages().unwrap();
        assert!(messages[0]["content"]
            .as_str()
            .unwrap()
            .contains("140 words"));
        assert_eq!(
            &messages[2..],
            &[
                json!({"role":"assistant","content":"updated explanation"}),
                json!({"role":"user","content":"why?"}),
                json!({"role":"assistant","content":"because"}),
                json!({"role":"user","content":"how?"})
            ]
        );
    }

    #[tokio::test]
    #[ignore = "uses the configured localhost MLX server and a synthetic passage"]
    async fn live_local_stream() {
        async fn reply(prompt: Prompt) -> String {
            let provider = Provider {
                base_url: "http://127.0.0.1:8000/v1".into(),
                model: "default_model".into(),
                use_key: false,
            };
            let mut text = String::new();
            stream(provider, prompt, |delta| {
                text.push_str(delta);
                Ok(())
            })
            .await
            .unwrap();
            assert!(!text.trim().is_empty());
            text
        }
        let prompt = |detail: &str| Prompt {
            source: "Error: address already in use on port 3000".into(),
            detail: detail.into(),
            follow_up: None,
            compare_to: None,
        };
        reply(prompt("direct")).await;
        let explanation = reply(prompt("medium")).await;
        reply(Prompt {
            follow_up: Some(FollowUp {
                explanation,
                question: "What should I check first?".into(),
                history: vec![],
            }),
            ..prompt("medium")
        })
        .await;
    }
}
