// The extension's link to Neco's Miniplayer: a WebSocket to the app on this computer only
// (127.0.0.1), never to any server. Music tabs report here; the app's commands go to them.
"use strict";

const api = globalThis.browser ?? globalThis.chrome;
const APP_URL = "ws://127.0.0.1:47811";

let ws = null;
let status = "connecting"; // connecting · no-app · unpaired · connected
let pairError = false;
let retryMs = 2000;
let retryTimer = null;
let theme = { on: false, theme: null };
const tabs = new Map(); // tab id → {port, state}

async function settings() {
  const s = await api.storage.local.get({ token: "", themeOn: true });
  return s;
}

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

function setStatus(s) {
  status = s;
  api.action.setBadgeText({ text: s === "connected" ? "" : s === "unpaired" ? "!" : "" }).catch(() => {});
  api.action.setBadgeBackgroundColor({ color: "#b07cff" }).catch(() => {});
  api.runtime.sendMessage({ t: "status-changed" }).catch(() => {});
}

function send(msg) {
  if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(msg));
}

function connect() {
  clearTimeout(retryTimer);
  retryTimer = null;
  if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) return;
  let socket;
  try {
    socket = new WebSocket(APP_URL);
  } catch (e) {
    return retry();
  }
  ws = socket;
  socket.onopen = async () => {
    retryMs = 2000;
    const { token } = await settings();
    socket.send(JSON.stringify({ t: "hello", token, browser: await browserName(), ext: api.runtime.getManifest().version }));
  };
  socket.onmessage = (ev) => {
    let msg;
    try {
      msg = JSON.parse(ev.data);
    } catch (e) {
      return;
    }
    onApp(msg);
  };
  socket.onclose = () => {
    if (ws === socket) ws = null;
    setStatus("no-app");
    paintTabs(false);
    retry();
  };
  socket.onerror = () => {}; // onclose follows
}

function retry() {
  if (retryTimer) return;
  retryTimer = setTimeout(connect, retryMs);
  retryMs = Math.min(retryMs * 2, 30000);
}

async function onApp(msg) {
  if (msg.t === "welcome") {
    setStatus(msg.paired ? "connected" : "unpaired");
    if (msg.paired) for (const t of tabs.values()) t.port.postMessage({ t: "resend" });
  } else if (msg.t === "paired") {
    await api.storage.local.set({ token: msg.token });
    pairError = false;
    setStatus("connected");
    for (const t of tabs.values()) t.port.postMessage({ t: "resend" });
  } else if (msg.t === "pair-failed") {
    pairError = true;
    api.runtime.sendMessage({ t: "status-changed" }).catch(() => {});
  } else if (msg.t === "forgotten") {
    await api.storage.local.set({ token: "" });
    setStatus("unpaired");
  } else if (msg.t === "theme") {
    theme = { on: !!msg.on, theme: msg.theme || null };
    paintTabs(true);
  } else if (msg.t === "cmd") {
    const id = Number(msg.tab);
    const t = tabs.get(id);
    if (!t) return;
    if (msg.action === "raise") {
      // The player's "open the music app": bring this tab (and its window) to the front.
      api.tabs.update(id, { active: true }).catch(() => {});
      if (t.port.sender.tab.windowId !== undefined) api.windows.update(t.port.sender.tab.windowId, { focused: true }).catch(() => {});
      return;
    }
    t.port.postMessage({ t: "cmd", action: msg.action, value: msg.value });
  }
}

async function paintTabs(connected) {
  const { themeOn } = await settings();
  const on = connected && themeOn && theme.on && !!theme.theme;
  for (const t of tabs.values()) t.port.postMessage({ t: "theme", on, theme: on ? theme.theme : null });
}

// ---- the music tabs ----
api.runtime.onConnect.addListener((port) => {
  if (port.name !== "neco-tab" || !port.sender || !port.sender.tab) return;
  const id = port.sender.tab.id;
  tabs.set(id, { port, state: null });
  connect();
  paintTabs(status === "connected");
  port.onMessage.addListener((msg) => {
    const t = tabs.get(id);
    if (!t) return;
    if (msg.t === "tab") {
      t.state = msg;
      if (status === "connected") send({ ...msg, tab: id });
    } else if (msg.t === "gone") {
      t.state = null;
      send({ t: "gone", tab: id });
    }
  });
  port.onDisconnect.addListener(() => {
    tabs.delete(id);
    send({ t: "gone", tab: id });
  });
});

// ---- the popup ----
api.runtime.onMessage.addListener((msg, sender, reply) => {
  if (msg.t === "status") {
    settings().then(({ themeOn }) =>
      reply({
        status,
        pairError,
        themeOn,
        themeName: theme.theme ? theme.theme.name : "",
        tabs: [...tabs.values()].filter((t) => t.state).map((t) => ({ site: t.state.site, title: t.state.title, artist: t.state.artist, playing: t.state.playing })),
      }),
    );
    return true;
  }
  if (msg.t === "pair") {
    pairError = false;
    browserName().then((browser) => send({ t: "pair", code: String(msg.code || "").replace(/\D/g, ""), browser }));
  } else if (msg.t === "theme-on") {
    api.storage.local.set({ themeOn: !!msg.on }).then(() => paintTabs(status === "connected"));
  } else if (msg.t === "retry") {
    retryMs = 2000;
    connect();
  }
  return false;
});

// Wakes the background now and then, so the link comes back after the app (re)starts.
api.alarms.create("neco-keepalive", { periodInMinutes: 0.5 });
api.alarms.onAlarm.addListener(() => {
  connect();
  send({ t: "ping" });
});
setInterval(() => send({ t: "ping" }), 20000);
connect();
