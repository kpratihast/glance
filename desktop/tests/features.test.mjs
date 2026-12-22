import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { JSDOM } from "jsdom";
import { build } from "vite";

const html = await readFile("index.html", "utf8");
const modules = {
  "@tauri-apps/api/core":
    "export const invoke = (...args) => window.host.invoke(...args); export class Channel {}",
  "@tauri-apps/api/window":
    "export const getCurrentWindow = () => window.host;",
};
const result = await build({
  configFile: false,
  logLevel: "silent",
  plugins: [
    {
      name: "mock-native-host",
      enforce: "pre",
      resolveId(id) {
        if (id in modules) return "\0" + id;
      },
      load(id) {
        return modules[id.slice(1)];
      },
    },
  ],
  build: {
    write: false,
    minify: false,
    lib: { entry: "src/main.ts", name: "GlanceTest", formats: ["iife"] },
  },
});
const code = result[0].output.find((asset) => asset.type === "chunk").code;
const flush = () => new Promise((resolve) => setImmediate(resolve));

async function fixture(t, stored, platform = {}) {
  const dom = new JSDOM(html, {
    url: "http://localhost",
    runScripts: "outside-only",
  });
  t.after(() => dom.window.close());
  const w = dom.window,
    calls = [],
    handlers = new Map(),
    notes = [];
  const timers = new Map();
  w.setInterval = (fn, ms) => {
    timers.set(ms, fn);
    return ms;
  };
  const tick = async (ms) => {
    timers.get(ms)();
    await flush();
  };
  if (stored) w.localStorage.setItem("features", JSON.stringify(stored));
  w.host = {
    listen(name, callback) {
      handlers.set(name, callback);
    },
    async invoke(command, args) {
      calls.push({ command, args });
      switch (command) {
        case "set_features":
        case "stop":
          return;
        case "platform":
          return { os: "macos", shortcut: true, ...platform };
        case "check_access":
          return w.granted ?? true;
        case "request_access":
          return;
        case "selection_text":
          if (!w.granted) throw "macOS denied access";
          return { app: "TextEdit", text: "Synthetic highlight" };
        case "configure":
          return args.baseUrl;
        case "generate":
          args.output.onmessage("partial ");
          return "Synthetic explanation";
        case "save_note":
          notes.push(args.entry);
          return "test-note";
        case "related_notes":
          return notes.map((n) => ({
            id: "test-note",
            title: n.highlight,
            outcome: n.outcome,
          }));
        case "open_note":
          return;
        default:
          throw new Error("Unexpected command " + command);
      }
    },
  };
  w.eval(code);
  await flush();
  const el = (id) => w.document.getElementById(id);
  const last = (cmd) => calls.filter((c) => c.command === cmd).at(-1)?.args;
  const receive = async (name, item) => {
    handlers.get(name)({ payload: item });
    await flush();
  };
  const select = async (app, text) =>
    receive("ask-selection", { Ok: { app, text } });
  const settings = async (fn) => {
    el("settingsButton").click();
    fn(el);
    el("settingsForm").requestSubmit();
    await flush();
    assert.equal(el("settingsError").textContent, "");
  };
  return { w, el, last, select, settings, receive, calls, notes, tick };
}

test("denial waits without capturing, then a grant resumes automatic highlights", async (t) => {
  const { w, el, tick, calls } = await fixture(t);
  w.document.hasFocus = () => true;
  w.granted = false;
  el("observe").click();
  assert.equal(el("status").textContent, "Checking access…");
  await flush();
  assert.equal(el("observe").checked, true);
  assert.equal(el("status").textContent, "Waiting for permission");
  w.document.hasFocus = () => false;
  await tick(400);
  await tick(2000);
  assert.ok(!calls.some((c) => ["selection_text", "request_access"].includes(c.command)));
  w.granted = true;
  await tick(2000);
  await tick(400);
  assert.equal(el("status").textContent, "Watching highlights");
  assert.equal(el("insight").textContent, "Synthetic explanation");
  w.granted = false;
  await tick(400);
  assert.equal(el("status").textContent, "Waiting for permission");
  assert.equal(el("observe").checked, true);
  el("observe").click();
  const count = calls.length;
  await tick(2000);
  assert.equal(calls.length, count);
  assert.equal(el("status").textContent, "Paused");
});

