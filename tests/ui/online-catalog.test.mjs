import assert from "node:assert/strict";
import test from "node:test";
import { loadCatalog, validCatalog } from "../../apps/desktop/ui/online-catalog.js";

function sampleCatalog(overrides = {}) {
  return {
    schema: 1,
    revision: "2026-12-02.test",
    mods: [{
      id: "bonus-standoff",
      order: 1,
      repo: "JamesGZM/machine-party-mod-manager",
      verified: true,
      version: "v0.2.0",
      minAppVersion: "0.2.9",
      minLoaderApi: 2,
      requires: [{id: "mpm-core", minVersion: "v0.2.0", maxVersion: "v0.3.0"}],
      aliases: ["standoff"],
      name: {"zh-CN": "暗枪分红", "zh-TW": "暗槍分紅", en: "Bonus Standoff"},
      summary: {"zh-CN": "暗枪分红", "zh-TW": "暗槍分紅", en: "Bonus Standoff"},
      detail: {"zh-CN": "暗枪分红", "zh-TW": "暗槍分紅", en: "Bonus Standoff"},
      ...overrides
    }]
  };
}

test("validCatalog accepts optional minAppVersion, minLoaderApi and requires[].maxVersion", () => {
  assert.equal(validCatalog(sampleCatalog()), true);
  assert.equal(validCatalog(sampleCatalog({minAppVersion: "0.2.9-rc1"})), true);
  assert.equal(validCatalog(sampleCatalog({minAppVersion: undefined, minLoaderApi: undefined, requires: undefined})), true);
});

test("validCatalog rejects malformed minAppVersion, minLoaderApi and requires[].maxVersion", () => {
  for (const bad of ["", " 0.2.9", "0.2.9 beta", 123, null]) {
    assert.equal(validCatalog(sampleCatalog({minAppVersion: bad})), false, String(bad));
  }
  for (const bad of [0, -1, 1.5, "2", null, Number.MAX_SAFE_INTEGER + 1]) {
    assert.equal(validCatalog(sampleCatalog({minLoaderApi: bad})), false, String(bad));
  }
  for (const bad of ["", "v0.2 0", 2, null]) {
    assert.equal(validCatalog(sampleCatalog({requires: [{id: "mpm-core", maxVersion: bad}]})), false, String(bad));
  }
});

test("validCatalog accepts optional legacyRepos string arrays and rejects malformed values", () => {
  assert.equal(validCatalog(sampleCatalog({legacyRepos: ["JamesGZM/machine-party-mod-manager"]})), true);
  assert.equal(validCatalog(sampleCatalog({legacyRepos: []})), true);
  assert.equal(validCatalog(sampleCatalog({legacyRepos: undefined})), true);
  for (const bad of ["JamesGZM/machine-party-mod-manager", [123], [null], null, {}]) {
    assert.equal(validCatalog(sampleCatalog({legacyRepos: bad})), false, JSON.stringify(bad));
  }
});

test("loadCatalog appends app and loaderApi query params when provided in clientInfo", async () => {
  const catalog = sampleCatalog();
  const seen = [];
  const request = async url => {
    seen.push(url);
    return Response.json(catalog);
  };
  await loadCatalog({}, request);
  await loadCatalog({}, request, undefined, {appVersion: "0.2.9", loaderApi: 2});
  await loadCatalog({}, request, undefined, {appVersion: "0.2.9-rc1", loaderApi: 3});
  await loadCatalog({}, request, undefined, {appVersion: "", loaderApi: 0});
  await loadCatalog({}, request, undefined, {appVersion: "0.2.9", loaderApi: null});
  await loadCatalog({}, request, undefined, {appVersion: "0.2.9", loaderApi: Number.NaN});

  assert.deepEqual(seen, [
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1",
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1&app=0.2.9&loaderApi=2",
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1&app=0.2.9-rc1&loaderApi=3",
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1",
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1&app=0.2.9",
    "https://machineparty.ailaogong.men/v1/catalog.json?inventory=id&prepare=1&app=0.2.9"
  ]);
});

