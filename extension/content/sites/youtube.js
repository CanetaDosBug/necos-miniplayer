// YouTube (www.youtube.com). The ♥ is the 👍 ("Like") under the video. Repeat: the video's own
// loop (what "Loop" in its right-click menu sets) or, in a playlist, the playlist's repeat button.
// Shuffle only exists in playlists.
"use strict";

(() => {
  const video = () => document.querySelector("video.html5-main-video");
  const panel = () => document.querySelector("ytd-playlist-panel-renderer#playlist:not([hidden]), ytd-watch-flexy ytd-playlist-panel-renderer:not([hidden])");
  const panelButtons = () => {
    const p = panel();
    return p ? [...p.querySelectorAll("#playlist-action-menu button, #top-level-buttons-computed button, ytd-playlist-loop-button-renderer button")] : [];
  };
  const loopButton = () => {
    const p = panel();
    return p && Neco.find(["ytd-playlist-loop-button-renderer button", 'button[aria-label*="loop" i]', 'button[aria-label*="repe" i]'], p);
  };
  const shuffleButton = () => panelButtons().find((b) => b.hasAttribute("aria-pressed") && !b.closest("ytd-playlist-loop-button-renderer"));
  const likeButton = () =>
    Neco.find([
      "ytd-watch-metadata like-button-view-model button",
      "#segmented-like-button button",
      "ytd-menu-renderer like-button-view-model button",
      "#top-level-buttons-computed ytd-toggle-button-renderer:first-child button",
    ]);

  // The playlist's repeat button is labelled with what the NEXT press does.
  function readRepeat() {
    const b = loopButton();
    if (b) {
      if (Neco.labelIs(b, /turn off|desligar|desativar|desactivar/i)) return "Track";
      if (Neco.labelIs(b, /video|vídeo|this|one|uma/i)) return "Playlist";
      if (Neco.labelIs(b, /playlist|lista/i)) return "None";
    }
    const v = video();
    return v ? (v.loop ? "Track" : "None") : null;
  }

  function readShuffle() {
    const b = shuffleButton();
    return b ? Neco.ariaState(b) === true : null;
  }

  function readLiked() {
    const b = likeButton();
    const s = b && Neco.ariaState(b);
    return typeof s === "boolean" ? s : null;
  }

  Neco.site = {
    id: "youtube",
    roots: () => [document.querySelector("ytd-watch-metadata"), panel(), document.querySelector("#movie_player")],
    ad: () => !!document.querySelector("#movie_player.ad-showing, #movie_player.ad-interrupting"),
    read() {
      if (!/^\/(watch|shorts\/)/.test(location.pathname) || !video()) return null;
      return {
        title: Neco.text(document.querySelector("ytd-watch-metadata h1, h1.ytd-watch-metadata")),
        artist: Neco.text(document.querySelector("ytd-watch-metadata #owner #channel-name a, #owner-name a")),
        playing: !video().paused,
        shuffle: readShuffle(),
        repeat: readRepeat(),
        liked: readLiked(),
        volume: Neco.sliderValue(document.querySelector(".ytp-volume-panel")) ?? undefined,
      };
    },
    async act(action, value) {
      // Play / pause and seeking: the video itself (the bridge's fallback); skipping: its buttons.
      if (action === "next" || action === "previous") {
        const b = document.querySelector(action === "next" ? ".ytp-next-button" : ".ytp-prev-button");
        if (!Neco.usable(b) || b.offsetParent === null) return false;
        b.click();
        return true;
      }
      if (action === "volume") return Neco.setSlider(document.querySelector(".ytp-volume-panel"), Number(value) || 0);
      if (action === "mute") {
        if (video() && video().muted !== !!value) document.querySelector(".ytp-mute-button")?.click();
        return true;
      }
      if (action === "shuffle") return Neco.pressUntil(shuffleButton, readShuffle, !!value, 1);
      if (action === "repeat") {
        if (loopButton()) return Neco.pressUntil(loopButton, readRepeat, value, 3);
        const v = video();
        if (v) v.loop = value === "Track" || value === "Playlist";
        return true;
      }
      if (action === "like") {
        if (readLiked() === !!value) return true;
        const b = likeButton();
        if (!Neco.usable(b)) return false;
        b.click();
        return !!(await Neco.until(() => readLiked() === !!value, 1500));
      }
      return false;
    },
  };
})();
