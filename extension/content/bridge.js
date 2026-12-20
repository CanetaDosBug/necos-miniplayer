// Runs in the music site's tab, after its adapter (Neco.site): tells the extension what plays
// and how shuffle, repeat and the ♥ are set, as soon as the page changes; presses the page's
// buttons when the app asks; and paints the page with the player's colors.
"use strict";

(() => {
  const api = globalThis.browser ?? globalThis.chrome;
  const site = Neco.site;
  if (!site || window.top !== window || globalThis.__necoBridge) return;
  globalThis.__necoBridge = true;

  let port = null;
  let last = "";
  let lastSent = 0;
  let pending = null;
  let theme = null;

  function state() {
    let s = null;
    try {
      s = site.read();
    } catch (e) {
      s = null;
    }
    if (!s) return null;
    const meta = Neco.mediaMeta();
    // The media session is what the system's media controls (and so the app) see: prefer it.
    return {
      site: site.id,
      title: (meta && meta.title) || s.title || "",
      artist: (meta && meta.artist) || s.artist || "",
      album: (meta && meta.album) || s.album || "",
      art: (meta && meta.art) || s.art || "",
      playing: s.playing ?? Neco.mediaPlaying(),
      shuffle: typeof s.shuffle === "boolean" ? s.shuffle : null,
      repeat: ["None", "Playlist", "Track"].includes(s.repeat) ? s.repeat : null,
      liked: typeof s.liked === "boolean" ? s.liked : null,
    };
  }

  function report(force = false) {
    pending = null;
    if (!port) return;
    const s = state();
    const text = JSON.stringify(s);
    // Unchanged: only a heartbeat now and then (keeps the extension awake while music plays).
    if (!force && text === last && Date.now() - lastSent < 15000) return;
    last = text;
    lastSent = Date.now();
    port.postMessage(s && s.title ? { t: "tab", ...s } : { t: "gone" });
  }

  function soon() {
    if (!pending) pending = setTimeout(report, 200);
  }

  async function act(action, value) {
    try {
      await site.act(action, value);
    } catch (e) {
      console.debug("[Neco] couldn't", action, e);
    }
    report(true);
  }

  // ---- the player's look ----
  function paint(on, t) {
    theme = on ? t : null;
    let style = document.getElementById("neco-theme");
    const css = theme && site.theme ? site.theme(theme, fontFace(theme)) : "";
    if (!css) {
      if (style) style.remove();
      document.documentElement.removeAttribute("data-neco-theme");
      return;
    }
    if (!style) {
      style = document.createElement("style");
      style.id = "neco-theme";
    }
    style.textContent = css;
    // Last in <head>, so it wins over the site's own styles of the same strength.
    (document.head || document.documentElement).append(style);
    document.documentElement.setAttribute("data-neco-theme", "");
  }

  function fontFace(t) {
    if (!t.font) return { css: "", family: "" };
    const family = "Neco " + t.font.replace(/["\\]/g, "");
    const src = t.fontData ? `url(data:font/ttf;base64,${t.fontData}) format("truetype"), ` : "";
    return {
      css: `@font-face { font-family: "${family}"; src: ${src}local("${t.font.replace(/["\\]/g, "")}"); font-display: swap; }`,
      family: `"${family}"`,
    };
  }

  // ---- the extension ----
  function connect() {
    try {
      port = api.runtime.connect({ name: "neco-tab" });
    } catch (e) {
      return; // the extension was reloaded or removed: this page's script is an orphan now
    }
    port.onMessage.addListener((msg) => {
      if (msg.t === "cmd") act(msg.action, msg.value);
      else if (msg.t === "theme") paint(msg.on, msg.theme);
      else if (msg.t === "resend") report(true);
    });
    port.onDisconnect.addListener(() => {
      port = null;
      // The background woke up again (or was updated): come back in a moment.
      setTimeout(() => {
        if (!port) connect();
      }, 1000);
    });
    last = "";
    report(true);
  }

  new MutationObserver(soon).observe(document.documentElement, {
    subtree: true,
    childList: true,
    characterData: true,
    attributes: true,
    attributeFilter: ["aria-checked", "aria-pressed", "aria-label", "title", "class", "src", "like-status", "repeat-mode"],
  });
  for (const ev of ["play", "pause", "ended", "loadedmetadata"]) document.addEventListener(ev, soon, true);
  setInterval(() => report(false), 5000);
  connect();
})();
