# ADR-020: Standalone MIT `mpm-core` SDK Repository & Main Repo Migration

**English** · [简体中文](../../zh-CN/architecture/ADR-020-standalone-mpm-core-sdk.md) · [繁體中文](../../zh-TW/architecture/ADR-020-standalone-mpm-core-sdk.md)

- **Status**: Implemented & Headless Verified
- **Date**: 2026-12-02
- **Related**: [ADR-001](ADR-001-project-boundaries.md), [ADR-009](ADR-009-bundled-first-party-mods.md), [ADR-010](ADR-010-shared-repository-mods.md), [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md), [ADR-018](ADR-018-mod-development-sdk.md), [ADR-019](ADR-019-version-compatibility-contracts.md)

## Context

After [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) and [ADR-018](ADR-018-mod-development-sdk.md), `mpm-core` provided Hub v3, `event_bus`, `locale`, `lobby_ui`, `minigame_sdk`, `fx_pool`, and `hook_chain`, while seven first-party minigames lived under `mods/`. Keeping `mpm-core` and `mods/_shared/` inside the GPL-3.0-only `machine-party-mod-manager` repository created three structural problems:

1. **Licensing & onboarding friction for external authors**: Third-party mod creators who want to build permissively licensed mods against `mpm-core`, copy starter templates, or run the Godot test harness should not have to clone a GPL-3.0 desktop manager repository.
2. **Duplicated runtime glue (`mods/_shared/`)**: Every minigame still bundled a copied `team_support.gd` (7 copies), and three minigames (`roller-carnival`, `bubble-blitz`, `spike-ring`) still carried legacy `override_{game,local_game,picker,playlist}.gd` copies (12 files), requiring `--sync-shared` parity scripts instead of true runtime composition.
3. **Coupled release cadence**: Evolving the shared runtime library, test harness, and SDK docs alongside the desktop app coupled unrelated review and release histories.

## Decision

