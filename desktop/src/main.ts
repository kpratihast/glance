import { Channel, invoke } from "@tauri-apps/api/core";
import { getCurrentWindow } from "@tauri-apps/api/window";
import "./style.css";
import { applyAppearance } from "./theme";
import {
  loadFeatures,
  readFeatures,
  editFeatures,
  nextAction,
  type Highlight,
  type RelatedNote,
} from "./features";

const el = <T extends HTMLElement = HTMLElement>(id: string) =>
  document.getElementById(id) as T;
const input = (id: string) => el<HTMLInputElement>(id);
const win = getCurrentWindow();
const defaults = {
  baseUrl: "http://127.0.0.1:8000/v1",
  model: "default_model",
  keyed: [] as string[],
  detail: "direct",
  color: "#13202b",
  opacity: 94,
};
function preferences() {
  try {
    return {
      ...defaults,
      ...JSON.parse(localStorage.getItem("preferences") ?? "{}"),
    } as typeof defaults;
  } catch {
    return { ...defaults };
  }
}
let prefs = preferences();
const save = () => localStorage.setItem("preferences", JSON.stringify(prefs));
const status = (s: string) => {
  el("status").textContent = s;
};
type Turn = { question: string; answer: string };
type FollowUp = { explanation: string; history: Turn[]; question: string };
let features = loadFeatures();
let featuresReady = false;
let origin = "";
let pin: Highlight | null = null;
let noteVersion = 0;
let saved = false;
let saving = false;
let pendingBrowser: Highlight | null = null;
let highlight = "";
let explanation = "";
let history: Turn[] = [];
let active: string | null = null;
let compareActive = false;
let pendingReply: HTMLElement | null = null;

let candidate = "",
  consumed = "",
  observing = false,
  sampling = false,
  epoch = 0;
let mac = false;
let browserOnly = false;
let waiting = false;
let checking = false;
let accessVersion = 0;

function readyStatus() {
  if (browserOnly) return features.browser ? "Ready" : "Unavailable";
  if (waiting) return "Waiting for permission";
  return observing ? "Watching highlights" : "Paused";
}

function updateHint() {
  el("waitingNotice").hidden = !waiting;
  el("hint").hidden = waiting || !el("result").hidden;
  if (browserOnly) {
    el("hint").textContent = features.browser
      ? "In Chrome or Edge, right-click selected text and choose Explain with Glance."
      : "Enable Browser highlights in Settings and pair Chrome or Edge.";
    return;
  }
  el("hint").textContent = observing
    ? "Select text in another app to see an insight here."
    : "Turn on Live highlights, then select text in another app.";
}

function appearance(color: string, opacity: number) {
  applyAppearance(color, opacity);
  el("opacityValue").textContent = opacity + "%";
}
function setChatOpen(open: boolean, focusInput = false) {
  const toggle = el("chatToggle");
  const composer = el("composer");
  if (!open && composer.contains(document.activeElement))
    toggle.focus({ preventScroll: true });
  toggle.setAttribute("aria-expanded", String(open));
  composer.inert = !open;
  if (open && focusInput) input("question").focus({ preventScroll: true });
}
el("chatToggle").onclick = () =>
  setChatOpen(el("chatToggle").getAttribute("aria-expanded") !== "true", true);
el("composer").onkeydown = (event) => {
  if (event.key === "Escape") {
    event.preventDefault();
    setChatOpen(false);
  }
};

