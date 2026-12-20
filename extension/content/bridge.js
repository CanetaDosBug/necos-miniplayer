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
  let busy = 0; // actions running: the page is half-way, its state would only mislead the app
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
    const media = Neco.mediaElement();
    const position = s.position ?? (media ? media.currentTime * 1000 : null);
    const length = s.length ?? (media && isFinite(media.duration) ? media.duration * 1000 : 0);
    // The media session is what the system's media controls (and so the app) see: prefer it.
    return {
      site: site.id,
      url: location.href,
      title: (meta && meta.title) || s.title || "",
      artist: (meta && meta.artist) || s.artist || "",
      album: (meta && meta.album) || s.album || "",
      art: (meta && meta.art) || s.art || "",
      playing: s.playing ?? Neco.mediaPlaying(),
      position: typeof position === "number" && isFinite(position) ? Math.round(position) : null,
      length: Math.round(length || 0),
      canSeek: !!(s.canSeek ?? (media && isFinite(media.duration))),
      volume: typeof s.volume === "number" ? s.volume : media ? media.volume : null,
      muted: typeof s.muted === "boolean" ? s.muted : media ? media.muted : null,
      shuffle: typeof s.shuffle === "boolean" ? s.shuffle : null,
      repeat: ["None", "Playlist", "Track"].includes(s.repeat) ? s.repeat : null,
      liked: typeof s.liked === "boolean" ? s.liked : null,
    };
  }

  function report(force = false) {
    pending = null;
    if (!port || busy) return;
    const s = state();
    // The position moves all the time: only the rest counts as a change (the app keeps the
    // clock; it asks for the position now and then, and gets it with every report).
    const text = JSON.stringify(s && { ...s, position: undefined });
    // Unchanged: only a heartbeat now and then (keeps the extension awake while music plays).
    if (!force && text === last && Date.now() - lastSent < 5000) return;
    last = text;
    lastSent = Date.now();
    port.postMessage(s && s.title ? { t: "tab", ...s } : { t: "gone" });
  }

  function soon() {
    if (!pending) pending = setTimeout(report, 200);
  }

  // What the site's adapter can't do itself, the page's audio/video does.
  async function fallback(action, value) {
    const media = Neco.mediaElement();
    if (!media) return false;
    if (action === "playpause") media.paused ? await media.play() : media.pause();
    else if (action === "seek") media.currentTime = Math.max(0, Number(value) || 0) / 1000;
    else if (action === "volume") media.volume = Math.min(1, Math.max(0, Number(value) || 0));
    else if (action === "mute") media.muted = !!value;
    else return false;
    return true;
  }

  async function act(action, value) {
    if (action === "report") return report(true);
    busy++;
    try {
      const done = await site.act(action, value);
      if (!done) await fallback(action, value);
    } catch (e) {
      console.debug("[Neco] couldn't", action, e);
    } finally {
      busy--;
    }
    // A moment for the page to show the result, then the truth.
    setTimeout(() => report(true), 250);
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
  for (const ev of ["play", "pause", "ended", "loadedmetadata", "seeked", "volumechange"]) document.addEventListener(ev, () => setTimeout(() => report(true), 150), true);
  setInterval(() => report(false), 5000);
  connect();
})();