test("Settings checks access without enabling observation or prompting", async (t) => {
  const { w, el, calls } = await fixture(t);
  w.granted = false;
  el("settingsButton").click();
  await flush();
  assert.match(el("permissionStatus").textContent, /Device Control and Data Access/);
  assert.equal(el("access").hidden, false);
  w.granted = true;
  el("checkAccess").click();
  await flush();
  assert.match(el("permissionStatus").textContent, /Access granted/);
  assert.equal(el("access").hidden, true);
  assert.equal(el("observe").checked, false);
  assert.ok(!calls.some((c) => ["selection_text", "request_access"].includes(c.command)));
});

test("a late grant cannot restart a cancelled session", async (t) => {
  const { w, el, tick } = await fixture(t);
  let resolve;
  w.host.invoke = () => new Promise((done) => { resolve = done; });
  el("observe").click();
  el("observe").click();
  resolve(true);
  await flush();
  await tick(2000);
  assert.equal(el("observe").checked, false);
  assert.equal(el("status").textContent, "Paused");
});

test("a temporary launch advises moving before requesting access", async (t) => {
  const { el, w } = await fixture(t, undefined, { temporaryLaunch: true });
  w.granted = false;
  assert.equal(el("installWarning").hidden, false);
  el("observe").click();
  await flush();
  el("reviewAccess").click();
  await flush();
  assert.match(el("permissionStatus").textContent, /Downloads to Applications/);
  assert.equal(el("access").hidden, true);
});

test("macOS permission controls stay hidden on Windows and Linux", async (t) => {
  for (const os of ["windows", "linux"]) {
    const { el, calls } = await fixture(t, undefined, { os });
    el("settingsButton").click();
    await flush();
    assert.equal(el("macPermissions").hidden, true);
    assert.equal(el("installWarning").hidden, true);
    assert.equal(el("observeLabel").hidden, os === "linux");
    assert.ok(!calls.some((c) => c.command === "check_access"));
  }
});

test("switches start off, Save persists them independently and Cancel discards edits", async (t) => {
  const { el, last, select, settings, w } = await fixture(t);
  const names = ["perApp", "actions", "compare", "recall", "browser"];
  for (const name of names)
    assert.equal(last("set_features").config[name], false);
  await select("TextEdit", "Error: test fixture");
  for (const id of ["nextAction", "pin", "vaultPanel"])
    assert.ok(el(id).hidden);
  await settings((el) => el("actions").click());
  assert.equal(el("nextAction").hidden, false);
  assert.ok(el("pin").hidden);
  el("nextAction").click();
  await flush();
  assert.match(last("generate").prompt.followUp.question, /diagnose/);
  el("settingsButton").click();
  el("actions").click();
  el("cancelSettings").click();
  assert.equal(el("nextAction").hidden, false);
  const next = await fixture(t, JSON.parse(w.localStorage.getItem("features")));
  assert.ok(next.last("set_features").config.actions);
  await settings((el) => el("actions").click());
  assert.ok(el("nextAction").hidden);
});

test("pin compares two passages across apps and is discarded on disable", async (t) => {
  const { el, last, select, settings } = await fixture(t);
  await settings((el) => el("compare").click());
  await select("Safari", "Retries must stop after 30 seconds.");
  el("pin").click();
  await select("Code", "The client retries for 45 seconds.");
  assert.equal(el("pinOrigin").textContent, "Safari");
  el("compareNow").click();
  await flush();
  assert.equal(
    last("generate").prompt.compareTo,
    "Retries must stop after 30 seconds.",
  );
  assert.equal(
    last("generate").prompt.source,
    "The client retries for 45 seconds.",
  );
  assert.equal(el("comparison").textContent, "Synthetic explanation");
  await settings((el) => el("compare").click());
  assert.ok(el("pinnedPanel").hidden);
  assert.equal(el("pinText").textContent, "");
});

