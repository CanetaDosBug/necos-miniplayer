// Apple Music (music.apple.com). Not tested signed in. Favorites live in a menu: no ♥ here.
"use strict";

Neco.site = Neco.genericSite({
  id: "applemusic",
  bar: ["amp-chrome-player", ".chrome-player", '[data-testid="chrome-player"]'],
  title: ['[data-testid="lcd-title"]', ".lcd-meta__primary", ".lcd-title"],
  artist: ['[data-testid="lcd-subtitle"]', ".lcd-meta__secondary"],
  shuffle: ["amp-playback-controls-shuffle button", 'button[aria-label*="shuffle" i]', 'button[aria-label*="aleat" i]'],
  repeat: ["amp-playback-controls-repeat button", 'button[aria-label*="repeat" i]', 'button[aria-label*="repet" i]'],
});