function controls() {
  el("card").classList.toggle("generating", !!active);
  const action = el<HTMLButtonElement>("nextAction");
  action.hidden = !features.actions || !highlight;
  action.disabled = !!active || !explanation;
  if (!action.hidden) action.textContent = nextAction(highlight, origin).label;
  const samePin = pin?.text === highlight && pin.app === origin;
  el("pin").hidden = !features.compare || !highlight || !!pin;
  el("pinnedPanel").hidden = !features.compare || !pin;
  el("compareNow").hidden = !features.compare || !pin || samePin || !highlight;
  el<HTMLButtonElement>("compareNow").disabled = !!active;
  el("vaultPanel").hidden = !features.recall || !highlight;
  el<HTMLButtonElement>("saveNote").disabled = !explanation || saving || saved;
  el("chat").hidden = !highlight;
  el<HTMLButtonElement>("send").disabled =
    !!active || !explanation || !input("question").value.trim();
  el("stop").hidden = !active;
  el("clear").hidden = !!active || el("result").hidden;
  for (const b of document.querySelectorAll<HTMLButtonElement>("[data-detail]"))
    b.setAttribute("aria-pressed", String(b.dataset.detail === prefs.detail));
}
function interrupt() {
  const id = active;
  compareActive = false;
  active = null;
  if (pendingReply) {
    pendingReply.textContent += pendingReply.textContent
      ? " · Stopped"
      : "Stopped";
    pendingReply = null;
  }
  if (id) void invoke("stop", { id }).catch(() => {});
  controls();
}
function reset() {
  interrupt();
  epoch++;
  highlight = "";
  origin = "";
  noteVersion++;
  saved = saving = false;
  el("comparison").textContent = "";
  el("vaultStatus").textContent = "";
  el("related").replaceChildren();
  el<HTMLDetailsElement>("saveDetails").open = false;
  input("outcome").value = "";
  explanation = "";
  history = [];
  el("thread").replaceChildren();
  input("question").value = "";
  setChatOpen(false);
  el("reading").scrollTop = 0;
  el("insight").textContent = "";
  el("excerpt").textContent = "";
  el("result").hidden = true;
  updateHint();
  controls();
  status(readyStatus());
}

async function request(
  target: HTMLElement,
  onComplete: (result: string) => void,
  followUp?: FollowUp,
  compareTo?: string,
) {
  const id = crypto.randomUUID();
  active = id;
  compareActive = !!compareTo;
  controls();
  status(compareTo ? "Comparing…" : followUp ? "Answering…" : "Generating…");
  const updateText = (content: string, append: boolean) => {
    const reading = el("reading");
    const atBottom =
      followUp &&
      reading.scrollHeight - reading.scrollTop - reading.clientHeight <= 12;
    if (append) target.append(document.createTextNode(content));
    else target.textContent = content;
    if (atBottom) reading.scrollTop = reading.scrollHeight;
  };
  const output = new Channel<string>();
  output.onmessage = (delta) => {
    if (active === id) updateText(delta, true);
  };
  try {
    const result = await invoke<string>("generate", {
      id,
      output,
      provider: {
        baseUrl: prefs.baseUrl,
        model: prefs.model,
        useKey: prefs.keyed.includes(prefs.baseUrl),
      },
      prompt: { source: highlight, detail: prefs.detail, followUp, compareTo },
    });
    if (active !== id) return;
    if (target.textContent !== result) updateText(result, false);
    onComplete(result);
    status(observing ? readyStatus() : "Ready");
  } catch (e) {
    if (active === id) {
      const partial = !!target.textContent;
      if (followUp)
        target.textContent += partial ? " · Incomplete" : "Reply unavailable";
      status((partial ? "Incomplete · " : "") + String(e));
    }
  } finally {
    if (active === id) {
      active = null;
      compareActive = false;
      pendingReply = null;
      controls();
    }
  }
}

function refreshExplanation() {
  if (!highlight) return;
  interrupt();
  epoch++;
  explanation = "";
  const target = el("insight");
  el("reading").scrollTop = 0;
  target.textContent = "";
  void request(target, (result) => {
    explanation = result;
  });
}

function showHighlight(item: Highlight) {
  const source = Array.from(item.text.trim()).slice(0, 2000).join("");
  if (!source) return;
  reset();
  highlight = source;
  origin = item.app;
  el("hint").hidden = true;
  el("result").hidden = false;
  el("excerpt").textContent = source;
  refreshExplanation();
  void recallNotes();
}

input("question").oninput = controls;
el("ask").onsubmit = (event) => {
  event.preventDefault();
  const question = input("question").value.trim();
  ask(question);
};

function ask(question: string) {
  if (!question || !explanation || active) return;
  const prompt = document.createElement("p");
  prompt.className = "chat-question";
  prompt.textContent = question;
  const reply = document.createElement("p");
  reply.className = "chat-answer";
  const thread = el("thread");
  thread.append(prompt, reply);
  el("reading").scrollTop = el("reading").scrollHeight;
  pendingReply = reply;
  void request(
    reply,
    (answer) => {
      history = [...history, { question, answer }].slice(-6);
      if (input("question").value.trim() === question)
        input("question").value = "";
    },
    { explanation, history, question },
  );
}

