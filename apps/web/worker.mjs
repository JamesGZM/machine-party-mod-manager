const ROUTE_REWRITES = new Map([
  ["/", "/index.html"],
  ["/index.html", "/index.html"],
  ["/mods", "/mods/"],
  ["/mods/", "/mods/"],
  ["/mods.html", "/mods/"],
  ["/thanks", "/thanks/"],
  ["/thanks/", "/thanks/"],
  ["/thanks.html", "/thanks/"],
  ["/privacy", "/privacy/"],
  ["/privacy/", "/privacy/"],
  ["/privacy.html", "/privacy/"]
]);

const STATIC_FILES = new Set([
  "/styles.css",
  "/i18n.js",
  "/releases.js",
  "/catalog.js",
  "/site.js",
  "/favicon.ico",
  "/robots.txt"
]);

function isAllowedAssetPath(pathname) {
  if (STATIC_FILES.has(pathname)) return true;
  if (!pathname.startsWith("/assets/")) return false;
  const filename = pathname.slice("/assets/".length);
  return /^[A-Za-z0-9._-]+$/.test(filename) && !filename.includes("..");
}

function applyHeaders(response, pathname) {
  const headers = new Headers(response.headers);
  headers.set("X-Content-Type-Options", "nosniff");
  headers.set("Referrer-Policy", "strict-origin-when-cross-origin");
  headers.set("X-Frame-Options", "DENY");
  if (!headers.has("Cache-Control")) {
    headers.set(
      "Cache-Control",
      pathname.startsWith("/assets/") || pathname === "/favicon.ico"
        ? "public, max-age=604800"
        : "public, max-age=300"
    );
  }
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers
  });
}

export default {
  async fetch(request, env) {
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response(null, { status: 405, headers: { Allow: "GET, HEAD" } });
    }
    if (!env?.ASSETS || typeof env.ASSETS.fetch !== "function") {
      return new Response("Website assets unavailable", {
        status: 503,
        headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store" }
      });
    }

    const url = new URL(request.url);
    const rewritten = ROUTE_REWRITES.get(url.pathname);
    if (!rewritten && !isAllowedAssetPath(url.pathname)) {
      return new Response("Not found", {
        status: 404,
        headers: {
          "Content-Type": "text/plain; charset=utf-8",
          "Cache-Control": "no-store",
          "X-Content-Type-Options": "nosniff"
        }
      });
    }

    const targetUrl = new URL(rewritten || url.pathname, url.origin);
    const assetRequest = new Request(targetUrl.href, {
      method: request.method,
      headers: request.headers
    });
    const response = await env.ASSETS.fetch(assetRequest);
    if (response.status === 404) {
      return new Response("Not found", {
        status: 404,
        headers: {
          "Content-Type": "text/plain; charset=utf-8",
          "Cache-Control": "no-store",
          "X-Content-Type-Options": "nosniff"
        }
      });
    }
    return applyHeaders(response, rewritten || url.pathname);
  }
};
