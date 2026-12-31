import test from "node:test";
import assert from "node:assert/strict";
import { batchMatches } from "../../apps/desktop/ui/batch.js";
import {
  catalogCategories, dependencyNeedsUpgrade, dependentsOf, isLibraryMod, modCompatibility,
  requiredMaxVersion, requiredMinVersion, resolveDependencies, visibleMods
} from "../../apps/desktop/ui/catalog.js";
import { locales, messages } from "../../apps/desktop/ui/languages.js";
import { catalogAction, modAction } from "../../apps/desktop/ui/mod-action.js";
import { validCatalog } from "../../apps/desktop/ui/online-catalog.js";

test("resolveDependencies orders topological DAG and rejects cycles, missing and old versions", () => {
  const mods = [
    {id: "mpm-core", order: 1, role: "library", version: "v0.2.0", requires: []},
    {id: "mid", order: 2, role: "library", version: "v0.1.0", requires: [{id: "mpm-core", minVersion: "v0.1.0"}]},
    {id: "leaf", order: 3, version: "v0.1.0", requires: [{id: "mid"}, {id: "mpm-core", minVersion: "v0.2.0"}]}
  ];
  assert.equal(isLibraryMod(mods[0]), true);
  assert.equal(isLibraryMod(mods[2]), false);

  const ok = resolveDependencies("leaf", mods);
  assert.equal(ok.error, undefined);
  assert.deepEqual(ok.order.map(m => m.id), ["mpm-core", "mid", "leaf"]);

  assert.equal(resolveDependencies("leaf", mods.slice(1)).error, "dependencyMissing");
  assert.equal(resolveDependencies("leaf", [
    {id: "mpm-core", order: 1, role: "library", version: "v0.1.0", requires: []},
    ...mods.slice(1)
  ]).error, "dependencyVersion");
  assert.equal(resolveDependencies("a", [
    {id: "a", order: 1, version: "v0.1.0", requires: [{id: "b"}]},
    {id: "b", order: 2, version: "v0.1.0", requires: [{id: "a"}]}
  ]).error, "dependencyCycle");
});

test("dependentsOf finds installed mods requiring a library mod", () => {
  const mods = [
    {id: "mpm-core", role: "library", requires: []},
    {id: "game-a", requires: [{id: "mpm-core"}]},
    {id: "game-b", requires: []}
  ];
  assert.deepEqual(dependentsOf("mpm-core", mods, ["mpm-core", "game-a", "game-b"]).map(m => m.id), ["game-a"]);
});

test("validCatalog accepts optional role and requires and rejects malformed entries", () => {
  const base = {
    schema: 1,
    revision: "2026-11-23.test",
    mods: [{
      id: "mpm-core",
      order: 1,
      repo: "JamesGZM/machine-party-mod-manager",
      verified: false,
      role: "library",
      requires: [],
      aliases: ["core"],
      name: {"zh-CN": "核心", "zh-TW": "核心", en: "Core"},
      summary: {"zh-CN": "核心", "zh-TW": "核心", en: "Core"},
      detail: {"zh-CN": "核心", "zh-TW": "核心", en: "Core"}
    }]
  };
  assert.equal(validCatalog(base), true);
  assert.equal(validCatalog({...base, mods: [{...base.mods[0], role: "unknown"}]}), false);
  assert.equal(validCatalog({...base, mods: [{...base.mods[0], requires: [{id: "Bad ID"}]}]}), false);
});

test("visibleMods and catalogCategories hide library mods from player-facing browse views", () => {
  const mods = [
    {id: "mpm-core", role: "library", category: "library", name: {"zh-CN": "核心", "zh-TW": "核心", en: "Core"}},
    {id: "bonus-standoff", category: "game", name: {"zh-CN": "暗枪分红", "zh-TW": "暗槍分紅", en: "Bonus Standoff"}}
  ];
  assert.deepEqual(catalogCategories(mods), ["game"]);
  assert.deepEqual(visibleMods(mods, {}).map(m => m.id), ["bonus-standoff"]);
  assert.deepEqual(visibleMods(mods, {includeLibraries: true}).map(m => m.id), ["mpm-core", "bonus-standoff"]);
});

