# 《机械派对》精品自研小游戏开发总规划

> 本目录为中文内部开发规划与企划文档，不面向终端用户发布，不要求三语同步。待各模组开发验收并合入 `catalog/mods.json` 后，再按仓库规范补齐三语文档与封面。

---

## 1. 产品定位与零同质化阵型

《机械派对（Machine Party）》原版 15 款关卡以反应躲避、滑稽操作与第一人称潜行感染为主。我们的自研小游戏矩阵坚持**品类零重样、圆桌仅保留《暗枪分红》一款标杆**，每一款都在视角、操作手感和社交笑点上彻底错开：

| 阶段 | Mod ID | 中文名 | 核心循环与品类（零同质化） | 单局时长 | 当前状态 / 企划 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 已有 | `bonus-standoff` | 暗枪分红 | 室内圆桌 · 同步三选一背刺 | ~40s | 已上架 · [README](../../mods/bonus-standoff/README.md) |
| 已有 | `bubble-blitz` | 泡泡爆破 | 俯视角 · 格点炸弹人动作 | ~65s | 已上架 · [README](../../mods/bubble-blitz/README.md) |
| **Wave 1** | **`mortar-roulette`** | **迫击炮点名** | **俯角棋盘 · 同步躲避 + 点名互炸** | **~48s** | 已并入 `main` 待统一上架目录 · [README](../../mods/mortar-roulette/README.md) |
| **Wave 2** | **`catwalk-shove`** | **脆皮钢桥** | **高空熔炉 · 自由 WASD 过桥 + 原版空格推搡探路** | **~45s** | 已并入 `main` 待统一上架目录 · [README](../../mods/catwalk-shove/README.md) |
| **Wave 3** | **`factory-impostor`** | **冒牌工人** | **克隆人群潜伏 · 正交假人 + 厂长查岗 + 偷打卡揪真人** | **~60s** | 已并入 `main` 待统一上架目录 · [README](../../mods/factory-impostor/README.md) |
| **Wave 4（下一开干）** | **`sawblade-fu`** | **回旋锯片** | **俯视角竞技场 · 弧线回旋圆锯 + 冲刺弹反** | **~55s** | 待启动 · [sawblade-fu.md](./sawblade-fu.md) |
| **Wave 5** | **`move-or-blow`** | **停步即爆** | **爆炸项圈乱斗 · 绊人原地引爆 + 4 波突变** | **~52s** | 待启动 · [move-or-blow.md](./move-or-blow.md) |

---

## 2. 所有新 Mod 必须遵守的 6 条硬红线

1. **一句话规则铁律**：玩家不看说明书、看 2 秒画面就能玩懂；核心交互不超过 **2–3 个动作**。
2. **清晰“谁坑了谁”**：把笑点留在玩家之间的互相针对、暴露、弹反、踹人与复仇，不做纯单机躲弹幕。
3. **45–60 秒紧凑节奏 + 零坐牢**：单局严格控在 `45s–60s`；严禁早死干坐 40 秒（采用**多轮全员返场**、**极速复活追击**或**秘密附身假人复活**）。
4. **原生 2–8+ 人联机 + `team-party` 组队**：全部基于 `mpm-core >= v0.2.0`（Hub v3 动态高位槽位 `>= 1000` + `create_team_support()`，详见 [mod-sdk.md](../zh-CN/development/mod-sdk.md)），兼容 `Overtime` 8 人房。
5. **官方资产优先，拒绝塑料积木风**：
   - 墙面、地板、工业道具、角色与武器优先复用 `Machine Party.pck` 原版 GLB 与 `TEXTURE_FILTER_NEAREST` 像素化做旧贴图；
   - 必须采用强对比工业主光源 + 压暗暗部 + 真实投影，严禁全屋惨白/绿灰平光与大块纯色基础几何体背景。
6. **高情商 Bot + 性能与静态检查红线**：标配 3 种性格原型 Bot；所有高频特效、锯片、碎板、炮弹、贴花开局预热进对象池；严格遵守 Godot 4.5.2 显式类型规范并通过 `scripts/mod-lint.mjs`。

---

## 3. 多会话并行开发防冲突规范

由于 `tests/contracts/catalog.test.mjs` 会通过 `listFirstPartyMods()` 扫描 `mods/` 下全部目录并校验其与 `catalog/mods.json` 一一对应，多会话并行统一采用 `git worktree` 物理隔离，并挂好 `.agent/mod-dev` 软链指向主仓的 Godot 4.5.2：

- `../mpm-mortar-roulette`（`feat/mortar-roulette`，已并入 `main` 并清理）
- `../mpm-catwalk-shove`（`feat/catwalk-shove`，已并入 `main` 并清理）
- `../mpm-factory-impostor`（`feat/factory-impostor`，已并入 `main` 并清理）
- 后续启动 Wave 4 / 5 时同理新建 `../mpm-sawblade-fu`、`../mpm-move-or-blow`

开发期间各分支**暂不修改 `catalog/mods.json` 与三语 README**；验收通过后回主仓按批次合并分支、统一登记目录并跑全量 `npm test`。

---

## 4. 上架前统一验收闸门

1. **无头测试全绿**：`--self-test`、`--smoke-test`、`node scripts/mod-lint.mjs`、`tests/mods/<id>-team.test.mjs`、`npm run check:architecture`、`npm test`。
2. **4 张实机截图视觉审图**：4P FFA、8P FFA、2v2 组队、核心高潮帧（核查无穿模、暗部层次分明、中英繁三语文案无截断）。
3. **盲测好玩度闸门**：找 1 位未读过企划的朋友进语音房直接开玩——前 10 秒无需解释规则，且 1 分钟内能自然引爆笑声，才允许上架 `catalog/mods.json`。
