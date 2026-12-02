# 暗槍分紅（Bonus Standoff）玩法與開發規格書

[English](../../en/development/bonus-standoff-design.md) · [简体中文](../../zh-CN/development/bonus-standoff-design.md) · **繁體中文**

本文件定義《機械狂歡》原味系列（Signature Series）第二款第一方自研小遊戲 **`bonus-standoff`（暗槍分紅）** 的玩法規格：以**地下金庫向心圓桌對峙舞台**與**單階段 007 × 黑幫分贓剪刀石頭布亮牌**為核心，涵蓋 2–8+ 人自適應 6 點鐘視角、原生 `team-party` 組隊聯動、防作弊房主權威同步契約與驗收標準。

---

## 1. 模組定位與准入宣告

- **模組 ID**：`bonus-standoff`（分類：`game`）
- **相依模組**：`requires: ["mpm-core"]`（於 [catalog/mods.json](../../../catalog/mods.json) 與 `mod.json` 宣告）。透過共用 `team_support.gd` 原生聯動 [`team-party`](../../../mods/team-party/README.md)，未開啟組隊時無痕降級為個人混戰；依據[協作對抗小遊戲規劃與准入門檻規範](coop-minigame-gating.md)，`"both"` 模式僅需依賴 [`mpm-core`](https://github.com/JamesGZM/mpm-core)。
- **槽位註冊**：使用 `mpm-core` 的 `register_minigame()` 動態高位槽位（`>= 1000`），依循[自研模組開發規範](mod-development.md)與[模組 SDK 參考手冊](mod-sdk.md)。
- **准入門檻宣告（`"both"`，2–8+ 人，停用本地同屏）**：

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

> **為何設為 `allow_local_couch = false`**：核心博弈依賴「秘密選擇搶錢／開槍目標／縮頭」，同屏共視會直接暴露選擇；依循同系列慣例僅開放連線大廳（支援 `lobby-bots` 補位），不進入本機同螢幕模式。

---

## 2. 核心玩法循環：5 輪單階段圓桌亮牌（約 40 秒）

對局全程採**房主權威模擬（Host-Authoritative）**，共 **2.5 秒準備 + 5 輪金庫分贓**（獎池 `[60, 80, 100, 120, 160]`）；全員連線玩家在 5 輪內持續參與、無觀戰冷場：

1. **準備階段（`PH_PREP`，2.5 秒）**：
   - 全員圍坐在八角地下工業密室的做舊螺栓鋼製圓桌四周並面向桌心，桌面正上方垂懸帶實景陰影的工業吊燈照亮中央金條鎖盒；客機鏡頭自動旋轉使本地玩家始終處於畫面下方 **6 點鐘** 位置。
   - 開局僅在準備期顯示 `YOU` 四角定位框與 `3-2-1-GO!` 倒數，並在視錐內預熱特效池。
2. **暗選階段（`PH_CHOOSE`，5.0 秒，全員鎖定後快進至 `0.45s`）**：
   - 每名玩家透過**純滑鼠直接互動**配合操作條上方醒目的進度倒數條與最後 3 秒聲光提示秘密選擇唯一動作，並搭配官方 `CursorManager` 四態游標（`point` / `hover` / `grab` / `invalid`）與 3D 懸停提示（超時預設 `ACT_GRAB` 搶金條）：
     - **左鍵點金條（`ACT_GRAB`）**：前撲伸手搶奪桌心金條並順勢回攬。所有未被開火擊中的搶錢者平分本輪獎池（`int(pool / grabbers)`）。
     - **左鍵點對手（`ACT_SHOOT`）**：消耗 `1` 發子彈（開局 `2` 發、上限 `3` 發，第 3 輪全員空投補給 `+1` 發）瞄準桌對面的對手開火：
       - **打中搶錢者**：目標連人帶椅被轟飛（本輪 `$0`），射手直接奪取目標原應分得的份額並額外獲得 **`+$20` 擊倒賞金（`TAKEDOWN_BONUS`）**（多人同打同一搶錢者則平分）。
       - **雙方互射對轟**：子彈在桌心對撞迸火花（雙方均被震飛且 `$0`）；非對稱側翼擊中另一名射手時，進攻方獲得 `+$20` 先手賞金。
       - **打中縮頭盾牌**：子彈被防彈護盾彈開並伴隨護盾震顫退縮反應，射手白費 1 發子彈（`$0`）。
     - **左鍵點自己 / 滑鼠右鍵（`ACT_DUCK`）**：閉眼並深彎縮至桌沿鑄鐵絞鏈固定的做舊防爆翻門（`desk center door`）後方免疫所有子彈。**每成功騙到 1 名對手對自己開火**，立即疊加 **`+$30` 誘騙賞金（`BAIT_BONUS`）與 `+1` 發彈藥**（上限 `3` 發；多人同射護盾按人數累計，如 2 人射擊即得 `+$60` 與 `+2` 發封頂 `3` 發）。
   - **全員縮頭彩蛋**：若本輪無人搶錢也無人開槍（全員抱頭），金庫自動沒收金條並播放滑稽小丑喇叭。
3. **亮牌演出（`PH_REVEAL`，2.6 秒）**：
   - 全場同時揭曉由 `SeatedPoseModifier` 驅動的真實骨骼動作（轉體舉槍並由真實 `hand.R` 握緊原版 3D 手槍配 3D 雷射準星與後座力、前撲抓錢後回手、深彎縮盾與受擊退縮）、原版貼地座椅 `chair player0` 穩坐姿態配雙坐姿錯位呼吸與自然眨眼/閉眼表情，以及原版 `death_1` 擊倒動畫，同步觸發槍口焰、旋轉黃銅拋殼、彈道、細碎紅琥珀命中火花、飛散立體金條與頭頂結果氣泡；外圍密室裝配原版鏽蝕鐵門、貨架、手推車、油桶、紙箱、壁燈與 `TONE_MAPPER_LINEAR` 光影體系。

---

## 3. 純滑鼠操作與極簡 HUD

| 操作 | 說明 |
| --- | --- |
| **左鍵點桌心金條 / 搶錢按鈕** | 游標切為 `grab` 且金條泛暖金微光，本機 6 點鐘角色收槍前傾試探（鎖定後蓄力維持 `0.78` 幅度並播放清脆上膛鎖定音）。 |
| **左鍵點任意對手 / 開槍按鈕** | 有彈懸停對手切換 `hover`（無彈切 `invalid` 且不掏槍），顯示 3D 瞄準線／準星環並驅動本機角色掏出實體手槍平滑追隨所指對手（鎖定後架高穩握 `0.85` 幅度）。 |
| **左鍵點自己座位 / 滑鼠右鍵 / 縮頭按鈕** | 懸停自己亮起綠色腳底光環、角色閉眼縮肩並微抬防爆翻門（`1.08`），點擊鎖定後翻門提前半立蓄勢（`0.56`），開牌瞬間拍立擋彈。 |

- **嚴格隱私與極簡 HUD**：上述懸停與鎖定 3D 預演動作僅於本地用戶端對自己可見，絕不下發或渲染在他人的畫面中；介面僅保留左上角短條與底部置中 3 鍵純滑鼠行動條，右上角 `100%` 留白給 `team-party` HUD。

---

## 4. 原生 `team-party` 組隊與 2–8+ 人錯層排布

- **圓桌對坐與錯層名牌**：2–4 人與 5–8+ 人統一採用單圈向心圓桌，無需雙層台階；8 人局採用 `fixed_size` 固定像素名牌並按相對 6 點鐘視角的上三席 V 字錯層與前排斜側下沉避讓，零遮擋彈道線。
- **團隊協同與積分**：同隊禁射友軍；可分工「一人搶金、隊友掩護狙擊或誘騙敵方子彈」。結算由 `team_support.sync_scores()` 按隊伍總金條排名輸出（間距 `2`，相容 `all_alive +1` 與勝場統計）。

---

## 5. 房主權威防作弊同步與驗收標準

- **`PH_CHOOSE` 隱私**：快照絕不下發任何人的 `action` 或 `aim_target_nid`；僅 `PH_REVEAL` 與 `PH_ENDED` 公開本輪亮牌結果。
- **跨回合防串台與拒絕／斷線確認**：`_rpc_submit_action(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` 僅接受當前 `PH_CHOOSE` 回合且同輪不退序的新請求，已鎖定玩家拒絕覆寫；`_rpc_action_ack(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` 在目標無效／零彈／超時拒絕時同樣回傳同輪最高 `submit_seq` 與房主權威狀態，忽略舊回合或同輪更小序號，並快取早於快照到達的未來回合確認至 `_pending_action_acks` 待 `_rpc_state_snapshot` 推進回合後立即套用。`PH_CHOOSE` 期間若目標斷線，僅解鎖以該玩家為目標的射手（遞增 `submit_seq`、退回 `ACT_GRAB`、發送 `_rpc_action_ack`，若已觸發全員鎖定快進則恢復原回合截止時間），已鎖定的 `ACT_DUCK`／`ACT_GRAB` 維持不變。
- **驗收**：`./mods/bonus-standoff/run_mac.sh --self-test`、`--smoke-test`、`node scripts/mod-lint.mjs`、`npm run check:architecture`、`npm test`（並發 `123/124` 項通過，並發競態項 `tests/mods/broadcast-8p.test.mjs` 單獨復跑 `1/1` 通過）及 `tests/mods/bonus-standoff-team.test.mjs`、macOS 4P/8P 實景圖驗收皆已通過；已在 [catalog/mods.json](../../../catalog/mods.json) 開啟 `verified: true` 供正式版用戶端直接安裝；Windows Steam `v2.1.2` 實機雙端連線待安裝後驗證。