test("outcomes are saved deliberately, recalled on later highlights and cleared on disable", async (t) => {
  const { el, last, select, settings, notes, calls } = await fixture(t);
  await settings((el) => {
    el("recall").click();
    el("vault").value = "/test/vault";
  });
  await select("TextEdit", "Error port 3000");
  assert.equal(notes.length, 0);
  el("outcome").value = "Restarted the test server";
  el("saveNote").click();
  await flush();
  assert.equal(notes[0].source, "TextEdit");
  await select("Terminal", "Error port 3001");
  assert.match(el("related").textContent, /Restarted the test server/);
  el("related").querySelector("button").click();
  assert.equal(last("open_note").id, "test-note");
  await settings((el) => el("recall").click());
  const count = calls.filter((c) => c.command === "related_notes").length;
  await select("Mail", "a new request");
  assert.ok(el("vaultPanel").hidden);
  assert.equal(el("related").textContent, "");
  assert.equal(
    calls.filter((c) => c.command === "related_notes").length,
    count,
  );
});

test("browser deliveries respect the independent browser switch and app rules", async (t) => {
  const { el, last, settings, receive, calls } = await fixture(t);
  const deliver = async () =>
    receive("browser-highlight", {
      app: "Google Chrome · teams.microsoft.com",
      text: "Please send the report.",
    });
  const requests = () => calls.filter((c) => c.command === "generate").length;
  await deliver();
  assert.equal(requests(), 0);
  await settings((el) => {
    el("browser").click();
    el("perApp").click();
    el("addRule").click();
    el("rules").querySelector("input").value = "Google Chrome";
    el("rules").querySelector("select").value = "off";
  });
  await deliver();
  assert.equal(requests(), 0);
  assert.ok(last("set_features").config.pairing);
  await settings((el) => {
    el("rules").querySelector("select").value = "shortcut";
  });
  await deliver();
  assert.equal(requests(), 1);
  await settings((el) => el("browser").click());
  await deliver();
  assert.equal(requests(), 1);
  assert.equal(last("set_features").config.pairing, "");
});

test("follow-ups stream into the main reader and survive closing and reopening the composer", async (t) => {
  const { w, el, select } = await fixture(t);
  await select("TextEdit", "A highlighted passage");
  assert.ok(el("reading").contains(el("thread")));
  assert.ok(!el("composer").contains(el("thread")));
  el("chatToggle").click();
  assert.equal(el("chatToggle").getAttribute("aria-expanded"), "true");
  assert.equal(w.document.activeElement, el("question"));
  let finish, output;
  w.host.invoke = async (command, args) => {
    assert.equal(command, "generate");
    output = args.output;
    output.onmessage("First ");
    return new Promise((resolve) => {
      finish = resolve;
    });
  };
  el("question").value = "What does that mean?";
  el("question").dispatchEvent(new w.Event("input"));
  el("ask").requestSubmit();
  assert.match(el("thread").textContent, /What does that mean\?First /);
  el("question").dispatchEvent(
    new w.KeyboardEvent("keydown", { key: "Escape", bubbles: true }),
  );
  assert.equal(el("chatToggle").getAttribute("aria-expanded"), "false");
  assert.equal(w.document.activeElement, el("chatToggle"));
  assert.ok(el("composer").inert);
  output.onmessage("part.");
  assert.match(el("thread").textContent, /First part\./);
  finish("First part.");
  await flush();
  el("chatToggle").click();
  assert.ok(!el("composer").inert);
  assert.equal(el("insight").textContent, "Synthetic explanation");
  assert.equal(
    el("thread").querySelector(".chat-answer").textContent,
    "First part.",
  );
  el("clear").click();
  assert.equal(el("thread").childElementCount, 0);
  assert.ok(el("chat").hidden);
});

