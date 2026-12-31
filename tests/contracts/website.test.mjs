import assert from "node:assert/strict";
import { access, readFile } from "node:fs/promises";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import {
  CATEGORY_ORDER,
  countByCategory,
  filterMods,
  isValidRepoSlug,
  normalizeCatalog,
  pickLocalized,
  resolveCatalogUrl,
  resolveModRepoUrl
} from "../../apps/web/public/catalog.js";
import {
  COPY,
  DEFAULT_LOCALE,
  LOCALES,
  PREVIEW_IMAGES,
  detectLocale,
  getCopy,
  normalizeLocale
} from "../../apps/web/public/i18n.js";
import {
  COMMUNITY_MODS_REPO_URL,
  FALLBACK_RELEASE,
  GITHUB_RELEASES_URL,
  MPM_CORE_REPO_URL,
  PRODUCTION_ORIGIN,
  buildLocalizedPath,
  buildThanksUrl,
  findChannel,
  normalizeReleaseManifest,
  resolveDownloadChannels
} from "../../apps/web/public/releases.js";
import websiteWorker from "../../apps/web/worker.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const publicDir = path.join(root, "apps/web/public");

test("website fallback release matches package.json version", async () => {
  const pkg = JSON.parse(await readFile(path.join(root, "package.json"), "utf8"));
  assert.equal(FALLBACK_RELEASE.version, pkg.version);
  assert.equal(FALLBACK_RELEASE.mirrorPath, `/v1/app-downloads/${pkg.version}/setup.exe`);
});

test("locale detection prioritizes query, then storage, then browser languages", () => {
  assert.equal(normalizeLocale("zh-Hant-TW"), "zh-TW");
  assert.equal(normalizeLocale("zh-HK"), "zh-TW");
  assert.equal(normalizeLocale("zh-CN"), "zh-CN");
  assert.equal(normalizeLocale("en-US"), "en");
  assert.equal(normalizeLocale("fr-FR"), null);

  assert.equal(
    detectLocale({ search: "?lang=en", stored: "zh-TW", languages: ["zh-CN"] }),
    "en"
  );
  assert.equal(
    detectLocale({ search: "?lang=invalid", stored: "zh-TW", languages: ["en-US"] }),
    "zh-TW"
  );
  assert.equal(
    detectLocale({ search: "", stored: "", languages: ["ja-JP", "en-GB"] }),
    "en"
  );
  assert.equal(
    detectLocale({ search: "", stored: "", languages: ["de-DE"] }),
    DEFAULT_LOCALE
  );
});

