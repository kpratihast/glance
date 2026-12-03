chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({
    id: "glance",
    title: "Explain with Glance",
    contexts: ["selection"],
    documentUrlPatterns: ["http://*/*", "https://*/*"],
  });
});
chrome.contextMenus.onClicked.addListener(async (info) => {
  if (info.menuItemId !== "glance" || !info.selectionText) return;
  const { pairing } = await chrome.storage.local.get("pairing");
  if (!pairing) {
    await chrome.runtime.openOptionsPage();
    return;
  }
  try {
    const bytes = Uint8Array.from(
      pairing.replaceAll("-", "").match(/../g) || [],
      (s) => parseInt(s, 16),
    );
    const key = await crypto.subtle.importKey("raw", bytes, "AES-GCM", false, [
      "encrypt",
    ]);
    const nonce = crypto.getRandomValues(new Uint8Array(12));
    const content = JSON.stringify({
      text: Array.from(info.selectionText.trim()).slice(0, 2000).join(""),
      host: new URL(info.pageUrl).hostname,
      browser: navigator.userAgent.includes("Edg/")
        ? "Microsoft Edge"
        : "Google Chrome",
    });
    const ciphertext = await crypto.subtle.encrypt(
      { name: "AES-GCM", iv: nonce },
      key,
      new TextEncoder().encode(content),
    );
    const hex = (bytes) =>
      Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
    const response = await fetch("http://127.0.0.1:47831/highlight", {
      method: "POST",
      redirect: "error",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        nonce: hex(nonce),
        ciphertext: hex(new Uint8Array(ciphertext)),
      }),
    });
    if (!response.ok)
      throw new Error(
        response.status === 403
          ? "This browser is off in your Glance app rules."
          : "Check the pairing code in Glance Settings.",
      );
    await chrome.storage.local.remove("error");
    await chrome.action.setBadgeText({ text: "" });
  } catch (e) {
    await chrome.storage.local.set({
      error:
        e.message === "Failed to fetch"
          ? "Open Glance Desktop and enable Browser highlights."
          : e.message,
    });
    await chrome.action.setBadgeText({ text: "!" });
  }
});
