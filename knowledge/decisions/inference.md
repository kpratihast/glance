---
type: Design Decision
title: "Reuse a configurable model endpoint"
description: "Connect to an existing OpenAI-compatible Chat Completions service using a base URL, model ID and optional key."
tags: [inference, providers]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: models
    resource: "Glance development chat, user requests for local server reuse and configurable hosted endpoints"
    title: "Provider requirements"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: readme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md"
    title: "Installation guide and preview downloads"
---

The user wanted to reuse a running server and share Glance with people who have no local model. The desktop app therefore sends requests to an existing service. It does not launch a second inference server. OpenAI compatibility describes the protocol. Users choose the provider and model.[^models][^ui][^provider]

## Configuration

| Scenario | Base URL | Model and authentication |
| --- | --- | --- |
| Existing local MLX service | `http://127.0.0.1:8000/v1` | The initial model ID is `default_model`. Set the ID accepted by the running server. A local setup can omit the key.[^ui][^guide] |
| Hosted service | For example, `https://openrouter.ai/api/v1` | Use a provider-supported model ID and supply its key when required. Selected passages leave the device.[^provider][^readme] |

Use the base path. Rust appends `chat/completions`, rejects full operation URLs, URL credentials, query strings and fragments, restricts HTTP to loopback and disables redirects. The key is stored by normalized provider URL and attached as a bearer token when configured.[^provider]

## Trade-offs

The client requests [streamed replies](streaming.md) with a 768-token limit and a 90-second timeout. For the local default model on the recognized localhost addresses it also requests disabled thinking. Compatibility depends on the endpoint accepting these options. No specific Qwen version is guaranteed by the alias.[^provider][^models]

Changing model or base URL pauses automatic capture and clears the current thread and pin. This prevents an active conversation from silently carrying into a new provider. Review the [data boundaries](../requirements/privacy.md) before enabling capture again.[^ui]

[^models]: Provider requirements.
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^readme]: [Installation guide and preview downloads](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md)