test("appearance preview, cancellation and saved palettes retain contrast across desktop backdrops", async (t) => {
  const { w, el } = await fixture(t);
  const root = w.document.documentElement;
  const rgb = (name) =>
    root.style
      .getPropertyValue("--" + name)
      .trim()
      .split(/\s+/)
      .map(Number);
  const mix = (a, b, alpha) =>
    a.map((x, i) => Math.round(x * (1 - alpha) + b[i] * alpha));
  const lum = (rgb) =>
    rgb
      .map((v) => v / 255)
      .map((v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4))
      .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0);
  const ratio = (a, b) =>
    (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05);
  el("settingsButton").click();
  for (const hex of [
    "#ffffff",
    "#000000",
    "#777777",
    "#206597",
    "#39ef70",
    "#ff215e",
    "#997700",
  ]) {
    for (const alpha of [10, 50, 81, 100]) {
      el("color").value = hex;
      el("opacity").value = alpha;
      el("opacity").dispatchEvent(new w.Event("input"));
      if (hex === "#ffffff") assert.equal(root.dataset.theme, "light");
      if (hex === "#000000") assert.equal(root.dataset.theme, "dark");
      const guard = Number(root.style.getPropertyValue("--guard"));
      for (const desktop of [
        [0, 0, 0],
        [255, 255, 255],
      ]) {
        const surface = mix(
          mix(desktop, rgb("surface"), alpha / 100),
          rgb("backing"),
          guard,
        );
        for (const name of ["ink", "muted", "accent", "error"])
          assert.ok(
            ratio(rgb(name), surface) >= 4.5,
            hex + " " + alpha + " " + name,
          );
      }
      assert.ok(ratio(rgb("accent"), rgb("on-accent")) >= 4.5);
    }
  }
  el("cancelSettings").click();
  assert.deepEqual(rgb("surface"), [19, 32, 43]);
  el("settingsButton").click();
  el("color").value = "#ffffff";
  el("settingsForm").requestSubmit();
  await flush();
  assert.equal(root.dataset.theme, "light");
  assert.equal(
    JSON.parse(w.localStorage.getItem("preferences")).color,
    "#ffffff",
  );
});

test("a browser explanation survives live polling of the same Chrome selection", async (t) => {
  const { w, calls, receive, tick, el } = await fixture(
    t,
    { browser: true },
    { os: "windows" },
  );
  const invoke = w.host.invoke;
  const text = "Checkout completion rose to 66%.";
  let selection = { app: "Google Chrome", text };
  w.host.invoke = async (cmd, args) =>
    cmd === "selection_text" ? selection : invoke(cmd, args);
  w.document.hasFocus = () => false;
  el("observe").click();
  await flush();
  await receive("browser-highlight", {
    app: "Google Chrome · fieldnotes.example",
    text,
  });
  await tick(400);
  await tick(400);
  const count = () => calls.filter((c) => c.command === "generate").length;
  assert.equal(count(), 1);
  selection = null;
  await tick(400);
  selection = { app: "Google Chrome", text };
  await tick(400);
  await tick(400);
  assert.equal(count(), 2);
});

test("late capture errors cannot disable a restarted live session", async (t) => {
  const { w, el, tick } = await fixture(t);
  const invoke = w.host.invoke;
  const pending = Promise.withResolvers();
  w.host.invoke = (cmd, args) =>
    cmd === "selection_text" ? pending.promise : invoke(cmd, args);
  w.document.hasFocus = () => false;
  el("observe").click();
  await flush();
  el("observe").click();
  el("observe").click();
  await flush();
  w.host.invoke = invoke;
  w.granted = true;
  pending.reject("Old read failed");
  await flush();
  assert.equal(el("observe").checked, true);
  await tick(400);
  await tick(400);
  assert.equal(el("insight").textContent, "Synthetic explanation");
});

test("Linux keeps browser instructions after enabling, clearing and disabling", async (t) => {
  const { settings, receive, el } = await fixture(t, undefined, {
    os: "linux",
  });
  await settings((el) => el("browser").click());
  assert.equal(el("status").textContent, "Ready");
  await receive("browser-highlight", {
    app: "Microsoft Edge · example.org",
    text: "Some text",
  });
  el("clear").click();
  assert.match(el("hint").textContent, /Explain with Glance/);
  await settings((el) => el("browser").click());
  assert.equal(el("status").textContent, "Unavailable");
  assert.match(el("hint").textContent, /Browser highlights/);
});

