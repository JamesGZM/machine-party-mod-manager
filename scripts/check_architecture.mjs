// Enforces the directory boundaries described in AGENTS.md and the architecture ADRs.
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { formatModLintIssues, lintAllMods } from "./mod-lint.mjs";
import { readMpmCoreLock } from "./mpm-core-resolver.mjs";

const root = fileURLToPath(new URL("../", import.meta.url));
const excluded = new Set(["node_modules", "target", "gen", "dist", "icons", "images"]);
const roots = ["apps", "services", "scripts", "tests"];
const ui = "apps/desktop/ui/";
const webPublic = "apps/web/public/";
const rustSrc = "apps/desktop/src-tauri/src/";
const tauriAllowed = new Set(["main.rs", "commands.rs", "app_updates.rs"].map(name => rustSrc + name));

export function checkSource(file, source) {
  const errors = [];
  const report = message => errors.push(`${file}: ${message}`);
  const imports = [...source.matchAll(/\b(?:import|export)\s+(?:[^;]*?\s+from\s*)?["']([^"']+)["']|\bimport\(\s*["']([^"']+)["']\s*\)/g)]
    .map(match => match[1] || match[2]);
  for (const specifier of imports) {
    const target = specifier.startsWith(".")
      ? path.posix.normalize(path.posix.join(path.posix.dirname(file), specifier))
      : specifier;
    if (target.startsWith("../")) report(`import escapes the repository: ${specifier}`);
    if (file.startsWith(ui) && (/^node:/.test(target) || !target.startsWith(ui))) report(`desktop UI imports ${specifier}`);
    if (file.startsWith(webPublic) && (/^node:/.test(target) || !target.startsWith(webPublic))) report(`website client imports ${specifier}`);
    if (file.startsWith("apps/web/") && target.startsWith("apps/desktop/")) report(`website imports desktop code ${specifier}`);
    if (file.startsWith("services/") && target.startsWith("apps/")) report(`service imports app code ${specifier}`);
  }
  if (file.startsWith(ui) && !file.endsWith("/bridge.js") && /__TAURI__/.test(source)) report("Tauri access must go through bridge.js");
  if (file.startsWith(rustSrc) && file.endsWith(".rs") && !tauriAllowed.has(file)
      && /\btauri(?:_plugin_\w+)?::|crate::commands\b/.test(source)) report("domain module depends on Tauri");
  if (file === rustSrc + "main.rs" && /#\[tauri::command\]/.test(source)) report("commands belong in commands.rs or their owning adapter");
  if (file.startsWith("tests/") && /readFile/.test(source) && /\.(?:replace|replaceAll)\s*\(/.test(source)
      && /writeFile|new Function|\beval\(|import\(\s*["'`]data:/.test(source)) report("tests must not rewrite production source");
  return errors;
}

async function walk(directory) {
  const found = [];
  for (const item of await fs.readdir(path.join(root, directory), {withFileTypes: true})) {
    if (excluded.has(item.name)) continue;
    const relative = path.posix.join(directory, item.name);
    if (item.isDirectory()) found.push(...await walk(relative));
    else if (/\.(?:m?js|rs)$/.test(item.name)) found.push(relative);
  }
  return found;
}

async function pathExists(targetPath) {
  try {
    await fs.access(targetPath);
    return true;
  } catch {
    return false;
  }
}

async function collectModFiles(dir) {
  const entries = await fs.readdir(dir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    if (entry.name.startsWith(".") || entry.isSymbolicLink()) continue;
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      files.push(...await collectModFiles(abs));
    } else if (entry.isFile()) {
      files.push(abs);
    }
  }
  return files;
}

export async function checkMpmCoreLockParity(rootDir = root) {
  const errors = [];

  for (const retiredDir of ["mods/mpm-core", "mods/_shared"]) {
    if (await pathExists(path.join(rootDir, retiredDir))) {
      errors.push(`${retiredDir}: must not exist; mpm-core is consumed externally via catalog/mpm-core-lock.json`);
    }
  }

  let lock = null;
  try {
    lock = await readMpmCoreLock(rootDir);
  } catch (err) {
    errors.push(`catalog/mpm-core-lock.json: ${err.message}`);
  }

  let catalog = null;
  try {
    catalog = JSON.parse(await fs.readFile(path.join(rootDir, "catalog/mods.json"), "utf8"));
  } catch (err) {
    errors.push(`catalog/mods.json: ${err.message}`);
  }

  if (lock && catalog && Array.isArray(catalog.mods)) {
    const entry = catalog.mods.find(mod => mod.id === "mpm-core");
    if (!entry) {
      errors.push("catalog/mods.json: missing mpm-core entry");
    } else {
      const expectedVersion = lock.version.startsWith("v") ? lock.version : `v${lock.version}`;
      if (entry.repo !== lock.repo) {
        errors.push(`catalog/mods.json: mpm-core repo '${entry.repo}' does not match lock '${lock.repo}'`);
      }
      if (entry.version !== expectedVersion) {
        errors.push(`catalog/mods.json: mpm-core version '${entry.version}' does not match lock '${expectedVersion}'`);
      }
      if (!entry.package) {
        errors.push("catalog/mods.json: mpm-core missing package metadata");
      } else {
        if (entry.package.filename !== lock.filename) {
          errors.push(`catalog/mods.json: mpm-core filename '${entry.package.filename}' does not match lock '${lock.filename}'`);
        }
        if (entry.package.size !== lock.size) {
          errors.push(`catalog/mods.json: mpm-core size '${entry.package.size}' does not match lock '${lock.size}'`);
        }
        if (entry.package.sha256 !== lock.sha256) {
          errors.push(`catalog/mods.json: mpm-core sha256 '${entry.package.sha256}' does not match lock '${lock.sha256}'`);
        }
      }
    }
  }

  const modsDir = path.join(rootDir, "mods");
  if (await pathExists(modsDir)) {
    const dirents = await fs.readdir(modsDir, { withFileTypes: true });
    for (const dirent of dirents) {
      if (!dirent.isDirectory() || dirent.name.startsWith(".")) continue;
      const modFiles = await collectModFiles(path.join(modsDir, dirent.name));
      for (const abs of modFiles) {
        const base = path.basename(abs);
        if (base === "team_support.gd" || /^override_.*\.gd$/.test(base)) {
          const rel = path.relative(rootDir, abs).split(path.sep).join("/");
          errors.push(`${rel}: duplicate shared runtime file must come from mpm-core instead of mods/${dirent.name}`);
        }
      }
    }
  }

  return errors;
}

export async function checkArchitecture() {
  const files = (await Promise.all(roots.map(walk))).flat()
    .filter(file => file !== "scripts/check_architecture.mjs" && !file.startsWith("tests/architecture/"));
  const errors = [];
  for (const file of files) errors.push(...checkSource(file, await fs.readFile(path.join(root, file), "utf8")));
  errors.push(...await checkMpmCoreLockParity(root));
  const modLint = await lintAllMods(root);
  errors.push(...formatModLintIssues(modLint.issues));
  return {files: files.length, errors};
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const result = await checkArchitecture();
  if (result.errors.length) {
    process.stderr.write(result.errors.join("\n") + "\n");
    process.exitCode = 1;
  } else {
    process.stdout.write(`Architecture boundaries passed (${result.files} source files).\n`);
  }
}