test("all three website locales have complete copy parity and existing preview assets", async () => {
  const base = getCopy("zh-CN");
  for (const locale of LOCALES) {
    const copy = COPY[locale];
    assert.ok(copy, `missing locale ${locale}`);
    assert.equal(copy.htmlLang, locale);
    assert.equal(copy.home.features.length, base.home.features.length);
    assert.equal(copy.home.ecosystemProjects.length, 2);
    assert.equal(copy.home.faqs.length, base.home.faqs.length);
    assert.equal(copy.thanks.steps.length, base.thanks.steps.length);
    assert.equal(copy.privacy.sections.length, base.privacy.sections.length);
    assert.ok(copy.thanks.summaryTemplate.includes("{channel}"));
    assert.ok(copy.thanks.summaryTemplate.includes("{version}"));
    assert.ok(copy.home.catalogTeaserBadge.includes("{count}"));
    assert.ok(copy.home.catalogTeaserBadgeFallback.length > 0);
    for (const cat of ["all", ...CATEGORY_ORDER]) {
      assert.ok(copy.mods.categories[cat], `missing mods category label ${cat} in ${locale}`);
    }

    const previewRel = PREVIEW_IMAGES[locale].replace(/^\//, "");
    await access(path.join(publicDir, previewRel));
  }

  assert.equal(MPM_CORE_REPO_URL, "https://github.com/JamesGZM/mpm-core");
  assert.equal(COMMUNITY_MODS_REPO_URL, "https://github.com/1140691970/MachineParty-Game-Mods");

  for (const asset of [
    "index.html",
    "mods/index.html",
    "thanks/index.html",
    "privacy/index.html",
    "styles.css",
    "catalog.js",
    "site.js",
    "favicon.ico",
    "robots.txt",
    "assets/logo.svg",
    "assets/icon-256.png",
    "assets/og-cover.jpg"
  ]) {
    await access(path.join(publicDir, asset));
  }
});

test("catalog helper parses repository catalog, hides library mods, resolves covers and filters trilingual queries", async () => {
  const raw = JSON.parse(await readFile(path.join(root, "catalog/mods.json"), "utf8"));
  const expectedVisible = raw.mods.filter(mod => mod.role !== "library");

  assert.equal(resolveCatalogUrl(PRODUCTION_ORIGIN), "/v1/catalog.json?inventory=id&prepare=1");
  assert.equal(
    resolveCatalogUrl("http://127.0.0.1:8788"),
    `${PRODUCTION_ORIGIN}/v1/catalog.json?inventory=id&prepare=1`
  );

  const prodCatalog = normalizeCatalog(raw, { currentOrigin: PRODUCTION_ORIGIN });
  assert.equal(prodCatalog.revision, raw.revision);
  assert.equal(prodCatalog.mods.length, expectedVisible.length);
  assert.ok(!prodCatalog.mods.some(mod => mod.id === "mpm-core"));

  const overtime = prodCatalog.mods.find(mod => mod.id === "overtime");
  assert.equal(overtime.repoUrl, "https://github.com/DarkJadeStone/MachineParty-Overtime");
  assert.equal(overtime.isFirstParty, false);
  assert.match(overtime.coverUrl, /^\/v1\/covers\/overtime\/[a-f0-9]{64}\.png$/);

  const standoff = prodCatalog.mods.find(mod => mod.id === "bonus-standoff");
  assert.equal(standoff.repoUrl, "https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/bonus-standoff");
  assert.equal(standoff.isFirstParty, true);
  assert.equal(standoff.requires[0].id, "mpm-core");
  assert.equal(pickLocalized(standoff.name, "en"), "Bonus Standoff");
  assert.deepEqual(
    prodCatalog.mods.filter(mod => mod.category === "game").map(mod => mod.id),
    ["bonus-standoff", "mortar-roulette", "catwalk-shove", "factory-impostor", "bubble-blitz"]
  );

  const previewCatalog = normalizeCatalog(raw, { currentOrigin: "http://127.0.0.1:8788" });
  assert.match(
    previewCatalog.mods.find(mod => mod.id === "overtime").coverUrl,
    new RegExp(`^${PRODUCTION_ORIGIN.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}/v1/covers/overtime/`)
  );

  const counts = countByCategory(prodCatalog.mods);
  assert.equal(counts.all, expectedVisible.length);
  assert.equal(counts.expansion + counts.game + counts.tool + counts.graphics, counts.all);

  assert.equal(filterMods(prodCatalog.mods, { category: "all", query: "八人" })[0].id, "overtime");
  assert.equal(filterMods(prodCatalog.mods, { category: "game", query: "standoff" })[0].id, "bonus-standoff");
  assert.equal(filterMods(prodCatalog.mods, { category: "game", query: "迫击炮" })[0].id, "mortar-roulette");
  assert.equal(filterMods(prodCatalog.mods, { category: "game", query: "shove" })[0].id, "catwalk-shove");
  assert.equal(filterMods(prodCatalog.mods, { category: "game", query: "impostor" })[0].id, "factory-impostor");
  assert.equal(filterMods(prodCatalog.mods, { category: "graphics", query: "standoff" }).length, 0);

  assert.equal(isValidRepoSlug("JamesGZM/mpm-core"), true);
  for (const bad of ["../evil", "a/b/c", "bad repo/x", "https://evil.example/a/b", "./repo", "owner/.."]) {
    assert.equal(isValidRepoSlug(bad), false, bad);
    assert.equal(
      resolveModRepoUrl({ id: "x", repo: bad }),
      "https://github.com/JamesGZM/machine-party-mod-manager"
    );
  }
  const badRoot = normalizeCatalog({ repo: "../evil", mods: [{ id: "x", repo: "../evil" }] });
  assert.equal(badRoot.repo, "JamesGZM/machine-party-mod-manager");
  assert.equal(badRoot.mods[0].repoUrl, "https://github.com/JamesGZM/machine-party-mod-manager");
});

test("release manifest normalization validates version and origin", () => {
  const live = normalizeReleaseManifest({
    version: "0.3.0",
    platforms: {
      "windows-x86_64": {
        url: "https://machineparty.ailaogong.men/v1/app-downloads/0.3.0/setup.exe"
      }
    }
  });
  assert.deepEqual(live, {
    version: "0.3.0",
    mirrorPath: "/v1/app-downloads/0.3.0/setup.exe"
  });

  const untrustedHost = normalizeReleaseManifest({
    version: "0.3.0",
    platforms: {
      "windows-x86_64": { url: "https://evil.example/v1/app-downloads/0.3.0/setup.exe" }
    }
  });
  assert.equal(untrustedHost.mirrorPath, "/v1/app-downloads/0.3.0/setup.exe");

  assert.deepEqual(normalizeReleaseManifest({ version: "bad" }), FALLBACK_RELEASE);
  assert.deepEqual(normalizeReleaseManifest(null), FALLBACK_RELEASE);
});

test("download channels resolve relative mirror URLs on production origin and absolute URLs elsewhere", () => {
  const prod = resolveDownloadChannels(
    { version: "0.2.12", mirrorPath: "/v1/app-downloads/0.2.12/setup.exe" },
    { currentOrigin: PRODUCTION_ORIGIN }
  );
  assert.equal(findChannel(prod, "mirror").url, "/v1/app-downloads/0.2.12/setup.exe");
  assert.equal(findChannel(prod, "mirror").sameOrigin, true);
  assert.equal(findChannel(prod, "github").url, `${GITHUB_RELEASES_URL}/download/v0.2.12/setup.exe`);

  const preview = resolveDownloadChannels(
    { version: "0.2.12", mirrorPath: "/v1/app-downloads/0.2.12/setup.exe" },
    { currentOrigin: "http://127.0.0.1:8787" }
  );
  assert.equal(findChannel(preview, "mirror").url, `${PRODUCTION_ORIGIN}/v1/app-downloads/0.2.12/setup.exe`);
  assert.equal(findChannel(preview, "mirror").sameOrigin, false);

  assert.equal(
    buildThanksUrl({ channel: "github", version: "0.2.12", locale: "en", start: true }),
    "/thanks?channel=github&v=0.2.12&lang=en&start=1"
  );
  assert.equal(buildLocalizedPath("/privacy", "zh-TW"), "/privacy?lang=zh-TW");
});

test("website worker serves canonical routes and static assets with security headers and rejects invalid paths", async () => {
  const requested = [];
  const env = {
    ASSETS: {
      async fetch(request) {
        const { pathname } = new URL(request.url);
        requested.push(pathname);
        if (pathname === "/assets/missing.webp") return new Response("missing", { status: 404 });
        return new Response(`ok:${pathname}`, {
          status: 200,
          headers: { "Content-Type": pathname.endsWith(".css") ? "text/css" : "text/html" }
        });
      }
    }
  };

  const home = await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/`), env);
  assert.equal(home.status, 200);
  assert.equal(await home.text(), "ok:/index.html");
  assert.equal(home.headers.get("X-Content-Type-Options"), "nosniff");
  assert.equal(home.headers.get("X-Frame-Options"), "DENY");
  assert.equal(home.headers.get("Cache-Control"), "public, max-age=300");

  const thanks = await websiteWorker.fetch(
    new Request(`${PRODUCTION_ORIGIN}/thanks?channel=mirror&start=1`),
    env
  );
  assert.equal(thanks.status, 200);
  assert.equal(await thanks.text(), "ok:/thanks/");

  const mods = await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/mods?lang=en`), env);
  assert.equal(mods.status, 200);
  assert.equal(await mods.text(), "ok:/mods/");

  const catalogJs = await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/catalog.js`), env);
  assert.equal(catalogJs.status, 200);

  const privacy = await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/privacy`), env);
  assert.equal(privacy.status, 200);
  assert.equal(await privacy.text(), "ok:/privacy/");

  const asset = await websiteWorker.fetch(
    new Request(`${PRODUCTION_ORIGIN}/assets/preview-zh-CN.webp`),
    env
  );
  assert.equal(asset.status, 200);
  assert.equal(asset.headers.get("Cache-Control"), "public, max-age=604800");

  assert.equal(
    (await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/`, { method: "POST" }), env)).status,
    405
  );
  assert.equal(
    (await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/unknown`), env)).status,
    404
  );
  assert.equal(
    (await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/assets/..%2Fsecret`), env)).status,
    404
  );
  assert.equal(
    (await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/assets/missing.webp`), env)).status,
    404
  );
  assert.equal(
    (await websiteWorker.fetch(new Request(`${PRODUCTION_ORIGIN}/`), {})).status,
    503
  );
  assert.deepEqual(requested, [
    "/index.html",
    "/thanks/",
    "/mods/",
    "/catalog.js",
    "/privacy/",
    "/assets/preview-zh-CN.webp",
    "/assets/missing.webp"
  ]);
});
