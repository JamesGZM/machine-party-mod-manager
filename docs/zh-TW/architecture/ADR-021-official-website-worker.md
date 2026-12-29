# ADR-021 · 基於獨立 Cloudflare Workers Static Assets 的官方網站

[English](../../en/architecture/ADR-021-official-website-worker.md) · [简体中文](../../zh-CN/architecture/ADR-021-official-website-worker.md) · **繁體中文**

日期：2026-12-28。狀態：已採納。

## 問題

玩家需要一個清晰的官方網站入口認識 Machine Party 模組管理器：直覺檢視客戶端介面、理解核心功能與檔案安全保障、透過鏡像或 GitHub Releases 一鍵下載 Windows 安裝程式、在下載後取得 Windows SmartScreen 放行指引，並查閱簡/繁/英三語的零遙測隱私說明。

現有自訂網域 `machineparty.ailaogong.men` 綁定於 `services/update-worker`，且 CI 透過單檔 REST 上傳腳本（`scripts/deploy-worker.mjs`）部署。若將官網靜態檔案直接放入 `services/update-worker`，會讓官網改版與桌面簽章更新服務耦合，並在後續更新 Worker 時有覆蓋靜態資產的風險。

## 決策

- 新增 `apps/web/` 作為零建置的獨立靜態網站，以 Cloudflare Workers Static Assets 部署為獨立 Worker（`machine-party-website`）；輕量 `worker.mjs` 處理規範路由（`/`、`/mods`、`/thanks`、`/privacy`）、安全標頭、快取策略以及未知路徑的嚴格 `404`。
- `apps/web/public/` 維持原生 HTML、CSS 與 ES 模組，不引入打包工具或外部相依；視覺延續桌面端工業暗色色票（`apps/desktop/ui/tokens.css`）並提供三語聯動 WebP 截圖。
- 於 `services/update-worker/wrangler.json` 加入 `WEBSITE` Service Binding 並同時綁定正式官網網域 `mpmodmanager.ailaogong.men`；`services/update-worker/app-updates.mjs` 於兩個網域保持所有 `/v1/*` 更新與目錄介面不變，將 `mpmodmanager.ailaogong.men` 的非 `/v1/*` 路徑轉交給 `machine-party-website`，並將 `machineparty.ailaogong.men` 的非 `/v1/*` 頁面訪問 `301` 永久重新導向至 `mpmodmanager.ailaogong.men`。因 `scripts/deploy-worker.mjs` 動態讀取 `wrangler.json` 中的 `services` 與自訂網域清單，既有 CI 無需改寫即可保留全部綁定。
- 官網同源讀取 `/v1/app-updates/stable/latest.json` 取得即時最新 Windows 版本與下載連結（保留與 `package.json` 同步的內建備援版本），並於 `/mods` 頁同源即時拉取 `/v1/catalog.json?inventory=id&prepare=1` 與 `/v1/covers/*` 呈現已收錄模組（更新目錄自動同步，無需重發官網），同時介紹開放生態專案（`JamesGZM/mpm-core` SDK 與 `1140691970/MachineParty-Game-Mods`）。
- 遵循專案隱私原則，官網不載入任何分析統計或第三方追蹤腳本。

## 備選方案

- **獨立網域部署 Cloudflare Pages**：需額外管理網域，並需為 `latest.json` 開放 CORS 或維護代理函式。
- **將 Static Assets 直接併入 `services/update-worker`**：擴大簽章更新 Worker 的影響面，且須重寫 `scripts/deploy-worker.mjs` 的靜態資源上傳流程。
- **導入 Vue/Vite 等 SPA 框架**：為 3 個靜態頁導入建置工具鏈與外部套件，不符合 [ADR-001](ADR-001-project-boundaries.md) 的零建置邊界。

## 相容性

- 所有 `/v1/app-updates/*`、`/v1/app-downloads/*`、`/v1/catalog.json`、`/v1/downloads/*` 與 `/v1/covers/*` 端點對已安裝桌面客戶端維持完全相容。
- 首次上線必須先部署 `machine-party-website`（`apps/web`），再部署含 `WEBSITE` 綁定的 `machine-party-updates`。
- 未來若切換至獨立官網網域，只需將 `machine-party-website` 綁定至新網域，無須修改網站程式碼。

## 證據

已通過 `npm run check:architecture`、`npm test`（包含 `tests/contracts/website.test.mjs`、`tests/contracts/update-worker.test.mjs` 與 `tests/architecture/boundaries.test.mjs`）以及桌面端與行動端本機瀏覽器實測截圖（涵蓋 `/`、`/thanks`、`/privacy`、三語切換與下載渠道選單）。
