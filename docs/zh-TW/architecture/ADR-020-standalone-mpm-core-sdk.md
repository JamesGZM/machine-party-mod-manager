# ADR-020 · 獨立 MIT `mpm-core` SDK 儲存庫與主倉消費遷移

[English](../../en/architecture/ADR-020-standalone-mpm-core-sdk.md) · [简体中文](../../zh-CN/architecture/ADR-020-standalone-mpm-core-sdk.md) · **繁體中文**

- **狀態**：已落地並完成無頭驗證
- **日期**：2026-12-02
- **關聯決策**：[ADR-001](ADR-001-project-boundaries.md)、[ADR-009](ADR-009-bundled-first-party-mods.md)、[ADR-010](ADR-010-shared-repository-mods.md)、[ADR-017](ADR-017-modular-boundaries-and-core-runtime.md)、[ADR-018](ADR-018-mod-development-sdk.md)、[ADR-019](ADR-019-version-compatibility-contracts.md)

## 背景與問題

在 [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) 與 [ADR-018](ADR-018-mod-development-sdk.md) 落地後，`mpm-core` 已承載 Hub v3、`event_bus`、`locale`、`lobby_ui`、`minigame_sdk`、`fx_pool` 與 `hook_chain`，主倉 `mods/` 下則維護著 7 款第一方小遊戲。但繼續將 `mpm-core` 與 `mods/_shared/` 留在 GPL-3.0-only 的 `machine-party-mod-manager` 儲存庫內，帶來三個結構性問題：

1. **第三方作者授權與上手門檻**：社群模組作者若希望以寬鬆授權基於 `mpm-core` 開發模組、複用範本腳手架與 Godot 測試沙盒，不應被迫複製 GPL-3.0 的桌面管理器主倉。
2. **膠水檔案跨模組重複（`mods/_shared/`）**：7 款小遊戲各自拷貝一份 `team_support.gd`（7 份），`roller-carnival`、`bubble-blitz`、`spike-ring` 還各自保留了舊版 `override_{game,local_game,picker,playlist}.gd`（12 份），只能靠 `--sync-shared` 同步腳本維持一致，而非真正的執行期複用。
3. **發佈節奏耦合**：共用運行庫、測試 Harness、開發者文件與桌面用戶端混在同一儲存庫中，導致變更歷史與版本週期互相牽絆。

## 決策方案

