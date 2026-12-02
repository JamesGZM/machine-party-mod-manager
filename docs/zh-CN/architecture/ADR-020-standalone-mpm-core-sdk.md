# ADR-020 · 独立 MIT `mpm-core` SDK 仓库与主仓消费迁移

[English](../../en/architecture/ADR-020-standalone-mpm-core-sdk.md) · **简体中文** · [繁體中文](../../zh-TW/architecture/ADR-020-standalone-mpm-core-sdk.md)

- **状态**：已落地并完成无头验证
- **日期**：2026-12-02
- **关联决策**：[ADR-001](ADR-001-project-boundaries.md)、[ADR-009](ADR-009-bundled-first-party-mods.md)、[ADR-010](ADR-010-shared-repository-mods.md)、[ADR-017](ADR-017-modular-boundaries-and-core-runtime.md)、[ADR-018](ADR-018-mod-development-sdk.md)、[ADR-019](ADR-019-version-compatibility-contracts.md)

## 背景与问题

在 [ADR-017](ADR-017-modular-boundaries-and-core-runtime.md) 与 [ADR-018](ADR-018-mod-development-sdk.md) 落地后，`mpm-core` 已承载 Hub v3、`event_bus`、`locale`、`lobby_ui`、`minigame_sdk`、`fx_pool` 与 `hook_chain`，主仓 `mods/` 下则维护着 7 款第一方小游戏。但继续将 `mpm-core` 与 `mods/_shared/` 留在 GPL-3.0-only 的 `machine-party-mod-manager` 仓库内，带来了三个结构性问题：

1. **第三方作者协议与上手门槛**：社区模组作者若希望以宽松协议基于 `mpm-core` 开发模组、复用模板脚手架与 Godot 测试沙盒，不应被迫克隆 GPL-3.0 的桌面管理器主仓。
2. **胶水文件跨模组重复（`mods/_shared/`）**：7 款小游戏各自拷贝一份 `team_support.gd`（7 份），`roller-carnival`、`bubble-blitz`、`spike-ring` 还各自保留了旧版 `override_{game,local_game,picker,playlist}.gd`（12 份），只能靠 `--sync-shared` 同步脚本维持一致，而非真正的运行时复用。
3. **发布节奏耦合**：共享运行库、测试 Harness、开发者文档与桌面客户端混在同一仓库中，导致变更历史与版本周期互相牵绊。

## 决策方案

