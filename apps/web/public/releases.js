export const REPO = "JamesGZM/machine-party-mod-manager";
export const PRODUCTION_ORIGIN = "https://mpmodmanager.ailaogong.men";
export const TRUSTED_MIRROR_ORIGINS = new Set([
  PRODUCTION_ORIGIN,
  "https://machineparty.ailaogong.men"
]);
export const LATEST_MANIFEST_PATH = "/v1/app-updates/stable/latest.json";

export const GITHUB_REPO_URL = `https://github.com/${REPO}`;
export const GITHUB_RELEASES_URL = `${GITHUB_REPO_URL}/releases`;
export const GITHUB_ISSUES_URL = `${GITHUB_REPO_URL}/issues`;
export const GITHUB_SECURITY_URL = `${GITHUB_REPO_URL}/blob/main/SECURITY.md`;
export const GITHUB_MOD_SUBMISSION_URL = `${GITHUB_REPO_URL}/issues/new?template=mod-submission.yml`;
export const MPM_CORE_REPO_URL = "https://github.com/JamesGZM/mpm-core";
export const COMMUNITY_MODS_REPO_URL = "https://github.com/1140691970/MachineParty-Game-Mods";

export const FALLBACK_RELEASE = Object.freeze({
  version: "0.2.11",
  mirrorPath: "/v1/app-downloads/0.2.11/setup.exe"
});

const SEMVER_RE = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;
const MIRROR_PATH_RE = /^\/v1\/app-downloads\/(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)\/setup\.exe$/;

export function isValidVersion(value) {
  return typeof value === "string" && SEMVER_RE.test(value.trim());
}

export function normalizeReleaseManifest(manifest) {
  if (!manifest || typeof manifest !== "object") return { ...FALLBACK_RELEASE };
  const version = typeof manifest.version === "string" ? manifest.version.trim() : "";
  if (!isValidVersion(version)) return { ...FALLBACK_RELEASE };

  let mirrorPath = `/v1/app-downloads/${version}/setup.exe`;
  const rawUrl = manifest.platforms?.["windows-x86_64"]?.url;
  if (typeof rawUrl === "string" && rawUrl.trim()) {
    try {
      const parsed = new URL(rawUrl.trim(), PRODUCTION_ORIGIN);
      if (TRUSTED_MIRROR_ORIGINS.has(parsed.origin) && MIRROR_PATH_RE.test(parsed.pathname)) {
        mirrorPath = parsed.pathname;
      }
    } catch {
      // Keep canonical mirror path derived from validated version.
    }
  }
  return { version, mirrorPath };
}

export function resolveDownloadChannels(release = FALLBACK_RELEASE, { currentOrigin = PRODUCTION_ORIGIN } = {}) {
  const version = isValidVersion(release?.version) ? release.version : FALLBACK_RELEASE.version;
  const mirrorPath = typeof release?.mirrorPath === "string" && MIRROR_PATH_RE.test(release.mirrorPath)
    ? release.mirrorPath
    : `/v1/app-downloads/${version}/setup.exe`;
  const sameOriginMirror = TRUSTED_MIRROR_ORIGINS.has(currentOrigin);
  const mirrorUrl = sameOriginMirror ? mirrorPath : `${PRODUCTION_ORIGIN}${mirrorPath}`;
  const githubUrl = `${GITHUB_RELEASES_URL}/download/v${version}/setup.exe`;
  const mirrorFilename = `MachinePartyModManager-${version}-setup.exe`;

  return [
    {
      id: "mirror",
      version,
      url: mirrorUrl,
      filename: mirrorFilename,
      sameOrigin: sameOriginMirror
    },
    {
      id: "github",
      version,
      url: githubUrl,
      filename: "setup.exe",
      sameOrigin: false
    }
  ];
}

export function findChannel(channels, id) {
  return channels.find(item => item.id === id) || channels[0];
}

export function buildLocalizedPath(pathname, locale) {
  const params = new URLSearchParams();
  if (locale) params.set("lang", locale);
  const query = params.toString();
  return query ? `${pathname}?${query}` : pathname;
}

export function buildThanksUrl({ channel = "mirror", version = FALLBACK_RELEASE.version, locale = "zh-CN", start = true } = {}) {
  const params = new URLSearchParams();
  params.set("channel", channel === "github" ? "github" : "mirror");
  if (isValidVersion(version)) params.set("v", version);
  if (locale) params.set("lang", locale);
  if (start) params.set("start", "1");
  return `/thanks?${params.toString()}`;
}
