// Apple Music (music.apple.com). Not tested signed in. Favorites live in a menu: no ♥ here.
"use strict";

Neco.site = Neco.genericSite({
  id: "applemusic",
  bar: ["amp-chrome-player", ".chrome-player", '[data-testid="chrome-player"]'],
  title: ['[data-testid="lcd-title"]', ".lcd-meta__primary", ".lcd-title"],
  artist: ['[data-testid="lcd-subtitle"]', ".lcd-meta__secondary"],
  playpause: ["amp-playback-controls-play button", 'button[aria-label*="play" i]', 'button[aria-label*="pause" i]', 'button[aria-label*="reproduzir" i]', 'button[aria-label*="pausar" i]'],
  next: ["amp-playback-controls-item-skip.next button", 'button[aria-label*="next" i]', 'button[aria-label*="próxima" i]'],
  previous: ["amp-playback-controls-item-skip.previous button", 'button[aria-label*="previous" i]', 'button[aria-label*="anterior" i]'],
  shuffle: ["amp-playback-controls-shuffle button", 'button[aria-label*="shuffle" i]', 'button[aria-label*="aleat" i]'],
  repeat: ["amp-playback-controls-repeat button", 'button[aria-label*="repeat" i]', 'button[aria-label*="repet" i]'],
});