将 `mpm-core`（`v0.2.0`）拆分为独立、零依赖的 **MIT 开源 SDK 仓库**（[`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core)），主仓 `machine-party-mod-manager` 通过 SHA-256 锁文件消费该运行库并彻底移除 `mods/_shared/` 与 `mods/mpm-core/`：

### 1. 独立 MIT SDK 仓库（`JamesGZM/mpm-core`，`v0.2.0`）

- **运行库（`src/`）**：
  - 升级至 `v0.2.0`（`priority: -100`、`minLoaderApi: 2`、`gameVersions: ["v2.1.2"]`），并在 lint 与打包阶段强制校验 `CORE_VERSION === mod.json.version`。
  - 将 `team_support.gd` 收编进 `mpm-core`（注册至 `res://mods_mpm_core/team_support.gd`），通过 `Engine.get_meta(&"mpm_core")` 与 `loader.registry("mpm_core")` 同时暴露 `team_support_script` 与 `create_team_support()`，并保持全部既有 API 100% 向后兼容。
  - 统一承载权威 Hub v3 覆写脚本（`override_game.gd`、`override_local_game.gd`、`override_picker.gd`、`override_playlist.gd`）及 `event_bus.gd`、`locale_utils.gd`、`lobby_ui_coordinator.gd`、`minigame_sdk.gd`、`fx_pool.gd`、`hook_chain.gd`。
- **一站式零依赖开发套件（Node 22 原生内置 + Godot 4.5.2 headless）**：
  - `harness/`：可复用 `mock_loader.gd`（API v2 + `LOADER_VERSION = "7"` 与版本约束辅助）与 `mock_game_env.gd`。
  - `templates/`：可运行的 `templates/minigame/` 与 `templates/tool/` 起步模板，默认声明 `minLoaderApi: 2`、字符串 `requires: ["mpm-core"]` 与同级 `requireVersions`。
  - `tools/`：确定性 LF 归一化打包器（`pack.mjs`）、静态 GDScript + 清单 Linter（`lint.mjs`）与新模组脚手架（`new-mod.mjs`）。
  - `docs/{en,zh-CN,zh-TW}/`：三语 `getting-started.md`、`sdk-reference.md`、`versioning.md`、`publishing.md`。
  - `tests/`：自包含 Node + Godot 无头测试套件，覆盖运行库服务、`team_support`、双模板、静态 Linter 与确定性打包校验。

### 2. 主仓锁文件与本地覆盖解析机制

- 新增 `catalog/mpm-core-lock.json` 锁定上游 `mpm-core` 发行制品的精确 `repo`、`version`、`filename`、`size`、`sha256` 与 `releaseUrl`。
- 新增零依赖解析模块 `scripts/mpm-core-resolver.mjs`，按固定优先级解析 `mpm-core` 目录：
  1. `MPM_CORE_DIR` 环境变量覆盖（供跨仓库本地联调）。
  2. 已校验 `.sha256` 标记与锁文件一致的 `.cache/mpm-core/<version>/`。
  3. 兄弟仓库本地构建产物 `../mpm-core/dist/<filename>`（核对精确 `size` 与 `sha256` 后解压至 `.cache/mpm-core/<version>/`）。
  4. 从锁定的 `releaseUrl` 下载并校验精确 `size` 与 `sha256` 后解压缓存。
- 在 `scripts/pack-mod.mjs --verify-catalog` 与 `scripts/check_architecture.mjs`（`checkMpmCoreLockParity`）中校验 `catalog/mpm-core-lock.json` 与 `catalog/mods.json` 完全一致，并禁止 `mods/mpm-core/`、`mods/_shared/` 或重复 `team_support.gd` / `override_*.gd` 回流主仓。

### 3. 迁移 7 款第一方小游戏并删除 `mods/_shared/`

- 7 款自研小游戏（`roller-carnival`、`bubble-blitz`、`spike-ring`、`bomb-cart`、`bonus-standoff`、`core-heist`、`voltage-greed`）全部改为运行时从 `mpm-core` 获取 `team_support`（`create_team_support()` / `res://mods_mpm_core/team_support.gd`，在独立 `--self-test` 无 `mpm-core` 时优雅降级为个人混战）。
- 删除 7 款小游戏中的 `team_support.gd` 与旧版 3 款小游戏中的 12 个 `override_*.gd` 副本，在 `mod.json` 中补充 `minLoaderApi: 2` 与 `requireVersions: { "mpm-core": { "minVersion": "0.2.0" } }`（保持字符串 `requires`），随后删除 `mods/mpm-core/` 与 `mods/_shared/`。

## 备选方案

- **在主仓内保留 `mods/mpm-core/` 并对子目录单独声明 MIT**：否决；GPL-3.0 仓库内的混合协议子目录对贡献者仍不友好，且作者仍需克隆整个桌面管理器才能获得模板与测试沙盒。
- **使用 Git Submodule 引入 `mpm-core`**：否决；submodule 会增加普通 `git clone`、CI 缓存与 Windows 本地协作摩擦，远不如纯 SHA-256 锁文件 + `MPM_CORE_DIR` 简洁可靠。
- **通过 npm 或 Cargo workspace 分发 `mpm-core`**：违背 [ADR-001](ADR-001-project-boundaries.md)；Godot GDScript 模组的原生分发介质是 GitHub Release 与 R2/Worker 确定性 ZIP，而非 JS/Rust 包注册表。

## 兼容性

- **安装记录与事务仓库平滑迁移（`legacyRepos`）**：`catalog/mods.json` 中的 `mpm-core` 保持 `"inventoryById": true` 并将 `"repo"` 更新为 `"JamesGZM/mpm-core"`（[ADR-010](ADR-010-shared-repository-mods.md)）。由于 `"JamesGZM/machine-party-mod-manager"` 已归属于 `roller-carnival` 的 `legacyInventoryRepos`（用于 `installations.json` 键迁移并由 `bundled_catalog_parses_with_unique_inventory_keys` 强制唯一性校验），因此 `mpm-core` 刻意不添加 `legacyInventoryRepos`，而是声明 `"legacyRepos": ["JamesGZM/machine-party-mod-manager"]`。自桌面端 `v0.2.10` 起，`ModEntry::matches_recorded_repo` 在加载器更新（`installer/update.rs`）、卸载（`installer/mod.rs`）与 Steam 原版还原（`installer/steam_restore.rs`）中同时校验 `repo`、`legacyInventoryRepos` 与 `legacyRepos`，使既有 `v0.2.8` 副本中 `transactions.json` 记录 `tx.repo = "JamesGZM/machine-party-mod-manager"` 的 `mpm-core` 可无缝升级至 `JamesGZM/mpm-core`，同时继续拒绝未知或伪造仓库。
- **`v0.2.8` / `v0.2.9` 桌面客户端行为与强制发布顺序**：`v0.2.8` 的 `approved_updates` 会因 `local.repo != remote.repo` 拒绝 `mpm-core v0.2.0`（继续保留内置 `mpm-core v0.1.3`），**但仍会放行 7 款已升级小游戏**（它们的 `repo` 未变，且新版本已要求 `mpm-core >= v0.2.0`）。此外，`v0.2.9` 缺少 `legacyRepos` 兼容匹配，会导致已有 `v0.1.3` 事务自动升级时报错 `statusUnavailable`。将 `mpm-core` 的 `"minAppVersion"` 设为 `"0.2.10"` 后，`v0.2.9` 客户端会经传递依赖 `modCompatibility` 预检直接提示玩家先升级至 `v0.2.10`。发布顺序如下：
  1. 先发布 [`JamesGZM/mpm-core`](https://github.com/JamesGZM/mpm-core) `v0.2.0` GitHub Release（与锁文件字节完全一致的 `mpm-core-0.2.0.zip`）。
  2. 再发布包含 `legacyRepos` 事务仓库匹配与 `mpm-core` `"minAppVersion": "0.2.10"` 的桌面客户端 `v0.2.10`（使 `v0.2.10+` 客户端在同一单一 Ed25519 签名下直接消费 `JamesGZM/mpm-core` 并执行版本门禁，见 [ADR-019](ADR-019-version-compatibility-contracts.md)）。
  3. 最后在桌面端 `v0.2.10` 就绪后，再部署目录与 R2 更新（`catalog-worker.yml`，修订号 `2026-12-02.2-mpml1`）。
- **外部 `MachinePartyModLoader.exe` 共存**：7 款迁移后的小游戏在 `mod.json` 中均保留纯字符串 `"requires"`，版本下界写在同级 `"requireVersions"` 中。

## 验收门禁

- **独立 SDK 仓库（`JamesGZM/mpm-core`）**：`npm run lint && npm run pack && npm test`（连续两次打包 SHA-256 一致、Godot 4.5.2 无头运行库与 `team_support` 测试、双模板冒烟测试、Linter 与 `new-mod` 脚手架测试全部通过）。
- **主仓（`machine-party-mod-manager`）**：
  - 7 款迁移小游戏全部通过独立 Godot `--self-test`（`SELF_TEST_PASSED`）。
  - `node scripts/pack-mod.mjs --all --verify-catalog`、`npm run check:architecture`、`npm run lint:rust`、`npm run test:rust` 与 `npm test`（含经 `scripts/mpm-core-resolver.mjs` 解析 `mpm-core` 的全量 Godot 组队/共存集成测试与 `tests/contracts/documentation.test.mjs`）全部通过。
