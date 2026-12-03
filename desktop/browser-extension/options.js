const code = document.querySelector("input"),
  statusLine = document.querySelector("p");
chrome.storage.local.get(["pairing", "error"]).then(({ pairing, error }) => {
  code.value = pairing || "";
  statusLine.textContent =
    error || "Find the code under Browser highlights in Glance Settings.";
});
document.querySelector("form").onsubmit = async (event) => {
  event.preventDefault();
  await chrome.storage.local.set({ pairing: code.value.trim() });
  await chrome.storage.local.remove("error");
  await chrome.action.setBadgeText({ text: "" });
  statusLine.textContent =
    "Code saved. Select text on a page and choose Explain with Glance.";
};
