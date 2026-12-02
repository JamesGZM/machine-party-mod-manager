// Pure helpers over catalog/mods.json entries.
import { locales } from "./languages.js";
import { versionState } from "./versions.js";

export const inventoryKey = mod => (mod.inventoryById || mod.legacyInventoryRepos?.length) ? mod.id : mod.repo;
export const isLibraryMod = mod => mod?.role === "library";

export function resolveDependencies(targetId, mods) {
  const byId = new Map((mods || []).map(mod => [mod.id, mod]));
  const state = new Map();
  const order = [];
  const visit = (id, minVersion, maxVersion) => {
    const mod = byId.get(id);
    if (!mod) return {error: "dependencyMissing", id};
    if (minVersion) {
      const cmp = mod.version ? versionState(mod.version, minVersion, true) : "review";
      if (cmp !== "same" && cmp !== "newer") return {error: "dependencyVersion", id};
    }
    if (maxVersion) {
      const cmp = mod.version ? versionState(mod.version, maxVersion, true) : "review";
      if (cmp !== "same" && cmp !== "available") return {error: "dependencyVersion", id};
    }
    const mark = state.get(id);
    if (mark === 1) return {error: "dependencyCycle", id};
    if (mark === 2) return null;
    state.set(id, 1);
    for (const req of mod.requires || []) {
      const depId = typeof req === "string" ? req : req?.id;
      const depMin = typeof req === "string" ? undefined : req?.minVersion;
      const depMax = typeof req === "string" ? undefined : req?.maxVersion;
      const err = visit(depId, depMin, depMax);
      if (err) return err;
    }
    state.set(id, 2);
    order.push(mod);
    return null;
  };
  const err = visit(targetId);
  return err ? {order: [], error: err.error, missingId: err.id} : {order};
}

function numericCore(value) {
  if (typeof value !== "string") return "";
  const match = value.trim().match(/^v?(\d+(?:\.\d+)*)(?:[-+].*)?$/i);
  return match ? match[1] : "";
}

function collectDependencyChain(mod, mods) {
  const byId = new Map((mods || []).map(item => [item.id, item]));
  if (mod?.id) byId.set(mod.id, mod);
  const visited = new Set();
  const chain = [];
  const walk = item => {
    if (!item || (item.id && visited.has(item.id))) return;
    if (item.id) visited.add(item.id);
    for (const req of item.requires || []) {
      const depId = typeof req === "string" ? req : req?.id;
      if (depId && byId.has(depId)) walk(byId.get(depId));
    }
    chain.push(item);
  };
  walk(mod);
  return chain;
}

export function modCompatibility(mod, {appVersion, loaderApi, mods} = {}) {
  if (!mod) return {ok: true};
  const chain = collectDependencyChain(mod, mods);
  const checkApp = typeof appVersion === "string" && appVersion.trim().length > 0;
  const appCore = checkApp ? numericCore(appVersion) : "";
  if (checkApp) {
    let requiredVersion;
    let requiredCore;
    for (const item of chain) {
      if (!item.minAppVersion) continue;
      const minCore = numericCore(item.minAppVersion);
      const cmp = appCore && minCore ? versionState(appCore, minCore, true) : "review";
      if (cmp !== "same" && cmp !== "newer") {
        if (!requiredVersion || (minCore && requiredCore && versionState(minCore, requiredCore, true) === "newer")) {
          requiredVersion = item.minAppVersion;
          requiredCore = minCore;
        }
      }
    }
    if (requiredVersion) return {ok: false, reason: "appUpdateRequired", requiredVersion};
  }
  if (typeof loaderApi === "number") {
    let requiredLoaderApi;
    for (const item of chain) {
      if (Number.isSafeInteger(item.minLoaderApi) && item.minLoaderApi > 0 && loaderApi < item.minLoaderApi) {
        if (requiredLoaderApi === undefined || item.minLoaderApi > requiredLoaderApi) {
          requiredLoaderApi = item.minLoaderApi;
        }
      }
    }
    if (requiredLoaderApi !== undefined) return {ok: false, reason: "loaderApiTooOld", requiredLoaderApi};
  }
  return {ok: true};
}

export function requiredMinVersion(depId, order) {
  let best;
  for (const item of order || []) {
    for (const req of item.requires || []) {
      const id = typeof req === "string" ? req : req?.id;
      const minVersion = typeof req === "string" ? undefined : req?.minVersion;
      if (id !== depId || !minVersion) continue;
      if (!best || versionState(minVersion, best, true) === "newer") best = minVersion;
    }
  }
  return best;
}

export function requiredMaxVersion(depId, order) {
  let best;
  for (const item of order || []) {
    for (const req of item.requires || []) {
      const id = typeof req === "string" ? req : req?.id;
      const maxVersion = typeof req === "string" ? undefined : req?.maxVersion;
      if (id !== depId || !maxVersion) continue;
      if (!best || versionState(maxVersion, best, true) === "available") best = maxVersion;
    }
  }
  return best;
}

