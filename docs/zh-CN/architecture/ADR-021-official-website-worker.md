# ADR-021 · 基于独立 Cloudflare Workers Static Assets 的官方网站

[English](../../en/architecture/ADR-021-official-website-worker.md) · **简体中文** · [繁體中文](../../zh-TW/architecture/ADR-021-official-website-worker.md)

日期：2026-12-28。状态：已采纳。

## 问题

玩家需要一个清晰的官方网站入口来了解 Machine Party 模组管理器：直观看见客户端界面、快速理解核心特性与文件安全保障、通过国内镜像或 GitHub Releases 一键下载 Windows 安装包、在下载后获得 Windows SmartScreen 放行指引，并查阅简/繁/英三语的零遥测隐私说明。

现有自定义域名 `machineparty.ailaogong.men` 绑定在 `services/update-worker` 上，且 CI 通过单文件 REST 上传脚本（`scripts/deploy-worker.mjs`）部署。如果把官网静态文件直接塞入 `services/update-worker`，会让官网迭代与桌面签名更新服务耦合，并在后续更新 Worker 时有覆盖静态资源的风险。

## 决策

- 新建 `apps/web/` 作为零构建的独立静态站点，通过 Cloudflare Workers Static Assets 部署为独立 Worker（`machine-party-website`）；薄封装 `worker.mjs` 负责规范路由（`/`、`/mods`、`/thanks`、`/privacy`）、安全响应头、缓存策略及未知路径的严格 `404`。
- `apps/web/public/` 坚持原生 HTML、CSS 与 ES 模块，不引入打包器或外部依赖；视觉延续桌面端工业暗色色板（`apps/desktop/ui/tokens.css`）并提供三语联动 WebP 截图。
- 在 `services/update-worker/wrangler.json` 中增加 `WEBSITE` Service Binding 并同时绑定正式官网域名 `mpmodmanager.ailaogong.men`；`services/update-worker/app-updates.mjs` 在两个域名上保持全部 `/v1/*` 更新与目录接口完全不变，将 `mpmodmanager.ailaogong.men` 的非 `/v1/*` 路径转发给 `machine-party-website`，并将 `machineparty.ailaogong.men` 的非 `/v1/*` 页面访问 `301` 永久重定向至 `mpmodmanager.ailaogong.men`。由于 `scripts/deploy-worker.mjs` 动态读取 `wrangler.json` 中的 `services` 与自定义域名列表，现有 CI 无需修改即可保留全部绑定。
- 官网同域读取 `/v1/app-updates/stable/latest.json` 获取实时最新 Windows 版本与下载地址（保留与 `package.json` 同步的内置兜底版本），并在 `/mods` 页同域实时拉取 `/v1/catalog.json?inventory=id&prepare=1` 与 `/v1/covers/*` 展示已收录模组（更新目录时自动同步，无需重发官网），同时展示开放生态项目（`JamesGZM/mpm-core` SDK 与 `1140691970/MachineParty-Game-Mods`）。
- 遵循项目隐私原则，官网不植入任何分析统计或第三方追踪脚本。

## 备选方案

- **独立域名部署 Cloudflare Pages**：需要额外维护域名，并需为 `latest.json` 放开 CORS 或额外维护代理函数。
- **把 Static Assets 直接合入 `services/update-worker`**：扩大签名更新 Worker 的变更面，且需要重写 `scripts/deploy-worker.mjs` 的资产上传逻辑。
- **引入 Vue/Vite 等 SPA 框架**：为 3 个静态页引入完整构建链和第三方依赖，违背 [ADR-001](ADR-001-project-boundaries.md) 的零构建边界。

## 兼容性

- 所有 `/v1/app-updates/*`、`/v1/app-downloads/*`、`/v1/catalog.json`、`/v1/downloads/*` 与 `/v1/covers/*` 端点对已安装桌面客户端保持完全兼容。
- 首次上线时必须先部署 `machine-party-website`（`apps/web`），再部署带 `WEBSITE` 绑定的 `machine-party-updates`。
- 未来若迁往独立官网域名，只需直接将 `machine-party-website` 绑定到新域名，无需改动站点代码。

## 证据

已通过 `npm run check:architecture`、`npm test`（含 `tests/contracts/website.test.mjs`、`tests/contracts/update-worker.test.mjs` 与 `tests/architecture/boundaries.test.mjs`）以及桌面端/移动端本地浏览器实测截图（覆盖 `/`、`/thanks`、`/privacy`、三语切换与下载渠道菜单）。
