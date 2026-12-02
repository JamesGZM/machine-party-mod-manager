import assert from "node:assert/strict";
import { createHash, randomBytes } from "node:crypto";
import { access, mkdir, readFile, rename, rm, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { inflateRawSync } from "node:zlib";

const DEFAULT_ROOT = fileURLToPath(new URL("../", import.meta.url));
const STAMP_FILE = ".sha256";

const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let k = 0; k < 8; k++) c = (c & 1) !== 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[i] = c >>> 0;
  }
  return table;
})();

function crc32(bytes) {
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) {
    c = CRC_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) >>> 0;
}

function sha256Hex(bytes) {
  return createHash("sha256").update(bytes).digest("hex");
}

function findEndOfCentralDirectory(buf) {
  const minOffset = Math.max(0, buf.length - 65557);
  for (let i = buf.length - 22; i >= minOffset; i--) {
    if (buf.readUInt32LE(i) === 0x06054b50) {
      const commentLen = buf.readUInt16LE(i + 20);
      if (i + 22 + commentLen === buf.length) return i;
    }
  }
  throw new Error("Invalid ZIP archive: End of Central Directory not found");
}

export function normalizeZipEntryPath(rawName) {
  const name = rawName.replace(/\\/g, "/");
  if (!name || name.startsWith("/") || /^[A-Za-z]:/.test(name)) {
    throw new Error(`Unsafe ZIP entry path: ${rawName}`);
  }
  const normalized = path.posix.normalize(name);
  if (
    normalized === "." ||
    normalized === "./" ||
    normalized === ".." ||
    normalized.startsWith("../") ||
    normalized.endsWith("/") ||
    normalized.includes("\0")
  ) {
    throw new Error(`Unsafe ZIP entry path: ${rawName}`);
  }
  return normalized;
}

export function extractZipEntries(zipBuffer) {
  const buf = Buffer.isBuffer(zipBuffer) ? zipBuffer : Buffer.from(zipBuffer);
  const eocdOffset = findEndOfCentralDirectory(buf);
  const totalEntries = buf.readUInt16LE(eocdOffset + 10);
  const cdSize = buf.readUInt32LE(eocdOffset + 12);
  const cdOffset = buf.readUInt32LE(eocdOffset + 16);
  if (cdOffset + cdSize > eocdOffset) {
    throw new Error("Invalid ZIP archive: central directory out of bounds");
  }

  const files = [];
  let cursor = cdOffset;
  for (let i = 0; i < totalEntries; i++) {
    if (cursor + 46 > buf.length || buf.readUInt32LE(cursor) !== 0x02014b50) {
      throw new Error(`Invalid ZIP central directory header at index ${i}`);
    }
    const method = buf.readUInt16LE(cursor + 10);
    const expectedCrc = buf.readUInt32LE(cursor + 16);
    const compressedSize = buf.readUInt32LE(cursor + 20);
    const uncompressedSize = buf.readUInt32LE(cursor + 24);
    const nameLen = buf.readUInt16LE(cursor + 28);
    const extraLen = buf.readUInt16LE(cursor + 30);
    const commentLen = buf.readUInt16LE(cursor + 32);
    const localHeaderOffset = buf.readUInt32LE(cursor + 42);
    const rawName = buf.subarray(cursor + 46, cursor + 46 + nameLen).toString("utf8");
    cursor += 46 + nameLen + extraLen + commentLen;

    if (rawName.endsWith("/")) continue;
    const relPath = normalizeZipEntryPath(rawName);

    if (localHeaderOffset + 30 > buf.length || buf.readUInt32LE(localHeaderOffset) !== 0x04034b50) {
      throw new Error(`Invalid ZIP local file header for ${relPath}`);
    }
    const localNameLen = buf.readUInt16LE(localHeaderOffset + 26);
    const localExtraLen = buf.readUInt16LE(localHeaderOffset + 28);
    const dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen;
    const dataEnd = dataStart + compressedSize;
    if (dataEnd > buf.length) {
      throw new Error(`Truncated ZIP entry data for ${relPath}`);
    }

    const compressed = buf.subarray(dataStart, dataEnd);
    let data;
    if (method === 0) {
      data = Buffer.from(compressed);
    } else if (method === 8) {
      data = inflateRawSync(compressed);
    } else {
      throw new Error(`Unsupported ZIP compression method ${method} for ${relPath}`);
    }

    if (data.length !== uncompressedSize) {
      throw new Error(`ZIP size mismatch for ${relPath}: expected ${uncompressedSize}, got ${data.length}`);
    }
    if (crc32(data) !== expectedCrc) {
      throw new Error(`ZIP CRC32 mismatch for ${relPath}`);
    }
    files.push({ relPath, data });
  }
  return files;
}

async function fileExists(filePath) {
  try {
    await access(filePath);
    return true;
  } catch {
    return false;
  }
}

