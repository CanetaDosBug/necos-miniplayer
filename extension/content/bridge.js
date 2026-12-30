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
  let reconnect = null;
  let current = null;
  const queue = [];
  const events = new AbortController();
  const observer = new MutationObserver(soon);
  const heartbeat = setInterval(report, 5000);
  let roots = [];

  function active() {
    try {
      if (api.runtime.id) return true;
    } catch (e) {}
    // Reloading the extension can invalidate its API without disconnecting the port.
    clearInterval(heartbeat);
    clearTimeout(pending);
    clearTimeout(reconnect);
    observer.disconnect();
    events.abort();
    port = null;
    queue.length = 0;
    paint(false);
    return false;
  }

  // Only the player needs observing. Media and navigation events rebind replaced
  // controls, and the heartbeat catches silent remounts.
  function observe() {
    const next = site.roots().filter(Boolean);
    if (next.length === roots.length && next.every((el, i) => el === roots[i])) return;
    observer.disconnect();
    roots = next;
    for (const root of roots) {
      if (root.id === "movie_player") {
        observer.observe(root, { attributeFilter: ["class"] }); // ad transitions
      } else {
        observer.observe(root, {
          subtree: true, childList: true, characterData: true,
          attributeFilter: ["aria-checked", "aria-pressed", "aria-label", "title", "class", "src", "like-status", "repeat-mode", "hidden", "data-testadtype"],
        });
      }
    }
  }

  function state() {
    let s = null;
    try {
      if (site.ad?.()) return null;
      s = site.read();
    } catch (e) {
      s = null;
    }
    if (!s) return null;
    const meta = Neco.mediaMeta();
    const media = Neco.mediaElement();
    const position = s.position ?? (media ? media.currentTime * 1000 : null);
    const length = s.length ?? (media && isFinite(media.duration) ? media.duration * 1000 : 0);
    const art = (meta && meta.art) || s.art || "";
    // The media session is what the system's media controls (and so the app) see: prefer it.
    return {
      site: site.id,
      url: location.href.length < 2048 ? location.href : "",
      title: ((meta && meta.title) || s.title || "").slice(0, 500),
      artist: ((meta && meta.artist) || s.artist || "").slice(0, 500),
      album: ((meta && meta.album) || s.album || "").slice(0, 500),
      art: art.startsWith("https://") && art.length < 2048 ? art : "",
      playing: s.playing ?? Neco.mediaPlaying(),
      position: typeof position === "number" && isFinite(position) ? Math.round(position) : null,
      length: Math.round(length || 0),
      rate: media && media.playbackRate > 0 ? media.playbackRate : 1,
      canSeek: !!(s.canSeek ?? (media && isFinite(media.duration))),
      volume: typeof s.volume === "number" ? s.volume : media ? media.volume : null,
      muted: typeof s.muted === "boolean" ? s.muted : media ? media.muted : null,
      shuffle: typeof s.shuffle === "boolean" ? s.shuffle : null,
      repeat: ["None", "Playlist", "Track"].includes(s.repeat) ? s.repeat : null,
      liked: typeof s.liked === "boolean" ? s.liked : null,
    };
  }

  function report(force = false) {
    clearTimeout(pending);
    pending = null;
    if (!active() || !port || current) return;
    observe();
    const s = state();
    // The position moves all the time: only the rest counts as a change (the app keeps the
    // clock; it asks for the position now and then, and gets it with every report).
    const text = JSON.stringify(s && { ...s, position: undefined });
    // Unchanged: only a heartbeat now and then (keeps the extension awake while music plays).
    if (!force && text === last && Date.now() - lastSent < 5000) return;
    last = text;
    lastSent = Date.now();
    try {
      port.postMessage(s?.title ? { t: "tab", ...s } : { t: "gone" });
    } catch (e) {
      disconnected();
    }
  }

  function soon(event) {
    if (event?.type === "seeked") last = "";
    if (!pending && port && !current) pending = setTimeout(report, 180);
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

  // A toggle may take several clicks. Finish it before the next command reads
  // its state, but let a newer slider destination interrupt a long series of keys.
  Neco.cancelled = () => !port || current?.cancelled || !active();
  async function act(msg) {
    if (msg.action === "report") return report(true);
    if (msg.action === "volume" || msg.action === "seek") {
      if (current?.action === msg.action) current.cancelled = true;
      if (queue.at(-1)?.action === msg.action) queue.pop();
    }
    queue.push(msg);
    if (current) return;
    while (queue.length) {
      current = queue.shift();
      const { action, value } = current;
      try {
        const now = state();
        // Asked about a song that isn't the one here any more.
        const late = current.title !== undefined && (now?.title !== current.title || now?.artist !== current.artist);
        if (!now || late) continue;
        const done = await site.act(action, value);
        if (!done && !Neco.cancelled() && !site.ad?.()) await fallback(action, value);
      } catch (e) {
        console.debug("[Neco] couldn't", action, e);
      } finally {
        current = null;
      }
    }
    clearTimeout(pending);
    if (active() && port) pending = setTimeout(() => report(true), 250);
  }

  // ---- the player's look ----
  function paint(on, t) {
    if (!site.theme) return;
    let style = document.getElementById("neco-theme");
    const css = on && t ? site.theme(t, fontFace(t)) : "";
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
    const family = "Neco " + t.font;
    const src = t.fontData ? `url(data:font/ttf;base64,${t.fontData}) format("truetype"), ` : "";
    return {
      css: `@font-face { font-family: "${family}"; src: ${src}local("${t.font}"); font-display: swap; }`,
      family: `"${family}"`,
    };
  }

  // ---- the extension ----
  function disconnected() {
    port = null;
    if (current) current.cancelled = true;
    queue.length = 0;
    if (active()) {
      paint(false);
      clearTimeout(reconnect);
      reconnect = setTimeout(connect, 1000);
    }
  }

  function connect() {
    if (!active() || port) return;
    try {
      const link = api.runtime.connect({ name: "neco-tab" });
      port = link;
      link.onMessage.addListener((msg) => {
        if (link !== port) return;
        if (msg.t === "cmd") act(msg);
        else if (msg.t === "theme") paint(msg.on, msg.theme);
        else if (msg.t === "resend") report(true);
      });
      link.onDisconnect.addListener(() => {
        if (link === port) disconnected();
      });
      report(true);
    } catch (e) {
      disconnected();
    }
  }

  for (const ev of ["play", "pause", "ended", "loadedmetadata", "seeked", "ratechange", "volumechange", "yt-navigate-finish", "visibilitychange"])
    document.addEventListener(ev, soon, { capture: true, signal: events.signal });
  window.addEventListener("popstate", soon, { signal: events.signal });
  window.addEventListener("pageshow", soon, { signal: events.signal });
  connect();
})();