export function dependencyNeedsUpgrade(dep, localVersion, order) {
  if (!localVersion) return false;
  const minReq = requiredMinVersion(dep.id, order);
  const maxReq = requiredMaxVersion(dep.id, order);
  if (maxReq) {
    const cmpMax = versionState(localVersion, maxReq, true);
    if (cmpMax !== "same" && cmpMax !== "available") throw "dependencyVersion: " + dep.id;
  }
  if (minReq) {
    const cmpMin = versionState(localVersion, minReq, true);
    if (cmpMin !== "same" && cmpMin !== "newer") {
      if (!dep.version) throw "dependencyVersion: " + dep.id;
      const catMin = versionState(dep.version, minReq, true);
      const catMax = maxReq ? versionState(dep.version, maxReq, true) : "same";
      if ((catMin !== "same" && catMin !== "newer") || (catMax !== "same" && catMax !== "available")) {
        throw "dependencyVersion: " + dep.id;
      }
      return true;
    }
  }
  if (isLibraryMod(dep) && Boolean(dep.version) && versionState(localVersion, dep.version, true) === "available") {
    if (!maxReq) return true;
    const catMax = versionState(dep.version, maxReq, true);
    return catMax === "same" || catMax === "available";
  }
  return false;
}

export function dependentsOf(modId, mods, installedIds) {
  const installed = installedIds instanceof Set ? installedIds : new Set(installedIds || []);
  return (mods || []).filter(mod =>
    mod.id !== modId && installed.has(mod.id)
    && (mod.requires || []).some(req => (typeof req === "string" ? req : req?.id) === modId));
}

export function releaseNotesFor(mod, locale) {
  const notes = mod.releaseNotes;
  if (!notes || notes.version !== mod.version) return "";
  const text = notes[locale];
  return typeof text === "string" ? text.trim() : "";
}

export function sortMods(catalog, bundled = []) {
  // Disk records use the identity rules shipped with this desktop build, even offline.
  const pinned = new Map(bundled.map(mod => [mod.id, mod]));
  return catalog.mods.map(mod => {
    const local = pinned.get(mod.id);
    if (local?.legacyInventoryRepos?.length && inventoryKey(mod) !== local.id)
      return {...mod, legacyInventoryRepos: local.legacyInventoryRepos};
    return mod;
  }).sort((a, b) => a.order - b.order);
}

export function installedRows(inventory, online, bundled) {
  const byRepo = new Map([...bundled, ...online].map(mod => [inventoryKey(mod), mod]));
  return Object.entries(inventory)
    .map(([repo, version]) => ({repo, version, mod:byRepo.get(repo)}))
    .sort((a, b) => (a.mod?.order ?? Infinity) - (b.mod?.order ?? Infinity) || a.repo.localeCompare(b.repo));
}

export const FILTER_STATUSES = ["all", "enabled", "disabled", "notInstalled", "updatable"];

export function catalogCategories(mods) {
  const seen = new Set();
  const list = [];
  for (const mod of mods || []) {
    if (isLibraryMod(mod)) continue;
    if (mod.category && !seen.has(mod.category)) {
      seen.add(mod.category);
      list.push(mod.category);
    }
  }
  return list;
}

export function modFilterStatus({action, removable, installed, disabled} = {}) {
  if (!(removable || installed || action === "uninstall" || action === "updateMod")) return "notInstalled";
  return disabled ? "disabled" : "enabled";
}

export function matchesStatusFilter(filter, row) {
  if (!filter || filter === "all") return true;
  if (filter === "updatable") return row?.action === "updateMod";
  const status = modFilterStatus(row);
  if (filter === "enabled") return status === "enabled";
  if (filter === "disabled") return status === "disabled";
  if (filter === "notInstalled") return status === "notInstalled";
  return true;
}

export function statusCounts(mods, statusOf) {
  const counts = {all: 0, enabled: 0, disabled: 0, notInstalled: 0, updatable: 0};
  for (const mod of mods || []) {
    counts.all++;
    const row = statusOf ? statusOf(mod) : undefined;
    const status = modFilterStatus(row);
    counts[status]++;
    if (row?.action === "updateMod") counts.updatable++;
  }
  return counts;
}

export function visibleMods(mods, {query = "", category = "all", status = "all", statusOf, includeLibraries = false} = {}) {
  const term = query.trim().toLowerCase();
  return mods.filter(mod => {
    if (!includeLibraries && isLibraryMod(mod)) return false;
    if (term && !locales.some(locale => mod.name[locale].toLowerCase().includes(term))) return false;
    if (category && category !== "all" && mod.category !== category) return false;
    if (status && status !== "all" && statusOf && !matchesStatusFilter(status, statusOf(mod))) return false;
    return true;
  });
}
