# Archived First-Party Mods (`mods-archive/`)

This directory preserves the complete source code, cover artwork (`covers/`), and dedicated Godot tests (`tests/`) of first-party minigames removed from the active online catalog (`catalog/mods.json`) so they remain available for future reference or rework.

> **Not packaged or published**: `scripts/pack-mod.mjs`, `scripts/mod-lint.mjs`, `scripts/check_architecture.mjs`, and `npm test` intentionally scan only active `mods/` and `tests/` directories and never package or publish entries under `mods-archive/`.

## Archived minigames

| ID | Name | Last catalog version | Source | Cover | Dedicated test |
| --- | --- | --- | --- | --- | --- |
| `roller-carnival` | Roller Carnival (滚筒嘉年华 / 滾筒嘉年華) | `v0.1.16` | [roller-carnival/README.md](roller-carnival/README.md) | [roller-carnival.png](covers/roller-carnival.png) | [roller-registration.test.mjs](tests/roller-registration.test.mjs) |
| `spike-ring` | Spike Ring (尖刺圆环 / 尖刺圓環) | `v0.1.8` | [spike-ring/README.md](spike-ring/README.md) | [spike-ring.png](covers/spike-ring.png) | — |
| `core-heist` | Core Heist (能源抢夺战 / 能源搶奪戰) | `v0.1.5` | [core-heist/README.md](core-heist/README.md) | [core-heist.png](covers/core-heist.png) | [core-heist-team.test.mjs](tests/core-heist-team.test.mjs) |
| `bomb-cart` | Bomb Cart (炸弹推车 / 炸彈推車) | `v0.1.5` | [bomb-cart/README.md](bomb-cart/README.md) | [bomb-cart.png](covers/bomb-cart.png) | [bomb-cart-team.test.mjs](tests/bomb-cart-team.test.mjs) |
| `voltage-greed` | Voltage Greed (高压绩效 / 高壓績效) | `v0.1.3` | [voltage-greed/README.md](voltage-greed/README.md) | [voltage-greed.png](covers/voltage-greed.png) | [voltage-greed-team.test.mjs](tests/voltage-greed-team.test.mjs) |

## Active mods

Active first-party mods live under [`mods/`](../mods/README.md) and are listed in [`catalog/mods.json`](../catalog/mods.json).
