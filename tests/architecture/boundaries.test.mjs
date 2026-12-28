import assert from "node:assert/strict";
import { mkdir, mkdtemp, rm, writeFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import { checkArchitecture, checkMpmCoreLockParity, checkSource } from "../../scripts/check_architecture.mjs";
import { normalizeZipEntryPath, resolveMpmCoreDir } from "../../scripts/mpm-core-resolver.mjs";

test("the repository satisfies its boundaries", async () => {
  const result = await checkArchitecture();
  assert.deepEqual(result.errors, []);
  assert.ok(result.files > 10);
});

test("only bridge.js may reach Tauri from the UI", () => {
  assert.equal(checkSource("apps/desktop/ui/bridge.js", "window.__TAURI__.core").length, 0);
  assert.match(checkSource("apps/desktop/ui/app.js", "window.__TAURI__.core.invoke('x')")[0], /bridge\.js/);
});

test("the UI cannot import outside its directory or Node built-ins", () => {
  assert.equal(checkSource("apps/desktop/ui/app.js", 'import { t } from "./state.js";').length, 0);
  assert.match(checkSource("apps/desktop/ui/app.js", 'import w from "../../../services/update-worker/app-updates.mjs";')[0], /desktop UI imports/);
  assert.match(checkSource("apps/desktop/ui/app.js", 'import fs from "node:fs";')[0], /desktop UI imports/);
});

test("the website stays isolated from desktop code and browser scripts avoid Node built-ins", () => {
  assert.equal(checkSource("apps/web/public/site.js", 'import { getCopy } from "./i18n.js";').length, 0);
  assert.match(checkSource("apps/web/public/site.js", 'import fs from "node:fs";')[0], /website client imports/);
  assert.match(checkSource("apps/web/worker.mjs", 'import x from "../desktop/ui/versions.js";')[0], /website imports desktop code/);
});

test("domain modules stay independent of Tauri", () => {
  assert.equal(checkSource("apps/desktop/src-tauri/src/game.rs", "use std::fs;").length, 0);
  assert.match(checkSource("apps/desktop/src-tauri/src/inventory.rs", "use tauri::Manager;")[0], /depends on Tauri/);
  assert.match(checkSource("apps/desktop/src-tauri/src/installer/zip.rs", "use tauri::Manager;")[0], /depends on Tauri/);
  assert.match(checkSource("apps/desktop/src-tauri/src/pck_loader/gdpc.rs", "use tauri_plugin_updater::UpdaterExt;")[0], /depends on Tauri/);
  assert.match(checkSource("apps/desktop/src-tauri/src/installer/update.rs", "use crate::commands;")[0], /depends on Tauri/);
  assert.equal(checkSource("apps/desktop/src-tauri/src/commands.rs", "use tauri::AppHandle;").length, 0);
  assert.equal(checkSource("apps/desktop/src-tauri/src/app_updates.rs", "use tauri::AppHandle;").length, 0);
  assert.match(checkSource("apps/desktop/src-tauri/src/main.rs", "#[tauri::command]\nfn x() {}")[0], /commands belong/);
});

test("tests may not patch and run production source", () => {
  const patched = 'const s = await readFile("x.js"); await writeFile("y.js", s.replace("a", "b"));';
  assert.match(checkSource("tests/ui/x.test.mjs", patched)[0], /rewrite production source/);
  const evaluated = 'const s = await readFile("x.js"); new Function(s.replace("a", "b"))();';
  assert.match(checkSource("tests/ui/x.test.mjs", evaluated)[0], /rewrite production source/);
  const parsing = 'const s = (await readFile("README.md")).replace(/```/g, "");';
  assert.equal(checkSource("tests/contracts/docs.test.mjs", parsing).length, 0);
});

test("mpm-core lockfile parity rejects retired directories, drifted catalog metadata, and duplicate shared files", async t => {
  assert.deepEqual(await checkMpmCoreLockParity(), []);
  const tmp = await mkdtemp(path.join(os.tmpdir(), "mpm-core-lock-parity-"));
  t.after(() => rm(tmp, {recursive: true, force: true}));

  const lock = {
    repo: "JamesGZM/mpm-core",
    version: "0.2.0",
    filename: "mpm-core-0.2.0.zip",
    size: 12345,
    sha256: "a".repeat(64),
    releaseUrl: "https://github.com/JamesGZM/mpm-core/releases/download/v0.2.0/mpm-core-0.2.0.zip"
  };
  const catalog = {
    schema: 1,
    mods: [
      {
        id: "mpm-core",
        repo: lock.repo,
        version: `v${lock.version}`,
        package: {
          filename: lock.filename,
          size: lock.size,
          sha256: lock.sha256
        }
      }
    ]
  };
  await mkdir(path.join(tmp, "catalog"), {recursive: true});
  await mkdir(path.join(tmp, "mods", "sample-game"), {recursive: true});
  await writeFile(path.join(tmp, "catalog", "mpm-core-lock.json"), JSON.stringify(lock, null, 2));
  await writeFile(path.join(tmp, "catalog", "mods.json"), JSON.stringify(catalog, null, 2));
  await writeFile(path.join(tmp, "mods", "sample-game", "main.gd"), "extends Node\n");

  assert.deepEqual(await checkMpmCoreLockParity(tmp), []);

  await writeFile(path.join(tmp, "mods", "sample-game", "team_support.gd"), "extends RefCounted\n");
  await writeFile(path.join(tmp, "mods", "sample-game", "override_game.gd"), "extends Node\n");
  await mkdir(path.join(tmp, "mods", "_shared"), {recursive: true});
  await mkdir(path.join(tmp, "mods", "mpm-core"), {recursive: true});
  catalog.mods[0].package.sha256 = "b".repeat(64);
  await writeFile(path.join(tmp, "catalog", "mods.json"), JSON.stringify(catalog, null, 2));

  const errs = await checkMpmCoreLockParity(tmp);
  assert.ok(errs.some(e => e.includes("mods/mpm-core")));
  assert.ok(errs.some(e => e.includes("mods/_shared")));
  assert.ok(errs.some(e => e.includes("sha256")));
  assert.ok(errs.some(e => e.includes("team_support.gd")));
  assert.ok(errs.some(e => e.includes("override_game.gd")));
});

test("resolveMpmCoreDir honors MPM_CORE_DIR override and verifies cache stamps", async t => {
  const tmp = await mkdtemp(path.join(os.tmpdir(), "mpm-core-resolve-"));
  t.after(() => rm(tmp, {recursive: true, force: true}));

  const prevOverride = process.env.MPM_CORE_DIR;
  t.after(() => {
    if (prevOverride === undefined) delete process.env.MPM_CORE_DIR;
    else process.env.MPM_CORE_DIR = prevOverride;
  });

  const overrideDir = path.join(tmp, "override-core");
  await mkdir(overrideDir, {recursive: true});
  await writeFile(path.join(overrideDir, "mod.json"), '{"id":"mpm-core","version":"0.2.0"}\n');
  process.env.MPM_CORE_DIR = overrideDir;
  assert.equal(await resolveMpmCoreDir({rootDir: tmp, allowDownload: false}), overrideDir);

  process.env.MPM_CORE_DIR = path.join(tmp, "missing-core");
  await assert.rejects(() => resolveMpmCoreDir({rootDir: tmp, allowDownload: false}), /does not contain mod\.json/);

  delete process.env.MPM_CORE_DIR;
  const sha = "c".repeat(64);
  await mkdir(path.join(tmp, "catalog"), {recursive: true});
  await writeFile(path.join(tmp, "catalog", "mpm-core-lock.json"), JSON.stringify({
    repo: "JamesGZM/mpm-core",
    version: "0.2.0",
    filename: "mpm-core-0.2.0.zip",
    size: 100,
    sha256: sha,
    releaseUrl: "https://example.invalid/mpm-core-0.2.0.zip"
  }));
  const cacheDir = path.join(tmp, ".cache", "mpm-core", "0.2.0");
  await mkdir(cacheDir, {recursive: true});
  await writeFile(path.join(cacheDir, "mod.json"), '{"id":"mpm-core","version":"0.2.0"}\n');
  await writeFile(path.join(cacheDir, ".sha256"), `${sha}\n`);
  assert.equal(await resolveMpmCoreDir({rootDir: tmp, allowDownload: false}), cacheDir);

  await writeFile(path.join(cacheDir, ".sha256"), `${"d".repeat(64)}\n`);
  await assert.rejects(() => resolveMpmCoreDir({rootDir: tmp, allowDownload: false}), /downloads disabled/);

  assert.equal(normalizeZipEntryPath("mod.json"), "mod.json");
  assert.equal(normalizeZipEntryPath("sub/file.gd"), "sub/file.gd");
  for (const unsafe of [".", "./", "..", "../escape.gd", "/etc/passwd", "C:\\win.gd", "bad\0name.gd"]) {
    assert.throws(() => normalizeZipEntryPath(unsafe), /Unsafe ZIP entry path/, unsafe);
  }
});
