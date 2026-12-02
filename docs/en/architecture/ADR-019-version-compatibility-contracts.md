# ADR-019: Two-Layer Version Compatibility Contracts

**English** · [简体中文](../../zh-CN/architecture/ADR-019-version-compatibility-contracts.md) · [繁體中文](../../zh-TW/architecture/ADR-019-version-compatibility-contracts.md)

- **Status**: Implemented & Headless Verified
- **Date**: 2026-12-02
- **Related**: [ADR-001](ADR-001-project-boundaries.md), [ADR-002](ADR-002-catalog-source.md), [ADR-006](ADR-006-online-catalog.md), [ADR-013](ADR-013-signed-native-installs.md), [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md), [ADR-018](ADR-018-mod-development-sdk.md)

## Context

After [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) and [ADR-018](ADR-018-mod-development-sdk.md), mods can depend on `mpm-core` and built-in loader API v2 features (`register_script`, `registry`, `on_lobby`, `hook_chain`, dynamic Hub slots). As `mpm-core` evolves independently and future manager releases add new loader or adapter capabilities, three compatibility gaps emerge:

1. **No runtime loader or dependency version checks**: `mpm_bootstrap.gd` v6 only checks whether a required mod ID exists, not whether its version satisfies lower/upper bounds or whether the active loader meets a mod's minimum API level. Manual installs or mismatched `mods/` directories fail with runtime GDScript errors instead of a clean per-mod skip.
2. **No manager/loader gating in the catalog**: `catalog/mods.json` supports `requires[].minVersion`, but cannot express an upper bound (`maxVersion`), a minimum manager version (`minAppVersion`), or a minimum built-in loader API (`minLoaderApi`). Older managers could download or install newer mods that depend on capabilities not yet shipped in that manager build.
3. **External loader coexistence & signed catalog constraints**: First-party mods must remain loadable under external `MachinePartyModLoader.exe` (which expects `"requires"` in `mod.json` to be an array of plain string IDs), and online catalog delivery must remain compatible with `v0.2.8` clients without breaking Ed25519 signature verification ([ADR-006](ADR-006-online-catalog.md), [ADR-013](ADR-013-signed-native-installs.md)).

## Decision

Adopt a **Two-Layer Version Compatibility Contract** spanning the in-game runtime loader and the desktop manager / online catalog pipeline, while keeping `catalog/mods.json` on `schema: 1` and preserving single Ed25519 catalog signing.

### Layer 1 — Runtime Enforcement (`mod.json` + `mpm_bootstrap.gd` v7)

- Bump `LOADER_VERSION` from `"6"` to `"7"` while keeping `API_VERSION = 2` (exposed to Rust as `pck_loader::LOADER_API_VERSION = 2` and serialized on `LoaderStatus` as camelCase `apiVersion`).
- Add a pure numeric comparator `_compare_numeric_versions(a, b)` in `mpm_bootstrap.gd` (optional leading `v`/`V`, dot-separated non-negative integers, trailing-zero normalization, returning `-999` on non-numeric input) matching `apps/desktop/ui/versions.js` and `catalog::compare_numeric_versions`.
- During `_discover_and_init_mods()`:
  - **Minimum loader API (`minLoaderApi`)**: If a manifest declares integer `minLoaderApi` and `API_VERSION < minLoaderApi`, log `"skipped mod <id>: requires loader API >= <min> (current <api>)"` to `user://modloader.log` and skip activation.
  - **Dependency version ranges (`minVersion` / `maxVersion`)**: Support **both**:
    1. Plain string `"requires": ["mpm-core"]` paired with an optional sibling map `"requireVersions": { "mpm-core": { "minVersion": "0.2.0", "maxVersion": "0.9.9" } }`.
    2. Object-form entries inside `"requires"`, e.g. `{ "id": "mpm-core", "minVersion": "0.2.0", "maxVersion": "0.9.9" }`.
  - Before activating a mod, verify every required dependency is loaded and satisfies `minVersion <= dep_ver <= maxVersion`. On mismatch or missing dependency, skip only the incompatible mod with an explicit `user://modloader.log` reason so healthy sibling mods continue to load normally.

### Layer 2 — Manager, Rust Domain, Desktop UI & Catalog Worker (`schema: 1`)

- **Optional schema-1 catalog fields** (`catalog/mods.json` & Rust `catalog.rs`):
  - `ModRequirement.max_version` (`"maxVersion"`): optional upper version bound for a dependency.
  - `ModEntry.min_app_version` (`"minAppVersion"`): optional minimum manager version.
  - `ModEntry.min_loader_api` (`"minLoaderApi"`): optional minimum built-in loader API version.