test("provider save uses the endpoint entered at submission even if fields change", async (t) => {
  const { el, last } = await fixture(t);
  el("settingsButton").click();
  el("baseUrl").value = "https://first.example/v1";
  el("key").value = "dummy";
  el("settingsForm").requestSubmit();
  el("baseUrl").value = "https://second.example/v1";
  await flush();
  assert.equal(last("configure").baseUrl, "https://first.example/v1");
});

test("detail refresh, new highlights and Stop reject late streaming results", async (t) => {
  const { w, el, select } = await fixture(t);
  const invoke = w.host.invoke;
  const requests = [];
  w.host.invoke = (cmd, args) => {
    if (cmd !== "generate") return invoke(cmd, args);
    const pending = Promise.withResolvers();
    requests.push({ ...args, ...pending });
    return pending.promise;
  };
  await select("TextEdit", "First passage");
  requests[0].output.onmessage("Direct");
  w.document.querySelector('[data-detail="medium"]').click();
  assert.equal(requests[1].prompt.source, "First passage");
  assert.equal(requests[1].prompt.detail, "medium");
  requests[1].output.onmessage("Medium");
  requests[0].resolve("Old answer");
  await flush();
  assert.equal(el("insight").textContent, "Medium");
  await select("TextEdit", "Second passage");
  requests[2].output.onmessage("Second answer");
  requests[1].output.onmessage("stale");
  requests[1].resolve("First answer");
  await flush();
  el("stop").click();
  requests[2].output.onmessage("more");
  requests[2].resolve("Discarded");
  await flush();
  assert.equal(el("insight").textContent, "Second answer");
  assert.equal(el("status").textContent, "Stopped");
});

test("browser selections queued in Settings never cross a provider switch", async (t) => {
  const { el, receive, calls } = await fixture(t, { browser: true });
  el("settingsButton").click();
  await receive("browser-highlight", {
    app: "Google Chrome · example.org",
    text: "Local only",
  });
  el("baseUrl").value = "https://other.example/v1";
  el("settingsForm").requestSubmit();
  await flush();
  assert.equal(el("settings").hidden, true);
  assert.ok(!calls.some((c) => c.command === "generate"));
});

test("detail changes preserve only six recent turns and a new selection resets the chat", async (t) => {
  const { w, el, select, last } = await fixture(t);
  await select("TextEdit", "First passage");
  el("chatToggle").click();
  for (let i = 1; i <= 8; i++) {
    if (i === 8) w.document.querySelector('[data-detail="high"]').click();
    await flush();
    el("question").value = "Question " + i;
    el("question").dispatchEvent(new w.Event("input"));
    el("send").click();
    await flush();
  }
  const { detail, followUp } = last("generate").prompt;
  assert.equal(detail, "high");
  assert.deepEqual(
    Array.from(followUp.history, (turn) => turn.question),
    [2, 3, 4, 5, 6, 7].map((i) => "Question " + i),
  );
  el("question").value = "Unsent";
  await select("Preview", "Second passage");
  assert.equal(el("question").value, "");
  assert.equal(el("thread").textContent, "");
  assert.equal(last("generate").prompt.followUp, undefined);
});

test("failed provider setup restores previous features and allows retry", async (t) => {
  const { w, el, last } = await fixture(t);
  const invoke = w.host.invoke;
  w.host.invoke = (cmd, args) =>
    cmd === "configure" ? Promise.reject("Save failed") : invoke(cmd, args);
  el("settingsButton").click();
  el("compare").click();
  el("settingsForm").requestSubmit();
  await flush();
  assert.equal(last("set_features").config.compare, false);
  assert.equal(el("settingsError").textContent, "Save failed");
  assert.equal(el("settingsForm").inert, false);
  assert.equal(el("settingsButton").disabled, false);
  w.host.invoke = invoke;
  el("settingsForm").requestSubmit();
  await flush();
  assert.equal(last("set_features").config.compare, true);
  assert.equal(el("settings").hidden, true);
});
