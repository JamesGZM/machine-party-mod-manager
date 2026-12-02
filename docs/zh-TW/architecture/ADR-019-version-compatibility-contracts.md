# ADR-019 · 雙層版本相容性契約

[English](../../en/architecture/ADR-019-version-compatibility-contracts.md) · [简体中文](../../zh-CN/architecture/ADR-019-version-compatibility-contracts.md) · **繁體中文**

- **狀態**：已落地並完成無頭驗證
- **日期**：2026-12-02
- **關聯決策**：[ADR-001](ADR-001-project-boundaries.md)、[ADR-002](ADR-002-catalog-source.md)、[ADR-006](ADR-006-online-catalog.md)、[ADR-013](ADR-013-signed-native-installs.md)、[ADR-017](ADR-017-modular-boundaries-and-core-runtime.md)、[ADR-018](ADR-018-mod-development-sdk.md)

## 背景與問題

在 [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) 與 [ADR-018](ADR-018-mod-development-sdk.md) 之後，模組已廣泛相依於 `mpm-core` 與內建載入器 API v2 能力（`register_script`、`registry`、`on_lobby`、`hook_chain`、動態 Hub 槽位等）。隨著 `mpm-core` 獨立演進以及後續管理器版本引入新能力，現有機制暴露出三類相容性缺口：

1. **遊戲執行期缺少載入器與相依版本校驗**：`mpm_bootstrap.gd` v6 僅檢查相依模組 ID 是否存在，不檢查相依版本上下界，也不檢查目前載入器是否滿足模組要求的最低 API 版本。手動安裝或 `mods/` 目錄版本失配時，問題會延遲到局內 GDScript 報錯，而非依模組安全跳過。
2. **目錄與管理器缺少前置版本門禁**：`catalog/mods.json` 雖已有 `requires[].minVersion`，但無法宣告相依上界（`maxVersion`）、最低管理器版本（`minAppVersion`）或最低內建載入器 API 版本（`minLoaderApi`），舊版管理器可能誤下載或安裝超出自身能力的新模組。
3. **外部載入器共存與單簽章目錄約束**：第一方模組必須持續相容外部 `MachinePartyModLoader.exe`（其要求 `mod.json` 中的 `"requires"` 為純字串 ID 陣列），同時線上目錄分發必須在不破壞 Ed25519 簽章校驗的前提下相容 `v0.2.8` 用戶端（[ADR-006](ADR-006-online-catalog.md)、[ADR-013](ADR-013-signed-native-installs.md)）。

## 決策方案：雙層版本相容性契約

在保持 `catalog/mods.json` 為 `schema: 1` 且維持單一 Ed25519 離線目錄簽章的前提下，於**遊戲執行期**與**管理器／線上目錄層**同步建立版本相容性契約。

### 第 1 層：執行期兜底（`mod.json` + `mpm_bootstrap.gd` v7）

- 將 `LOADER_VERSION` 從 `"6"` 升至 `"7"`，維持 `API_VERSION = 2`（Rust 側同步匯出 `pck_loader::LOADER_API_VERSION = 2`，並在 `LoaderStatus` 中以小駝峰 `apiVersion` 序列化）。
- 在 `mpm_bootstrap.gd` 中新增純數字版本比較器 `_compare_numeric_versions(a, b)`（支援可選前綴 `v`/`V`、點分非負整數、末尾零正規化，非數字輸入回傳 `-999`），與 `apps/desktop/ui/versions.js` 及 `catalog::compare_numeric_versions` 行為完全一致。
- 在 `_discover_and_init_mods()` 中執行逐模組相容性檢查：
  - **最低載入器 API（`minLoaderApi`）**：若清單宣告了整數型 `minLoaderApi` 且 `API_VERSION < minLoaderApi`，向 `user://modloader.log` 寫入 `"skipped mod <id>: requires loader API >= <min> (current <api>)"` 並跳過該模組。
  - **相依版本區間（`minVersion` / `maxVersion`）**：同時支援兩種寫法：
    1. 純字串陣列 `"requires": ["mpm-core"]` 搭配可選同級映射 `"requireVersions": { "mpm-core": { "minVersion": "0.2.0", "maxVersion": "0.9.9" } }`；
    2. `"requires"` 內的物件項目 `{ "id": "mpm-core", "minVersion": "0.2.0", "maxVersion": "0.9.9" }`。
  - 啟用模組前驗證所有相依均已載入且滿足 `minVersion <= dep_ver <= maxVersion`。不滿足時僅跳過目前模組並在 `user://modloader.log` 記錄清晰原因，絕不阻塞健康的同級模組載入。

### 第 2 層：管理器、Rust 領域層、桌面 UI 與目錄 Worker（`schema: 1`）

- **目錄可選欄位擴充（`catalog/mods.json` 與 `catalog.rs`）**：
  - `ModRequirement.max_version`（`"maxVersion"`）：相依版本上界。
  - `ModEntry.min_app_version`（`"minAppVersion"`）：最低管理器版本要求。
  - `ModEntry.min_loader_api`（`"minLoaderApi"`）：最低內建載入器 API 版本要求。
