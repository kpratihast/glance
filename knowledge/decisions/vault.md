---
type: Design Decision
title: "Local recall through Obsidian"
description: "Save selected outcomes as linked Markdown notes and retrieve related passages using local word overlap."
tags: [obsidian, recall]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: graph
    resource: "Glance development chat, user proposal for an Obsidian knowledge graph and related answers"
    title: "Knowledge graph proposal"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: vault
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs"
    title: "Vault storage and related notes"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
---

The user proposed connecting related questions across time. The first implementation gives users control over what becomes durable. Enable [Obsidian recall](../requirements/optional-features.md), choose an existing vault and explicitly save a highlight. A useful outcome might record which command or decision resolved the issue.[^graph][^guide][^vault]

## Storage and retrieval

1. Resolve an absolute vault path containing `.obsidian`. Use the dedicated `Glance` directory and reject a symlink at that directory.[^vault]
2. Save the source, highlight, explanation and optional outcome in a new Markdown file. Write a temporary file first, then rename it. Add wikilinks to existing related Glance notes when matches exist.[^vault]
3. Compare the new passage with the Highlight section of eligible Glance notes. Lowercase and filter tokens, divide the size of the intersection by the size of the union, and retain scores of at least 0.12. Return up to three titles and outcomes with note identifiers.[^vault]

## Consequences

The links are usable in Obsidian without a graph service. Lexical matching can miss paraphrases and can surface passages sharing common terms. Results appear locally beside the explanation. The [inference request](inference.md) does not automatically include retrieved vault text.[^vault][^ui][^provider]

A semantic topic graph, automatic question classification and answers grounded in retrieved notes remain proposals. Adding them would change the [data boundary](../requirements/privacy.md) if note contents were sent to a model.[^graph][^vault][^provider]

[^graph]: Knowledge graph proposal.
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^vault]: [Vault storage and related notes](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
