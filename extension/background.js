// The extension's link to Neco's Miniplayer: a WebSocket to the app on this computer only
// (127.0.0.1), never to any server. Music tabs report here; the app's commands go to them.
"use strict";

const api = globalThis.browser ?? globalThis.chrome;
const APP_URL = "ws://127.0.0.1:47811";

let ws = null;
let browserLabel = "";
let status = "connecting"; // connecting · no-app · unpaired · connected
let pairError = false;
let retryMs = 2000;
let retryTimer = null;
let theme = null;
let themeOn = true;
let pairing = false;
let pairTimer = null;
const tabs = new Map(); // tab id → {port, state}
const popups = new Set();

async function browserName() {
  try {
    if (api.runtime.getBrowserInfo) return (await api.runtime.getBrowserInfo()).name; // Firefox and forks
  } catch (e) {}
  if (navigator.brave && (await navigator.brave.isBrave().catch(() => false))) return "Brave";
  const brands = (navigator.userAgentData && navigator.userAgentData.brands) || [];
  const named = brands.map((b) => b.brand).find((b) => !/not.a.brand|chromium/i.test(b));
  if (named) return named.replace(/^Google /, "");
  return /Edg\//.test(navigator.userAgent) ? "Edge" : /OPR\//.test(navigator.userAgent) ? "Opera" : "Chromium";
}

// Neither side says the pairing key: each signs the numbers the other made up. So a program that
// takes the app's port while it is closed can't pass for it, nor learn anything from the greeting.
const hex = (bytes) => Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");
const utf8 = (text) => new TextEncoder().encode(text);
async function keyOf(token) {
  const hash = hex(await crypto.subtle.digest("SHA-256", utf8(token))); // what the app keeps of it
  return crypto.subtle.importKey("raw", utf8(hash), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
}
const sign = async (key, text) => hex(await crypto.subtle.sign("HMAC", key, utf8(text)));

function post(port, msg) {
  try {
    port.postMessage(msg);
  } catch (e) {} // its disconnect event may still be in flight
}

function refresh() {
  if (!popups.size) return;
  const songs = [];
  for (const [id, { state }] of tabs) {
    if (status !== "connected" || !state) continue;
    const { site, title, artist, playing } = state;
    songs.push({ id, site, title, artist, playing });
  }
  for (const popup of popups) {
    post(popup.port, {
      status, pairError, pairing, themeOn, themeName: theme?.name || "", tabs: songs,
      reload: popup.active !== undefined && !tabs.has(popup.active),
    });
  }
}

function setStatus(s) {
  status = s;
  clearTimeout(pairTimer);
  pairing = pairError = false;
  api.action.setBadgeText({ text: s === "unpaired" ? "!" : "" }).catch(() => {});
  if (s !== "connected") {
    theme = null;
    paintTabs();
  }
  refresh();
}

function send(msg) {
  if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify(msg));
}