- **Rust 領域校驗與 IPC 硬門禁**（保持領域模組不相依於 Tauri，遵循 [ADR-001](ADR-001-project-boundaries.md)）：
  - `catalog::check_entry_compatibility(entry, app_version, loader_api)` 剝離 `app_version` 的預發行／建置後綴（例如 `0.2.9-rc1` → `0.2.9`）後再與 `minAppVersion` 做數值比較，並校驗 `loader_api >= minLoaderApi`，不滿足時回傳 `"appUpdateRequired: <min>"` 或 `"loaderApiTooOld: <min>"`。
  - `installer::deps::resolve_install_order` 與 `dependency_needs_upgrade` 同步校驗 `max_version` 與 `min_version`，目錄版本或已安裝版本越界時統一回傳 `"dependencyVersion: <id>"`（絕不靜默降級已安裝相依）。
  - `installer::deps::check_chain_compatibility(order, app_version, loader_api)` 校驗完整拓撲相依鏈，確保相依於不相容運行庫的模組在下載或落盤前即回報最嚴格的升級要求。
  - `commands.rs` 在 `download_mod`、`install_mod` 與 `update_mod` 中於觸碰快取套件或磁碟前呼叫相依鏈相容性校驗；`uninstall_mod` 保持暢通，所有既有 IPC 命令名不變。
- **桌面 UI 透明提示與防呆**：
  - `online-catalog.js` 校驗可選的 `minAppVersion`、`minLoaderApi` 與 `requires[].maxVersion`，並在請求 `/v1/catalog.json` 時附帶可選的 `app` 與 `loaderApi` 查詢參數。
  - 純邏輯模組 `catalog.js`（`resolveDependencies` 與 `modCompatibility`）同步檢查目標模組及其傳遞相依鏈。
  - 不相容模組繼續於目錄中可見，卡片與詳情彈窗顯示簡潔三語提示（`languages.js`）；未安裝模組的主按鈕轉為引導更新管理器，批次安裝自動排除不相容項目，已安裝模組仍保留移除入口。
- **目錄 Worker（`services/catalog-worker/catalog.mjs`）**：
  - 相容接收可選的 `app` 與 `loaderApi` 查詢參數，同時對 `prepare=1` 繼續原樣回傳 R2 中的已簽章目錄文件。

### 外部 `MachinePartyModLoader.exe` 字串 `requires` 相容保障

外部 `MachinePartyModLoader.exe` 假定 `mod.json` 中的 `"requires"` 為純字串 ID 陣列。若第一方清單直接改為物件陣列，會導致外部載入器使用者無法載入模組。因此所有第一方模組與官方 SDK 範本維持 `"requires": ["mpm-core"]` 純字串格式，將版本區間寫在可選的同級 `"requireVersions"` 映射中並搭配 `"minLoaderApi"`；內建 `mpm_bootstrap.gd` v7 則同時相容 `"requireVersions"` 與物件形式的 `"requires"`。

### 與 `v0.2.8` 的單 Ed25519 簽章相容

`authorize_mod_updates` 繼續針對 R2 原始 JSON 文件校驗單一分離式 Ed25519 簽章（`X-Mod-Catalog-Signature`）。由於 `minAppVersion`、`minLoaderApi` 與 `requires[].maxVersion` 均為 `schema: 1` 的可選增量欄位，`v0.2.8` 用戶端會安全忽略未知欄位而不破壞驗簽；`v0.2.9+` 用戶端則完整解析這些欄位，於 UI 展示不相容卡片與更新引導，並由 Rust 命令層執行最終硬門禁。

## 備選方案

- **將 `catalog/mods.json` 升級至 `schema: 2`**：否決；`v0.2.8` 用戶端會直接拒絕非 `1` 的 schema，導致存量使用者無法重新整理線上目錄。
- **在 `catalog-worker` 維護雙簽章目錄或依用戶端動態裁剪 JSON**：否決；動態裁剪會破壞單一離線簽章驗證（違背 [ADR-013](ADR-013-signed-native-installs.md)），雙簽章則會顯著增加發佈與維運出錯面。
- **在 `mod.json` 中僅使用物件陣列形式的 `"requires"`**：否決；會破壞外部 `MachinePartyModLoader.exe` 共存。
- **在 `mod.json` 新增獨立的 `godotVersion` 欄位**：否決；Godot `4.5.2` 與 `Machine Party` `v2.1.2`（`gameVersions`）一對一綁定，新增欄位徒增維護面。
- **在桌面 UI 中直接隱藏不相容模組**：否決；使用者會誤以為模組下架，而非得知只需更新管理器即可安裝。

## 相容性

- 完全保留 `catalog/mods.json` `schema: 1`、單一 Ed25519 簽章、`installations.json`、`game-path.json`、既有 Tauri IPC 命令名以及外部 `MachinePartyModLoader.exe` 共存。
- 未宣告 `minLoaderApi`、`requireVersions`、`minAppVersion` 或 `maxVersion` 的既有模組行為完全不變。
- `LOADER_VERSION` 從 `"6"` 升至 `"7"`，`API_VERSION` 維持 `2`，已受管 PCK 副本可透過既有載入器升級路徑平滑更新。

## 驗收門禁

- **執行期（Godot 4.5.2 無頭測試）**：`node --test tests/mods/loader-version-constraints.test.mjs tests/mods/loader-lobby-ui.test.mjs` 驗證數值版本比較器、`minLoaderApi` 跳過、`requireVersions` 與物件形式 `minVersion`/`maxVersion` 攔截、`user://modloader.log` 日誌與健康同級模組正常載入。
- **Rust**：`npm run lint:rust && npm run test:rust` 驗證 `LoaderStatus.apiVersion`、`catalog::check_entry_compatibility`（含預發行後綴）、`deps` 的 `max_version` 與傳遞鏈相容檢查及 `commands.rs` 門禁。
- **UI 與 Worker 契約**：`node --test tests/ui/*.test.mjs tests/contracts/*.test.mjs` 驗證 UI 相容性提示與攔截、批次安裝排除、Worker 查詢參數相容且簽章標頭不變，以及三語文件連結完整性。
