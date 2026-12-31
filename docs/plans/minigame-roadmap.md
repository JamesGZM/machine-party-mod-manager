# 《机械派对》精品自研小游戏开发总规划

> 本目录为中文内部开发规划与企划文档，不面向终端用户发布，不要求三语同步。待各模组开发验收并合入 `catalog/mods.json` 后，再按仓库规范补齐三语文档与封面。

---

## 1. 产品定位与精品阵型

《机械派对（Machine Party）》原版 15 款关卡（`Table Manners`、`Smoke Break`、`Inside Job`、`Duck Hunt`、`Minefield`、`Forklift Certified`、`Firearm Factory` 等）以反应躲避、滑稽操作与潜行感染为主，原版缺乏**圆桌心理博弈**与**棋盘同步预判互炸**玩法。

当前活跃目录保留了 2 款验证通过的第一方小游戏：
- **`bonus-standoff`（暗枪分红）**：圆桌同步三选一背刺心理战（核心标杆）
- **`bubble-blitz`（泡泡爆破）**：俯视角格点炸弹人即时动作（节奏调剂）

接下来分期打造 **四款体验完全不重样的“黄金四角”**（另备两款三期储备）：

| 阶段 | Mod ID | 中文名 | 核心循环类型 | 单局时长 | 详细企划 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 已有 | `bonus-standoff` | 暗枪分红 | 圆桌 · 同步三选一背刺 | ~40s | [bonus-standoff README](../../mods/bonus-standoff/README.md) |
| 已有 | `bubble-blitz` | 泡泡爆破 | 俯视角 · 格点即时动作 | ~65s | [bubble-blitz README](../../mods/bubble-blitz/README.md) |
| **一期（并行会话 A）** | **`mortar-roulette`** | **迫击炮点名** | **棋盘 · 同步躲避 + 点名轰炸** | **~48s** | [mortar-roulette.md](./mortar-roulette.md) |
| **二期（并行会话 B）** | **`buckshot-blitz`** | **速射恶魔轮盘** | **圆桌 · 4s 极速轮盘 + 场外偷塞** | **~58s** | [buckshot-blitz.md](./buckshot-blitz.md) |
| 三期储备 | `catwalk-shove` | 脆皮钢桥 | 离散跳板 · 踹前排当肉垫 | ~45s | 见下方第 4 节简案 |
| 三期储备 | `skull-hatch` | 铁盖埋雷 | 圆桌 · 同步藏金/藏雷竞拍 | ~50s | 见下方第 4 节简案 |

---

## 2. 所有新 Mod 必须遵守的 6 条硬红线

1. **一句话规则铁律**：玩家不看说明书、看 2 秒画面就能玩懂；核心交互不超过 **2 个动作**（纯鼠标点击或 2–3 键离散操作）。
2. **清晰“谁坑了谁”**：炮弹落点标发射者颜色与短名、枪口激光直指目标，把笑点留在玩家之间的互相针对与复仇。
3. **45–65 秒紧凑节奏 + 零坐牢**：单局严格控在 `45s–65s`；严禁出现早死后干等 45 秒的体验（采用**多轮全员返场**或**出局变场外黑手干预**）。
4. **原生 2–8+ 人联机 + `team-party` 组队**：全部基于 `mpm-core >= v0.2.0`（Hub v3 动态高位槽位 `>= 1000` + `create_team_support()`，详见 [mod-sdk.md](../zh-CN/development/mod-sdk.md)），兼容 `Overtime` 8 人房；含秘密选择时设 `allow_local_couch = false`。
5. **官方资产优先，拒绝塑料积木风**：
   - 墙面、地板、工业道具、角色与武器优先复用 `Machine Party.pck` 原版 GLB 与 `TEXTURE_FILTER_NEAREST` 像素化做旧贴图；
   - 必须采用顶部工业聚光灯 + 压暗四周暗部 + 真实投影，严禁全屋惨白/绿灰平光与大块纯色基础几何体背景。
6. **高情商 Bot + 性能与静态检查红线**：标配 3 种性格原型 Bot；所有高频特效、炮弹、弹壳、贴花开局预热进对象池；严格遵守 Godot 4.5.2 显式类型规范并通过 `scripts/mod-lint.mjs`。

---

## 3. 多会话并行开发防冲突规范

由于仓库测试 `tests/contracts/catalog.test.mjs` 会通过 `listFirstPartyMods()` 扫描 `mods/` 下的全部子目录并校验其与 `catalog/mods.json` 一一对应，**两个会话同时在同一个工作目录修改 `mods/` 与 `catalog/mods.json` 会互相破坏对方测试**。

推荐采用以下两种隔离方式之一：

1. **推荐方案：使用 `git worktree` 物理隔离（两个会话互不干扰）**
   ```bash
   git worktree add ../mpm-mortar-roulette -b feat/mortar-roulette
   git worktree add ../mpm-buckshot-blitz -b feat/buckshot-blitz
   ```
   - 会话 A 专注 `../mpm-mortar-roulette`，会话 B 专注 `../mpm-buckshot-blitz`，各自可以独立跑全量 `npm test`、截图与提交；
   - 两个模组都验收通过后，回主仓合并分支并统一合并 `catalog/mods.json` 与三语 README 表格。
2. **备选方案：同目录并行 + 延迟注册**
   - 开发阶段两个会话仅写入各自独立路径（`mods/<id>/`、`tests/mods/<id>-team.*`、`catalog/covers/<id>.png`），**严禁修改 `catalog/mods.json`、三个 README 与共享测试**；
   - 开发期间各自只跑本模组专属命令（`run_mac.sh --self-test` / `--smoke-test`、`node --test tests/mods/<id>-team.test.mjs`、`node scripts/mod-lint.mjs`）；
   - 两边全部完成后统一一次登记 `catalog/mods.json`、更新三语 README 并跑全量 `npm test`。

---

## 4. 三期储备简案

- **`catwalk-shove`（脆皮钢桥）**：熔炉上方 7 排左右双钢板（每排 1 真 1 假，踩假碎裂坠落）。纯离散格操作：选跳左板 / 跳右板，或踹前排磨蹭的对手迫使其先跳探路；全员堵桥头互相踹人下水。
- **`skull-hatch`（铁盖埋雷）**：改编自极简心理桌游 *Skull*。3 轮圆桌局，4 秒全员同步暗扣 1 个“金块 / 骷髅雷”铁盖，6 秒极速竞拍连翻个数，最高赌徒依次翻开对手铁盖——全金暴富，踩中谁的骷髅雷当场被炸飞且由埋雷者独吞赏金。

---

## 5. 上架前统一验收闸门

1. **无头测试全绿**：`--self-test`、`--smoke-test`、`node scripts/mod-lint.mjs`、`tests/mods/<id>-team.test.mjs`、`npm run check:architecture`、`npm test`。
2. **4 张实机截图视觉审图**：4P FFA、8P FFA、2v2 组队、核心高潮帧（核查无穿模、暗部层次分明、中英繁三语文案无截断）。
3. **盲测好玩度闸门**：找 1 位未读过企划的朋友进语音房直接开玩——前 10 秒无需解释规则，且 1 分钟内能自然引爆笑声，才允许上架 `catalog/mods.json`。