test("requiredMinVersion and dependencyNeedsUpgrade use transitive diamond max minVersion and auto-upgrade libraries", () => {
  const mods = [
    {id: "helper-lib", order: 1, role: "library", version: "v0.3.0", requires: []},
    {id: "mid", order: 2, role: "library", version: "v0.1.0", requires: [{id: "helper-lib", minVersion: "v0.2.0"}]},
    {id: "leaf", order: 3, version: "v0.1.0", requires: [{id: "mid"}, {id: "helper-lib", minVersion: "v0.1.0"}]},
    {id: "helper-normal", order: 4, version: "v0.3.0", requires: []},
    {id: "mid-n", order: 5, version: "v0.1.0", requires: [{id: "helper-normal", minVersion: "v0.2.0"}]},
    {id: "leaf-n", order: 6, version: "v0.1.0", requires: [{id: "mid-n"}, {id: "helper-normal", minVersion: "v0.1.0"}]}
  ];
  const libOrder = resolveDependencies("leaf", mods).order;
  assert.equal(requiredMinVersion("helper-lib", libOrder), "v0.2.0");
  assert.equal(dependencyNeedsUpgrade(mods[0], "v0.2.0", libOrder), true);

  const normalOrder = resolveDependencies("leaf-n", mods).order;
  assert.equal(requiredMinVersion("helper-normal", normalOrder), "v0.2.0");
  assert.equal(dependencyNeedsUpgrade(mods[3], "v0.1.0", normalOrder), true);
  assert.equal(dependencyNeedsUpgrade(mods[3], "v0.2.0", normalOrder), false);
});

test("resolveDependencies enforces optional req.maxVersion bounds", () => {
  const mods = [
    {id: "mpm-core", order: 1, role: "library", version: "v0.3.0", requires: []},
    {id: "ok-eq", order: 2, version: "v0.1.0", requires: [{id: "mpm-core", minVersion: "v0.2.0", maxVersion: "v0.3.0"}]},
    {id: "ok-below", order: 3, version: "v0.1.0", requires: [{id: "mpm-core", maxVersion: "v0.4.0"}]},
    {id: "too-new", order: 4, version: "v0.1.0", requires: [{id: "mpm-core", minVersion: "v0.1.0", maxVersion: "v0.2.9"}]}
  ];
  assert.deepEqual(resolveDependencies("ok-eq", mods).order.map(m => m.id), ["mpm-core", "ok-eq"]);
  assert.deepEqual(resolveDependencies("ok-below", mods).order.map(m => m.id), ["mpm-core", "ok-below"]);
  assert.deepEqual(resolveDependencies("too-new", mods), {
    order: [],
    error: "dependencyVersion",
    missingId: "mpm-core"
  });
});

test("requiredMaxVersion and dependencyNeedsUpgrade enforce maxVersion bounds on local and library deps", () => {
  const lib = {id: "mpm-core", order: 1, role: "library", version: "v0.3.0", requires: []};
  const mid = {id: "mid", order: 2, version: "v0.1.0", requires: [{id: "mpm-core", minVersion: "v0.1.0", maxVersion: "v0.2.5"}]};
  const leaf = {id: "leaf", order: 3, version: "v0.1.0", requires: [{id: "mid"}, {id: "mpm-core", maxVersion: "v0.3.0"}]};
  const order = [lib, mid, leaf];

  assert.equal(requiredMaxVersion("mpm-core", order), "v0.2.5");
  // Installed dependency already exceeds maxVersion -> reject immediately in UI preflight.
  assert.throws(() => dependencyNeedsUpgrade(lib, "v0.2.6", order), err => err === "dependencyVersion: mpm-core");
  // Installed dependency satisfies [0.1.0, 0.2.5], catalog v0.3.0 exceeds maxVersion -> do not auto-upgrade past maxVersion.
  assert.equal(dependencyNeedsUpgrade(lib, "v0.2.0", order), false);
  // Installed dependency below minVersion while catalog exceeds maxVersion -> reject cleanly.
  assert.throws(() => dependencyNeedsUpgrade(lib, "v0.0.9", order), err => err === "dependencyVersion: mpm-core");
  // When catalog satisfies maxVersion, library auto-upgrade still applies.
  const compatibleLib = {...lib, version: "v0.2.4"};
  assert.equal(dependencyNeedsUpgrade(compatibleLib, "v0.2.0", [compatibleLib, mid, leaf]), true);
});

