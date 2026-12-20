// Tidal (listen.tidal.com). Not tested signed in: buttons by data-test, then by label.
"use strict";

Neco.site = Neco.genericSite({
  id: "tidal",
  bar: ['[data-test="footer-player"]', "#footerPlayer", 'div[class*="footerPlayer"]'],
  title: ['[data-test="footer-track-title"]', 'a[data-test="footer-track-title"]'],
  artist: ['[data-test="grid-item-detail-text-title-artist"]', '[data-test="footer-artist"]'],
  shuffle: ['button[data-test="shuffle"]', 'button[aria-label*="shuffle" i]', 'button[aria-label*="aleat" i]'],
  repeat: ['button[data-test="repeat"]', 'button[aria-label*="repeat" i]', 'button[aria-label*="repet" i]'],
  like: ['button[data-test="footer-favorite-button"]', 'button[data-test="favorite-button"]', 'button[aria-label*="favorit" i]', 'button[aria-label*="collection" i]'],
});
