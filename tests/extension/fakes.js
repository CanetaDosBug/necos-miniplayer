"use strict";
const fs = require("node:fs");
const vm = require("node:vm");

function load(file, context) {
  vm.runInNewContext(fs.readFileSync(require.resolve("../../extension/" + file), "utf8"), context, { filename: file });
}

function event() {
  let listener;
  return { addListener(fn) { listener = fn; }, emit(...args) { return listener(...args); } };
}

function port(id) {
  const sent = [];
  return {
    name: id ? "neco-tab" : "neco-popup",
    sender: id ? { tab: { id, windowId: 1 } } : { url: "chrome-extension://neco/popup/popup.html" },
    onMessage: event(), onDisconnect: event(), sent,
    postMessage(msg) { sent.push(structuredClone(msg)); },
  };
}

module.exports = { load, event, port };