- **Rust domain & IPC hard gate** (keeping domain modules Tauri-free per [ADR-001](ADR-001-project-boundaries.md)):
  - `catalog::check_entry_compatibility(entry, app_version, loader_api)` compares the numeric core of `app_version` (stripping pre-release/build suffixes such as `0.2.9-rc1` → `0.2.9`) against `minAppVersion` and checks `loader_api >= minLoaderApi`, returning `"appUpdateRequired: <min>"` or `"loaderApiTooOld: <min>"`.
  - `installer::deps::resolve_install_order` and `dependency_needs_upgrade` enforce optional `max_version` alongside `min_version`, rejecting out-of-range catalog or installed versions with `"dependencyVersion: <id>"` (never silently downgrading an installed dependency).
  - `installer::deps::check_chain_compatibility(order, app_version, loader_api)` validates the entire resolved dependency chain so a mod depending on an incompatible library surfaces the strictest upgrade requirement before any download or file write.
  - `commands.rs` invokes chain compatibility checks in `download_mod`, `install_mod`, and `update_mod` before touching packages or disk, while keeping `uninstall_mod` unblocked and preserving all existing IPC command names.
- **Desktop UI transparent gating**:
  - `online-catalog.js` validates optional `minAppVersion`, `minLoaderApi`, and `requires[].maxVersion`, and appends optional `app` and `loaderApi` query parameters when fetching `/v1/catalog.json`.
  - Pure `catalog.js` (`resolveDependencies` and `modCompatibility`) evaluates both the target mod and its transitive `requires` chain.
  - Incompatible mods remain visible in the catalog with concise trilingual upgrade guidance (`languages.js`) on cards and in detail dialogs; install/update actions switch to a manager-update prompt, batch installs exclude incompatible mods automatically, and already-installed mods keep uninstall available.
- **Catalog Worker (`services/catalog-worker/catalog.mjs`)**:
  - Accepts optional `app` and `loaderApi` query parameters cleanly while continuing to serve the exact unmodified signed R2 catalog document for `prepare=1`.

### External `MachinePartyModLoader.exe` Compatibility Safeguard

External `MachinePartyModLoader.exe` parses `"requires"` in `mod.json` as an array of plain string IDs. Replacing string entries with objects in first-party manifests would break external loader users. Therefore, all first-party mods and official SDK templates keep `"requires": ["mpm-core"]` as plain strings and declare version constraints in the optional sibling `"requireVersions"` map alongside `"minLoaderApi"`, while built-in `mpm_bootstrap.gd` v7 accepts both `"requireVersions"` and object-form `"requires"`.

### Single Ed25519 Signature Compatibility with `v0.2.8`

`authorize_mod_updates` continues verifying the single detached Ed25519 signature (`X-Mod-Catalog-Signature`) over the exact R2 JSON document. Because `minAppVersion`, `minLoaderApi`, and `requires[].maxVersion` are optional additive fields on `schema: 1`, `v0.2.8` clients safely ignore unknown fields without breaking signature verification, while `v0.2.9+` clients parse and enforce them directly—allowing the UI to render incompatible cards with upgrade prompts while Rust commands enforce the hard install/download gate.

## Alternatives Considered

- **Bump `catalog/mods.json` to `schema: 2`**: Rejected; `v0.2.8` clients reject any schema other than `1`, which would immediately break online catalog refreshes for existing users.
- **Serve dual-signed or dynamically filtered catalog snapshots from `catalog-worker`**: Rejected; filtering JSON per client would require signing multiple variants or weakening offline signature verification, violating [ADR-013](ADR-013-signed-native-installs.md) and increasing operational error surface.
- **Use object-only `"requires"` in `mod.json`**: Rejected; breaks external `MachinePartyModLoader.exe` coexistence.
- **Add a separate `godotVersion` field to `mod.json`**: Rejected; Godot `4.5.2` is bound 1:1 to `Machine Party` `v2.1.2` (`gameVersions`), so an extra field adds surface area without distinct semantics.
- **Hide incompatible mods completely from the desktop UI**: Rejected; players would assume mods vanished instead of seeing a clear prompt to update the manager.

## Compatibility

- Preserves `catalog/mods.json` `schema: 1`, single Ed25519 signing, `installations.json`, `game-path.json`, existing Tauri IPC command names, and `MachinePartyModLoader.exe` coexistence.
- Existing mods without `minLoaderApi`, `requireVersions`, `minAppVersion`, or `maxVersion` continue to load and install unchanged.
- `LOADER_VERSION` advances from `"6"` to `"7"` while `API_VERSION` remains `2`, so managed PCK copies upgrade cleanly via the existing loader upgrade path.

## Verification Gates

- **Runtime (Godot 4.5.2 headless)**: `node --test tests/mods/loader-version-constraints.test.mjs tests/mods/loader-lobby-ui.test.mjs` verifies numeric version comparison, `minLoaderApi` skipping, `requireVersions` and object-form `minVersion`/`maxVersion` enforcement, `user://modloader.log` diagnostics, and healthy sibling loading.
- **Rust**: `npm run lint:rust && npm run test:rust` verifies `LoaderStatus.apiVersion`, `catalog::check_entry_compatibility` (including pre-release suffixes), `deps` `max_version` & transitive chain compatibility, and `commands.rs` gating.
- **UI & Worker contracts**: `node --test tests/ui/*.test.mjs tests/contracts/*.test.mjs` verifies UI compatibility gating, batch-install exclusion, Worker query parameter passthrough with intact signature headers, and trilingual documentation links.
