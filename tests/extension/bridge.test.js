"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { load, port } = require("./fakes.js");

function page() {
  const links = [], timers = new Map(), observed = new Set();
  const runtime = { id: "test", connect() { links.push(port(1)); return links.at(-1); } };
  const window = new EventTarget();
  window.top = window;
  const document = new EventTarget();
  document.querySelectorAll = () => [];
  document.documentElement = { removeAttribute() {} };
  document.getElementById = () => null;
  function timer(fn, ms) { timers.set(ms, fn); return ms; }
  function clear(id) { timers.delete(id); }
  const ctx = {
    chrome: { runtime }, window, document, navigator: {}, location: { href: "https://www.youtube.com/watch?v=stub" },
    MutationObserver: class {
      observe(root) { observed.add(root); }
      disconnect() { observed.clear(); }
    },
    setTimeout: timer, setInterval: timer, clearTimeout: clear, clearInterval: clear, AbortController,
  };
  load("content/dom.js", ctx);
  const site = ctx.Neco.site = {
    id: "youtube", roots: () => [document.bar], read: () => ({ title: document.bar.title, playing: true }),
    ad: () => document.bar.ad,
  };
  document.bar = { title: "First" };
  load("content/bridge.js", ctx);
  return { site, runtime, links, timers, observed, document };
}

test("navigation rebinds player roots, ads clear state, worker loss resends, orphan stops", () => {
  const { runtime, links, timers, observed, document } = page();
  const first = links[0];
  assert.equal(first.sent[0].title, "First");
  document.bar = { title: "Second" };
  document.dispatchEvent(new Event("yt-navigate-finish"));
  timers.get(180)();
  assert.deepEqual([...observed], [document.bar]);
  assert.equal(first.sent.at(-1).title, "Second");
  document.bar.ad = true;
  timers.get(5000)();
  assert.equal(first.sent.at(-1).t, "gone");
  document.bar.ad = false;
  first.onDisconnect.emit();
  timers.get(1000)();
  timers.delete(1000);
  assert.equal(links[1].sent[0].title, "Second");
  runtime.id = undefined;
  timers.get(5000)();
  document.dispatchEvent(new Event("play"));
  assert.equal(timers.size, 0);
  assert.equal(observed.size, 0);
});

test("two toggles serialize, slider drags skip obsolete targets, no command during ads", async () => {
  const { site, links: [link], document } = page();
  const calls = [];
  let finish;
  site.act = (action, value) => {
    calls.push(value);
    return new Promise((resolve) => { finish = () => resolve(true); });
  };
  const command = (action, value) => link.onMessage.emit({ t: "cmd", action, value });
  command("like", true);
  command("like", false);
  command("volume", .2);
  command("volume", .9);
  assert.deepEqual(calls, [true]);
  finish();
  await new Promise(setImmediate);
  assert.deepEqual(calls, [true, false]);
  finish();
  await new Promise(setImmediate);
  assert.deepEqual(calls, [true, false, .9]);
  finish();
  await new Promise(setImmediate);
  document.bar.ad = true;
  command("like", true);
  assert.equal(calls.length, 3);
});
