// Spotify Web Player (open.spotify.com). The buttons are found by data-testid (steady across
// languages and redesigns so far), then by their labels in English and Portuguese.
"use strict";

(() => {
  const bar = () => Neco.find(['[data-testid="now-playing-bar"]', "footer[data-testadtype]", "aside[aria-label] footer", "footer"]);
  const widget = () => Neco.find(['[data-testid="now-playing-widget"]']);
  const shuffleButton = () =>
    Neco.find([
      '[data-testid="control-button-shuffle"]',
      '[data-testid="player-controls"] button[aria-label*="shuffle" i]',
      '[data-testid="now-playing-bar"] button[aria-label*="shuffle" i]',
      '[data-testid="player-controls"] button[aria-label*="aleat" i]',
      '[data-testid="now-playing-bar"] button[aria-label*="aleat" i]',
    ]);
  const repeatButton = () =>
    Neco.find([
      '[data-testid="control-button-repeat"]',
      '[data-testid="player-controls"] button[aria-label*="repeat" i]',
      '[data-testid="player-controls"] button[aria-label*="repet" i]',
    ]);
  // The ♥ (a "+" / ✓ in the newer design) next to the song in the bar: by test id, else by its
  // label, else by its place (the first button after the song's cover, before the controls).
  // Liked or not, the label changes ("Add to Liked Songs" → "Add to playlist"), and the
  // checked state isn't always there.
  const likeLabel = /liked songs|músicas curtidas|curtid|curtir|like|playlist|biblioteca|library|salvar|save/i;
  const likeButton = () => {
    const w = Neco.find(['[data-testid="now-playing-bar"]']) || widget();
    if (!w) return null;
    const byId = Neco.find(['button[data-testid="add-button"]', 'button[data-testid="add-to-liked-songs-button"]'], w);
    if (byId) return byId;
    const buttons = [...w.querySelectorAll("button")].filter((b) => !b.closest('[data-testid="player-controls"]'));
    const byLabel = buttons.find((b) => likeLabel.test(b.getAttribute("aria-label") || ""));
    if (byLabel) return byLabel;
    const cover = w.querySelector('[data-testid="cover-art-button"]');
    const i = cover ? buttons.indexOf(cover.closest("button") || cover) : -1;
    const next = i >= 0 ? buttons[i + 1] : null;
    return next && !next.dataset.testid ? next : null;
  };
  const playButton = () => Neco.find(['[data-testid="control-button-playpause"]']);
  const controls = {
    playpause: playButton,
    next: () => Neco.find(['[data-testid="control-button-skip-forward"]']),
    previous: () => Neco.find(['[data-testid="control-button-skip-back"]']),
  };
  const progress = () => Neco.find(['[data-testid="playback-progressbar"] input[type="range"]']);

  // Where the song is, from the clock under the bar ("-1:23" when it shows the time left).
  function clock() {
    const pos = Neco.clock(Neco.text(Neco.find(['[data-testid="playback-position"]'])));
    const dur = Neco.clock(Neco.text(Neco.find(['[data-testid="playback-duration"]'])));
    if (pos === null) return {};
    return { position: pos, length: dur === null ? 0 : dur < 0 ? pos - dur : dur };
  }

  // The bars are range inputs React listens to: set them the way dragging would, then tell React.
  function setRange(input, value) {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set.call(input, String(value));
    input.dispatchEvent(new Event("input", { bubbles: true }));
    input.dispatchEvent(new Event("change", { bubbles: true }));
  }

  function seek(ms) {
    const input = progress();
    if (!Neco.usable(input)) return false;
    const max = Number(input.max) || 0;
    const length = clock().length || 0;
    setRange(input, Math.round(max > 0 && length > 0 ? (ms / length) * max : ms));
    return true;
  }

  // Spotify's own volume (its bar, 0…max) and mute button ("Mute" / "Unmute").
  const volumeBar = () => Neco.find(['[data-testid="volume-bar"] input[type="range"]']);
  const muteButton = () => Neco.find(['[data-testid="volume-bar-toggle-mute-button"]']);
  function readVolume() {
    const input = volumeBar();
    const max = input ? Number(input.max) || 1 : 0;
    return input ? Math.min(1, Math.max(0, Number(input.value) / max)) : null;
  }
  const readMuted = () => {
    const b = muteButton();
    return b ? Neco.labelIs(b, /^(unmute|ativar som|ativar o som|reativar)/i) : null;
  };
  function setVolume(v) {
    const input = volumeBar();
    if (!Neco.usable(input)) return false;
    if (readMuted()) muteButton().click(); // turning it up means hearing it
    const max = Number(input.max) || 1;
    const step = Number(input.step) || 0;
    const raw = Math.min(1, Math.max(0, v)) * max;
    setRange(input, step > 0 ? Math.round(raw / step) * step : raw);
    return true;
  }

  function readShuffle() {
    const b = shuffleButton();
    if (!b) return null;
    const s = Neco.ariaState(b);
    if (s !== null) return s !== false; // "mixed" = smart shuffle: still shuffling
    // Newer Spotify: no aria-checked, the label says what a press does ("Enable Shuffle for…",
    // "Enable Smart Shuffle for…" while shuffling, "Disable Shuffle for…" in smart shuffle).
    if (Neco.labelIs(b, /smart|inteligente/i, /^(disable|desativar|desactivar)/i)) return true;
    if (Neco.labelIs(b, /^(enable|ativar|activar)/i)) return false;
    return null;
  }

  function readRepeat() {
    const b = repeatButton();
    if (!b) return null;
    const s = Neco.ariaState(b);
    if (s === "mixed") return "Track";
    if (s === true)
      // Some versions mark "repeat one" as checked with its own label.
      return Neco.labelIs(b, /disable repeat|desativar repeti|não repetir/i) ? "Track" : "Playlist";
    return s === false ? "None" : null;
  }

  function readLiked() {
    const b = likeButton();
    if (!b) return null;
    const s = Neco.ariaState(b);
    if (s !== null) return s === true;
    // No checked state: "Add to Liked Songs" means not yet; anything else ("Add to playlist")
    // is the button of a liked song.
    return !Neco.labelIs(b, /^(add to liked|adicionar às músicas curtidas|adicionar a músicas curtidas|añadir a canciones|save to your|salvar na sua)/i);
  }

  const visible = (el) => el.getClientRects().length > 0 && !el.closest('[hidden], [aria-hidden="true"]');

  // Taking a song out of Liked Songs opens a little "Save in" menu: untick Liked Songs there,
  // then Done. (The page keeps other dialogs around, hidden, like the language picker: only the
  // visible row counts.)
  async function unlike(button) {
    const liked = /^(?:liked songs|músicas curtidas|canciones que te gustan|titres likés|lieblingssongs)(?:\s*(?:pinned|fixad[ao]s?|fijad[ao]s?|épinglé[es]*|angeheftet))?$/i;
    const rows = () => [...document.querySelectorAll('[aria-checked="true"]')].filter((el) => el !== button && liked.test(Neco.text(el)) && visible(el));
    const before = new Set(rows());
    button.click();
    const row = await Neco.until(() => {
      const found = rows().filter((el) => !before.has(el));
      return found.length === 1 && found[0];
    }, 2000);
    if (Neco.cancelled()) return false;
    if (!row) {
      document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
      return readLiked() === false;
    }
    // Some versions use a popover without role="dialog". Stay inside the row's branch.
    const dialog = row.closest('[role="dialog"], [data-radix-popper-content-wrapper]');
    const parent = row.parentElement;
    row.click();
    const done = await Neco.until(() => {
      for (let root = dialog || parent; root && root !== document.body && root.id !== "main"; root = root.parentElement) {
        const match = [...root.querySelectorAll("button")].find((b) =>
          /^(done|concluído|concluir|pronto|ok|listo|fertig|terminé|salvar|save)$/i.test(Neco.text(b)) && visible(b) && Neco.usable(b));
        if (match || dialog) return match;
      }
    }, 1500);
    if (done && !Neco.cancelled()) done.click();
    return !!(await Neco.until(() => readLiked() === false, 2000));
  }

  Neco.site = {
    id: "spotify",
    roots: () => [bar()],
    ad: () => !!document.querySelector('[data-testid="now-playing-bar"] [data-testid="ad-link"], [data-testid="now-playing-bar"][data-testadtype="ad"]'),
    read() {
      if (!bar()) return null;
      const w = widget();
      const play = playButton();
      return {
        title: Neco.text(Neco.find(['[data-testid="context-item-info-title"]', '[data-testid="context-item-link"]'], w || document)),
        artist: Neco.text(Neco.find(['[data-testid="context-item-info-subtitles"]', '[data-testid="context-item-info-artist"]'], w || document)),
        art: (Neco.find(['[data-testid="cover-art-image"]', "img"], w || document) || {}).src || "",
        // The media session first: signed out, the (disabled) button says "Pause" over nothing.
        playing: ["playing", "paused"].includes(navigator.mediaSession?.playbackState)
          ? navigator.mediaSession?.playbackState === "playing"
          : Neco.usable(play) && Neco.labelIs(play, /^(pause|pausar|pausa)/i),
        ...clock(),
        canSeek: Neco.usable(progress()),
        volume: readVolume(),
        muted: readMuted(),
        shuffle: readShuffle(),
        repeat: readRepeat(),
        liked: readLiked(),
      };
    },
    async act(action, value) {
      if (controls[action]) {
        const b = controls[action]();
        if (!Neco.usable(b)) return false;
        b.click();
        return true;
      }
      if (action === "seek") return seek(Number(value) || 0);
      if (action === "volume") return setVolume(Number(value) || 0);
      if (action === "mute") return readMuted() === !!value || (muteButton()?.click(), true);
      if (action === "shuffle") return Neco.pressUntil(shuffleButton, readShuffle, !!value, 3);
      if (action === "repeat") return Neco.pressUntil(repeatButton, readRepeat, value, 3);
      if (action === "like") {
        const b = likeButton();
        if (!Neco.usable(b) || readLiked() === !!value) return true;
        if (value) {
          b.click();
          return !!(await Neco.until(() => readLiked() === true, 1500));
        }
        return unlike(b);
      }
      return false;
    },
    // Spotify's design system ("Encore") takes its colors from CSS variables: give it ours.
    theme(t, font) {
      const r = Math.round(t.radius ?? 8);
      return `${font.css}
html[data-neco-theme] .encore-dark-theme, html[data-neco-theme].encore-dark-theme,
html[data-neco-theme] .encore-dark-theme .encore-base-set, html[data-neco-theme].encore-dark-theme .encore-base-set,
html[data-neco-theme] .encore-light-theme, html[data-neco-theme].encore-light-theme,
html[data-neco-theme] .encore-light-theme .encore-base-set {
  --background-base: ${t.surface} !important;
  --background-highlight: ${t.highlight} !important;
  --background-press: ${t.press} !important;
  --background-elevated-base: ${t.highlight} !important;
  --background-elevated-highlight: ${t.press} !important;
  --background-elevated-press: ${t.surface} !important;
  --background-tinted-base: ${t.text}1a !important;
  --background-tinted-highlight: ${t.text}24 !important;
  --background-tinted-press: ${t.text}36 !important;
  --text-base: ${t.text} !important;
  --text-subdued: ${t.subtext} !important;
  --text-bright-accent: ${t.accent} !important;
  --essential-base: ${t.text} !important;
  --essential-subdued: ${t.subtext} !important;
  --essential-bright-accent: ${t.accent} !important;
  --decorative-base: ${t.text} !important;
  --decorative-subdued: ${t.highlight} !important;
  --encore-corner-radius-base: ${Math.max(4, r)}px !important;
}
html[data-neco-theme] .encore-bright-accent-set, html[data-neco-theme] .encore-inverted-light-set {
  --background-base: ${t.accent} !important;
  --background-highlight: ${t.accent} !important;
  --background-press: ${t.accent} !important;
  --text-base: ${t.accentText} !important;
  --essential-base: ${t.accentText} !important;
}
html[data-neco-theme], html[data-neco-theme] body, html[data-neco-theme] #main {
  background: linear-gradient(160deg, ${t.bg}, ${t.base} 60%) fixed !important;
}
/* What Spotify paints black or dark gray by hand, not through its variables: the frame around
   the panels, the top bar, the bottom bar's strip, the page headers and the carousels' edges. */
html[data-neco-theme] [data-testid="root"] > div,
html[data-neco-theme] #global-nav-bar,
html[data-neco-theme] [data-testid="root"] > div > div:has(> [data-testid="now-playing-bar"]) {
  background: transparent !important;
}
html[data-neco-theme] [data-testid="footer-div"] { background: var(--background-base) !important; }
html[data-neco-theme] #main-view [style*="background-color"] {
  background-color: ${t.surface} !important;
  background-image: linear-gradient(color-mix(in srgb, ${t.accent} 22%, transparent), transparent) !important;
}
html[data-neco-theme] div:has(> [data-testid="carousel-scroller"])::before {
  background-image: linear-gradient(90deg, color-mix(in srgb, ${t.surface} 70%, transparent), transparent) !important;
}
html[data-neco-theme] div:has(> [data-testid="carousel-scroller"])::after {
  background-image: linear-gradient(-90deg, color-mix(in srgb, ${t.surface} 70%, transparent), transparent) !important;
}
${font.family ? `html[data-neco-theme] h1, html[data-neco-theme] h2, html[data-neco-theme] [class*="encore-text-title"], html[data-neco-theme] [data-testid="context-item-info-title"] { font-family: ${font.family}, var(--font-family, sans-serif) !important; }` : ""}
`;
    },
  };
})();
