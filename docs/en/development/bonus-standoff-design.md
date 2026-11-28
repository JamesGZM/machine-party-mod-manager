# Bonus Standoff (`bonus-standoff`) Gameplay and Development Specification

**English** · [简体中文](../../zh-CN/development/bonus-standoff-design.md) · [繁體中文](../../zh-TW/development/bonus-standoff-design.md)

This specification defines **`bonus-standoff`** (Signature Series P1): an underground bank-vault round-table showdown built around a streamlined **1-phase simultaneous Rock-Paper-Scissors loop** (*Ca$h 'n Guns × 007*), centripetal 2–8+ player framing, native `team-party` crossfire, anti-cheat host-authoritative networking, and clean-room asset reuse.

---

## 1. Module Identity & Admission Declaration

- **Module ID**: `bonus-standoff` (category: `game`)
- **Dependencies**: `requires: ["mpm-core"]` in `mod.json` and [catalog/mods.json](../../../catalog/mods.json). Integrates natively with [`team-party`](../../../mods/team-party/README.md) via shared `team_support.gd` and degrades cleanly to FFA when teams are disabled. Follows [Co-op & Team Minigame Admission Gating](coop-minigame-gating.md).
- **Dynamic Slot**: Allocated via `mpm-core` `register_minigame()` (`slot >= 1000`) per [Mod Development Specification](mod-development.md) and [Mod SDK](mod-sdk.md).
- **Admission (`both`, 2–8+P, no local couch)**:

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

---

## 2. Core 1-Phase RPS Showdown Loop (~40s, 5 Rounds)

Every match is **Host-Authoritative** across **2.5s Prep + 5 Showdown Rounds** (gold pots `[60, 80, 100, 120, 160]`; all connected players stay active for all 5 rounds with zero spectator downtime):

1. **Prep (`PH_PREP`, `2.5s`)**: All 2–8+ players sit inward around the bolted weathered-steel industrial round table under a suspended worklamp with real-time shadows, while the camera rotates each client to 6 o'clock bottom-center. Displays the opening `YOU` corner bracket and `3-2-1-GO!` countdown while pre-warming the FX pool in-frustum.
2. **Choose (`PH_CHOOSE`, `5.0s`)**: Every player secretly locks **ONE** move using pure mouse controls (`0.45s` fast-forward once all connected active players lock; un-locked timeout defaults to `ACT_GRAB`), guided by a prominent countdown bar above the action strip and last-3s urgent cues:
   - **Grab Gold (Click Gold)**: Left-click the center beveled bullion tray (or bottom Grab chip) to lunge forward and rake gold inward; all un-shot Grabbers split the round gold pool evenly (`int(pool / unshot_grabbers)`).
   - **Shoot Rival (Click Rival)**: Left-click any rival (or hover a rival to aim, then click the bottom Shoot chip) to spend `1` ammo (start `2`, max `3`, `+1` resupply drop on Round 3) and fire across the table.
     - Hits a **Grabber**: blasts them back (`$0` round payout) and steals their grab share + `+$20` `TAKEDOWN_BONUS` (split evenly if multiple non-clashing shooters hit the same Grabber).
     - Mutual **Shoot vs. Shoot** clash: bullets collide in mid-air (`$0` both, both knocked back). Non-mutual shooter hits award `+$20` takedown bonus to the quickdraw attacker.
     - Hits a **Ducker**: bullet ricochets off their flip-up vault shield (`$0` for shooter) with shield impact recoil/flinch.
   - **Duck Behind Blast Hatch (Click Self / Right-Click)**: Left-click your own seat (with green hover ring + hatch peek), right-click anywhere, or click the bottom Duck chip to close your eyes and flip up the permanent table-bolted armored blast hatch. Every attacker who fires at a Ducker triggers **`+$30` `BAIT_BONUS` + `+1` ammo** (capped at `3`).
   - **All-Duck Confiscation**: If every active player ducks and nobody grabs or fires, the vault confiscates the pot with a clown horn SFX.
3. **Showdown Reveal (`PH_REVEAL`, `2.6s`)**: Simultaneous skeleton-driven poses (`SeatedPoseModifier`: real `hand.R`-held official 3D handguns with gripped fingers & recoil, two-handed pot reach & inward rake, deep shield crouch & impact flinch) + open/closed eye expressions, vanilla `death_1` knockback reactions, 3D aim lasers, tracers, spinning brass shell casings, clash sparks, blood/smoke impacts, flying bullion bars, and overhead outcome popups before advancing to the next round.

---

## 3. Controls & HUD

- **Pure Mouse Controls + Official `CursorManager` & Client-Only 3D Preview Poses**:
  - **Grab Gold**: Left-click the center beveled gold stack (cursor switches to `&"grab"`, bullion emits warm gold glow, and your 6-o'clock character leans forward reaching toward the pot) or click the bottom Grab chip; locking holds a ready crouch (`0.78` blend) with a crisp lock click.
  - **Shoot Rival**: Hover any rival to show `&"hover"` (or `&"invalid"` at 0 ammo), local 3D aim line/ring, and draw/aim your physical `hand.R` handgun smoothly across hovered rivals (with ammo > 0; holstered at 0 ammo); locking holds a aimed shot pose (`0.85` blend) until Reveal.
  - **Duck & Bait**: Left-click your own 6-o'clock seat (cursor shows `&"hover"`, green floor ring lights up, character slouches with eyes closed, and blast hatch peeks to `1.08`), right-click anywhere, or click the bottom Duck chip; locking pre-raises the hatch half-way (`0.56`) behind cover before slamming upright (`0.0`) on Reveal.
  - **Minimalist HUD & Strict Privacy**: Remote clients never receive `Choose` actions or show opponent previews. Top-left shows a compact `R1/5 · CHOOSE · YOU $0` badge, bottom-center holds the 3-chip pure-mouse strip, and top-right stays 100% clear for `team-party`.

---

## 4. Native `team-party` Synergy (`both`)

- Team members sit grouped around the round vault table in team-colored seats (`[RED]/[BLU]/[GRN]/[YEL]`), friendly fire targeting is blocked on both client cycling and host validation, and squad scores sync via `team_support.sync_scores()` with spacing `2` (`rank_base = (num_teams - rank) * 2`).

---

## 5. Centripetal Staging & Anti-Cheat Networking

- **Single Circle Layout & Gritty Industrial Aesthetics**: Features an octagonal brick-and-steel industrial chamber (concrete floor + treadplate apron, oil/scorch decals, official `wall light fixture_001`, exhaust fans, rusted vault doors, steel shelves, desk trolleys, barrels, cardboard crates, grounded official `chair player0` seats over matte bolted floor plates, heavy bolted weathered-steel round table at `y=0.798` matching chair ergonomics, recessed 8-bar brushed metallic bullion tray under focused warm tray lighting, permanent table-bolted `desk center door` blast hatches on cast-iron hinges, suspended official worklamp with gentle sway & real-time shadows, official 3D firearm props, staggered dual seated idles with open/closed eye expressions, spinning brass shell casings) using vanilla PCK assets, calibrated `TONE_MAPPER_LINEAR` + SSAO + depth fog lighting, post-FX shaders (`SCREEN_WIDTH=320`, 12 levels), and vanilla SFX.
- **Anti-Cheat Snapshots & Round-Tagged RPCs**:
  - `PH_CHOOSE` snapshots omit `action` and `aim_target_nid` completely.
  - `_rpc_submit_action(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` accepts only matching `PH_CHOOSE` rounds with non-decreasing `submit_seq` and refuses overwriting already-locked players.
  - `_rpc_action_ack(round_idx: int, submit_seq: int, action: int, target_nid: int, locked_in: bool)` echoes the highest matching-round `submit_seq` (including on rejections for invalid targets, zero ammo, or timeout) alongside host-authoritative state, ignores past rounds or lower same-round sequences, and buffers early future-round acks into `_pending_action_acks` until `_rpc_state_snapshot` advances rounds.
  - When a player disconnects during `PH_CHOOSE`, only Shooters targeting that peer are unlocked (bumping `submit_seq`, reverting to `ACT_GRAB`, emitting `_rpc_action_ack`, and restoring the un-fast-forwarded `PH_CHOOSE` deadline timer if fast-forward was active), preserving locked `ACT_DUCK` and `ACT_GRAB`.

---

## 6. Files & Acceptance Criteria

- Files under `mods/bonus-standoff/`: `mod.json`, `main.gd`, `config.gd`, `official_minigame.gd`, `bonus_standoff_game.gd`, `arena_meshes.gd`, `fx_pool.gd`, `hud_ui.gd`, `ai_controller.gd`, `team_support.gd`, `self_test.gd`, `bonus_standoff_scene.tscn`, `project.godot`, `run_mac.sh`, `README.md`.
- `./mods/bonus-standoff/run_mac.sh --self-test` and `--smoke-test` pass.
- `node scripts/mod-lint.mjs`, `npm run check:architecture`, and `npm test` (including `tests/mods/bonus-standoff-team.test.mjs`) pass.
- 4P & 8P screenshots verify distinct underground vault round-table framing, 6-o'clock camera rotation, and clean staggered 8P badges.
- Enabled with `verified: true` in [catalog/mods.json](../../../catalog/mods.json) for direct stable desktop installation; Windows Steam `v2.1.2` live online playtest remains to be verified on-device.
