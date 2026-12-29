# ADR-021: Official website served via dedicated Cloudflare Workers Static Assets

**English** · [简体中文](../../zh-CN/architecture/ADR-021-official-website-worker.md) · [繁體中文](../../zh-TW/architecture/ADR-021-official-website-worker.md)

Date: 2026-12-28. Status: accepted.

## Problem

Players need a dedicated landing page for Machine Party Mod Manager that showcases the desktop interface, explains core features and safety guarantees, offers fast multi-channel Windows downloads (Cloudflare mirror and GitHub Releases), provides post-download Windows SmartScreen guidance, and states the project's zero-telemetry privacy policy in all three supported languages.

The existing `machineparty.ailaogong.men` custom domain is bound to `services/update-worker`, which CI deploys via a single-file REST upload (`scripts/deploy-worker.mjs`). Embedding static website files directly inside `services/update-worker` would couple website iterations to the signed desktop update Worker and risk overwriting static assets during update-Worker deploys.

## Decision

- Create `apps/web/` as a standalone, zero-build static web application deployed to Cloudflare Workers Static Assets (`machine-party-website`) with a thin `worker.mjs` entry handling canonical routes (`/`, `/mods`, `/thanks`, `/privacy`), security headers, cache headers, and strict 404 responses for unknown paths.
- Keep `apps/web/public/` strictly native HTML, CSS, and ES modules with no bundler or external runtime dependencies, reusing the desktop app's industrial dark color system (`apps/desktop/ui/tokens.css`) and trilingual WebP screenshots.
- Add a `WEBSITE` Service Binding and a second custom domain (`mpmodmanager.ailaogong.men`) to `services/update-worker/wrangler.json` so `services/update-worker/app-updates.mjs` leaves all `/v1/*` release and catalog routes untouched on both domains while forwarding non-`/v1/*` requests on `mpmodmanager.ailaogong.men` to `machine-party-website` and permanently redirecting (`301`) non-`/v1/*` page requests from `machineparty.ailaogong.men` to `mpmodmanager.ailaogong.men`. Because `scripts/deploy-worker.mjs` reads `services` and `routes` dynamically from `wrangler.json`, existing CI update-Worker deployments preserve both domains and the binding without script changes.
- Fetch live Windows release version metadata from same-origin `/v1/app-updates/stable/latest.json` (with a version-checked fallback matching `package.json`) and live curated mod catalog metadata/covers on `/mods` from same-origin `/v1/catalog.json?inventory=id&prepare=1` and `/v1/covers/*`, keeping the catalog view automatically in sync without redeploying the website and highlighting the open ecosystem (`JamesGZM/mpm-core` SDK and `1140691970/MachineParty-Game-Mods`).
- Keep zero analytics or tracking scripts on the website, consistent with project privacy rules.

## Alternatives

- **Cloudflare Pages on a separate hostname**: adds a second domain to manage and requires CORS headers or a proxy function to read `/v1/app-updates/stable/latest.json`.
- **Single-Worker Static Assets inside `services/update-worker`**: increases blast radius on the signed updater Worker and requires rewriting `scripts/deploy-worker.mjs` to upload static asset manifests.
- **SPA framework (Vue/Vite)**: adds build tooling and dependencies unnecessary for three static pages, conflicting with [ADR-001](ADR-001-project-boundaries.md).

## Compatibility

- All `/v1/app-updates/*`, `/v1/app-downloads/*`, `/v1/catalog.json`, `/v1/downloads/*`, and `/v1/covers/*` paths remain byte-for-byte compatible for installed desktop clients.
- First-time production rollout must deploy `machine-party-website` (`apps/web`) before deploying the updated `machine-party-updates` binding so Cloudflare resolves the `WEBSITE` service target.
- If the website moves to a dedicated domain later, `machine-party-website` can be bound directly to that domain without changing website routing.

## Evidence

`npm run check:architecture`, `npm test` (including `tests/contracts/website.test.mjs`, `tests/contracts/update-worker.test.mjs`, and `tests/architecture/boundaries.test.mjs`), and local browser verification across desktop and mobile viewports covering `/`, `/thanks`, `/privacy`, language switching, and the channel menu.
