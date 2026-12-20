// Small helpers shared by the site adapters: finding the site's own buttons, reading their
// state, and pressing them until they show what was asked.
"use strict";

var Neco = globalThis.Neco || (globalThis.Neco = {});

// The first element that matches any of the selectors (in order: the steadiest first).
Neco.find = (selectors, root = document) => {
  for (const s of [].concat(selectors)) {
    const el = root && root.querySelector(s);
    if (el) return el;
  }
  return null;
};

Neco.text = (el) => (el ? (el.textContent || "").replace(/\s+/g, " ").trim() : "");

// aria-checked / aria-pressed: true, false, "mixed", or null when the element doesn't say.
Neco.ariaState = (el) => {
  if (!el) return null;
  const v = el.getAttribute("aria-checked") ?? el.getAttribute("aria-pressed");
  if (v === "true") return true;
  if (v === "false") return false;
  if (v === "mixed") return "mixed";
  return null;
};

// Matches the element's label (aria-label, title or text) against patterns in several languages.
Neco.labelIs = (el, ...patterns) => {
  if (!el) return false;
  const label = `${el.getAttribute("aria-label") || ""} ${el.getAttribute("title") || ""}`.trim() || Neco.text(el);
  return patterns.some((p) => p.test(label));
};

Neco.usable = (el) => !!el && !el.disabled && el.getAttribute("aria-disabled") !== "true";

Neco.sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Waits (up to `ms`) for `fn` to return something truthy.
Neco.until = async (fn, ms = 1500) => {
  const end = Date.now() + ms;
  for (;;) {
    const v = fn();
    if (v || Date.now() > end) return v;
    await Neco.sleep(60);
  }
};

// Presses a button until `read()` returns `want` (a toggle with three states may need two
// presses). Stops after `max` presses, or when a press changes nothing.
Neco.pressUntil = async (button, read, want, max = 3) => {
  for (let i = 0; i < max; i++) {
    const now = read();
    if (now === want) return true;
    const el = typeof button === "function" ? button() : button;
    if (!Neco.usable(el)) return false;
    el.click();
    if (!(await Neco.until(() => read() !== now, 1200))) return false;
  }
  return read() === want;
};

