<div align="center">

<img src="apps/desktop/src-tauri/icons/128x128@2x.png" width="80" alt="Machine Party Mod Manager icon">

# Machine Party Mod Manager

### One-click mod management for Machine Party.

Browse hand-curated mods for [Machine Party](https://store.steampowered.com/app/4108000/Machine_Party/), compare versions per Steam copy, and install or restore cleanly from one desktop window.

<p align="center">
  <a href="https://github.com/JamesGZM/machine-party-mod-manager/actions/workflows/check.yml"><img src="https://img.shields.io/github/actions/workflow/status/JamesGZM/machine-party-mod-manager/check.yml?branch=main&amp;style=flat-square&amp;label=checks" height="24" alt="Source checks"></a>
  <a href="https://github.com/JamesGZM/machine-party-mod-manager/releases/latest"><img src="https://img.shields.io/github/v/release/JamesGZM/machine-party-mod-manager?style=flat-square&amp;label=release&amp;color=C99A49" height="24" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/JamesGZM/machine-party-mod-manager?style=flat-square&amp;color=64748B" height="24" alt="License: GPL-3.0-only"></a>
</p>

<p align="center">
  <a href="https://mpmodmanager.ailaogong.men/"><img src="https://img.shields.io/badge/Website-mpmodmanager.ailaogong.men-C58D24?style=flat-square" height="24" alt="Official website: https://mpmodmanager.ailaogong.men"></a>
  <a href="#download"><img src="https://img.shields.io/badge/Windows-x64-D99A24?style=flat-square" height="24" alt="Windows: x64"></a>
  <a href="#catalogued-mods"><img src="https://img.shields.io/badge/Steam-Machine%20Party%20v2.1.2-7A2431?style=flat-square" height="24" alt="Steam: Machine Party v2.1.2"></a>
</p>

**[Website](https://mpmodmanager.ailaogong.men/)** · **[Download](#download)** · [Getting started](#getting-started) · [Documentation](docs/en/README.md) · [Changelog](CHANGELOG.md)

**English** · [简体中文](docs/readme/README.zh-CN.md) · [繁體中文](docs/readme/README.zh-TW.md)

</div>

<p align="center">
  <img src="docs/images/screenshot-catalog.png" width="100%" alt="Mod catalog with version and category tags">
</p>

<p align="center"><sub>The catalog shows each mod’s version, category, per-mod enable/disable switch, live-counted status &amp; category filters, and batch mode.</sub></p>

## At a glance

| Curated mod catalog | Verified backups & restore | Mirror access & signed updates |
| --- | --- | --- |
| Search mod titles in Simplified Chinese, Traditional Chinese and English across all catalogued mods. | Checks running processes, game fingerprints and mutual-exclusion conflicts before editing files, keeping per-copy backups for offline uninstall. | Syncs the online catalog and approved packages via the project's Cloudflare Worker without needing GitHub; silent signed app updates include release notes. |

Automatic Steam detection · Offline cache & restore · Trilingual UI (简体中文 / 繁體中文 / English)

## Download

Visit the official website **[mpmodmanager.ailaogong.men](https://mpmodmanager.ailaogong.men/)** (with Windows SmartScreen walkthrough), download directly from the mirror below, or use [GitHub Releases](https://github.com/JamesGZM/machine-party-mod-manager/releases/latest).

| Platform | Architecture | Download | Notes |
| --- | --- | --- | --- |
| Windows | x64 | [Stable v0.2.12 (`setup.exe`)](https://mpmodmanager.ailaogong.men/v1/app-downloads/0.2.12/setup.exe) | NSIS installer, signed in-app updates |

Run the Windows x64 NSIS installer.

Installed Windows clients verify the updater signature before installing.

## Future plans

Machine Party is available on Windows. macOS support is planned for a future release.

## Getting started

1. Launch the manager — it automatically locates your Steam copy of *Machine Party* (App ID `4108000`), or lets you pick a game folder manually in Settings.
2. Browse or search mods across all three languages; open any entry to check multiplayer requirements, conflicts, supported game versions and the author's repository.
3. Select **Install**. If the game is running, save your progress and choose **Close game and continue**. The manager verifies the package and backs up the files before applying it.
4. Use the card switch to enable or disable individual mods, filter by status (**All**, **Enabled**, **Disabled**, **Not installed**, **Updates**) or category (**Expansion**, **Game**, **Tool**, **Graphics**), enter **Batch** mode to install, enable, disable or uninstall multiple mods at once, or click the top-right gear icon to open **Settings** (language, game folder, built-in loader, Steam restore and app updates).

## The desktop app

| Settings modal | In-app update prompt |
| --- | --- |
| ![Settings modal](docs/images/screenshot-settings.png) | ![In-app update prompt](docs/images/screenshot-update.png) |

**v0.2.12** · Wasteland old-factory UI · Per-mod enable/disable switches · Live-counted status & category filters · Batch install/enable/disable/uninstall · Automatic dependency resolution · Settings modal (built-in loader v7 & Steam restore)

The update prompt illustrates a simulated upgrade from 0.1.2-11 to 0.1.2-12.

## Catalogued mods

The table lists the versions in this repository’s [catalog](catalog/mods.json). The manager offers them after the corresponding catalog revision is published.

| Mod | Version | Summary | Adapter & `v2.1.2` status |
| --- | --- | --- | --- |
| [Overtime](https://github.com/DarkJadeStone/MachineParty-Overtime) | `v1.7` | Play online or locally with up to eight players | Author CLI payload → MPML |
| [MachineParty+](https://github.com/Ghostx10742/MachineParty-Plus) | `v2.1.0` | Public lobbies, voice chat and text chat | Native MPML |
| [Bonus Standoff](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/bonus-standoff) | `v0.1.3` | 5-round underground vault round-table showdown (2-8+P, online FFA & team-party, pure mouse): Click Gold to Grab, Click Rival to Shoot & Steal +$20, or Click Self / Right-Click to Duck & Bait +$30/+1 ammo, plus Round 3 ammo drop | Native MPML |
| [Mortar Roulette](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/mortar-roulette) | `v0.1.0` | 5-round simultaneous artillery prediction (2-8+P, Pure Mouse): pick a tile to dodge & grab Gold Pallets, drop color-tagged shells on rivals, and unleash R5 '+' cross blasts | Native MPML |
| [Catwalk Shove](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/catwalk-shove) | `v0.1.0` | High-altitude molten-foundry twin-plate crossing (2-8+P, Pure Keyboard WASD + Space Shove): shove rivals onto untested plates or into the furnace | Native MPML |
| [Factory Impostor](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/factory-impostor) | `v0.1.0` | 60s crowd-stealth social deduction (2-8+P, WASD + Space): mimic orthogonal NPC dummies to sneak punch-clocks and punch real rivals to unmask them | Native MPML |
| [Bubble Blitz](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/bubble-blitz) | `v0.1.10` | Fast 3-HP hybrid water-bubble arena across 4 randomized maps | Native MPML |
| [Team Party](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/team-party) | `v0.1.2` | Room-level 2-4 team setup & chair swapping, vanilla minigame hooks, and shared team registry API | Native MPML |
| [Lobby Bots](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/lobby-bots) | `v0.2.2` | Add or remove ready bots in online rooms. | Native MPML |
| [Standalone HD](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/standalone-hd) | `v0.1.2` | Sharper 3D rendering with the existing window and HUD layout | Native MPML |
| [Player Spotlight](https://github.com/JamesGZM/machine-party-mod-manager/tree/main/mods/player-spotlight) | `v0.1.1` | Local-only overhead industrial spotlight on your own character across 3D minigames | Native MPML |

See [candidate mods and inclusion rules](docs/en/catalog/mods.md) for acceptance checklists, upstream licensing notes and conflict groups.

## Release notes

- **App `v0.2.12` & Catalog `2026-12-31.2-mpml1`** · Preserves full offline toggle, uninstall, shared `mpm-core` protection, and Steam restore for locally installed archived first-party mods, bundles the refreshed catalog, and adds three new first-party minigames — **Mortar Roulette (`v0.1.0`)**, **Catwalk Shove (`v0.1.0`)**, and **Factory Impostor (`v0.1.0`)** — with R2 cover art and native `team-party` support.
- **App `v0.2.11`** · Refreshes the desktop UI with a dilapidated *Machine Party* wasteland old-factory theme (peeling bloodstained concrete wall backdrop, bolted rusted scrap-iron cards, chipped safety-ochre pushbuttons, scuffed caution stripes, and vintage green Bakelite toggle switches) while keeping the original logo, layout, filters and workflows intact.
- **App `v0.2.10` & Catalog `2026-12-02.2-mpml1`** · Fixes `mpm-core` (`v0.1.3` → `v0.2.0`) auto-upgrade `statusUnavailable` for players upgrading from `v0.2.8` by adding optional `legacyRepos` transaction-repo matching across updates, uninstalls, and Steam restores, and stamps `minAppVersion: "0.2.10"` on `mpm-core` so `v0.2.9` clients prompt to update first.
- **App `v0.2.9` & Catalog `2026-12-02.1-mpml1`** · Adds two-layer version compatibility checks (built-in loader v7 `minLoaderApi`/`requireVersions`/`maxVersion` + desktop `minAppVersion`/`minLoaderApi`/`maxVersion` gating with update prompts), extracts standalone MIT [`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core) (`v0.2.0`) with shared `team_support` and Hub v3, and migrates all 7 first-party minigames (`roller-carnival` `v0.1.16`, `bubble-blitz` `v0.1.10`, `spike-ring` `v0.1.8`, `core-heist` `v0.1.5`, `bomb-cart` `v0.1.5`, `voltage-greed` `v0.1.3`, `bonus-standoff` `v0.1.3`) onto `mpm-core >= v0.2.0`.
- **App `v0.2.8` & Catalog `2026-11-29.2-mpml1`** · Auto-upgrades outdated hidden `library` dependencies (`mpm-core` `v0.1.3`), adds legacy Overtime conflict detection and dependency preflight cleanup before file swaps, keeps `team_only` minigames (**Core Heist `v0.1.4`**, **Bomb Cart `v0.1.4`**) visible and greyed out (`[Team Mode]`) until Team Party is enabled, counts `lobby-bots` before minigame admission, isolates Stage HUD temp-team scoring (`team-party` `v0.1.2`), and updates `voltage-greed` (`v0.1.2`), `bonus-standoff` (`v0.1.2`), `bubble-blitz` (`v0.1.9`), `roller-carnival` (`v0.1.15`), and `spike-ring` (`v0.1.7`).
- **App `v0.2.7`** · Opens **Bomb Cart** and **Core Heist** in the verified stable catalog, backed by `mpm-core` (`v0.1.1`) minigame admission gating and `team-party` (`v0.1.1`).
- **Catalog `2026-11-29.1-mpml1`** · Adds **Bonus Standoff (`v0.1.1`)**, updates **MPM Core (`v0.1.2`)**, and polishes multi-round hub loading, picker/briefing input icons, PauseMenu/unpause guards, vanilla state restoration, and celebration disconnect score handling across **Roller Carnival (`v0.1.14`)**, **Bubble Blitz (`v0.1.8`)**, **Spike Ring (`v0.1.6`)**, **Core Heist (`v0.1.3`)**, **Bomb Cart (`v0.1.3`)**, and **Voltage Greed (`v0.1.1`)**. [Full changelog](CHANGELOG.md).

## Documentation

| Guide | Purpose |
| --- | --- |
| [Product requirements](docs/en/requirements.md) | Player flows, catalog order, search and acceptance criteria |
| [Current architecture](docs/en/architecture/README.md) | Components, Steam detection, catalog, installs and ADRs |
| [Development guide](docs/en/development/README.md) | Setup, layout, commands and verification |
| [Mod development specification](docs/en/development/mod-development.md) | Authoring, testing, catalog integration and deterministic R2 packaging |
| [Releasing](docs/en/development/releasing.md) | Signed desktop updates, release notes and release workflow |
| [Candidate mods and inclusion](docs/en/catalog/mods.md) | Game baseline, candidates, licences and the acceptance checklist |
| [Catalog delivery](docs/en/catalog/delivery.md) | Worker catalog, owner-approved publishing and mainland China acceptance (planned) |
| [UI design](docs/en/ui-design.md) | Layout, cards, settings, dialogs and planned flows |

All guides: [docs](docs/README.md).

## Privacy

The manager and [official website](https://mpmodmanager.ailaogong.men/privacy) have no telemetry or analytics. Chosen game paths (`game-path.json`), per-copy install records (`installations.json`), package caches and backups stay strictly on disk. Network requests only reach the project's Worker endpoints for the online catalog, approved packages and signed app updates. Read [SECURITY.md](SECURITY.md) before sharing diagnostics.

## Contributing

Recommend a mod or submit a new version with the [mod submission form](https://github.com/JamesGZM/machine-party-mod-manager/issues/new?template=mod-submission.yml). For bugs, features and code, read [CONTRIBUTING.md](CONTRIBUTING.md). Coding agents follow [AGENTS.md](AGENTS.md). Get help through [SUPPORT.md](SUPPORT.md) and report vulnerabilities privately via [SECURITY.md](SECURITY.md).

## License

The manager is licensed under the [GNU General Public License v3.0 only](LICENSE) (SPDX `GPL-3.0-only`). Official builds are free.

Machine Party Mod Manager is a community project and is not affiliated with the game's developer. The game, third-party mods and cover images belong to their respective owners and keep their own licences; authors, versions and sources are shown on each entry. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Acknowledgements

- Community mod authors: [DarkJadeStone (Overtime)](https://github.com/DarkJadeStone/MachineParty-Overtime), [Ghostx10742 (MachineParty+)](https://github.com/Ghostx10742/MachineParty-Plus), [Lnksoul (Broadcast 8P Freecam)](https://github.com/Lnksoul/MachineParty_Broadcast8P_Freecam_Patcher), [Binary1936 (eight-player mod)](https://github.com/Binary1936/machine-party-8p) and [Krunk-theduck (MPML)](https://github.com/Krunk-theduck/MachinePartyModLoader).
- [Tauri](https://tauri.app/) and the open-source Rust and JavaScript dependencies listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
