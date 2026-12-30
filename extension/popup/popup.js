"use strict";

const api = globalThis.browser ?? globalThis.chrome;
const $ = (id) => document.getElementById(id);
const msg = (key, ...subs) => api.i18n.getMessage(key, subs) || key;
const sites = { spotify: "Spotify", ytmusic: "YouTube Music", youtube: "YouTube", soundcloud: "SoundCloud", deezer: "Deezer", applemusic: "Apple Music", tidal: "Tidal" };

for (const el of document.querySelectorAll("[data-i18n]")) el.textContent = msg(el.dataset.i18n);
document.documentElement.lang = api.i18n.getUILanguage();

let port;
const rows = new Map();

function updateTabs(tabs) {
  const list = $("tabs");
  const ordered = tabs.sort((a, b) => Number(b.playing) - Number(a.playing));
  for (const [id, row] of rows) {
    if (tabs.some((t) => t.id === id)) continue;
    row.remove();
    rows.delete(id);
  }
  ordered.forEach(({ id, title, artist, site, playing }, index) => {
    if (!rows.has(id)) {
      const row = $("song").content.firstElementChild.cloneNode(true);
      row.querySelector("button").onclick = () => port.postMessage({ t: "raise", id });
      rows.set(id, row);
    }
    const row = rows.get(id);
    const button = row.querySelector("button");
    const name = sites[site] || site;
    button.classList.toggle("playing", playing);
    button.title = [title, artist, name].filter(Boolean).join(" · ");
    button.setAttribute("aria-label", [msg("showTab"), msg(playing ? "playing" : "paused"), button.title].join(", "));
    row.querySelector("strong").textContent = title;
    row.querySelector(".artist").textContent = artist;
    row.querySelector(".site").textContent = name;
    if (list.children[index] !== row) {
      const focused = button === document.activeElement;
      list.insertBefore(row, list.children[index] || null);
      if (focused) button.focus();
    }
  });
}

function render(s) {
  const previous = document.body.dataset.state;
  document.body.dataset.state = s.status;
  const online = s.status === "connected";
  $("online").hidden = !online;
  if (previous !== s.status) {
    $("status").textContent = msg({ connected: "musicTabs", unpaired: "statusUnpaired", "no-app": "statusNoApp" }[s.status] || "statusConnecting");
    $("no-app").hidden = s.status !== "no-app";
    $("pair").hidden = s.status !== "unpaired";
    $("connected").hidden = !online;
    $("code").value = "";
  }
  $("pair-error").hidden = !s.pairError;
  $("code").setAttribute("aria-invalid", String(s.pairError));
  $("pair-form").querySelector("button").disabled = s.pairing;
  $("code").readOnly = s.pairing;
  if (s.status === "unpaired" && (previous !== s.status || s.pairError)) $("code").focus();
  if (!online) return;
  $("theme-on").checked = s.themeOn;
  $("theme-name").textContent = s.themeOn && s.themeName ? msg("themeFrom", s.themeName) : "";
  $("theme-name").title = $("theme-name").textContent;
  $("reload").hidden = !s.reload;
  $("no-tabs").hidden = s.reload || s.tabs.length > 0;
  updateTabs(s.tabs);
}

$("pair-form").onsubmit = (e) => {
  e.preventDefault();
  port.postMessage({ t: "pair", code: $("code").value });
  $("code").value = "";
};
$("code").oninput = (e) => {
  $("pair-error").hidden = true;
  $("code").removeAttribute("aria-invalid");
  e.target.value = e.target.value.replace(/\D/g, "");
  if (e.target.value.length === 6) $("pair-form").requestSubmit();
};
$("retry").onclick = () => port.postMessage({ t: "retry" });
$("theme-on").onchange = (e) => port.postMessage({ t: "theme-on", on: e.target.checked });

function connect() {
  port = api.runtime.connect({ name: "neco-popup" });
  port.onMessage.addListener(render);
  port.onDisconnect.addListener(() => setTimeout(connect, 300));
}
connect();