export async function readMpmCoreLock(rootDir = DEFAULT_ROOT) {
  const lockPath = path.join(rootDir, "catalog", "mpm-core-lock.json");
  const lock = JSON.parse(await readFile(lockPath, "utf8"));
  assert.equal(typeof lock.repo, "string", "mpm-core-lock.json missing repo");
  assert.equal(typeof lock.version, "string", "mpm-core-lock.json missing version");
  assert.equal(typeof lock.filename, "string", "mpm-core-lock.json missing filename");
  assert.ok(Number.isInteger(lock.size) && lock.size > 0, "mpm-core-lock.json invalid size");
  assert.match(lock.sha256, /^[a-f0-9]{64}$/, "mpm-core-lock.json invalid sha256");
  assert.equal(typeof lock.releaseUrl, "string", "mpm-core-lock.json missing releaseUrl");
  return lock;
}

function verifyZipBytes(bytes, lock, sourceLabel) {
  if (bytes.length !== lock.size) {
    throw new Error(
      `mpm-core ZIP size mismatch from ${sourceLabel}: expected ${lock.size}, got ${bytes.length}`
    );
  }
  const actualHash = sha256Hex(bytes);
  if (actualHash !== lock.sha256) {
    throw new Error(
      `mpm-core ZIP sha256 mismatch from ${sourceLabel}: expected ${lock.sha256}, got ${actualHash}`
    );
  }
}

async function isCacheValid(cacheDir, expectedSha256) {
  try {
    const stamp = (await readFile(path.join(cacheDir, STAMP_FILE), "utf8")).trim();
    if (stamp !== expectedSha256) return false;
    return await fileExists(path.join(cacheDir, "mod.json"));
  } catch {
    return false;
  }
}

async function extractToCache(zipBytes, cacheDir, lock) {
  const parentDir = path.dirname(cacheDir);
  await mkdir(parentDir, { recursive: true });
  const stageDir = path.join(
    parentDir,
    `.tmp-${lock.version}-${process.pid}-${randomBytes(4).toString("hex")}`
  );
  await mkdir(stageDir, { recursive: true });
  try {
    const entries = extractZipEntries(zipBytes);
    assert.ok(entries.some(entry => entry.relPath === "mod.json"), "mpm-core ZIP missing mod.json");
    for (const { relPath, data } of entries) {
      const dest = path.join(stageDir, relPath);
      await mkdir(path.dirname(dest), { recursive: true });
      await writeFile(dest, data);
    }
    await writeFile(path.join(stageDir, STAMP_FILE), `${lock.sha256}\n`, "utf8");

    if (await fileExists(cacheDir)) {
      if (await isCacheValid(cacheDir, lock.sha256)) {
        return cacheDir;
      }
      await rm(cacheDir, { recursive: true, force: true });
    }
    try {
      await rename(stageDir, cacheDir);
    } catch (err) {
      if (await isCacheValid(cacheDir, lock.sha256)) {
        return cacheDir;
      }
      throw err;
    }
    return cacheDir;
  } finally {
    await rm(stageDir, { recursive: true, force: true });
  }
}

export async function resolveMpmCoreDir({ rootDir = DEFAULT_ROOT, allowDownload = true } = {}) {
  if (process.env.MPM_CORE_DIR) {
    const overrideDir = path.resolve(process.env.MPM_CORE_DIR);
    if (!(await fileExists(path.join(overrideDir, "mod.json")))) {
      throw new Error(`MPM_CORE_DIR (${overrideDir}) does not contain mod.json`);
    }
    return overrideDir;
  }

  const lock = await readMpmCoreLock(rootDir);
  const cacheDir = path.join(rootDir, ".cache", "mpm-core", lock.version);
  if (await isCacheValid(cacheDir, lock.sha256)) {
    return cacheDir;
  }

  const siblingZip = path.resolve(rootDir, "../mpm-core/dist", lock.filename);
  if (await fileExists(siblingZip)) {
    const bytes = await readFile(siblingZip);
    verifyZipBytes(bytes, lock, siblingZip);
    return await extractToCache(bytes, cacheDir, lock);
  }

  if (!allowDownload) {
    throw new Error(
      `Unable to resolve mpm-core ${lock.version}: cache missing, sibling ${siblingZip} not found, and downloads disabled`
    );
  }

  const response = await fetch(lock.releaseUrl, { redirect: "follow" });
  if (!response.ok) {
    throw new Error(`Failed to download mpm-core from ${lock.releaseUrl}: HTTP ${response.status}`);
  }
  const bytes = Buffer.from(await response.arrayBuffer());
  verifyZipBytes(bytes, lock, lock.releaseUrl);
  return await extractToCache(bytes, cacheDir, lock);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const dir = await resolveMpmCoreDir();
  process.stdout.write(`${dir}\n`);
}
