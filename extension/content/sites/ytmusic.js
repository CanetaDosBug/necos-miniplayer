// YouTube Music (music.youtube.com). The player bar keeps its state in attributes that don't
// depend on the language: repeat-mode (NONE / ALL / ONE) and like-status (LIKE / INDIFFERENT…).
// Its shuffle is a one-time "shuffle the queue", not a mode: pressing it shuffles once.
"use strict";

(() => {
  const bar = () => document.querySelector("ytmusic-player-bar");
  const likeRenderer = () => bar() && bar().querySelector("ytmusic-like-button-renderer");
  const likeButton = () => {
    const r = likeRenderer();
    return r && Neco.find(["#button-shape-like button", "button[aria-pressed]", "#like-button-renderer button", "tp-yt-paper-icon-button.like"], r);
  };
  const repeatModes = { NONE: "None", ALL: "Playlist", ONE: "Track" };
  const readRepeat = () => {
    const b = bar();
    return b ? repeatModes[b.getAttribute("repeat-mode")] ?? null : null;
  };
  const readLiked = () => {
    const r = likeRenderer();
    const s = r && r.getAttribute("like-status");
    if (s) return s === "LIKE";
    const b = likeButton();
    return b ? Neco.ariaState(b) === true : null;
  };

  Neco.site = {
    id: "ytmusic",
    roots: () => [bar(), document.querySelector("#movie_player")],
    ad: () => !!document.querySelector("#movie_player.ad-showing, #movie_player.ad-interrupting"),
    read() {
      const b = bar();
      if (!b || b.hidden) return null;
      return {
        title: Neco.text(b.querySelector(".title")),
        artist: Neco.text(b.querySelector(".byline")).split(" • ")[0],
        art: (b.querySelector(".image") || {}).src || "",
        playing: undefined, // the media session tells
        shuffle: b.querySelector(".shuffle") ? false : null,
        repeat: readRepeat(),
        liked: readLiked(),
        volume: Neco.sliderValue(b.querySelector("#volume-slider")) ?? undefined,
      };
    },
    async act(action, value) {
      const b = bar();
      if (!b) return false;
      const control = { playpause: "#play-pause-button", next: ".next-button", previous: ".previous-button" }[action];
      if (control) {
        const el = b.querySelector(control);
        if (!Neco.usable(el)) return false;
        el.click();
        return true;
      }
      if (action === "volume") return Neco.setSlider(b.querySelector("#volume-slider"), Number(value) || 0);
      if (action === "shuffle") {
        if (value) b.querySelector(".shuffle")?.click();
        return true;
      }
      if (action === "repeat") return Neco.pressUntil(() => b.querySelector(".repeat"), readRepeat, value, 3);
      if (action === "like") {
        if (readLiked() === !!value) return true;
        const like = likeButton();
        if (!Neco.usable(like)) return false;
        like.click();
        return !!(await Neco.until(() => readLiked() === !!value, 1500));
      }
      return false;
    },
    theme(t, font) {
      return `${font.css}
html[data-neco-theme], html[data-neco-theme] body, html[data-neco-theme] ytmusic-app {
  --ytmusic-general-background-a: ${t.base} !important;
  --ytmusic-general-background-b: ${t.surface} !important;
  --ytmusic-general-background-c: ${t.bg} !important;
  --ytmusic-brand-background-solid: ${t.surface} !important;
  --ytmusic-player-bar-background: ${t.surface} !important;
  --ytmusic-nav-bar: ${t.base} !important;
  --ytmusic-text-primary: ${t.text} !important;
  --ytmusic-text-secondary: ${t.subtext} !important;
  --ytmusic-play-button-icon-color: ${t.accentText} !important;
  --yt-spec-text-primary: ${t.text} !important;
  --yt-spec-text-secondary: ${t.subtext} !important;
  --yt-spec-static-brand-red: ${t.accent} !important;
  --paper-slider-active-color: ${t.accent} !important;
  --paper-slider-knob-color: ${t.accent} !important;
  background: ${t.base} !important;
}
html[data-neco-theme] ytmusic-player-bar, html[data-neco-theme] ytmusic-nav-bar, html[data-neco-theme] #nav-bar-background,
html[data-neco-theme] #player-bar-background, html[data-neco-theme] ytmusic-app-layout > [slot="guide"] {
  background: ${t.surface} !important;
}
html[data-neco-theme] #progress-bar { --paper-slider-active-color: ${t.accent} !important; }
${font.family ? `html[data-neco-theme] ytmusic-player-bar .title, html[data-neco-theme] h1, html[data-neco-theme] h2 { font-family: ${font.family}, Roboto, sans-serif !important; }` : ""}
`;
    },
  };
})();
