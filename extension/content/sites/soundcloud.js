// SoundCloud. The bottom bar keeps its state in classes: m-shuffling on shuffle, m-none / m-one /
// m-all on repeat, sc-button-selected on the ♥ — the same in every language.
"use strict";

(() => {
  const controls = () => document.querySelector(".playControls");
  const shuffleButton = () => document.querySelector(".playControls .shuffleControl");
  const repeatButton = () => document.querySelector(".playControls .repeatControl");
  const likeButton = () => document.querySelector(".playControls .playbackSoundBadge__like, .playbackSoundBadge .sc-button-like");

  const readShuffle = () => {
    const b = shuffleButton();
    return b ? b.classList.contains("m-shuffling") : null;
  };
  const readRepeat = () => {
    const b = repeatButton();
    if (!b) return null;
    return b.classList.contains("m-one") ? "Track" : b.classList.contains("m-all") ? "Playlist" : "None";
  };
  const readLiked = () => {
    const b = likeButton();
    return b ? b.classList.contains("sc-button-selected") : null;
  };

  Neco.site = {
    id: "soundcloud",
    roots: () => [controls()],
    read() {
      const c = controls();
      const link = document.querySelector(".playbackSoundBadge__titleLink");
      if (!c || !link) return null;
      const play = document.querySelector(".playControls .playControl");
      const art = document.querySelector(".playbackSoundBadge__avatar .sc-artwork span, .playbackSoundBadge .image__full");
      const artUrl = art ? (getComputedStyle(art).backgroundImage.match(/url\("?(https:[^")]+)"?\)/) || [])[1] || "" : "";
      return {
        title: link.getAttribute("title") || Neco.text(link),
        artist: Neco.text(document.querySelector(".playbackSoundBadge__lightLink")),
        art: artUrl.replace(/-t\d+x\d+\./, "-t500x500."),
        playing: play ? play.classList.contains("playing") : undefined,
        position: Neco.clock(Neco.text(document.querySelector('.playbackTimeline__timePassed span[aria-hidden="true"]'))),
        length: Neco.clock(Neco.text(document.querySelector('.playbackTimeline__duration span[aria-hidden="true"]'))) || 0,
        canSeek: false,
        shuffle: readShuffle(),
        repeat: readRepeat(),
        liked: readLiked(),
      };
    },
    async act(action, value) {
      const control = { playpause: ".playControls__play", next: ".skipControl__next", previous: ".skipControl__previous" }[action];
      if (control) {
        const b = document.querySelector(".playControls " + control);
        if (!Neco.usable(b)) return false;
        b.click();
        return true;
      }
      if (action === "shuffle") return Neco.pressUntil(shuffleButton, readShuffle, !!value, 1);
      if (action === "repeat") return Neco.pressUntil(repeatButton, readRepeat, value, 3);
      if (action === "like") return Neco.pressUntil(likeButton, readLiked, !!value, 1);
      return false;
    },
  };
})();