// What the page told the browser it plays (the same that reaches MPRIS / Windows' media
// controls, so the app can tell which tab plays its song).
Neco.mediaMeta = () => {
  try {
    const m = navigator.mediaSession && navigator.mediaSession.metadata;
    if (!m || !m.title) return null;
    const art = [...(m.artwork || [])].map((a) => a.src).filter((s) => /^https:\/\//.test(s));
    return { title: m.title, artist: m.artist || "", album: m.album || "", art: art[art.length - 1] || "" };
  } catch (e) {
    return null;
  }
};

// A site's own volume slider (role="slider", aria-valuenow): 0…1, and set by pressing the
// arrow keys on it, the way the site expects, so its slider, its saved volume and the sound
// agree (setting the video's volume directly is undone by the site at the next song).
Neco.sliderValue = (el) => {
  if (!el || el.getAttribute("aria-valuenow") === null) return null;
  return Number(el.getAttribute("aria-valuenow")) / (Number(el.getAttribute("aria-valuemax")) || 100);
};
Neco.setSlider = async (el, fraction) => {
  if (!el) return false;
  const max = Number(el.getAttribute("aria-valuemax")) || 100;
  const target = Math.min(1, Math.max(0, fraction)) * max;
  const press = (key) =>
    el.dispatchEvent(new KeyboardEvent("keydown", { key, code: key, keyCode: key === "ArrowRight" ? 39 : 37, bubbles: true, composed: true }));
  for (let i = 0, stuck = 0; i < 120 && stuck < 2; i++) {
    const now = Number(el.getAttribute("aria-valuenow"));
    const up = target > now;
    press(up ? "ArrowRight" : "ArrowLeft");
    await Neco.sleep(10);
    const after = Number(el.getAttribute("aria-valuenow"));
    if (after === now) stuck++;
    // Stop on the step closest to the target.
    if (up ? after >= target : after <= target) {
      if (Math.abs(after - target) > Math.abs(now - target)) press(up ? "ArrowLeft" : "ArrowRight");
      break;
    }
  }
  return true;
};

// The page's main audio/video (the longest one that has a length), if it has one in the page.
Neco.mediaElement = () => {
  let best = null;
  for (const m of document.querySelectorAll("audio, video")) {
    if (!isFinite(m.duration) || m.duration <= 0) continue;
    if (!best || (!m.paused && best.paused) || m.duration > best.duration) best = m;
  }
  return best;
};

// "1:23" / "1:02:03" → ms ("-0:42", time left, → -42000).
Neco.clock = (text) => {
  const t = (text || "").trim();
  const m = t.match(/^(-)?(\d+):(\d{2})(?::(\d{2}))?$/);
  if (!m) return null;
  const parts = m[4] !== undefined ? [m[2], m[3], m[4]] : [m[2], m[3]];
  const sec = parts.reduce((acc, p) => acc * 60 + Number(p), 0);
  return (m[1] ? -1 : 1) * sec * 1000;
};

// Playing or not, from the media session, else from the page's audio/video.
Neco.mediaPlaying = () => {
  try {
    const s = navigator.mediaSession && navigator.mediaSession.playbackState;
    if (s === "playing") return true;
    if (s === "paused") return false;
  } catch (e) {}
  return [...document.querySelectorAll("audio, video")].some((m) => !m.paused && !m.ended && m.readyState > 2);
};

// Sites we couldn't test signed in (Deezer, Apple Music, Tidal): their buttons are looked up by
// test ids first, then by labels, inside the player bar; state from aria-pressed/aria-checked or
// an "active" class. `cfg`: {id, bar, title, artist, shuffle, repeat, like} (selector lists).
Neco.genericSite = (cfg) => {
  const bar = () => Neco.find(cfg.bar);
  const btn = (key) => {
    const b = bar();
    return b && cfg[key] ? Neco.find(cfg[key], b) : null;
  };
  const on = (el) => {
    if (!el) return null;
    const s = Neco.ariaState(el);
    if (s !== null) return s;
    return /(^|[\s_-])(active|is-active|selected|checked|on)($|[\s_-])/i.test(el.className.toString());
  };
  const readShuffle = () => {
    const b = btn("shuffle");
    return b ? on(b) === true : null;
  };
  const readRepeat = () => {
    const b = btn("repeat");
    if (!b) return null;
    const s = on(b);
    if (s === "mixed" || Neco.labelIs(b, /repeat one|repetir uma|repetir faixa|repeat track|single/i) || /one|single/i.test(b.className.toString()))
      return s === false ? "None" : "Track";
    return s ? "Playlist" : "None";
  };
  const readLiked = () => {
    const b = btn("like");
    return b ? on(b) === true : null;
  };
  return {
    id: cfg.id,
    read() {
      const b = bar();
      if (!b) return null;
      return {
        title: Neco.text(Neco.find(cfg.title || [], b)),
        artist: Neco.text(Neco.find(cfg.artist || [], b)),
        shuffle: readShuffle(),
        repeat: readRepeat(),
        liked: readLiked(),
      };
    },
    async act(action, value) {
      if (action === "playpause" || action === "next" || action === "previous") {
        const b = btn(action);
        if (!Neco.usable(b)) return false;
        b.click();
        return true;
      }
      if (action === "shuffle") return Neco.pressUntil(() => btn("shuffle"), readShuffle, !!value, 1);
      if (action === "repeat") return Neco.pressUntil(() => btn("repeat"), readRepeat, value, 3);
      if (action === "like") return Neco.pressUntil(() => btn("like"), readLiked, !!value, 1);
      return false;
    },
  };
};
