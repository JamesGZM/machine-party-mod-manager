# 暗枪分红（Bonus Standoff）玩法与开发规格书

[English](../../en/development/bonus-standoff-design.md) · **简体中文** · [繁體中文](../../zh-TW/development/bonus-standoff-design.md)

本文件定义《机械狂欢》原味系列（Signature Series）第二款第一方自研小游戏 **`bonus-standoff`（暗枪分红）** 的玩法规格：以**地下金库向心圆桌对峙舞台**与**单阶段 007 × 黑帮分赃剪刀石头布亮牌**为核心，涵盖 2–8+ 人自适应 6 点钟视角、原生 `team-party` 组队联动、防作弊房主权威同步契约与验收标准。

---

## 1. 模组定位与准入宣告

- **模组 ID**：`bonus-standoff`（分类：`game`）
- **依赖模组**：`requires: ["mpm-core"]`（于 [catalog/mods.json](../../../catalog/mods.json) 与 `mod.json` 宣告）。通过共享 `team_support.gd` 原生联动 [`team-party`](../../../mods/team-party/README.md)，未开启组队时无痕降级为个人混战；依据[协作对抗小游戏规划与准入门槛规范](coop-minigame-gating.md)，`"both"` 模式仅需依赖 [`mpm-core`](https://github.com/JamesGZM/mpm-core)。
- **槽位注册**：使用 `mpm-core` 的 `register_minigame()` 动态高位槽位（`>= 1000`），遵循[自研模组开发规范](mod-development.md)与[模组 SDK 参考手册](mod-sdk.md)。
- **准入门槛宣告（`"both"`，2–8+ 人，停用本地同屏）**：

```gdscript
"admission": {
	"mode_support": "both",
	"min_teams": 2,
	"max_teams": 4,
	"min_total_players": 2,
	"min_players_per_team": 1,
	"allow_local_couch": false,
}
```

> **为何设为 `allow_local_couch = false`**：核心博弈依赖「秘密选择抢钱／开枪目标／缩头」，同屏共视会直接暴露选择；依据同系列惯例仅开放联机大厅（支持 `lobby-bots` 补位），不进入本地同屏模式。

---

## 2. 核心玩法循环：5 轮单阶段圆桌亮牌（约 40 秒）

对局全程由**房主权威模拟（Host-Authoritative）**，共 **2.5 秒准备 + 5 轮金库分赃**（奖池 `[60, 80, 100, 120, 160]`）；全员连线玩家在 5 轮内持续参与、无观战冷场：

1. **准备阶段（`PH_PREP`，2.5 秒）**：
   - 全员围坐在八角地下工业密室的做旧螺栓钢制圆桌四周并面向桌心，桌面正上方垂悬带实景阴影的工业吊灯照亮中央金条锁盒；客机镜头自动旋转使本地玩家始终处于画面下方 **6 点钟** 位置。
   - 开局仅在准备期显示 `YOU` 四角定位框与 `3-2-1-GO!` 倒数，并在视锥内预热特效池。
2. **暗选阶段（`PH_CHOOSE`，5.0 秒，全员锁定后快进至 `0.45s`）**：
   - 每名玩家通过**纯鼠标直接交互**配合操作条上方醒目的进度倒数条与最后 3 秒声光提示秘密选择唯一动作，并结合官方 `CursorManager` 四态光标（`point` / `hover` / `grab` / `invalid`）与 3D 悬停高亮（超时默认 `ACT_GRAB` 抢金条）：
     - **左键点金条（`ACT_GRAB`）**：伸手扑向桌心金条并顺手回揽。所有未被开火击中的抢钱者平分本轮奖池（`int(pool / grabbers)`）。
     - **左键点对手（`ACT_SHOOT`）**：消耗 `1` 发子弹（开局 `2` 发、上限 `3` 发，第 3 轮全员空投补给 `+1` 发）瞄准桌对面的对手开火：
       - **打中抢钱者**：目标连人带椅被轰飞（本轮 `$0`），射手直接夺取目标原应分得的份额并额外获得 **`+$20` 击倒赏金（`TAKEDOWN_BONUS`）**（多人同打同一抢钱者则平分）。
       - **双方互射对轰**：子弹在桌心对撞迸火花（双方均被震飞且 `$0`）；非对称侧翼击中另一名射手时，进攻方获得 `+$20` 先手赏金。
       - **打中缩头盾牌**：子弹被防弹护盾弹开并伴随护盾震颤退缩反馈，射手白费 1 发子弹（`$0`）。
     - **左键点自己 / 鼠标右键（`ACT_DUCK`）**：闭眼并深弯缩至桌沿铸铁铰链固定的做旧防爆翻门（`desk center door`）后方免疫所有子弹。**每成功骗到 1 名对手对自己开火**，立即叠加 **`+$30` 诱骗赏金（`BAIT_BONUS`）与 `+1` 发弹药**（上限 `3` 发；多人同射护盾按人数累计，如 2 人射击即得 `+$60` 与 `+2` 发封顶 `3` 发）。
   - **全员缩头彩蛋**：若本轮无人抢钱也无人开枪（全员抱头），金库自动没收金条并播放滑稽小丑喇叭。
3. **亮牌演出（`PH_REVEAL`，2.6 秒）**：
   - 全场同时揭晓由 `SeatedPoseModifier` 驱动的真实骨骼动作（转体举枪并由真实 `hand.R` 握紧原版 3D 手枪配 3D 激光准星与后坐力、前扑抓钱后回收手、深弯缩盾与受击震颤）、原版贴地座椅 `chair player0` 稳坐姿态配双坐姿错位呼吸与自然眨眼/闭眼表情，以及原版 `death_1` 击倒动画，同步触发枪口焰、旋转黄铜抛壳、弹道、细碎红琥珀命中火花、飞散立体金条与头顶结果气泡；外围密室装配原版锈蚀铁门、货架、手推车、油桶、纸箱、壁灯与 `TONE_MAPPER_LINEAR` 光影体系。

---

## 3. 纯鼠标操作与极简 HUD

| 操作 | 说明 |
| --- | --- |
| **左键点桌心金条 / 抢钱按钮** | 光标切为 `grab` 且金条泛暖金微光，本机 6 点钟角色收枪前倾试探（锁定后蓄力保持 `0.78` 幅度并播放清脆上膛锁止音）。 |
| **左键点任意对手 / 开枪按钮** | 有弹悬停对手切换 `hover`（无弹切 `invalid` 且不掏枪），显示 3D 瞄准线／准星环并驱动本机角色掏出实体手枪平滑追随所指对手（锁定后架高稳握 `0.85` 幅度）。 |
| **左键点自己座位 / 鼠标右键 / 缩头按钮** | 悬停自己亮起绿色脚底光环、角色闭眼缩肩并微抬防爆翻门（`1.08`），点击锁定后翻门提前半立蓄势（`0.56`），开牌瞬间拍立挡弹。 |

- **严格隐私与极简 HUD**：上述悬停与锁定 3D 预演动作仅在本地客户端对自己可见，绝不下发或渲染在他人的观感中；界面仅保留左上角短条与底部置中 3 键纯鼠标行动条，右上角 `100%` 留白给 `team-party` HUD。

---

## 4. 原生 `team-party` 组队与 2–8+ 人错层排布

- **圆桌对坐与错层名牌**：2–4 人与 5–8+ 人统一采用单圈向心圆桌，无需双层台阶；8 人局采用 `fixed_size` 固定像素名牌并按相对 6 点钟视角的上三席 V 字错层与前排斜侧下沉避让，零遮挡弹道线。
- **团队协同与积分**：同队禁射友军；可分工「一人抢金、队友掩护狙击或诱骗敌方子弹」。结算由 `team_support.sync_scores()` 按队伍总金条排名输出（间距 `2`，兼容 `all_alive +1` 与胜场统计）。

---

## 5. 房主权威防作弊同步与验收标准

- **`PH_CHOOSE` 隐私**：快照绝不下发任何人的 `action` 或 `aim_target_nid`；仅 `PH_REVEAL` 与 `PH_ENDED` 公开本轮亮牌结果。
- **跨回合防串台与拒绝／掉线确认**：`_rpc_submit_action(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` 仅接受当前 `PH_CHOOSE` 回合且同轮不退序的新请求，已锁定玩家拒绝覆写；`_rpc_action_ack(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` 在目标无效／零弹／超时拒绝时同样回传同轮最高 `submit_seq` 与房主权威状态，忽略旧回合或同轮更小序号，并缓存早于快照到达的未来回合确认至 `_pending_action_acks` 待 `_rpc_state_snapshot` 推进回合后立即应用。`PH_CHOOSE` 期间若目标掉线，仅解锁以该玩家为目标的射手（递增 `submit_seq`、回退 `ACT_GRAB`、发送 `_rpc_action_ack`，若已触发全员锁定快进则恢复原回合截止时间），已锁定的 `ACT_DUCK`／`ACT_GRAB` 保持不变。
- **验收**：`./mods/bonus-standoff/run_mac.sh --self-test`、`--smoke-test`、`node scripts/mod-lint.mjs`、`npm run check:architecture`、`npm test`（并发 `123/124` 项通过，并发竞态项 `tests/mods/broadcast-8p.test.mjs` 单独复跑 `1/1` 通过）及 `tests/mods/bonus-standoff-team.test.mjs`、macOS 4P/8P 实景图验收均已通过；已在 `catalog/mods.json` 中开启 `verified: true` 供正式版客户端直接安装；Windows Steam `v2.1.2` 实机双端联机待安装后验证。