將 `mpm-core`（`v0.2.0`）拆分為獨立、零相依的 **MIT 開源 SDK 儲存庫**（[`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core)），主倉 `machine-party-mod-manager` 透過 SHA-256 鎖檔消費該運行庫並徹底移除 `mods/_shared/` 與 `mods/mpm-core/`：

### 1. 獨立 MIT SDK 儲存庫（`JamesGZM/mpm-core`，`v0.2.0`）

- **運行庫（`src/`）**：
  - 升級至 `v0.2.0`（`priority: -100`、`minLoaderApi: 2`、`gameVersions: ["v2.1.2"]`），並在 lint 與打包階段強制校驗 `CORE_VERSION === mod.json.version`。
  - 將 `team_support.gd` 收編進 `mpm-core`（註冊至 `res://mods_mpm_core/team_support.gd`），透過 `Engine.get_meta(&"mpm_core")` 與 `loader.registry("mpm_core")` 同時公開 `team_support_script` 與 `create_team_support()`，並維持全部既有 API 100% 向後相容。
  - 統一承載權威 Hub v3 覆寫腳本（`override_game.gd`、`override_local_game.gd`、`override_picker.gd`、`override_playlist.gd`）及 `event_bus.gd`、`locale_utils.gd`、`lobby_ui_coordinator.gd`、`minigame_sdk.gd`、`fx_pool.gd`、`hook_chain.gd`。
- **一站式零相依開發套件（Node 22 原生內建 + Godot 4.5.2 headless）**：
  - `harness/`：可複用 `mock_loader.gd`（API v2 + `LOADER_VERSION = "7"` 與版本約束輔助）與 `mock_game_env.gd`。
  - `templates/`：可執行的 `templates/minigame/` 與 `templates/tool/` 起步範本，預設宣告 `minLoaderApi: 2`、字串 `requires: ["mpm-core"]` 與同級 `requireVersions`。
  - `tools/`：確定性 LF 正規化打包器（`pack.mjs`）、靜態 GDScript + 清單 Linter（`lint.mjs`）與新模組腳手架（`new-mod.mjs`）。
  - `docs/{en,zh-CN,zh-TW}/`：三語 `getting-started.md`、`sdk-reference.md`、`versioning.md`、`publishing.md`。
  - `tests/`：自包含 Node + Godot 無頭測試套件，涵蓋運行庫服務、`team_support`、雙範本、靜態 Linter 與確定性打包校驗。

### 2. 主倉鎖檔與本機覆蓋解析機制

- 新增 `catalog/mpm-core-lock.json` 鎖定上游 `mpm-core` 發行製品的精確 `repo`、`version`、`filename`、`size`、`sha256` 與 `releaseUrl`。
- 新增零相依解析模組 `scripts/mpm-core-resolver.mjs`，依固定優先序解析 `mpm-core` 目錄：
  1. `MPM_CORE_DIR` 環境變數覆蓋（供跨儲存庫本機聯調）。
  2. 已校驗 `.sha256` 標記與鎖檔一致的 `.cache/mpm-core/<version>/`。
  3. 兄弟儲存庫本機建置產物 `../mpm-core/dist/<filename>`（核對精確 `size` 與 `sha256` 後解壓至 `.cache/mpm-core/<version>/`）。
  4. 從鎖定的 `releaseUrl` 下載並校驗精確 `size` 與 `sha256` 後解壓快取。
- 於 `scripts/pack-mod.mjs --verify-catalog` 與 `scripts/check_architecture.mjs`（`checkMpmCoreLockParity`）中校驗 `catalog/mpm-core-lock.json` 與 `catalog/mods.json` 完全一致，並禁止 `mods/mpm-core/`、`mods/_shared/` 或重複 `team_support.gd` / `override_*.gd` 回流主倉。

### 3. 遷移 7 款第一方小遊戲並刪除 `mods/_shared/`

- 7 款自研小遊戲（`roller-carnival`、`bubble-blitz`、`spike-ring`、`bomb-cart`、`bonus-standoff`、`core-heist`、`voltage-greed`）全部改為執行期從 `mpm-core` 取得 `team_support`（`create_team_support()` / `res://mods_mpm_core/team_support.gd`，於獨立 `--self-test` 無 `mpm-core` 時優雅降級為個人混戰）。
- 刪除 7 款小遊戲中的 `team_support.gd` 與舊版 3 款小遊戲中的 12 個 `override_*.gd` 複本，於 `mod.json` 中補齊 `minLoaderApi: 2` 與 `requireVersions: { "mpm-core": { "minVersion": "0.2.0" } }`（維持字串 `requires`），隨後刪除 `mods/mpm-core/` 與 `mods/_shared/`。

## 備選方案

- **在主倉內保留 `mods/mpm-core/` 並對子目錄單獨宣告 MIT**：否決；GPL-3.0 儲存庫內的混合授權子目錄對貢獻者仍不友善，且作者仍須複製整個桌面管理器才能取得範本與測試沙盒。
- **使用 Git Submodule 引入 `mpm-core`**：否決；submodule 會增加一般 `git clone`、CI 快取與 Windows 本機協作摩擦，遠不如純 SHA-256 鎖檔 + `MPM_CORE_DIR` 簡潔可靠。
- **透過 npm 或 Cargo workspace 分發 `mpm-core`**：違背 [ADR-001](ADR-001-project-boundaries.md)；Godot GDScript 模組的原生分發介質是 GitHub Release 與 R2/Worker 確定性 ZIP，而非 JS/Rust 套件登錄庫。

## 相容性

- **安裝紀錄與事務儲存庫平滑遷移（`legacyRepos`）**：`catalog/mods.json` 中的 `mpm-core` 維持 `"inventoryById": true` 並將 `"repo"` 更新為 `"JamesGZM/mpm-core"`（[ADR-010](ADR-010-shared-repository-mods.md)）。由於 `"JamesGZM/machine-party-mod-manager"` 已歸屬於 `roller-carnival` 的 `legacyInventoryRepos`（用於 `installations.json` 鍵遷移並由 `bundled_catalog_parses_with_unique_inventory_keys` 強制唯一性校驗），因此 `mpm-core` 刻意不新增 `legacyInventoryRepos`，而是宣告 `"legacyRepos": ["JamesGZM/machine-party-mod-manager"]`。自桌面端 `v0.2.10` 起，`ModEntry::matches_recorded_repo` 於載入器更新（`installer/update.rs`）、解除安裝（`installer/mod.rs`）與 Steam 原版還原（`installer/steam_restore.rs`）中同時校驗 `repo`、`legacyInventoryRepos` 與 `legacyRepos`，使既有 `v0.2.8` 副本中 `transactions.json` 記錄 `tx.repo = "JamesGZM/machine-party-mod-manager"` 的 `mpm-core` 可無縫升級至 `JamesGZM/mpm-core`，同時繼續拒絕未知或偽造儲存庫。
- **`v0.2.8` / `v0.2.9` 桌面用戶端行為與強制發佈順序**：`v0.2.8` 的 `approved_updates` 會因 `local.repo != remote.repo` 拒絕 `mpm-core v0.2.0`（維持內建 `mpm-core v0.1.3`），**但仍會放行 7 款已升級小遊戲**（其 `repo` 未變，且新版本已要求 `mpm-core >= v0.2.0`）。此外，`v0.2.9` 缺少 `legacyRepos` 相容比對，會導致既有 `v0.1.3` 事務自動升級時報錯 `statusUnavailable`。將 `mpm-core` 的 `"minAppVersion"` 設為 `"0.2.10"` 後，`v0.2.9` 用戶端會經傳遞依賴 `modCompatibility` 預檢直接提示玩家先升級至 `v0.2.10`。發佈順序如下：
  1. 先發佈 [`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core) `v0.2.0` GitHub Release（與鎖檔位元組完全一致的 `mpm-core-0.2.0.zip`）。
  2. 再發佈包含 `legacyRepos` 事務儲存庫比對與 `mpm-core` `"minAppVersion": "0.2.10"` 的桌面用戶端 `v0.2.10`（使 `v0.2.10+` 用戶端在同一單一 Ed25519 簽章下直接消費 `JamesGZM/mpm-core` 並執行版本門禁，見 [ADR-019](ADR-019-version-compatibility-contracts.md)）。
  3. 最後在桌面端 `v0.2.10` 就緒後，再部署目錄與 R2 更新（`catalog-worker.yml`，修訂號 `2026-12-02.2-mpml1`）。
- **外部 `MachinePartyModLoader.exe` 共存**：7 款遷移後的小遊戲在 `mod.json` 中皆維持純字串 `"requires"`，版本下界寫在同級 `"requireVersions"` 中。

## 驗收門禁

- **獨立 SDK 儲存庫（`JamesGZM/mpm-core`）**：`npm run lint && npm run pack && npm test`（連續兩次打包 SHA-256 一致、Godot 4.5.2 無頭運行庫與 `team_support` 測試、雙範本冒煙測試、Linter 與 `new-mod` 腳手架測試全部通過）。
- **主倉（`machine-party-mod-manager`）**：
  - 7 款遷移小遊戲全數通過獨立 Godot `--self-test`（`SELF_TEST_PASSED`）。
  - `node scripts/pack-mod.mjs --all --verify-catalog`、`npm run check:architecture`、`npm run lint:rust`、`npm run test:rust` 與 `npm test`（含經 `scripts/mpm-core-resolver.mjs` 解析 `mpm-core` 的全量 Godot 組隊／共存整合測試與 `tests/contracts/documentation.test.mjs`）全數通過。