test("modCompatibility evaluates mod and transitive requires chain for minAppVersion and minLoaderApi", () => {
  const core = {id: "mpm-core", role: "library", version: "v0.2.0", minAppVersion: "0.2.9", minLoaderApi: 2, requires: []};
  const game = {id: "bonus-standoff", version: "v0.2.0", requires: [{id: "mpm-core", minVersion: "v0.2.0"}]};
  const future = {id: "future", version: "v0.3.0", minAppVersion: "0.3.0", requires: [{id: "mpm-core"}]};
  const futureApi = {id: "api3", version: "v0.3.0", minLoaderApi: 3, requires: [{id: "mpm-core"}]};
  const mods = [core, game, future, futureApi];

  assert.deepEqual(modCompatibility(game, {appVersion: "0.2.9", loaderApi: 2, mods}), {ok: true});
  assert.deepEqual(modCompatibility(game, {appVersion: "0.2.9-rc1", loaderApi: 2, mods}), {ok: true});
  assert.deepEqual(modCompatibility(game, {appVersion: "v0.3.0", loaderApi: 2, mods}), {ok: true});

  assert.deepEqual(modCompatibility(game, {appVersion: "0.2.8", loaderApi: 2, mods}), {
    ok: false, reason: "appUpdateRequired", requiredVersion: "0.2.9"
  });
  assert.deepEqual(modCompatibility(game, {appVersion: "0.2.8-rc1", loaderApi: 2, mods}), {
    ok: false, reason: "appUpdateRequired", requiredVersion: "0.2.9"
  });
  assert.deepEqual(modCompatibility(future, {appVersion: "0.2.8", loaderApi: 2, mods}), {
    ok: false, reason: "appUpdateRequired", requiredVersion: "0.3.0"
  });
  assert.deepEqual(modCompatibility(futureApi, {appVersion: "0.3.0", loaderApi: 2, mods}), {
    ok: false, reason: "loaderApiTooOld", requiredLoaderApi: 3
  });
  assert.deepEqual(modCompatibility(game, {appVersion: "0.3.0", loaderApi: 1, mods}), {
    ok: false, reason: "loaderApiTooOld", requiredLoaderApi: 2
  });
  assert.deepEqual(modCompatibility(game, {appVersion: "", loaderApi: 2, mods}), {ok: true});
});

test("incompatible mods prompt manager update, preserve uninstall and are excluded from batch install", () => {
  const base = {disk: "vanilla", game: "copy", scan: "ready", bundled: false, approved: true, version: "v2"};
  assert.equal(catalogAction({...base, compatible: false}), "appUpdateRequired");
  assert.equal(catalogAction({...base, game: "", compatible: false}), "appUpdateRequired");
  assert.equal(catalogAction({...base, scan: "checking", compatible: false}), "checking");
  assert.equal(catalogAction({...base, scan: "failed", compatible: false}), "retryCheck");
  assert.equal(catalogAction({...base, disk: "modConflict", compatible: false}), "appUpdateRequired");
  assert.equal(catalogAction({...base, disk: "needsRepair", compatible: false}), "review");

  // Installed mod with incompatible remote update keeps uninstall available and blocks updateMod.
  assert.equal(catalogAction({...base, disk: "installed", installed: true, local: "v1", compatible: false}), "uninstall");
  assert.equal(modAction({managed: true, verified: true, game: "copy", scan: "ready", disk: "installed", update: true, compatible: false}), "uninstall");

  // Batch install excludes incompatible not-installed mods and incompatible updates.
  assert.equal(batchMatches("install", {ready: true, action: "appUpdateRequired", removable: false}), false);
  assert.equal(batchMatches("install", {ready: true, action: "uninstall", removable: true}), false);
  assert.equal(batchMatches("uninstall", {ready: true, action: "uninstall", removable: true}), true);

  for (const key of ["appUpdateRequired", "loaderApiTooOld", "requiresAppVersion", "requiresLoaderApi", "updateManager"]) {
    assert.equal(messages[key]?.filter(Boolean).length, locales.length, `missing translations for ${key}`);
  }
});

test("requestManagerUpdate does not overwrite an open dialog or act while busyMod is active", async () => {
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
    append(...items) { this.children.push(...items); },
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

  const {state} = await import("../../apps/desktop/ui/state.js");
  const {requestManagerUpdate} = await import("../../apps/desktop/ui/mod-dialogs.js");

  const mod = {
    id: "future-mod",
    repo: "JamesGZM/machine-party-mod-manager",
    version: "v1.0.0",
    minAppVersion: "0.3.0",
    name: {"zh-CN": "未来模组", "zh-TW": "未來模組", en: "Future Mod"},
    summary: {"zh-CN": "摘要", "zh-TW": "摘要", en: "Summary"},
    detail: {"zh-CN": "详情", "zh-TW": "詳情", en: "Detail"}
  };
  state.locale = "en";
  state.appVersion = "0.2.8";
  state.mods = [mod];
  state.release = undefined;
  state.checking = false;
  state.installing = false;
  state.busyMod = "";

  // Case 1: another modal opens while checkApp(true) is in flight -> must not overwrite it.
  title.textContent = "Install in progress";
  window.__TAURI__.core.invoke = async command => {
    assert.equal(command, "check_app_update");
    dialog.open = true;
    title.textContent = "Install in progress";
    return null;
  };
  await requestManagerUpdate(mod);
  assert.equal(dialog.open, true);
  assert.equal(title.textContent, "Install in progress");

  // Case 2: state.busyMod becomes active while checkApp(true) is in flight -> must not show status dialog.
  dialog.open = false;
  title.textContent = "";
  window.__TAURI__.core.invoke = async command => {
    assert.equal(command, "check_app_update");
    state.busyMod = "overtime";
    return null;
  };
  await requestManagerUpdate(mod);
  assert.equal(dialog.open, false);
  assert.equal(title.textContent, "");
  state.busyMod = "";
});
