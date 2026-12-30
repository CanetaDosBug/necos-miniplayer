"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { load } = require("./fakes.js");

function button(label, id, checked) {
  return {
    label, checked, dataset: { testid: id }, clicks: 0,
    getAttribute(key) {
      if (key === "aria-label") return this.label;
      if (key === "aria-checked" && this.checked !== undefined) return String(this.checked);
      return null;
    },
    click() { this.clicks++; },
    closest() { return null; },
    getClientRects: () => [1],
  };
}

for (const pt of [false, true]) {
  test("Spotify signed-in controls and Save in, " + (pt ? "pt-BR" : "en"), async () => {
    const like = button(pt ? "Adicionar às músicas curtidas" : "Add to Liked Songs", undefined, false);
    const shuffle = button(pt ? "Ativar modo aleatório para AM" : "Enable Shuffle for AM");
    const repeat = button(pt ? "Ativar repetição" : "Enable repeat", "control-button-repeat", false);
    const buttons = [
      button(pt ? "Tocando agora" : "Now playing view", "cover-art-button"), like, shuffle,
      button(pt ? "Anterior" : "Previous", "control-button-skip-back"),
      button(pt ? "Pausar" : "Pause", "control-button-playpause"),
      button(pt ? "Próxima" : "Next", "control-button-skip-forward"), repeat,
    ];
    const bar = {
      querySelectorAll: () => buttons,
      querySelector: (s) => buttons.find((b) => b.dataset.testid && s.includes('"' + b.dataset.testid + '"')),
    };
    const done = button();
    done.textContent = pt ? "Concluído" : "Done";
    done.click = () => { like.checked = false; };
    const dialog = { querySelectorAll: () => [done] };
    const row = button("", undefined, true);
    row.textContent = pt ? "Músicas curtidasFixado" : "Liked SongsPinned";
    row.closest = (s) => s.includes('[role="dialog"]') && !pt ? dialog : null;
    row.parentElement = dialog;
    const hidden = { ...row, getClientRects: () => [] };
    const other = { ...row, textContent: "My Liked Songs archive" };
    const outside = { ...row };
    const unrelated = button();
    unrelated.textContent = "OK";
    let opened = false;
    like.click = () => { if (like.checked) opened = true; else like.checked = true; };
    const document = {
      querySelector(s) {
        if (s === '[data-testid="now-playing-bar"]') return bar;
        if (s === '[role="dialog"]') return hidden;
        if (s.includes("button[aria-label") && s.includes(pt ? "aleat" : "shuffle")) return shuffle;
        return bar.querySelector(s);
      },
      querySelectorAll(s) {
        if (s === "button") return [unrelated, done];
        if (s === '[role="dialog"]') return [hidden, dialog];
        return opened ? [outside, hidden, other, row] : [outside, hidden];
      },
    };
    const ctx = { document, navigator: { mediaSession: {} }, setTimeout };
    load("content/dom.js", ctx);
    load("content/sites/spotify.js", ctx);
    const { read, act } = ctx.Neco.site;
    assert.equal(read().playing, true);
    assert.equal(read().liked, false);
    assert.equal(read().shuffle, false);
    assert.equal(read().repeat, "None");
    shuffle.label = pt ? "Ativar modo aleatório inteligente" : "Enable Smart Shuffle for AM";
    assert.equal(read().shuffle, true);
    shuffle.label = pt ? "Desativar modo aleatório" : "Disable Shuffle for AM";
    assert.equal(read().shuffle, true);
    repeat.checked = true;
    repeat.label = pt ? "Repetir faixa" : "Repeat one";
    assert.equal(read().repeat, "Playlist");
    repeat.checked = "mixed";
    assert.equal(read().repeat, "Track");
    for (const action of ["previous", "playpause", "next"]) await act(action);
    assert.deepEqual(buttons.map((b) => b.clicks), [0, 0, 0, 1, 1, 1, 0]);
    assert.ok(await act("like", true));
    assert.ok(await act("like", false));
    assert.equal(row.clicks, 1);
    for (const el of [outside, hidden, other, unrelated]) assert.equal(el.clicks, 0);
    like.checked = undefined;
    assert.equal(read().liked, false);
    like.label = pt ? "Adicionar à playlist" : "Add to playlist";
    assert.equal(read().liked, true);
  });
}
