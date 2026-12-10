---
okf_version: "0.3"
title: Glance Desktop requirements, design decisions and test plans
description: Use this bundle to review what Glance should do, why its desktop design changed and which behaviors need testing before a release.
---

# Glance Desktop

Glance explains selected text in a floating card. Start with [live highlights](requirements/live-highlights.md) for the user journey or [the desktop architecture](decisions/desktop-runtime.md) for the implementation. The [requirements index](requirements/index.md) groups acceptance checks. The [decision index](decisions/index.md) groups trade-offs and platform limits. The [test plans](test-plans/index.md) include a smoke test, automated commands and a run report template.

## Which version am I testing?

This snapshot covers [source revision a747d2d](https://github.com/kpratihast/glance/tree/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918). The [published preview](https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1) predates automatic permission recovery. See [macOS access](decisions/macos-access.md) for the observed failure and the revised behavior.

## Where to start

| Question | Reading path |
| --- | --- |
| Why did the switch turn off? | [Capture](decisions/selection-capture.md) → [Mac permissions](decisions/macos-access.md) |
| What leaves my computer? | [Privacy](requirements/privacy.md) → [Model endpoint](decisions/inference.md) → [Saved notes](decisions/vault.md) |
| Can an old reply overwrite a new one? | [Follow-ups](requirements/follow-ups.md) → [Streaming](decisions/streaming.md) |
| What can another user install? | [Packages and verification limits](decisions/distribution.md) |

Source footnotes point to versioned files or identify project discussions when a decision came from user feedback. Acceptance checks describe expected behavior. They do not certify that each platform was tested.

## Requirements

* [Live highlights](requirements/live-highlights.md) - Explain a stable selection in another app and keep watching as the user moves between passages.
* [Persistent insight card](requirements/insight-card.md) - Keep the explanation visible, readable and adjustable while the user works in the source app.
* [Follow-up conversation](requirements/follow-ups.md) - Keep follow-up questions and streamed replies attached to the current passage in the main card.
* [Optional productivity features](requirements/optional-features.md) - Let users enable five independent tools without changing the default highlight workflow.
* [Selection and data boundaries](requirements/privacy.md) - Limit capture to supported selections and make provider transmission and durable storage explicit.

## Design decisions

* [One Tauri desktop client](decisions/desktop-runtime.md) - Use a shared TypeScript card and Rust backend with small platform-specific capture adapters.
* [Selection-first capture](decisions/selection-capture.md) - Use native selection APIs where supported and provide an explicit paired browser path for web content.
* [Reuse a configurable model endpoint](decisions/inference.md) - Connect to an existing OpenAI-compatible Chat Completions service using a base URL, model ID and optional key.
* [Stream only the current response](decisions/streaming.md) - Show partial text promptly and prevent superseded requests from overwriting newer explanations.
* [Local recall through Obsidian](decisions/vault.md) - Save selected outcomes as linked Markdown notes and retrieve related passages using local word overlap.
* [macOS permission recovery](decisions/macos-access.md) - Check the running app’s effective access and preserve the user’s intent while waiting for a grant.
* [GitHub preview distribution](decisions/distribution.md) - Deliver native packages through GitHub and distinguish release artifacts from later source changes.

## Test plans

* [Installation and release checks](test-plans/installation.md) - Verify the downloaded package on each target before testing the first explanation.
* [Live selection and exclusion checks](test-plans/capture.md) - Test automatic capture, explicit shortcuts, duplicate suppression and protected inputs.
* [macOS permission regression](test-plans/macos-access.md) - Reproduce the stale-grant incident and test waiting, cancellation and recovery on the installed build.
* [Card and conversation checks](test-plans/card-chat.md) - Test persistent display, detail regeneration, follow-up context and replacement by a new selection.
* [Provider and streaming checks](test-plans/provider-streaming.md) - Verify endpoint isolation, prompt boundaries, cancellation and incomplete replies using controlled responses.
* [Optional tools and browser pairing](test-plans/optional-features.md) - Exercise each opt-in switch, browser delivery rules, comparison context and local Obsidian recall.