el("clear").onclick = () => {
  clearPin();
  reset();
};
el("nextAction").onclick = () => {
  if (!features.actions || !highlight || !explanation || active) return;
  ask(nextAction(highlight, origin).question);
};
function clearPin() {
  pin = null;
  el("pinText").textContent =
    el("pinOrigin").textContent =
    el("comparison").textContent =
      "";
}
el("pin").onclick = () => {
  if (!features.compare || !highlight) return;
  pin = { app: origin, text: highlight };
  el("pinText").textContent = highlight;
  el("pinOrigin").textContent = origin;
  controls();
};
el("unpin").onclick = () => {
  if (compareActive) {
    interrupt();
    status(readyStatus());
  }
  clearPin();
  controls();
};
el("compareNow").onclick = () => {
  if (!features.compare || !pin || !highlight || active) return;
  const target = el("comparison");
  target.textContent = "";
  void request(target, () => {}, undefined, pin.text);
};
async function recallNotes() {
  const version = ++noteVersion;
  el("related").replaceChildren();
  if (!features.recall || !highlight) return;
  try {
    const notes = await invoke<RelatedNote[]>("related_notes", { highlight });
    if (version !== noteVersion) return;
    const related = el("related");
    if (notes.length) {
      const title = document.createElement("strong");
      title.textContent = "Related saved notes";
      related.append(title);
    }
    for (const note of notes) {
      const link = document.createElement("button");
      link.textContent = note.title;
      link.title = "Open in Obsidian";
      link.onclick = () => {
        if (features.recall)
          void invoke("open_note", { id: note.id }).catch((e) =>
            status(String(e)),
          );
      };
      related.append(link);
      if (note.outcome) {
        const outcome = document.createElement("p");
        outcome.textContent = note.outcome;
        related.append(outcome);
      }
    }
  } catch (e) {
    if (version === noteVersion) el("vaultStatus").textContent = String(e);
  }
}
el("saveNote").onclick = async () => {
  if (!features.recall || !highlight || !explanation || saving || saved) return;
  const version = noteVersion;
  saving = true;
  controls();
  try {
    await invoke("save_note", {
      entry: {
        source: origin,
        highlight,
        explanation,
        outcome: input("outcome").value.trim(),
      },
    });
    if (version !== noteVersion) return;
    saved = true;
    el("vaultStatus").textContent = "Saved to your vault.";
    el<HTMLDetailsElement>("saveDetails").open = false;
  } catch (e) {
    if (version === noteVersion) el("vaultStatus").textContent = String(e);
  } finally {
    if (version === noteVersion) {
      saving = false;
      controls();
    }
  }
};
el("extensionFolder").onclick = () => {
  void invoke("extension_folder").catch((e) => {
    el("settingsError").textContent = String(e);
  });
};
el("stop").onclick = () => {
  interrupt();
  status("Stopped");
};
el("hide").onclick = () => {
  cancelObservation();
  epoch++;
  interrupt();
  status(readyStatus());
  void win.hide();
};
el("resize").onpointerdown = (e) => {
  if (e.button === 0) void win.startResizeDragging("SouthEast");
};
for (const btn of document.querySelectorAll<HTMLButtonElement>("[data-detail]"))
  btn.onclick = () => {
    const detail = btn.dataset.detail!;
    if (detail === prefs.detail) return;
    prefs.detail = detail;
    save();
    controls();
    refreshExplanation();
  };

function settings(open: boolean) {
  epoch++;
  el("card").hidden = open;
  el("settings").hidden = !open;
  el("viewName").hidden = !open;
  el("settingsButton").setAttribute("aria-expanded", String(open));
  if (open) {
    if (active) {
      interrupt();
      status("Stopped");
    }
    if (mac) void checkAccess();
    editFeatures(features, origin);
    input("baseUrl").value = prefs.baseUrl;
    input("model").value = prefs.model;
    input("key").value = "";
    input("removeKey").checked = false;
    input("color").value = prefs.color;
    input("opacity").value = String(prefs.opacity);
    el("opacityValue").textContent = prefs.opacity + "%";
    el("settingsError").textContent = "";
  } else {
    input("key").value = "";
    appearance(prefs.color, prefs.opacity);
    if (pendingBrowser) {
      const item = pendingBrowser;
      pendingBrowser = null;
      if (features.browser) acceptManual(item);
    }
  }
}
el("settingsButton").onclick = () => settings(el("settings").hidden);
el("cancelSettings").onclick = () => settings(false);
for (const id of ["color", "opacity"])
  input(id).oninput = () =>
    appearance(input("color").value, +input("opacity").value);