function installDialogTestEnv() {
  const storage = new Map();
  globalThis.localStorage = {
    getItem: key => storage.get(key) ?? null,
    setItem: (key, value) => storage.set(key, value),
    removeItem: key => storage.delete(key)
  };
  globalThis.window = {__TAURI__: {core: {}}};
  const makeNode = (tag = "div") => ({
    tag,
    className: "",
    textContent: "",
    dataset: {},
    style: {setProperty() {}},
    classList: {add() {}, remove() {}, toggle() {}, contains() { return false; }},
    children: [],
    get childElementCount() { return this.children.length; },
    matches: sel => sel === ".btn" && tag === "button",
    append(...items) {
      for (const item of items) {
        if (typeof item === "string") this.textContent += item;
        else this.children.push(item);
      }
    },
    prepend(...items) { this.children.unshift(...items); },
    replaceChildren(...items) { this.children = items; },
    setAttribute() {},
    addEventListener() {},
    removeEventListener() {},
    remove() {},
    onclick: null
  });
  const title = makeNode("h2");
  const body = makeNode("div");
  const dialog = {
    open: false,
    showModal() { this.open = true; },
    close() { this.open = false; },
    addEventListener() {},
    removeEventListener() {}
  };
  globalThis.document = {
    querySelector(sel) {
      if (sel === "dialog[open]") return dialog.open ? dialog : null;
      return {"dialog": dialog, "#dialogTitle": title, "#dialogBody": body}[sel] ?? makeNode();
    },
    createElement: makeNode,
    createElementNS: () => makeNode("svg")
  };
  return {dialog, title, body};
}

test("loaderApiVersion handles external/null apiVersion cleanly and mod-dialogs surfaces update feedback and gates migrateLoader", async () => {
  const {dialog, title, body} = installDialogTestEnv();
  const {state} = await import("../../apps/desktop/ui/state.js");
  const {loaderApiVersion} = await import("../../apps/desktop/ui/mod-helpers.js");
  const {details, requestManagerUpdate} = await import("../../apps/desktop/ui/mod-dialogs.js");

  state.locale = "en";
  state.appVersion = "0.2.8";
  state.loaderApiVersion = 2;

  // External loader with omitted/null apiVersion must never produce undefined or NaN.
  state.lastScan = {loader: {kind: "external"}};
  assert.equal(loaderApiVersion(), 2);
  state.lastScan = {loader: {kind: "external", apiVersion: null}};
  assert.equal(loaderApiVersion(), 2);
  state.loaderApiVersion = Number.NaN;
  assert.equal(loaderApiVersion(), 2);
  state.loaderApiVersion = 2;
  state.lastScan = {loader: {kind: "builtin", apiVersion: 3}};
  assert.equal(loaderApiVersion(), 3);

  const mod = {
    id: "future-mod",
    repo: "JamesGZM/machine-party-mod-manager",
    version: "v1.0.0",
    verified: true,
    minAppVersion: "0.3.0",
    package: {sha256: "a".repeat(64), mirrorApproved: true, filename: "future-mod-1.0.0.zip"},
    name: {"zh-CN": "未来模组", "zh-TW": "未來模組", en: "Future Mod"},
    summary: {"zh-CN": "摘要", "zh-TW": "摘要", en: "Summary"},
    detail: {"zh-CN": "详情", "zh-TW": "詳情", en: "Detail"}
  };
  state.mods = [mod];
  state.pinned = [mod];
  state.modStates = {"future-mod": "legacyInstalled"};
  state.release = undefined;
  state.checking = false;
  state.installing = false;

  // Incompatible legacyInstalled mod must NOT render migrateLoader button.
  details(mod);
  const collectText = node => [node.textContent, ...(node.children || []).flatMap(collectText)].join(" ");
  assert.equal(collectText(body).includes("Switch to loader installation"), false);

  // Compatible legacyInstalled mod still offers migrateLoader button.
  state.appVersion = "0.3.0";
  details(mod);
  assert.equal(collectText(body).includes("Switch to loader installation"), true);

  // Clicking "Update manager" when no release is available surfaces visible feedback dialog.
  state.appVersion = "0.2.8";
  dialog.open = false;
  window.__TAURI__.core.invoke = async command => {
    assert.equal(command, "check_app_update");
    return null;
  };
  await requestManagerUpdate(mod);
  assert.equal(dialog.open, true);
  assert.match(title.textContent, /Update manager.*Future Mod/);
  assert.match(collectText(body), /Requires manager v0\.3\.0\+/);
  assert.match(collectText(body), /up to date/i);

  // Offline error shows error message and Retry button.
  dialog.open = false;
  window.__TAURI__.core.invoke = async () => { throw Error("network down"); };
  await requestManagerUpdate(mod);
  assert.equal(dialog.open, true);
  assert.match(collectText(body), /Could not check for updates/);
  assert.match(collectText(body), /Retry/);

  // Unsupported platform (macOS) surfaces visible unsupportedPlatform message.
  dialog.open = false;
  window.__TAURI__.core.invoke = async () => { throw "unsupportedPlatform"; };
  await requestManagerUpdate(mod);
  assert.equal(dialog.open, true);
  assert.match(collectText(body), /unavailable on this platform/i);
});
