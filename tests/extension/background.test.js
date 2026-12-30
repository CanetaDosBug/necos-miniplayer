"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { load, event, port } = require("./fakes.js");
const manifest = require("../../extension/manifest.json");
const token = "ab".repeat(32);
const tick = () => new Promise((resolve) => setImmediate(resolve));
const song = { t: "tab", title: "Oceano", artist: "Djavan", site: "spotify", playing: true };

function worker(storage = {}) {
  const sockets = [], raised = [], timers = new Map();
  class Socket {
    static OPEN = 1;
    sent = [];
    constructor(url) {
      assert.equal(url, "ws://127.0.0.1:47811");
      sockets.push(this);
    }
    open() { this.readyState = 1; return this.onopen(); }
    send(json) { this.sent.push(JSON.parse(json)); }
    receive(msg) { this.onmessage({ data: JSON.stringify(msg) }); }
    close() { this.readyState = 3; this.onclose(); }
  }
  const api = {
    runtime: { onConnect: event(), getURL: (p) => "chrome-extension://neco/" + p, getManifest: () => manifest },
    action: { setBadgeText: async () => {} },
    alarms: { create() {}, onAlarm: event() },
    storage: { local: {
      get: async (defaults) => ({ ...defaults, ...storage }),
      set: async (values) => Object.assign(storage, values),
      remove: async (key) => delete storage[key],
    } },
    tabs: {
      query: async () => [{ id: 7, status: "complete", url: "https://open.spotify.com/track/1" }],
      update: async (id) => { raised.push(id); return { windowId: 42 }; },
    },
    windows: { update: async (id) => raised.push(id) },
  };
  const context = {
    chrome: api, navigator: { userAgent: "" }, WebSocket: Socket, setInterval() {},
    setTimeout(fn, ms) { timers.set(ms, fn); return ms; }, clearTimeout(ms) { timers.delete(ms); },
  };
  load("background.js", context);
  function attach(id) {
    const p = port(id);
    api.runtime.onConnect.emit(p);
    return p;
  }
  const popup = attach();
  return { attach, storage, sockets, timers, raised, popup, status: () => popup.sent.at(-1), context };
}

test("only a requested pairing can persist a token, wrong code retries and forgetting clears it", async () => {
  const { sockets: [ws], status, attach, popup, storage } = worker();
  const tab = attach(7);
  await ws.open();
  assert.equal(ws.sent[0].t, "hello");
  ws.receive({ t: "welcome", paired: false });
  ws.receive({ t: "paired", token });
  tab.onMessage.emit(song);
  ws.receive({ t: "cmd", tab: "7", action: "like", value: true });
  assert.equal(tab.sent.at(-1).t, "theme");
  assert.equal(status().status, "unpaired");
  tab.onMessage.emit({ t: "gone" });
  assert.equal(ws.sent.length, 1);
  popup.onMessage.emit({ t: "pair", code: "012345" });
  await tick();
  assert.equal(ws.sent.at(-1).code, "012345");
  ws.receive({ t: "pair-failed" });
  assert.ok(status().pairError);
  popup.onMessage.emit({ t: "pair", code: "123456" });
  await tick();
  ws.receive({ t: "paired", token });
  assert.equal(storage.token, token);
  assert.equal(status().status, "connected");
  assert.equal(status().pairError, false);
  assert.equal(tab.sent.at(-1).t, "resend");
  ws.receive({ t: "forgotten" });
  assert.equal(storage.token, undefined);
  assert.equal(status().status, "unpaired");
  assert.equal(tab.sent.at(-1).on, false);
});

test("reconnect and fresh worker restore settings and request fresh reports", async () => {
  const storage = { token, themeOn: false };
  for (let i = 0; i < 2; i++) {
    const { sockets, attach, timers, status } = worker(storage);
    const tab = attach(7);
    const ws = sockets[0];
    await ws.open();
    ws.receive({ t: "welcome", paired: true });
    tab.onMessage.emit(song);
    assert.equal(ws.sent.at(-1).tab, 7);
    ws.close();
    assert.equal(status().status, "no-app");
    assert.equal(tab.sent.at(-1).on, false);
    timers.get(2000)();
    const next = sockets[1];
    await next.open();
    assert.equal(next.sent[0].token, token);
    next.receive({ t: "welcome", paired: true });
    assert.equal(status().themeOn, false);
    assert.equal(tab.sent.at(-1).t, "resend");
    ws.receive({ t: "forgotten" });
    ws.onclose();
    assert.equal(status().status, "connected");
    assert.equal(storage.token, token);
  }
});

