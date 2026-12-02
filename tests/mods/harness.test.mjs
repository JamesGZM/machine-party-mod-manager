import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(fileURLToPath(new URL("../../", import.meta.url)));
const bundled = path.join(ROOT, ".agent/mod-dev/tools/Godot.app/Contents/MacOS/Godot");
const GODOT = process.env.GODOT_BIN || (existsSync(bundled) ? bundled : "godot");
const missing = spawnSync(GODOT, ["--version"]).error?.code === "ENOENT";

test("shared Godot mod test harness (MockLoader + MockGameEnv) passes smoke checks", {
  skip: missing && !process.env.GODOT_BIN && "Godot unavailable"
}, async t => {
  const project = await mkdtemp(path.join(os.tmpdir(), "mpm-harness-smoke-"));
  t.after(() => rm(project, { recursive: true, force: true }));
  await writeFile(
    path.join(project, "project.godot"),
    'config_version=5\n\n[application]\nconfig/name="HarnessSmokeTest"\n',
    "utf8"
  );
  const res = spawnSync(GODOT, [
    "--headless", "--path", project,
    "--script", path.join(ROOT, "tests/mods/harness_smoke_test.gd")
  ], { encoding: "utf8", timeout: 20000 });
  assert.equal(res.status, 0, res.stdout + res.stderr);
  assert.match(res.stdout, /Harness smoke checks passed/);
});