Extract `mpm-core` (`v0.2.0`) into a standalone, zero-dependency, **MIT-licensed** SDK repository ([`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core)) and consume it in `machine-party-mod-manager` via a SHA-256 pinned lockfile:

### 1. Standalone MIT SDK Repository (`JamesGZM/mpm-core`, `v0.2.0`)

- **Runtime library (`src/`)**:
  - Promotes `mpm-core` to `v0.2.0` (`priority: -100`, `minLoaderApi: 2`, `gameVersions: ["v2.1.2"]`) and enforces `CORE_VERSION == mod.json.version` parity at lint and pack time.
  - Folds `team_support.gd` directly into `mpm-core` (`res://mods_mpm_core/team_support.gd`), exposing `team_support_script` and `create_team_support()` on both `Engine.get_meta(&"mpm_core")` and `loader.registry("mpm_core")` while keeping all existing APIs 100% backward-compatible.
  - Owns the canonical Hub v3 overrides (`override_game.gd`, `override_local_game.gd`, `override_picker.gd`, `override_playlist.gd`) alongside `event_bus.gd`, `locale_utils.gd`, `lobby_ui_coordinator.gd`, `minigame_sdk.gd`, `fx_pool.gd`, and `hook_chain.gd`.
- **One-stop authoring toolkit (zero npm dependencies, Node 22 built-ins + Godot 4.5.2 headless)**:
  - `harness/`: reusable `mock_loader.gd` (API v2 + `LOADER_VERSION = "7"`, version constraint helpers) and `mock_game_env.gd`.
  - `templates/`: working `templates/minigame/` and `templates/tool/` starters using `minLoaderApi: 2`, string `requires: ["mpm-core"]`, and sibling `requireVersions`.
  - `tools/`: deterministic LF-normalized packager (`pack.mjs`), static GDScript + manifest linter (`lint.mjs`), and mod scaffolder (`new-mod.mjs`).
  - `docs/{en,zh-CN,zh-TW}/`: trilingual `getting-started.md`, `sdk-reference.md`, `versioning.md`, and `publishing.md`.
  - `tests/`: self-contained Node + Godot headless test suite covering runtime services, `team_support`, templates, linter, and deterministic ZIP parity.

### 2. Lockfile & Local-Override Resolution in `machine-party-mod-manager`

- Pin the exact upstream `mpm-core` release artifact in `catalog/mpm-core-lock.json` (`repo`, `version`, `filename`, `size`, `sha256`, `releaseUrl`).
- Provide zero-dependency `scripts/mpm-core-resolver.mjs` resolving `mpm-core` in strict priority order:
  1. `MPM_CORE_DIR` environment override (for local cross-repo development).
  2. Verified `.cache/mpm-core/<version>/` directory whose `.sha256` stamp matches `catalog/mpm-core-lock.json`.
  3. Local sibling build `../mpm-core/dist/<filename>` verified against lockfile `size` and `sha256`, extracted cleanly into `.cache/mpm-core/<version>/`.
  4. Pinned `releaseUrl` download verified against lockfile `size` and `sha256` before extraction.
- Enforce `catalog/mpm-core-lock.json` ↔ `catalog/mods.json` parity in `scripts/pack-mod.mjs --verify-catalog` and `scripts/check_architecture.mjs` (`checkMpmCoreLockParity`), and verify that neither `mods/mpm-core/`, `mods/_shared/`, nor duplicate `team_support.gd` / `override_*.gd` copies re-enter `mods/`.

### 3. Migrating the 7 First-Party Minigames & Deleting `mods/_shared/`

- Migrate all 7 first-party minigames (`roller-carnival`, `bubble-blitz`, `spike-ring`, `bomb-cart`, `bonus-standoff`, `core-heist`, `voltage-greed`) to acquire `team_support` at runtime from `mpm-core` (`create_team_support()` / `res://mods_mpm_core/team_support.gd`, degrading cleanly to FFA when `mpm-core` is absent in standalone `--self-test`).
- Remove `team_support.gd` from all 7 minigames, remove the 12 legacy `override_*.gd` duplicates from `roller-carnival`, `bubble-blitz`, and `spike-ring`, declare `minLoaderApi: 2` and `requireVersions: { "mpm-core": { "minVersion": "0.2.0" } }` alongside string `requires`, and delete `mods/mpm-core/` and `mods/_shared/`.

## Alternatives Considered

- **Keep `mpm-core` inside `machine-party-mod-manager` with per-directory MIT relicensing**: Rejected; mixed-license subdirectories inside a GPL-3.0 repo remain confusing for contributors and still force authors to clone the desktop manager for templates and harness code.
- **Embed `mpm-core` as a Git submodule**: Rejected; submodules complicate casual `git clone`, CI caching, and Windows developer workflows compared to a plain SHA-256 lockfile + optional `MPM_CORE_DIR`.
- **Publish `mpm-core` via npm or Cargo workspace**: Rejected per [ADR-001](ADR-001-project-boundaries.md); Godot GDScript mods are distributed as deterministic ZIPs via GitHub Releases and R2/Worker, not JS/Rust package registries.

## Compatibility

- **Seamless inventory & transaction repo migration (`legacyRepos`)**: `catalog/mods.json` keeps `"inventoryById": true` on `mpm-core` while updating `"repo"` to `"JamesGZM/mpm-core"` ([ADR-010](ADR-010-shared-repository-mods.md)). Because `roller-carnival` already owns `"JamesGZM/machine-party-mod-manager"` in `legacyInventoryRepos` (enforced by `bundled_catalog_parses_with_unique_inventory_keys` for `installations.json` key migration), `mpm-core` intentionally omits `legacyInventoryRepos` and instead declares `"legacyRepos": ["JamesGZM/machine-party-mod-manager"]`. Starting in desktop `v0.2.10`, `ModEntry::matches_recorded_repo` checks `repo`, `legacyInventoryRepos`, and `legacyRepos` across loader updates (`installer/update.rs`), uninstalls (`installer/mod.rs`), and Steam restores (`installer/steam_restore.rs`), allowing existing `v0.2.8` installs with `transactions.json` recording `tx.repo = "JamesGZM/machine-party-mod-manager"` to upgrade seamlessly to `JamesGZM/mpm-core` while still rejecting unknown/forged repositories.
- **`v0.2.8` / `v0.2.9` desktop client behavior & mandatory rollout order**: `v0.2.8`'s `approved_updates` rejects `mpm-core v0.2.0` (`local.repo != remote.repo`), leaving bundled `mpm-core v0.1.3` active, **while still approving all 7 updated minigames** (whose `repo` is unchanged and which now require `mpm-core >= v0.2.0`). Furthermore, `v0.2.9` lacked `legacyRepos` matching and failed auto-upgrading existing `v0.1.3` transactions with `statusUnavailable`. Stamping `"minAppVersion": "0.2.10"` on `mpm-core` causes `v0.2.9` clients to prompt for the `v0.2.10` manager update via transitive `modCompatibility` checks before attempting the upgrade. Rollout order:
  1. Publish the [`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core) `v0.2.0` GitHub Release (exact lockfile artifact `mpm-core-0.2.0.zip`).
  2. Release desktop manager `v0.2.10` with `legacyRepos` transaction-repo matching and `"minAppVersion": "0.2.10"` on `mpm-core` (so `v0.2.10+` clients adopt `JamesGZM/mpm-core` cleanly under the same single Ed25519 signature per [ADR-019](ADR-019-version-compatibility-contracts.md)).
  3. Deploy the catalog & R2 update (`catalog-worker.yml`, revision `2026-12-02.2-mpml1`) after desktop `v0.2.10` is published.
- **External `MachinePartyModLoader.exe` coexistence**: All migrated minigames keep `"requires"` as plain string IDs in `mod.json` and store minimum version bounds in sibling `"requireVersions"`.

## Verification Gates

- **Standalone SDK (`JamesGZM/mpm-core`)**: `npm run lint && npm run pack && npm test` (deterministic ZIP build run twice with identical SHA-256, Godot 4.5.2 headless tests for `mpm-core` runtime + `team_support` + both starter templates, linter, and `new-mod` CLI).
- **Main repository (`machine-party-mod-manager`)**:
  - Standalone Godot `--self-test` (`SELF_TEST_PASSED`) on all 7 migrated minigames.
  - `node scripts/pack-mod.mjs --all --verify-catalog`, `npm run check:architecture`, `npm run lint:rust`, `npm run test:rust`, and `npm test` (including headless Godot team & multi-minigame coexistence suites resolved via `scripts/mpm-core-resolver.mjs`, plus `tests/contracts/documentation.test.mjs`).
