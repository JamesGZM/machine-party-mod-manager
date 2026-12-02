# ADR-019 · 双层版本兼容性契约

[English](../../en/architecture/ADR-019-version-compatibility-contracts.md) · **简体中文** · [繁體中文](../../zh-TW/architecture/ADR-019-version-compatibility-contracts.md)

- **状态**：已落地并完成无头验证
- **日期**：2026-12-02
- **关联决策**：[ADR-001](ADR-001-project-boundaries.md)、[ADR-002](ADR-002-catalog-source.md)、[ADR-006](ADR-006-online-catalog.md)、[ADR-013](ADR-013-signed-native-installs.md)、[ADR-017](ADR-017-modular-boundaries-and-core-runtime.md)、[ADR-018](ADR-018-mod-development-sdk.md)

## 背景与问题

在 [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) 与 [ADR-018](ADR-018-mod-development-sdk.md) 之后，模组已广泛依赖 `mpm-core` 与内置加载器 API v2 能力（`register_script`、`registry`、`on_lobby`、`hook_chain`、动态 Hub 槽位等）。随着 `mpm-core` 独立演进以及后续管理器版本引入新能力，现有机制暴露出三类兼容性缺口：

1. **游戏运行期缺少加载器与依赖版本校验**：`mpm_bootstrap.gd` v6 仅检查依赖模组 ID 是否存在，不检查依赖版本上下界，也不检查当前加载器是否满足模组要求的最低 API 版本。手动安装或 `mods/` 目录版本失配时，问题会延迟到局内 GDScript 报错，而不是按模组安全跳过。
2. **目录与管理器缺少前置版本门禁**：`catalog/mods.json` 虽已有 `requires[].minVersion`，但无法声明依赖上界（`maxVersion`）、最低管理器版本（`minAppVersion`）或最低内置加载器 API 版本（`minLoaderApi`），旧版管理器可能误下载或安装超出自身能力的新模组。
3. **外部加载器共存与单签名目录约束**：第一方模组必须继续兼容外部 `MachinePartyModLoader.exe`（其要求 `mod.json` 中的 `"requires"` 为纯字符串 ID 数组），同时在线目录分发必须在不破坏 Ed25519 签名校验的前提下兼容 `v0.2.8` 客户端（[ADR-006](ADR-006-online-catalog.md)、[ADR-013](ADR-013-signed-native-installs.md)）。

## 决策方案：双层版本兼容性契约

在保持 `catalog/mods.json` 为 `schema: 1` 且维持单一 Ed25519 离线目录签名的前提下，在**游戏运行期**与**管理器/在线目录层**同步建立版本兼容性契约。

### 第 1 层：运行期兜底（`mod.json` + `mpm_bootstrap.gd` v7）

- 将 `LOADER_VERSION` 从 `"6"` 升至 `"7"`，保持 `API_VERSION = 2`（Rust 侧同步暴露 `pck_loader::LOADER_API_VERSION = 2`，并在 `LoaderStatus` 中以小驼峰 `apiVersion` 序列化）。
- 在 `mpm_bootstrap.gd` 中新增纯数字版本比较器 `_compare_numeric_versions(a, b)`（支持可选前缀 `v`/`V`、点分非负整数、末尾零归一化，非数字输入返回 `-999`），与 `apps/desktop/ui/versions.js` 及 `catalog::compare_numeric_versions` 行为完全一致。
- 在 `_discover_and_init_mods()` 中执行逐模组兼容性检查：
  - **最低加载器 API（`minLoaderApi`）**：若清单声明了整型 `minLoaderApi` 且 `API_VERSION < minLoaderApi`，向 `user://modloader.log` 写入 `"skipped mod <id>: requires loader API >= <min> (current <api>)"` 并跳过该模组。
  - **依赖版本区间（`minVersion` / `maxVersion`）**：同时支持两种写法：
    1. 纯字符串数组 `"requires": ["mpm-core"]` 搭配可选同级映射 `"requireVersions": { "mpm-core": { "minVersion": "0.2.0", "maxVersion": "0.9.9" } }`；
    2. `"requires"` 内的对象条目 `{ "id": "mpm-core", "minVersion": "0.2.0", "maxVersion": "0.9.9" }`。
  - 激活模组前验证所有依赖均已加载且满足 `minVersion <= dep_ver <= maxVersion`。不满足时仅跳过当前模组并在 `user://modloader.log` 记录清晰原因，绝不阻塞健康的同级模组加载。

### 第 2 层：管理器、Rust 领域层、桌面 UI 与目录 Worker（`schema: 1`）

- **目录可选字段扩展（`catalog/mods.json` 与 `catalog.rs`）**：
  - `ModRequirement.max_version`（`"maxVersion"`）：依赖版本上界。
  - `ModEntry.min_app_version`（`"minAppVersion"`）：最低管理器版本要求。
  - `ModEntry.min_loader_api`（`"minLoaderApi"`）：最低内置加载器 API 版本要求。
