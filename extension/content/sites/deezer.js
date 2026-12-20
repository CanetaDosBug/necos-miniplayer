// Deezer (www.deezer.com). Not tested signed in: buttons by test id, then by label.
"use strict";

Neco.site = Neco.genericSite({
  id: "deezer",
  bar: ['[data-testid="player"]', "#page_player", ".player-bottom", 'div[class*="player-bottom"]'],
  title: ['[data-testid="item_title"]', ".track-title", ".marquee-content a"],
  artist: ['[data-testid="item_subtitle"]', ".track-artists", ".marquee-content a + a"],
  playpause: ['[data-testid="play_button_play"]', '[data-testid="play_button_pause"]', 'button[aria-label*="play" i]', 'button[aria-label*="pause" i]', 'button[aria-label*="reproduzir" i]', 'button[aria-label*="pausar" i]'],
  next: ['[data-testid="next_track_button"]', 'button[aria-label*="next" i]', 'button[aria-label*="próxima" i]'],
  previous: ['[data-testid="previous_track_button"]', 'button[aria-label*="previous" i]', 'button[aria-label*="anterior" i]'],
  shuffle: ['[data-testid="shuffle_button"]', 'button[aria-label*="shuffle" i]', 'button[aria-label*="aleat" i]'],
  repeat: ['[data-testid="repeat_button"]', '[data-testid="repeat_one_button"]', 'button[aria-label*="repeat" i]', 'button[aria-label*="repet" i]'],
  like: ['[data-testid="add_to_favorite_button"]', '[data-testid="favorite_button"]', 'button[aria-label*="favorit" i]', 'button[aria-label*="like" i]', 'button[aria-label*="curt" i]'],
});
