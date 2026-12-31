# Factory Impostor (`factory-impostor` / 冒牌工人)

60-second crowd-stealth social-deduction minigame set inside a dim industrial factory workshop (`both` mode: FFA + native [`team-party`](../team-party/README.md); `allow_local_couch = false`) built on [`mpm-core`](https://github.com/JamesGZM/mpm-core) `>= v0.2.0` (`minigame_sdk` Hub v3 dynamic slot `>= 1000`, `create_fx_pool()`, & `create_team_support()`).

## Gameplay

- **Admission (`both`, 2–8+ Players, Online / Bots)**:
  - `mode_support = "both"`, `min_teams = 2`, `max_teams = 4`, `min_total_players = 2`, `min_players_per_team = 1`, `allow_local_couch = false` (split-screen would leak local `YOU` boxes and teammate markers).
  - Adaptive single-screen `55°` overhead workshop:
    - **2–4 Players**: `14m × 10m` workshop, **`14` NPC mechanical dummies** (`16–18` total identical gray workers), `1` active punch clock (`2` active in final `15s`).
    - **5–8+ Players**: `18m × 12m` workshop, **`18` NPC mechanical dummies** (`23–26` total identical gray workers), `2` active punch clocks (`3` active in final `15s`).
- **Identical Clone Disguise & Local-Only Orientation**:
  - Every human player and NPC dummy wears the exact same cold-gray coveralls with **no hat, no glasses, and no nameplate**, walking at the exact same `3.2 m/s` speed. NPC dummies strictly walk along 90° cardinal axes (`N/S/E/W`), giving observant detectives real movement tells whenever a greedy rival cuts diagonally!
  - **Local-Only Self-Marker & Punch Cone**: Because `allow_local_couch = false` (private monitor per player), your own client shows an always-on subtle green foot ring, `100°` forward punch-range fan (brightening when any target is in range), overhead green pip, plus opening (`4.0s`) / respawn (`2.0s`) amber `YOU` corner brackets and `Shift` / `Tab` self-ping (`6.0s` CD) — 100% invisible to rivals.
- **2-Action Stealth, Deduction & Boss Inspection Loop (`~60s`)**:
  - **Walk & Auto Clock-In (`WASD` / Arrows)**: Stand still within `1.65m` of any amber-lit Punch Clock for `1.2s` (with local golden outer charge ring & mechanical ticks; sparks on the slot give sharp detectives a live tell!) to automatically earn `+$45` (`+$90` in Overtime). Completing a clock-in triggers a **`2.0s` red siren strobe + `airplane ding.ogg` + expanding red floor exposure wave** — alerting everyone without naming who clocked in!
  - **Boss Inspection Freeze (`厂长查岗！全体立正！`, every `~15.5s`)**: After a `1.45s` warning siren, every NPC dummy in the workshop snaps frozen facing the camera for `2.2s`; any real player caught moving or punching during the freeze triggers a `2.2s` red head siren!
  - **Punch Suspect (`Space`, `1.65s` cooldown, `1.65m` / `100°` forward cone + lunge & hitstop)**:
    - **Catch Real Impostor**: Sends them flying (`dd shove.ogg` + `dd fall scream impact.ogg` + `death_1.res`), bursts back their **real hat, glasses, colorful coveralls & nameplate**, pops `+$80!` (`+$160!` in Overtime) in 3D!
    - **Punch Innocent NPC Dummy**: Triggers `definitely_not_a_clown_horn.ogg` + 4 bouncing `GLB_SPRING` coils while the dummy wobbles off unharmed; **a spinning red alarm siren rises above the attacker's head for `3.0s`** (temporarily revealing their real hat)!
  - **Zero Sitting Out (`2.5s` Secret NPC Possession Respawn)**: Knocked-out players secretly take over a distant living NPC dummy in-place after `2.5s` (while a replacement dummy walks in through a side door), flashing a local-only `1.6s` `YOU` box to blend right back in for revenge.
  - **Final 15s Blackout `2×` Overtime (`45–60s`)**: Overhead lights dim to dark-amber emergency lighting, active punch clocks expand & upgrade to `+$90`, and catches double to `+$160`.
- **Strict Anti-Cheat & Native `team-party` Synergy**:
  - Public snapshots use shuffled opaque `actor_id`s and **never** expose `owner_nid`, human vs. NPC flags, or clock-in progress.
  - Directed per-peer `rpc_id` delivers only your own `actor_id` and (in team mode) your living teammates' `actor_id`s to render subtle local-only overhead team triangles for bait-and-ambush plays, plus full friendly-fire punch immunity.

## Files

| File | Purpose |
| --- | --- |
| `mod.json` | Manifest (`id: "factory-impostor"`, `minLoaderApi: 2`, `requires: ["mpm-core"]`, `mpm-core >= 0.2.0`) |
| `main.gd` | MPML v2 entry registering `res://mods_factory_impostor/` scripts & `"both"` (`allow_local_couch = false`) Hub v3 admission |
| `official_minigame.gd` | Official `Minigame` lifecycle & RPC adapter |
| `config.gd` | Workshop dimensions (`14×10` / `18×12`), `55°` camera pose, punch-clock/station layout, cone & obstacle collision math |
| `factory_impostor_game.gd` | Host-authoritative stealth simulation, opaque `actor_id` anti-cheat snapshots, directed private identity RPCs & secret possession respawn |
| `arena_meshes.gd` | Official `Machine Party.pck` workshop environment, scaled `server rack` punch clocks, industrial props, disguised worker rigs with zero-alloc cosmetic reveal swapping & 256×256 CRT icon |
| `fx_pool.gd` | `MpmFxPool`-backed pre-warmed pools for `GLB_SPRING` coils, `2.0s` red exposure waves, `smoke_07` bursts, `scorch_01` marks & max-2 `OmniLight3D` flashes |
| `hud_ui.gd` | Amber `YOU` bracket, `3-2-1-GO!`, top-left clock/cash badge (top-right clear for `team-party`), event banners, 3-chip bottom action strip & summary titles |
| `ai_controller.gd` | Mechanical NPC dummy patrol controller & 3-archetype fair-play Bot AI (`Actor`, `Paranoid`, `Rusher`) |
| `self_test.gd` | Deterministic headless `--self-test` covering scaling, anti-cheat snapshots, clock-in, punch/alarm, secret respawn, local ping, teams, overtime, FX pool & full 60s matches |

## Local Testing

```bash
./mods/factory-impostor/run_mac.sh --self-test
./mods/factory-impostor/run_mac.sh --smoke-test
node scripts/mod-lint.mjs
node --test tests/mods/factory-impostor-team.test.mjs
./mods/factory-impostor/run_mac.sh --screenshot .agent/mod-dev/dist/factory_4p_ffa.png --players=4 --scenario=stealth
./mods/factory-impostor/run_mac.sh --screenshot .agent/mod-dev/dist/factory_8p_ffa.png --players=8 --scenario=stealth
./mods/factory-impostor/run_mac.sh --screenshot .agent/mod-dev/dist/factory_2v2_team.png --teams=2 --per-team=2 --scenario=stealth
./mods/factory-impostor/run_mac.sh --screenshot .agent/mod-dev/dist/factory_climax.png --players=4 --scenario=climax
```
