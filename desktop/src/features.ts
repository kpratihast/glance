export type Mode = "automatic" | "shortcut" | "off";
export type Features = {
  perApp: boolean;
  defaultMode: Mode;
  rules: Record<string, Mode>;
  actions: boolean;
  compare: boolean;
  recall: boolean;
  vault: string;
  browser: boolean;
  pairing: string;
};
export type Highlight = { app: string; text: string };
export type RelatedNote = { id: string; title: string; outcome: string };
export const featureDefaults: Features = {
  perApp: false,
  defaultMode: "automatic",
  rules: {},
  actions: false,
  compare: false,
  recall: false,
  vault: "",
  browser: false,
  pairing: "",
};
const field = (id: string) => document.getElementById(id) as HTMLInputElement;
const featureNames = [
  "perApp",
  "actions",
  "compare",
  "recall",
  "browser",
] as const;
const modes = [
  ["automatic", "Automatic"],
  ["shortcut", "Shortcut only"],
  ["off", "Off"],
] as const;

export function loadFeatures(): Features {
  try {
    return {
      ...featureDefaults,
      ...JSON.parse(localStorage.getItem("features") || "{}"),
    };
  } catch {
    return { ...featureDefaults };
  }
}

export function nextAction(
  text: string,
  app: string,
): { label: string; question: string } {
  if (
    /\b(error|exception|failed|timeout|panic|eaddrinuse|traceback)\b/i.test(
      text,
    )
  ) {
    return {
      label: "What should I check first?",
      question:
        "What should I check first to diagnose this error? Give one concrete check and what its result would tell me.",
    };
  }
  if (
    /outlook|teams|mail|slack/i.test(app) ||
    /\b(please|deadline|due|send me|by friday|follow up)\b/i.test(text)
  ) {
    return {
      label: "What do I owe them?",
      question:
        "Identify the requested action, owner and deadline in this highlight. Say when the text leaves any of these unspecified.",
    };
  }
  if (/\b(must|shall|required|requires|at least)\b/i.test(text)) {
    return {
      label: "How would I verify this?",
      question:
        "Turn this requirement into a concrete acceptance check. Mention any missing criterion.",
    };
  }
  return {
    label: "Give me an example",
    question:
      "Give one concrete example that makes this highlight easier to understand.",
  };
}

function addRule(name = "", mode: Mode = "automatic") {
  const row = document.createElement("div");
  row.className = "rule row";
  const app = document.createElement("input");
  app.value = name;
  app.placeholder = "App name";
  app.setAttribute("aria-label", "App name");
  app.setAttribute("list", "appNames");
  app.maxLength = 150;
  const select = document.createElement("select");
  select.setAttribute("aria-label", "Highlight mode");
  for (const [value, label] of modes) select.add(new Option(label, value));
  select.value = mode;
  const remove = document.createElement("button");
  remove.type = "button";
  remove.textContent = "×";
  remove.setAttribute("aria-label", "Remove app rule");
  remove.onclick = () => row.remove();
  row.append(app, select, remove);
  field("rules").append(row);
}
function details() {
  for (const name of ["perApp", "recall", "browser"])
    field(name + "Options").hidden = !field(name).checked;
}
export function editFeatures(config: Features, source: string) {
  for (const name of featureNames) {
    field(name).checked = config[name];
    field(name).onchange = details;
  }
  field("defaultMode").value = config.defaultMode;
  field("vault").value = config.vault;
  field("pairing").value = config.pairing || crypto.randomUUID();
  field("rules").replaceChildren();
  for (const [name, mode] of Object.entries(config.rules)) addRule(name, mode);
  field("addRule").onclick = () => addRule(source.split(" · ")[0]);
  const names = [
    "Microsoft Teams",
    "Microsoft Outlook",
    "ChatGPT",
    "Google Chrome",
    "Microsoft Edge",
    "TextEdit",
    "Safari",
    "Terminal",
    "Code",
  ];
  if (source) names.unshift(source.split(" · ")[0]);
  field("appNames").replaceChildren(
    ...Array.from(new Set(names), (name) => new Option(name)),
  );
  details();
}
export function readFeatures(): Features {
  const rules: Record<string, Mode> = Object.create(null);
  const names = new Set<string>();
  for (const row of document.querySelectorAll<HTMLElement>("#rules .rule")) {
    const name = row.querySelector("input")!.value.trim();
    if (!name) continue;
    if (names.has(name.toLowerCase()))
      throw new Error("Give each app a single rule.");
    names.add(name.toLowerCase());
    rules[name] = row.querySelector("select")!.value as Mode;
  }
  return {
    perApp: field("perApp").checked,
    defaultMode: field("defaultMode").value as Mode,
    rules,
    actions: field("actions").checked,
    compare: field("compare").checked,
    recall: field("recall").checked,
    vault: field("vault").value.trim(),
    browser: field("browser").checked,
    pairing: field("browser").checked ? field("pairing").value : "",
  };
}