function connect() {
  if (ws) return;
  clearTimeout(retryTimer);
  let socket;
  try {
    socket = new WebSocket(APP_URL);
  } catch (e) {
    return retry();
  }
  ws = socket;
  let greeted = false;
  let key;
  let nonce;
  const timeout = setTimeout(() => socket.close(), 8000);
  socket.onopen = async () => {
    try {
      const settings = await api.storage.local.get({ token: "", themeOn: true });
      browserLabel ||= await browserName();
      if (socket !== ws || socket.readyState !== WebSocket.OPEN) return;
      themeOn = settings.themeOn;
      const hello = { t: "hello", browser: browserLabel, ext: api.runtime.getManifest().version };
      if (settings.token) {
        key = await keyOf(settings.token);
        hello.id = await sign(key, "id");
      }
      hello.nonce = nonce = hex(crypto.getRandomValues(new Uint8Array(32)));
      if (socket === ws) send(hello);
    } catch (e) {
      socket.close();
    }
  };
  socket.onmessage = async ({ data }) => {
    if (socket !== ws || typeof data !== "string" || data.length > 900000) return;
    let msg;
    try {
      msg = JSON.parse(data);
    } catch (e) {
      return;
    }
    if (typeof msg?.t !== "string") return;
    if (!greeted) {
      if (!nonce || msg.t !== "welcome" || typeof msg.paired !== "boolean") return;
      greeted = true;
      clearTimeout(timeout);
      if (!msg.paired || !key) {
        // The key is kept all the same: whoever answered hasn't shown to be the app.
        retryMs = 2000;
        return setStatus("unpaired");
      }
      const nonces = `${nonce} ${msg.nonce}`;
      const real = msg.proof === (await sign(key, "app " + nonces));
      const proof = await sign(key, "browser " + nonces);
      if (socket !== ws) return;
      if (!real) return socket.close();
      retryMs = 2000;
      send({ t: "proof", proof });
      connected();
      return;
    }
    onApp(msg);
  };
  socket.onclose = () => {
    clearTimeout(timeout);
    if (socket !== ws) return;
    ws = null;
    retry();
  };
}

function retry() {
  setStatus("no-app");
  retryTimer = setTimeout(connect, retryMs);
  retryMs = Math.min(retryMs * 2, 30000);
}

function connected() {
  setStatus("connected");
  for (const { port } of tabs.values()) post(port, { t: "resend" });
}

