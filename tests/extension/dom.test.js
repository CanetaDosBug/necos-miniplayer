"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
require("../../extension/content/dom.js");

test("clock reads elapsed and remaining time, rejects impossible fields", () => {
  for (const [text, value] of [[" 1:23 ", 83000], ["1:02:03", 3723000], ["-0:42", -42000], ["90:00", 5400000],
    ["0:00", 0], ["LIVE", null], ["1:2", null], ["1:60", null], ["1:60:00", null], [null, null]])
    assert.equal(Neco.clock(text), value);
});

test("pressUntil follows a replaced button, stops on target, disabled or stuck", async () => {
  const states = ["None", "Playlist", "Track"];
  let i = 0;
  const read = () => states[i % 3];
  const button = () => ({ getAttribute: () => null, click: () => i++ });
  assert.equal(await Neco.pressUntil(button, read, "Track"), true);
  assert.equal(i, 2);
  assert.equal(await Neco.pressUntil(button, read, "Track"), true);
  assert.equal(await Neco.pressUntil({ disabled: true }, read, "None"), false);
  assert.equal(await Neco.pressUntil(button, read, "Playlist", 1), false);
  assert.equal(i, 3);
  let clicks = 0;
  assert.equal(await Neco.pressUntil({ ...button(), click: () => clicks++ }, read, "Track"), false);
  assert.equal(clicks, 1);
});

test("slider sends only needed steps, yields, and stops on a missing or stuck control", async () => {
  globalThis.KeyboardEvent = class { constructor(type, options) { Object.assign(this, options); } };
  let now = 50, presses = 0, step = 5;
  const el = {
    getAttribute: (key) => key === "aria-valuenow" ? (now === null ? null : String(now)) : key === "aria-valuemax" ? "100" : null,
    dispatchEvent(e) { presses++; now += e.key === "ArrowRight" ? step : -step; },
  };
  assert.equal(await Neco.setSlider(el, .5), true);
  assert.equal(presses, 0);
  const change = Neco.setSlider(el, .63);
  assert.ok(presses <= 1);
  assert.equal(await change, true);
  assert.equal(now, 65);
  await Neco.setSlider(el, .54);
  assert.equal(now, 55);
  step = 0;
  assert.equal(await Neco.setSlider(el, 0), false);
  now = null;
  assert.equal(await Neco.setSlider(el, .9), false);
});

test("a paused, longer preview cannot replace the playing media element", () => {
  const playing = { duration: 30, paused: false };
  globalThis.document = { querySelectorAll: () => [playing, { duration: 400, paused: true }] };
  assert.equal(Neco.mediaElement(), playing);
});