test("same-site tabs, replacement ports, missing scripts, moved windows and malformed commands", async () => {
  const { sockets: [ws], raised, popup, attach, status } = worker({ token });
  await ws.open();
  ws.receive(null);
  ws.receive({ t: "welcome", paired: "true" });
  assert.equal(status().status, "connecting");
  ws.receive({ t: "welcome", paired: true });
  assert.ok(status().reload);
  const old = attach(7);
  assert.equal(status().reload, false);
  old.onMessage.emit(song);
  const other = attach(8);
  other.onMessage.emit(song);
  const tab = attach(7);
  tab.onMessage.emit({ ...song, title: "Luz" });
  old.onMessage.emit(song);
  old.onDisconnect.emit();
  assert.equal(status().tabs.length, 2);
  assert.equal(status().tabs.find((t) => t.id === 7).title, "Luz");
  const count = popup.sent.length;
  other.onMessage.emit({ ...song, position: 5000 });
  assert.equal(popup.sent.length, count);
  for (const [action, value] of [["constructor"], ["like", "false"], ["repeat", "all"], ["volume", 2], ["seek", -1], ["raise", {}]])
    ws.receive({ t: "cmd", tab: "7", action, value });
  assert.equal(tab.sent.length, 1);
  assert.equal(raised.length, 0);
  ws.receive({ t: "cmd", tab: "7", action: "repeat", value: "Track" });
  assert.equal(tab.sent.at(-1).value, "Track");
  assert.equal(other.sent.length, 1);
  popup.onMessage.emit({ t: "raise", id: 7 });
  await tick();
  assert.deepEqual(raised, [7, 42]);
  tab.onDisconnect.emit();
  assert.deepEqual(ws.sent.at(-1), { t: "gone", tab: 7 });
});

test("only the bridge's CSS values and bounded base64 reach a tab", async () => {
  const { sockets: [ws], attach, popup } = worker({ token });
  const tab = attach(7);
  await ws.open();
  ws.receive({ t: "welcome", paired: true });
  const theme = { name: "Test", radius: 7.5, font: "Adwaita Sans", fontData: "AAEAAA==" };
  for (const key of "base bg bg2 surface highlight press text subtext accent accentText".split(" ")) theme[key] = "#ff8fab";
  ws.receive({ t: "theme", on: true, theme });
  assert.deepEqual(tab.sent.at(-1).theme, theme);
  popup.onMessage.emit({ t: "theme-on", on: false });
  assert.equal(tab.sent.at(-1).theme, null);
  popup.onMessage.emit({ t: "theme-on", on: true });
  assert.equal(tab.sent.at(-1).on, true);
  for (const bad of [{ base: "#fff; }" }, { accent: ["#ffffff"] }, { radius: "7" }, { radius: -1 }, { radius: 25 },
    { font: 'a");}' }, { fontData: "AA=A" }, { fontData: "AAA" }, { fontData: "A".repeat(819204) }]) {
    ws.receive({ t: "theme", on: true, theme: { ...theme, ...bad } });
    assert.equal(tab.sent.at(-1).theme, null);
  }
});

test("a stalled handshake times out, rejected credentials clear and a late pair cannot sign in", async () => {
  const { sockets, timers, storage, status, popup } = worker({ token });
  await sockets[0].open();
  timers.get(8000)();
  assert.equal(status().status, "no-app");
  popup.onMessage.emit({ t: "retry" });
  const ws = sockets[1];
  await ws.open();
  ws.receive({ t: "welcome", paired: false });
  assert.equal(storage.token, undefined);
  popup.onMessage.emit({ t: "pair", code: "000000" });
  ws.receive({ t: "paired", token: "short" });
  assert.equal(status().status, "unpaired");
  timers.get(8000)();
  ws.receive({ t: "paired", token });
  assert.equal(status().status, "no-app");
  assert.equal(storage.token, undefined);
});