el("settingsForm").onsubmit = async (e) => {
  e.preventDefault();
  const model = input("model").value.trim(),
    key = input("key").value.trim();
  const removeKey = input("removeKey").checked;
  if (!model || (key && removeKey)) {
    el("settingsError").textContent =
      "Enter a model and choose either replacing or removing the key.";
    return;
  }
  const submit = el<HTMLButtonElement>("saveSettings");
  if (submit.disabled) return;
  const endpoint = input("baseUrl").value;
  const color = input("color").value;
  const opacity = +input("opacity").value;
  submit.disabled = true;
  el("settingsForm").inert = true;
  el<HTMLButtonElement>("settingsButton").disabled = true;
  try {
    const next = readFeatures();
    await invoke("set_features", { config: next });
    let baseUrl: string;
    try {
      baseUrl = await invoke<string>("configure", {
        baseUrl: endpoint,
        key: key || null,
        removeKey,
      });
    } catch (error) {
      await invoke("set_features", { config: features });
      throw error;
    }
    const vaultChanged =
      features.recall !== next.recall || features.vault !== next.vault;
    const browserChanged = features.browser !== next.browser;
    features = next;
    if (browserOnly && browserChanged) {
      updateHint();
      status(readyStatus());
    }
    localStorage.setItem("features", JSON.stringify(features));
    if (!features.compare) clearPin();
    if (vaultChanged) {
      saved = saving = false;
      input("outcome").value = "";
      el("vaultStatus").textContent = "";
      el<HTMLDetailsElement>("saveDetails").open = false;
      void recallNotes();
    }
    controls();
    const keyed = new Set(prefs.keyed);
    if (key) keyed.add(baseUrl);
    else if (removeKey) keyed.delete(baseUrl);
    if (baseUrl !== prefs.baseUrl || model !== prefs.model) {
      // A queued passage was selected for the old provider.
      pendingBrowser = null;
      cancelObservation();
      clearPin();
      reset();
    }
    prefs = {
      ...prefs,
      baseUrl,
      model,
      keyed: [...keyed],
      color,
      opacity,
    };
    save();
    settings(false);
  } catch (err) {
    el("settingsError").textContent = String(err);
  } finally {
    submit.disabled = false;
    el("settingsForm").inert = false;
    el<HTMLButtonElement>("settingsButton").disabled = false;
  }
};
function cancelObservation() {
  accessVersion++;
  checking = false;
  el<HTMLButtonElement>("checkAccess").disabled = false;
  observing = waiting = false;
  input("observe").checked = false;
  updateHint();
}

function renderAccess(granted: boolean) {
  const warning = el("installWarning");
  const help = granted
    ? "Access granted for this copy of Glance Desktop."
    : "In System Settings → Privacy & Security, enable Glance Desktop under Device Control and Data Access or Accessibility. If already enabled, remove it and add the copy in Applications again.";
  el("permissionStatus").textContent = warning.hidden
    ? help
    : warning.textContent!.trim() + " " + help;
  el("access").hidden = granted || !warning.hidden;
}

// A permission check never reads a selection or starts a paused session.
async function checkAccess() {
  const version = ++accessVersion;
  checking = true;
  el<HTMLButtonElement>("checkAccess").disabled = true;
  try {
    const granted = await invoke<boolean>("check_access");
    if (version !== accessVersion) return;
    renderAccess(granted);
    if (!input("observe").checked) return;
    const wasWaiting = waiting;
    waiting = !granted;
    observing = granted;
    if (waiting || wasWaiting) {
      candidate = consumed = "";
      updateHint();
      if (!active) status(readyStatus());
      if (granted && !document.hasFocus() && el("settings").hidden) void poll();
    }
  } catch (error) {
    if (version !== accessVersion) return;
    el("permissionStatus").textContent = String(error);
    if (waiting) {
      cancelObservation();
      status("Permission check failed. Try again in Settings.");
    }
  } finally {
    if (version === accessVersion) {
      checking = false;
      el<HTMLButtonElement>("checkAccess").disabled = false;
    }
  }
}