- **Rust 领域校验与 IPC 硬门禁**（保持领域模块不依赖 Tauri，遵循 [ADR-001](ADR-001-project-boundaries.md)）：
  - `catalog::check_entry_compatibility(entry, app_version, loader_api)` 剥离 `app_version` 的预发布/构建后缀（例如 `0.2.9-rc1` → `0.2.9`）后再与 `minAppVersion` 做数值比较，并校验 `loader_api >= minLoaderApi`，不满足时返回 `"appUpdateRequired: <min>"` 或 `"loaderApiTooOld: <min>"`。
  - `installer::deps::resolve_install_order` 与 `dependency_needs_upgrade` 同步校验 `max_version` 与 `min_version`，目录版本或已安装版本越界时统一返回 `"dependencyVersion: <id>"`（绝不静默降级已安装依赖）。
  - `installer::deps::check_chain_compatibility(order, app_version, loader_api)` 校验完整拓扑依赖链，确保依赖了不兼容运行库的模组在下载或落盘前即给出最严格的升级要求。
  - `commands.rs` 在 `download_mod`、`install_mod` 与 `update_mod` 中于触碰缓存包或磁盘之前调用依赖链兼容性校验；`uninstall_mod` 保持畅通，所有既有 IPC 命令名不变。
- **桌面 UI 透明提示与防呆**：
  - `online-catalog.js` 校验可选的 `minAppVersion`、`minLoaderApi` 与 `requires[].maxVersion`，并在请求 `/v1/catalog.json` 时附带可选的 `app` 与 `loaderApi` 查询参数。
  - 纯逻辑模块 `catalog.js`（`resolveDependencies` 与 `modCompatibility`）同步检查目标模组及其传递依赖链。
  - 不兼容模组继续在目录中可见，卡片与详情弹窗展示简洁三语提示（`languages.js`）；未安装模组的主按钮转为引导更新管理器，批量安装自动排除不兼容项，已安装模组仍保留卸载入口。
- **目录 Worker（`services/catalog-worker/catalog.mjs`）**：
  - 兼容接收可选的 `app` 与 `loaderApi` 查询参数，同时对 `prepare=1` 继续原样返回 R2 中的已签名目录文档。

### 外部 `MachinePartyModLoader.exe` 字符串 `requires` 兼容保障

外部 `MachinePartyModLoader.exe` 假定 `mod.json` 中的 `"requires"` 为纯字符串 ID 数组。若第一方清单直接改为对象数组，会导致外部加载器用户无法加载模组。因此所有第一方模组与官方 SDK 模板保持 `"requires": ["mpm-core"]` 纯字符串格式，将版本区间写在可选的同级 `"requireVersions"` 映射中并配合 `"minLoaderApi"`；内置 `mpm_bootstrap.gd` v7 则同时兼容 `"requireVersions"` 与对象形式的 `"requires"`。

### 与 `v0.2.8` 的单 Ed25519 签名兼容

`authorize_mod_updates` 继续针对 R2 原始 JSON 文档校验单一分离式 Ed25519 签名（`X-Mod-Catalog-Signature`）。由于 `minAppVersion`、`minLoaderApi` 与 `requires[].maxVersion` 均为 `schema: 1` 的可选增量字段，`v0.2.8` 客户端会安全忽略未知字段而不破坏验签；`v0.2.9+` 客户端则完整解析这些字段，在 UI 中展示不兼容卡片与更新引导，并由 Rust 命令层执行最终硬门禁。

## 备选方案

- **将 `catalog/mods.json` 升级至 `schema: 2`**：否决；`v0.2.8` 客户端会直接拒绝非 `1` 的 schema，导致存量用户无法刷新在线目录。
- **在 `catalog-worker` 维护双签名目录或按客户端动态裁剪 JSON**：否决；动态裁剪会破坏单一离线签名验证（违背 [ADR-013](ADR-013-signed-native-installs.md)），双签名会显著增加发布与运维出错面。
- **在 `mod.json` 中仅使用对象数组形式的 `"requires"`**：否决；会破坏外部 `MachinePartyModLoader.exe` 共存。
- **在 `mod.json` 新增独立的 `godotVersion` 字段**：否决；Godot `4.5.2` 与 `Machine Party` `v2.1.2`（`gameVersions`）一对一绑定，新增字段徒增维护面。
- **在桌面 UI 中直接隐藏不兼容模组**：否决；用户会误以为模组下架，而非得知只需更新管理器即可安装。

## 兼容性

- 完全保留 `catalog/mods.json` `schema: 1`、单一 Ed25519 签名、`installations.json`、`game-path.json`、既有 Tauri IPC 命令名以及外部 `MachinePartyModLoader.exe` 共存。
- 未声明 `minLoaderApi`、`requireVersions`、`minAppVersion` 或 `maxVersion` 的既有模组行为完全不变。
- `LOADER_VERSION` 从 `"6"` 升至 `"7"`，`API_VERSION` 保持 `2`，已受管 PCK 副本可通过既有加载器升级链路平滑更新。

## 验收门禁

- **运行期（Godot 4.5.2 无头测试）**：`node --test tests/mods/loader-version-constraints.test.mjs tests/mods/loader-lobby-ui.test.mjs` 验证数值版本比较器、`minLoaderApi` 跳过、`requireVersions` 与对象形式 `minVersion`/`maxVersion` 拦截、`user://modloader.log` 日志与健康同级模组正常加载。
- **Rust**：`npm run lint:rust && npm run test:rust` 验证 `LoaderStatus.apiVersion`、`catalog::check_entry_compatibility`（含预发布后缀）、`deps` 的 `max_version` 与传递链兼容检查及 `commands.rs` 门禁。
- **UI 与 Worker 契约**：`node --test tests/ui/*.test.mjs tests/contracts/*.test.mjs` 验证 UI 兼容性提示与拦截、批量安装排除、Worker 查询参数兼容且签名头不变，以及三语文档链接完整性。
