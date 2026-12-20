"use strict";

const api = globalThis.browser ?? globalThis.chrome;
const $ = (id) => document.getElementById(id);
const msg = (key, ...subs) => api.i18n.getMessage(key, subs) || key;
const sites = { spotify: "Spotify", ytmusic: "YouTube Music", youtube: "YouTube", soundcloud: "SoundCloud", deezer: "Deezer", applemusic: "Apple Music", tidal: "Tidal" };

for (const el of document.querySelectorAll("[data-i18n]")) el.textContent = msg(el.dataset.i18n);
document.documentElement.lang = api.i18n.getUILanguage();

async function refresh() {
  const s = await api.runtime.sendMessage({ t: "status" });
  if (!s) return;
  document.body.dataset.state = s.status;
  $("status-text").textContent = msg({ connected: "statusConnected", unpaired: "statusUnpaired", "no-app": "statusNoApp" }[s.status] || "statusConnecting");
  $("no-app").hidden = s.status !== "no-app";
  $("pair").hidden = s.status !== "unpaired";
  $("pair-error").hidden = !s.pairError;
  $("connected").hidden = s.status !== "connected";
  $("theme-on").checked = s.themeOn;
  $("theme-name").textContent = s.themeOn && s.themeName ? msg("themeFrom", s.themeName) : "";
  const list = $("tabs");
  list.replaceChildren(
    ...s.tabs.map((t) => {
      const li = document.createElement("li");
      const site = document.createElement("span");
      site.className = "site";
      site.textContent = (t.playing ? "▶ " : "") + (sites[t.site] || t.site);
      const song = document.createElement("span");
      song.className = "song";
      song.textContent = t.title;
      if (t.artist) {
        const a = document.createElement("small");
        a.textContent = " · " + t.artist;
        song.append(a);
      }
      li.append(site, song);
      return li;
    }),
  );
  $("no-tabs").hidden = s.tabs.length > 0;
}

$("pair-form").addEventListener("submit", (e) => {
  e.preventDefault();
  api.runtime.sendMessage({ t: "pair", code: $("code").value });
  $("code").value = "";
});
// A pasted code (Copy in the app's Settings) pairs right away.
$("code").addEventListener("input", (e) => {
  if (e.target.value.replace(/\D/g, "").length === 6) $("pair-form").requestSubmit();
});
$("retry").addEventListener("click", () => api.runtime.sendMessage({ t: "retry" }));
$("theme-on").addEventListener("change", (e) => api.runtime.sendMessage({ t: "theme-on", on: e.target.checked }).then(refresh));
api.runtime.onMessage.addListener((m) => {
  if (m.t === "status-changed") refresh();
});
refresh();
setInterval(refresh, 2000);
