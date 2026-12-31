# Catwalk Shove (`catwalk-shove` / 脆皮钢桥)

High-altitude molten-foundry twin-plate crossing and slapstick shove chaos (`both` mode: FFA + native [`team-party`](../team-party/README.md); `allow_local_couch = false`) built on [`mpm-core`](https://github.com/JamesGZM/mpm-core) `>= v0.2.0` (`minigame_sdk` Hub v3 dynamic slot `>= 1000`, `MpmFxPool` & `create_team_support()`).

## Gameplay

- **Flush Continuous Twin Steel Plates Over a Molten Furnace (`6` rows for `2–3P`, `7` rows for `4–8+P`, NO jump key!)**:
  - Every row holds **1 Real** and **1 Fake** visually identical weathered steel plate (`2.6m × 2.2m`) laid flush side-by-side and row-to-row with weathered yellow/black painted dividing stripes and a forgiving `0.32m` foot-support radius for diagonal crossings.
  - **Pure Keyboard Controls (Zero Mouse / Hidden Cursor)**:
    - **`WASD` / `Arrow Keys`**: Smooth 8-way crossing (`4.6 m/s`), edge-stop feints, hole weaving & lane blocking (gentle outer-edge guard damping prevents accidental drift walk-offs while walking voluntarily).
    - **`SPACE`**: **Vanilla-Style Power Shove** (`1.2s` cooldown, `1.55m / 110°` forward cone, `dd shove.ogg` + `shoved_main.res`) imparting a `7.8 m/s` knockback slide & `0.55s` stagger that **bypasses outer-edge damping** — shove hesitant rivals onto unknown plates, sideways into broken holes, or straight off the catwalk into the furnace!
- **50/50 Scout Gamble & 2.5s Attribution**:
  - Stepping onto an unknown **Fake Plate** triggers a `0.15s` violent metallic tremble before the center hinge splits wide open into the molten furnace; if shoved within the last **`2.5s`** (onto a fake plate, into a hole, or off the edge), the shover scores **`+$40` Meat-Shield Scout**!
  - Stepping (or getting shoved!) onto an unknown **Real Plate** locks its safety-green edge strips and awards **`+$30` Trailblazer**!
- **Zero-Camping & Zero-Downtime Pacing (`~40–48s`)**:
  - Starting at `5.0s`, the rear-most bridge row flashes red with mechanical alarm (`1.5s` warning) every `5.0s` and collapses into the furnace.
  - Falling never eliminates you: after **`1.6s`** you drop back from an overhead scrap chute onto the back-most intact safe platform with **`0.8s` spawn-shield**, retaining 100% of your points to hunt revenge.
  - Crossing the Golden Finish Gate awards **`+$120 / +$90 / +$65 / +$45`** and triggers an **`8.0s` Final Sprint Countdown**.
- **Native `team-party` Synergy**: Friendly shoves are blocked; once any squadmate crosses the Finish Gate, remaining teammates gain **`+15%` move speed**.

## Files

| File | Purpose |
| --- | --- |
| `mod.json` | Manifest (`id: "catwalk-shove"`, `minLoaderApi: 2`, `requires: ["mpm-core"]`, `mpm-core >= 0.2.0`) |
| `main.gd` | MPML v2 entry registering scripts & `"both"` (`allow_local_couch = false`) Hub v3 admission |
| `official_minigame.gd` | Official `Minigame` signal/RPC lifecycle adapter |
| `config.gd` | Flush 6/7-row twin-plate bounds, continuous WASD + shove physics constants, scoring & trilingual helpers |
| `catwalk_shove_game.gd` | Host-authoritative continuous simulation (`PH_PREP -> PH_RACE -> PH_ENDED`), pure keyboard `WASD + Space`, 0.32m foot support, outer-edge guard damping, 2.5s shove attribution, 20 Hz anti-cheat snapshots & team synergy |
| `arena_meshes.gd` | Official Machine Party gritty foundry hall, flush twin hinged plates with painted seam stripes, skeletal two-handed shove/cheer modifier & 256×256 CRT icon |
| `fx_pool.gd` | `MpmFxPool`-backed pre-warmed shove rings, scrap shards, furnace splashes, dust, gold fountains & 2 capped warm-abyss `OmniLight3D`s |
| `hud_ui.gd` | `YOU` bracket, `3-2-1-GO!`, top-left header, bridge progress bar, 8s sprint pill, comedy broadcast ticker, minimalist `[WASD] · [SPACE]` strip & award titles |
| `ai_controller.gd` | 3 continuous steering archetypes (`Coward`, `Daredevil`, `Opportunist`) with edge feints, hole weaving, grudge tracking & team safety |
| `self_test.gd` | Deterministic headless `--self-test`, `--smoke-test`, and 4-scene `--screenshot` staging |

## Local Testing

```bash
./mods/catwalk-shove/run_mac.sh --self-test
./mods/catwalk-shove/run_mac.sh --smoke-test
node scripts/mod-lint.mjs
node --test tests/mods/catwalk-shove-team.test.mjs
./mods/catwalk-shove/run_mac.sh --players=4 --locale=zh_CN
./mods/catwalk-shove/run_mac.sh --screenshot .agent/mod-dev/dist/catwalk_shove_4p.png --players=4 --scene=4p --locale=zh_CN
./mods/catwalk-shove/run_mac.sh --screenshot .agent/mod-dev/dist/catwalk_shove_8p.png --players=8 --scene=8p --locale=zh_CN
./mods/catwalk-shove/run_mac.sh --screenshot .agent/mod-dev/dist/catwalk_shove_2v2.png --teams=2 --per-team=2 --scene=team --locale=zh_CN
./mods/catwalk-shove/run_mac.sh --screenshot .agent/mod-dev/dist/catwalk_shove_climax.png --players=4 --scene=climax --locale=zh_CN
```