el("reviewAccess").onclick = () => {
  settings(true);
  el("macPermissions").parentElement!.scrollTop = 0;
};
el("checkAccess").onclick = () => void checkAccess();
el("access").onclick = async () => {
  try {
    await invoke("request_access");
    await checkAccess();
  } catch (error) {
    el("permissionStatus").textContent = String(error);
  }
};
input("observe").onchange = () => {
  candidate = consumed = "";
  epoch++;
  if (!input("observe").checked) {
    cancelObservation();
    interrupt();
    status(readyStatus());
    return;
  }
  waiting = mac;
  observing = !mac;
  updateHint();
  status(mac ? "Checking access…" : readyStatus());
  if (mac) void checkAccess();
  else void poll();
};
async function poll() {
  if (!featuresReady || sampling || !observing || !el("settings").hidden)
    return;
  sampling = true;
  const check = epoch;
  try {
    const item = await invoke<Highlight | null>("selection_text");
    if (check !== epoch) return;
    if (document.hasFocus()) return;
    const selected = item?.text.trim() || "";
    if (!item || selected.length < 3) {
      candidate = "";
      consumed = "";
      return;
    }
    const key = JSON.stringify([item.app, selected]);
    if (key !== candidate) {
      candidate = key;
      return;
    }
    if (key !== consumed) {
      consumed = key;
      showHighlight(item);
    }
  } catch (e) {
    if (check !== epoch) return;
    // Distinguish revoked access from unrelated capture failures without
    // depending on the wording of native errors.
    const denied = mac && !(await invoke<boolean>("check_access").catch(() => true));
    if (check !== epoch) return;
    if (denied) {
      observing = false;
      waiting = true;
      renderAccess(false);
      updateHint();
      status(readyStatus());
    } else {
      cancelObservation();
      status(String(e));
    }
  } finally {
    sampling = false;
  }
}
function acceptManual(item: Highlight) {
  const app = item.app.split(" · ")[0];
  const rule = Object.entries(features.rules).find(
    ([name]) => name.toLowerCase() === app.toLowerCase(),
  );
  if (features.perApp && (rule?.[1] ?? features.defaultMode) === "off") return;
  // Native polling reports the app name without the extension's hostname.
  candidate = consumed = JSON.stringify([app, item.text.trim()]);
  showHighlight(item);
}
async function init() {
  appearance(prefs.color, prefs.opacity);
  controls();
  await win.listen<{ Ok?: Highlight | null; Err?: string }>(
    "ask-selection",
    ({ payload }) => {
      if (!featuresReady || !el("settings").hidden) return;
      if (payload.Ok?.text.trim()) acceptManual(payload.Ok);
      else
        status(
          payload.Err ??
            "Highlight some text in an app that shares its selection.",
        );
    },
  );
  await win.listen<Highlight>("browser-highlight", ({ payload }) => {
    if (!featuresReady || !features.browser) return;
    if (!el("settings").hidden) pendingBrowser = payload;
    else acceptManual(payload);
  });
  const desired = features;
  features = { ...desired, recall: false, browser: false };
  await invoke("set_features", { config: features });
  const issues: string[] = [];
  for (const option of ["recall", "browser"] as const) {
    if (!desired[option]) continue;
    const next = { ...features, [option]: true };
    try {
      await invoke("set_features", { config: next });
      features = next;
    } catch (error) {
      issues.push(String(error));
    }
  }
  if (issues.length) status(issues.join(" "));
  featuresReady = true;
  controls();
  const platform = await invoke<{
    os: string;
    shortcut: boolean;
    temporaryLaunch: boolean;
  }>("platform");
  mac = platform.os === "macos";
  el("macPermissions").hidden = !mac;
  el("installWarning").hidden = !mac || !platform.temporaryLaunch;
  if (mac) {
    window.setInterval(() => {
      if (waiting && !checking) void checkAccess();
    }, 2000);
  }
  input("observe").disabled = false;
  browserOnly = !["macos", "windows"].includes(platform.os);
  el("observeLabel").hidden = browserOnly;
  if (browserOnly) {
    if (!issues.length) status(readyStatus());
    updateHint();
    return;
  }
  if (platform.shortcut) {
    el("observeLabel").title =
      "For one highlight, press Ctrl + Alt + Shift + G in the source app.";
  }
  window.setInterval(() => {
    if (!document.hasFocus()) void poll();
  }, 400);
}
void init().catch((e) => status(String(e)));
