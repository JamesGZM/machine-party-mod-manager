# Mortar Roulette (`mortar-roulette` / 迫擊砲點名)

5-round simultaneous artillery prediction minigame set in an underground heavy-industrial test pit (`both` mode: FFA + native [`team-party`](../team-party/README.md); `allow_local_couch = false`) built on [`mpm-core`](https://github.com/JamesGZM/mpm-core) `>= v0.2.0` (`minigame_sdk` Hub v3 dynamic slot `>= 1000` & `create_team_support()`).

## Gameplay

- **Admission (`both`, 2–8+ Players, Online / Bots)**:
  - `mode_support = "both"`, `min_teams = 2`, `max_teams = 4`, `min_total_players = 2`, `min_players_per_team = 1`, `allow_local_couch = false`.
  - Adaptive steel grid density keeps mortar coverage in the 38%–55% sweet spot at every room size:
    - **2–3 Players**: `3×3` grid with **1 random pre-cratered corner lava pit** + **1 Gold Pallet**.
    - **4–5 Players**: Full `3×3` grid + **1 Gold Pallet**.
    - **6–8+ Players**: Full `4×4` grid + **2 Gold Pallets**.
- **5 Fast Zero-Downtime Rounds (`~46–50s`)**:
  - **Prep (`2.5s`)**: `52°` overhead spotlight framing, opening `YOU` bracket, `3-2-1-GO!`, and in-frustum FX pool warmup.
  - **Choose (`5.0s`, fast-forwards to `0.45s` when all lock; final `2.5s` EKG ticks)**: Pure 2-click mouse flow with contextual `CursorManager` icons:
    - **Click 1 (Dodge Tile)**: Left-click any intact steel tile (hover shows green border + parabolic jump arc). Click your current tile to stay put.
    - **Click 2 (Mortar Target)**: Left-click any intact tile other than your chosen dodge tile (`invalid` cursor guards against accidental self-click). Right-click anywhere or click bottom chips `[1. Dodge]` / `[2. Mortar]` to re-pick before the timer ends.
  - **Dash (`0.8s`)**: Simultaneous parabolic leaps into chosen tiles (multiple players landing on the Gold Pallet crowd around the ingots!).
  - **Incoming (`0.8s`)**: Mortar batteries fire; ground crosshairs lock on and 3D shells painted with **each launcher's color & short name** drop from above.
  - **Impact (`1.8s`)**: Simultaneous detonations, ground scorch decals, flying gold bars, kill popups (`+$50–$100`), survival payouts (`+$30–$60`), and blasted players flying out before dropping back in next round (zero sitting out!).
- **5-Round Escalation**:
  - **R1**: Standard grid & Gold Pallet mind-games.
  - **R2–R3**: **Stacked Crater Collapse** — any tile hit by `≥2` shells punches permanently into a glowing molten lava pit (R2 guarantees at least 1 crater even without stacks).
  - **R4 (Double Vault)**: Gold Pallet `+$80`, Mortar Kill `+$80`, Survive `+$50`.
  - **R5 (Cross Heavy Mortar)**: Same 2 clicks, upgraded into a **5-tile `+` cross blast** (`+$100` Gold, `+$100` Kill, `+$60` Survive).
- **Native `team-party` Synergy**: Teammates see soft team-colored dashed dodge arrows via directed team-only RPCs during `Choose` (zero leaks to rivals); friendly mortar shells trigger metallic deflect sparks + **Friendly Shield** (`友军护盾!`) without harming teammates.

## Files

| File | Purpose |
| --- | --- |
| `mod.json` | Manifest (`id: "mortar-roulette"`, `minLoaderApi: 2`, `requires: ["mpm-core"]`, `mpm-core >= 0.2.0`) |
| `main.gd` | MPML v2 entry registering scripts & `"both"` (`allow_local_couch = false`) Hub v3 admission |
| `official_minigame.gd` | Official `Minigame` lifecycle & RPC adapter |
| `config.gd` | Adaptive 3×3 / 4×4 grid math, 52° camera pose, 5-round payout table & multi-occupant sub-offsets |
| `mortar_roulette_game.gd` | Host-authoritative 5-round state machine, 2-step mouse raycast picking, anti-cheat snapshots, team hints & `CursorManager` lifecycle |
| `arena_meshes.gd` | Underground industrial pit, collapsible steel tiles over molten furnace, Gold Pallets, official GLB props, mortar batteries, standing worker rigs & 256×256 CRT icon |
| `fx_pool.gd` | Pre-warmed pools for color/name-tagged shells, crosshairs, explosions, scorch decals, flying bullion, friendly shields, jump/team arcs & max-2 `OmniLight3D` lights |
| `hud_ui.gd` | `YOU` bracket, `3-2-1-GO!`, top-left badge (top-right clear for `team-party`), countdown bar, clickable 2-step chips & summary awards |
| `ai_controller.gd` | 3-archetype AI (`Greedy`, `Hunter` w/ grudge memory, `Ghost`) with 2-step timing & team coordination |
| `self_test.gd` | Deterministic headless `--self-test` covering mechanics, privacy, craters, R5 cross, team shields & cursor lifecycle |

## Local Testing

```bash
./mods/mortar-roulette/run_mac.sh --self-test
./mods/mortar-roulette/run_mac.sh --smoke-test
node scripts/mod-lint.mjs
node --test tests/mods/mortar-roulette-team.test.mjs
./mods/mortar-roulette/run_mac.sh --screenshot .agent/mod-dev/dist/mortar_4p_ffa.png --players=4 --round=3 --phase=incoming
./mods/mortar-roulette/run_mac.sh --screenshot .agent/mod-dev/dist/mortar_8p_ffa.png --players=8 --round=3 --phase=incoming
./mods/mortar-roulette/run_mac.sh --screenshot .agent/mod-dev/dist/mortar_2v2_team.png --teams=2 --per-team=2 --round=2 --phase=choose
./mods/mortar-roulette/run_mac.sh --screenshot .agent/mod-dev/dist/mortar_r5_cross.png --players=4 --round=5 --phase=impact
```
