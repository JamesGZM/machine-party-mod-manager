import { PRODUCTION_ORIGIN, TRUSTED_MIRROR_ORIGINS } from "./releases.js";

export const CATALOG_PATH = "/v1/catalog.json?inventory=id&prepare=1";
export const CATEGORY_ORDER = ["expansion", "game", "tool", "graphics"];

const COVER_EXT = {
  "image/png": "png",
  "image/webp": "webp",
  "image/jpeg": "jpg"
};

const REPO_SLUG_RE = /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/;

export function isValidRepoSlug(value) {
  if (typeof value !== "string" || !REPO_SLUG_RE.test(value)) return false;
  const [owner, name] = value.split("/");
  return owner !== "." && owner !== ".." && name !== "." && name !== "..";
}

export function resolveCatalogUrl(currentOrigin = PRODUCTION_ORIGIN) {
  return TRUSTED_MIRROR_ORIGINS.has(currentOrigin)
    ? CATALOG_PATH
    : `${PRODUCTION_ORIGIN}${CATALOG_PATH}`;
}

export function resolveCoverUrl(mod, currentOrigin = PRODUCTION_ORIGIN) {
  const cover = mod?.cover;
  const ext = cover && COVER_EXT[cover.contentType];
  if (!ext || typeof cover.sha256 !== "string" || !/^[a-f0-9]{64}$/i.test(cover.sha256)) {
    return "";
  }
  const path = `/v1/covers/${encodeURIComponent(mod.id)}/${cover.sha256.toLowerCase()}.${ext}`;
  return TRUSTED_MIRROR_ORIGINS.has(currentOrigin) ? path : `${PRODUCTION_ORIGIN}${path}`;
}

export function resolveModRepoUrl(mod, catalogRepo = "JamesGZM/machine-party-mod-manager") {
  const safeCatalogRepo = isValidRepoSlug(catalogRepo) ? catalogRepo : "JamesGZM/machine-party-mod-manager";
  if (!mod || !isValidRepoSlug(mod.repo)) {
    return `https://github.com/${safeCatalogRepo}`;
  }
  const base = `https://github.com/${mod.repo}`;
  return mod.repo === safeCatalogRepo ? `${base}/tree/main/mods/${encodeURIComponent(mod.id)}` : base;
}

export function normalizeRequires(requires) {
  if (!Array.isArray(requires)) return [];
  const items = [];
  for (const entry of requires) {
    if (typeof entry === "string" && entry.trim()) {
      items.push({ id: entry.trim(), minVersion: "", maxVersion: "" });
    } else if (entry && typeof entry === "object" && typeof entry.id === "string" && entry.id.trim()) {
      items.push({
        id: entry.id.trim(),
        minVersion: typeof entry.minVersion === "string" ? entry.minVersion.trim() : "",
        maxVersion: typeof entry.maxVersion === "string" ? entry.maxVersion.trim() : ""
      });
    }
  }
  return items;
}

export function pickLocalized(record, locale = "zh-CN") {
  if (!record || typeof record !== "object") return "";
  return record[locale] || record["zh-CN"] || record.en || record["zh-TW"] || "";
}

export function normalizeCatalog(data, { currentOrigin = PRODUCTION_ORIGIN } = {}) {
  if (!data || typeof data !== "object" || !Array.isArray(data.mods)) {
    return { revision: "", repo: "JamesGZM/machine-party-mod-manager", mods: [] };
  }
  const catalogRepo = isValidRepoSlug(data.repo) ? data.repo : "JamesGZM/machine-party-mod-manager";
  const revision = typeof data.revision === "string" ? data.revision : "";

  const mods = data.mods
    .filter(mod => mod && typeof mod === "object" && typeof mod.id === "string" && mod.role !== "library")
    .slice()
    .sort((a, b) => (Number(a.order) || 9999) - (Number(b.order) || 9999))
    .map(mod => ({
      id: mod.id,
      order: Number(mod.order) || 0,
      category: typeof mod.category === "string" ? mod.category : "tool",
      version: typeof mod.version === "string" ? mod.version : "",
      repo: isValidRepoSlug(mod.repo) ? mod.repo : catalogRepo,
      author: isValidRepoSlug(mod.repo) ? mod.repo.split("/")[0] : "",
      isFirstParty: mod.repo === catalogRepo,
      repoUrl: resolveModRepoUrl(mod, catalogRepo),
      coverUrl: resolveCoverUrl(mod, currentOrigin),
      supportedGameVersions: Array.isArray(mod.supportedGameVersions) ? mod.supportedGameVersions : [],
      requires: normalizeRequires(mod.requires),
      conflictGroup: typeof mod.adapter?.conflictGroup === "string" ? mod.adapter.conflictGroup : "",
      verified: Boolean(mod.verified),
      name: mod.name && typeof mod.name === "object" ? mod.name : { en: mod.id },
      summary: mod.summary && typeof mod.summary === "object" ? mod.summary : {},
      detail: mod.detail && typeof mod.detail === "object" ? mod.detail : {},
      releaseNotes: mod.releaseNotes && typeof mod.releaseNotes === "object" ? mod.releaseNotes : null,
      aliases: Array.isArray(mod.aliases) ? mod.aliases.filter(a => typeof a === "string") : []
    }));

  return { revision, repo: catalogRepo, mods };
}

export function countByCategory(mods) {
  const counts = { all: mods.length };
  for (const cat of CATEGORY_ORDER) counts[cat] = 0;
  for (const mod of mods) {
    if (Object.hasOwn(counts, mod.category)) counts[mod.category] += 1;
  }
  return counts;
}

export function filterMods(mods, { category = "all", query = "" } = {}) {
  const q = typeof query === "string" ? query.trim().toLowerCase() : "";
  return mods.filter(mod => {
    if (category && category !== "all" && mod.category !== category) return false;
    if (!q) return true;
    const haystack = [
      mod.id,
      mod.repo,
      mod.name?.["zh-CN"],
      mod.name?.["zh-TW"],
      mod.name?.en,
      mod.summary?.["zh-CN"],
      mod.summary?.["zh-TW"],
      mod.summary?.en,
      ...mod.aliases
    ]
      .filter(Boolean)
      .join("\n")
      .toLowerCase();
    return haystack.includes(q);
  });
}
