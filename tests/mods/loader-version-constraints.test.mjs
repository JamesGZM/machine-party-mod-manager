import {copyFile, mkdir, mkdtemp, rm, writeFile} from "node:fs/promises";
import {tmpdir} from "node:os";
import {join} from "node:path";
import {existsSync} from "node:fs";
import {fileURLToPath} from "node:url";
import {spawnSync} from "node:child_process";
import assert from "node:assert/strict";
import test from "node:test";

const local = path => fileURLToPath(new URL(path, import.meta.url));
const bundled = local("../../.agent/mod-dev/tools/Godot.app/Contents/MacOS/Godot");
const godot = process.env.GODOT_BIN || (existsSync(bundled) ? bundled : "godot");
const available = !spawnSync(godot, ["--version"]).error;

async function writeMod(modsDir, folder, manifest, scriptBody = "extends Node\n") {
  const modDir = join(modsDir, folder);
  await mkdir(modDir, {recursive: true});
  await writeFile(join(modDir, "mod.json"), JSON.stringify(manifest, null, 2));
  await writeFile(join(modDir, manifest.entry || "main.gd"), scriptBody);
}

test("built-in loader v7 enforces minLoaderApi, requireVersions, and object-form requires without blocking healthy siblings", {
  skip: !available && "Godot unavailable"
}, async t => {
  const dir = await mkdtemp(join(tmpdir(), "loader-version-constraints-"));
  t.after(() => rm(dir, {recursive: true, force: true}));
  await writeFile(
    join(dir, "project.godot"),
    'config_version=5\n\n[application]\nconfig/name="LoaderVersionConstraintsTest"\n'
  );
  await copyFile(local("../../apps/desktop/src-tauri/assets/mpm_bootstrap.gd"), join(dir, "mpm_bootstrap.gd"));

  const modsDir = join(dir, "test_mods");
  await mkdir(modsDir, {recursive: true});

  await writeMod(modsDir, "mpm-core", {
    id: "mpm-core",
    name: "MPM Core",
    version: "0.2.0",
    entry: "main.gd",
    priority: -100,
    minLoaderApi: 2,
    requires: []
  });

  await writeMod(modsDir, "too-new-api", {
    id: "too-new-api",
    version: "0.1.0",
    entry: "main.gd",
    minLoaderApi: 99
  });

  await writeMod(modsDir, "dep-on-skipped-api", {
    id: "dep-on-skipped-api",
    version: "0.1.0",
    entry: "main.gd",
    requires: ["too-new-api"]
  });

  await writeMod(modsDir, "healthy-string-req", {
    id: "healthy-string-req",
    version: "0.1.0",
    entry: "main.gd",
    minLoaderApi: 2,
    requires: ["mpm-core"],
    requireVersions: {
      "mpm-core": {
        minVersion: "0.2.0",
        maxVersion: "0.9.9"
      }
    }
  });

  await writeMod(modsDir, "min-ver-fail", {
    id: "min-ver-fail",
    version: "0.1.0",
    entry: "main.gd",
    requires: ["mpm-core"],
    requireVersions: {
      "mpm-core": {
        minVersion: "0.3.0"
      }
    }
  });

  await writeMod(modsDir, "max-ver-fail", {
    id: "max-ver-fail",
    version: "0.1.0",
    entry: "main.gd",
    requires: ["mpm-core"],
    requireVersions: {
      "mpm-core": {
        minVersion: "0.1.0",
        maxVersion: "0.1.9"
      }
    }
  });

  await writeMod(modsDir, "healthy-obj-req", {
    id: "healthy-obj-req",
    version: "0.1.0",
    entry: "main.gd",
    requires: [
      {
        id: "mpm-core",
        minVersion: "v0.1.5",
        maxVersion: "V0.2"
      }
    ]
  });

  await writeMod(modsDir, "obj-min-fail", {
    id: "obj-min-fail",
    version: "0.1.0",
    entry: "main.gd",
    requires: [
      {
        id: "mpm-core",
        minVersion: "0.2.1"
      }
    ]
  });

  await writeMod(modsDir, "obj-max-fail", {
    id: "obj-max-fail",
    version: "0.1.0",
    entry: "main.gd",
    requires: [
      {
        id: "mpm-core",
        maxVersion: "0.1.0"
      }
    ]
  });

  await writeMod(modsDir, "healthy-sibling", {
    id: "healthy-sibling",
    version: "1.0.0",
    entry: "main.gd",
    minLoaderApi: 2
  });

  const result = spawnSync(
    godot,
    ["--headless", "--path", dir, "--script", local("./loader_version_constraints_test.gd")],
    {
      encoding: "utf8",
      timeout: 20000
    }
  );
  const output = result.stdout + result.stderr;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|ERROR:/);
  assert.match(output, /Loader version constraint checks passed/);
});