// BrowserBridge sends opaque RGB colors and at most 600 KiB of bundled font data.
function validTheme(t) {
  const colors = ["base", "bg", "bg2", "surface", "highlight", "press", "text", "subtext", "accent", "accentText"];
  if (!t || !colors.every((key) => typeof t[key] === "string" && /^#[\da-f]{6}$/i.test(t[key]))) return false;
  if (!Number.isFinite(t.radius) || t.radius < 0 || t.radius > 24 || typeof t.name !== "string") return false;
  if (t.font !== undefined && (typeof t.font !== "string" || !/^[\p{L}\p{M}\d ._-]{1,128}$/u.test(t.font))) return false;
  if (t.fontData !== undefined) {
    const data = t.fontData;
    if (!t.font || typeof data !== "string" || data.length > 819200 || data.length % 4 || !/^[a-zA-Z0-9+/]+={0,2}$/.test(data)) return false;
  }
  return true;
}

function validCommand({ action, value }) {
  switch (action) {
    case "playpause": case "next": case "previous": case "report": case "raise": return value == null;
    case "shuffle": case "like": case "mute": return typeof value === "boolean";
    case "repeat": return ["None", "Playlist", "Track"].includes(value);
    case "seek": return Number.isSafeInteger(value) && value >= 0;
    case "volume": return Number.isFinite(value) && value >= 0 && value <= 1;
    default: return false;
  }
}

function onApp(msg) {
  if (msg.t === "forgotten" && status === "connected") {
    api.storage.local.remove("token");
    setStatus("unpaired");
  } else if (msg.t === "paired" && pairing && typeof msg.token === "string" && /^[a-f0-9]{64}$/.test(msg.token)) {
    const socket = ws;
    api.storage.local.set({ token: msg.token }).catch(() => socket.close());
    connected();
  } else if (msg.t === "pair-failed" && pairing) {
    clearTimeout(pairTimer);
    pairing = false;
    pairError = true;
    refresh();
  } else if (status !== "connected") {
    return;
  } else if (msg.t === "theme" && typeof msg.on === "boolean") {
    theme = msg.on && validTheme(msg.theme) ? msg.theme : null;
    paintTabs();
    refresh();
  } else if (msg.t === "cmd" && validCommand(msg) && typeof msg.tab === "string" && /^\d{1,10}$/.test(msg.tab)) {
    const id = Number(msg.tab);
    const tab = tabs.get(id);
    if (!tab?.state) return;
    if (msg.action === "raise") raise(id);
    else post(tab.port, { t: "cmd", action: msg.action, value: msg.value, title: msg.title, artist: msg.artist });
  }
}

async function raise(id) {
  if (!tabs.get(id)?.state) return;
  try {
    // A tab can move to another window after the content script connects.
    const tab = await api.tabs.update(id, { active: true });
    await api.windows.update(tab.windowId, { focused: true });
  } catch (e) {} // closed in the meantime
}

function paintTabs() {
  for (const { port } of tabs.values()) paint(port);
}

function paint(port) {
  const url = port.sender.url;
  if (url && !/^https:\/\/(open\.spotify\.com|music\.youtube\.com)\//.test(url)) return;
  const on = themeOn && !!theme;
  post(port, { t: "theme", on, theme: on ? theme : null });
}

function musicTab(port) {
  const id = port.sender.tab.id;
  const tab = { port, state: null };
  const previous = tabs.get(id);
  tabs.set(id, tab);
  if (previous?.state && status === "connected") send({ t: "gone", tab: id });
  paint(port);
  refresh();
  port.onMessage.addListener((msg) => {
    if (tabs.get(id) !== tab) return;
    const old = tab.state;
    if (msg.t === "tab") {
      tab.state = msg;
      if (status === "connected") send({ ...msg, tab: id });
      if (old && ["site", "title", "artist", "playing"].every((key) => old[key] === msg[key])) return;
    } else if (msg.t === "gone" && old) {
      tab.state = null;
      if (status === "connected") send({ t: "gone", tab: id });
    } else return;
    refresh();
  });
  port.onDisconnect.addListener(() => {
    if (tabs.get(id) !== tab) return;
    tabs.delete(id);
    if (tab.state && status === "connected") send({ t: "gone", tab: id });
    refresh();
  });
}

function openPopup(port) {
  const popup = { port };
  popups.add(popup);
  port.onDisconnect.addListener(() => popups.delete(popup));
  refresh();
  // activeTab is granted only when the user opens the popup. A loaded page with no
  // content port can predate installation, unlike a connected tab with no song yet.
  api.tabs.query({ active: true, currentWindow: true }).then(([tab]) => {
    const matches = api.runtime.getManifest().content_scripts.flatMap((c) => c.matches);
    if (tab?.status === "complete" && matches.some((pattern) => tab.url?.startsWith(pattern.slice(0, -1)))) {
      popup.active = tab.id;
      refresh();
    }
  }).catch(() => {});
  port.onMessage.addListener((msg) => {
    if (msg.t === "pair" && status === "unpaired" && !pairing && typeof msg.code === "string" && /^\d{6}$/.test(msg.code)) {
      pairing = true;
      pairError = false;
      refresh();
      const socket = ws;
      pairTimer = setTimeout(() => socket.close(), 8000);
      send({ t: "pair", code: msg.code, browser: browserLabel });
    } else if (msg.t === "theme-on" && typeof msg.on === "boolean") {
      themeOn = msg.on;
      api.storage.local.set({ themeOn });
      paintTabs();
      refresh();
    } else if (msg.t === "retry" && status === "no-app") {
      retryMs = 2000;
      setStatus("connecting");
      connect();
    } else if (msg.t === "raise") {
      raise(msg.id);
    }
  });
}

api.runtime.onConnect.addListener((port) => {
  if (port.name === "neco-tab" && port.sender?.tab) musicTab(port);
  // By its address, not by "has no tab": some browsers open the popup as a page of its own.
  else if (port.name === "neco-popup" && port.sender?.url?.startsWith(api.runtime.getURL("popup/"))) openPopup(port);
  else return;
  connect();
});

// Timers die with the worker. An alarm wakes it even if no music tabs are open.
api.alarms.create("neco-keepalive", { periodInMinutes: 0.5 });
api.alarms.onAlarm.addListener(({ name }) => {
  if (name === "neco-keepalive") connect();
});
setInterval(() => send({ t: "ping" }), 20000);
connect();
