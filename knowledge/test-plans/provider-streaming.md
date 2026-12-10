---
type: Test Plan
title: "Provider and streaming checks"
description: "Verify endpoint isolation, prompt boundaries, cancellation and incomplete replies using controlled responses."
tags: [provider, security, streaming]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
---

Use two controlled OpenAI-compatible endpoints, synthetic text and disposable credentials. Have the test server record request counts, model IDs and whether authorization was present. Redact tokens from evidence. Configure deterministic streaming chunks, delayed replies and an interrupted connection to exercise the [provider contract](../decisions/inference.md).[^provider][^ui]

## Integration cases

| ID | Steps | Pass condition |
| --- | --- | --- |
| API-01 | Save a loopback HTTP base URL and model. Try non-loopback HTTP, embedded credentials, a query string and a URL ending in `/chat/completions`. | Loopback works. Invalid inputs are rejected before any request. A valid base produces a single Chat Completions path.[^provider] |
| API-02 | Save a dummy key for A. Switch to B without a key. Return to A, remove its key and retry. Have A redirect to B. | B never receives A’s key. Removal stops authorization for A. The redirect is not followed. Provider changes pause automatic observation.[^provider][^ui] |
| API-03 | Stream a reasoning field and two visible text chunks. End with a normal stop. Repeat with malformed data, a non-stop finish reason and a dropped connection after the first chunk. | Only visible text renders. Successful text appears once. Failed partial text is marked incomplete and never becomes a completed chat turn.[^provider][^ui] |
| API-04 | Delay response A after its first chunk. Select B, complete B, then release A. Repeat and stop B midstream. | Only B can update its result. Late events from A cannot restore the previous explanation. Stop prevents further appends.[^runtime][^ui] |
| API-05 | Return 8,001 ASCII characters. In a separate fresh process, start 13 short requests within a minute using a local stub. | Oversized output reports a limit. The thirteenth start is rejected without another provider call. Run isolated from the other cases.[^provider][^runtime] |

## Automated checks

The Rust suite checks URL isolation, prompt structure, fragmented events and broken streams. The optional command below sends synthetic Direct, Medium and follow-up requests to `127.0.0.1:8000/v1` with `default_model`. Run it only with that local endpoint available. It checks for nonempty replies. The delayed [stream ownership](../decisions/streaming.md) case still needs controlled timing.[^provider][^runtime]

```sh
cargo test --locked --manifest-path desktop/src-tauri/Cargo.toml live_local_stream -- --ignored
```

[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
