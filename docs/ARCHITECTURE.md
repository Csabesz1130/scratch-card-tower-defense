# Foilbound — architecture contract (v0.1)

Everything under `src/core/` is **pure Lua 5.1 / LuaJIT compatible** and must not
reference `love`, rendering, or the filesystem. The same files run in the game and
in the headless balance simulator. The UI layer (`src/app/`) owns all LÖVE calls.

Logical screen: 1280 x 720. Battlefield occupies y=0..390 (wall at y=64, enemies
spawn at y=372 and walk upward); card tray occupies y=390..720.

## Modules

### `src/core/config.lua`
Returns a table `C` with:
- `C.W = 1280`, `C.H = 720`, `C.GRID = 3`
- `C.WALL_Y = 64`, `C.SPAWN_Y = 372`, `C.BATTLE_H = 390`
- `C.MAX_HEROES = 5`
- `C.SYMBOLS` — array of `{ id, name, kind, color = {r,g,b}, weight }`, ids exactly:
  `sword`, `bow`, `staff`, `shield`, `coin`, `heart`, `skull`.
  `kind` is one of `unit`, `gold`, `heal`, `skull`. Unit symbols map to
  `sword -> knight`, `bow -> ranger`, `staff -> mage`, `shield -> guardian`.
- `C.SYMBOL_BY_ID` — map id -> symbol entry.
- `C.UNIT_NAMES` — map symbol id -> unit kind string as above.
- `C.RELICS` — array of `{ id, name, desc, price, glyph }` with ids:
  `monocle` (peek corners), `magnet` (skull -> necromancer), `autocoin`
  (auto-scratch patterns), `gilded` (bigger brush), `horseshoe` (better odds),
  `warmth` (heal wall each wave).
- `C.RELIC_BY_ID` — map.
- `C.COSTS = { card = 12, cardStep = 2 }` (card price = card + cardStep * cardsBoughtThisWave)
- `C.waveSpec(wave)` -> `{ count, hp, speed, interval, reward }` (pure function).

### `src/core/rng.lua`
`RNG.new(seed)` -> deterministic generator (xorshift32 or equivalent), methods:
`:random(a, b)` inclusive int, `:float()` [0,1), `:pick(list)`, `:chance(p)`,
`:shuffle(list)` in place and returns it, `:weighted(weights)` returns a key.
Reject zero seed by normalising.

### `src/core/cards.lua`
- `Cards.new(rng, opts)` -> card `{ grid, foil, revealed, state, scratches, matched }`.
  `grid` = 9 symbol ids, `foil[i]` in [0,1] (1 = covered), `revealed[i]` bool,
  `state = "active" | "cashed" | "done"`, `matched` = array of revealed indices
  that participated in a match (used by UI for glow).
- `Cards.brush(card, nx, ny, radius, strength)` — nx/ny normalised 0..1 inside card,
  radius normalised (e.g. 0.16), returns array of newly revealed cell indices.
  Reduces `foil` for cells whose centre is within `radius + 0.12` of the brush.
- `Cards.reveal(card, i)` — force reveal one cell, returns true if newly revealed.
- `Cards.lines()` — the 8 winning triplets (rows, columns, diagonals), 1-based.
- `Cards.resolve(card, relics, rng)` -> `{ events, matchedCells, skullCount, heat }`.
  Rules: any symbol id with >= 3 revealed cells counts as one match (units summon,
  `coin` gives gold, `heart` heals). Each revealed `skull` normally produces
  `{ type = "enrage", amount = 0.18 }`; with `magnet` relic the first
  `2 * magnetStacks` skulls instead produce `{ type = "summon", unit = "necromancer", level = 1 }`.
  Match events: `{ type = "summon", unit = "knight", level = 1 }`,
  `{ type = "gold", amount = n }`, `{ type = "heal", amount = n }`.
  Never resolve the same card twice: set `card.state = "done"` when resolved.
- `Cards.cashOut(runOrNil...)` — NO. Cash-out is handled by `Run.cashOut`.
- `Cards.peek(card, rng)` — reveal the four corner cells (monocle), returns indices.

### `src/core/combat.lua`
- `Combat.new()` -> state `{ wallHP, maxWallHP, wave, enemies, heroes, projectiles,
  enrage, time, waveActive, spawnQueue, spawnTimer, kills, leaks, goldEarned }`.
- `Combat.startWave(state, wave, rng)` — fills spawn queue from `C.waveSpec(wave)`.
- `Combat.update(state, dt, rng)` -> array of events:
  `{ type = "attack", x, y, tx, ty, kind }`, `{ type = "kill", x, y }`,
  `{ type = "leak", x, y, damage }`, `{ type = "waveEnd" }`,
  `{ type = "wallBreak" }`. Mutates state; safe with dt up to 0.05.
- `Combat.addHero(state, kind, level)` -> `{ type = "summon"|"upgrade"|"full", hero, level }`.
  Same kind upgrades level (cap 8); otherwise fill a free slot; if all 5 slots
  taken, upgrade the lowest-level hero. Slots at x = 180 + i*180, y = 270.
  Base stats per kind in this module; damage scales with level, rate improves.
- `Combat.applyRewards(state, events, rng)` -> derived events (summon/upgrade/etc are
  applied here, enrage increases `state.enrage`; clamp enrage to 2.5).
- `Combat.isWaveOver(state)` -> bool.

### `src/core/run.lua`
- `Run.new(seed)` -> `{ rng, gold, wave, phase, cards, relics, shop, combat,
  stats, log, cardsBought }`; `gold = 30`, `phase = "prep"`, `wave = 1`,
  `combat = Combat.new()`, `shop` = 2-3 relic offers with prices.
- `Run.cardPrice(run)` -> int.
- `Run.buyCard(run)` -> bool (spends gold, appends card, max 3 cards).
- `Run.buyRelic(run, id)` -> bool (spends gold, adds relic, removes offer).
- `Run.cashOut(run, cardIndex)` -> `{ ok, events, combatEvents }`; resolves card,
  applies rewards, marks card `"cashed"`; caller may remove it.
- `Run.scrubCards(run)` — remove `cashed`/`done` cards (call after animation).
- `Run.startWave(run)` -> bool; sets phase `"wave"`, starts combat wave.
- `Run.update(run, dt)` -> combat events; on wave end: award gold, heal wall if
  `warmth`, increment wave, reroll shop, phase `"prep"`, reset cardsBought.
- `Run.isOver(run)` -> bool; sets phase `"gameover"` when wallHP <= 0.
- `Run.autoScratch(run, cardIndex)` — used by autocoin relic + sim: brute-forces
  brush strokes over all 9 cells, returns newly revealed indices.

## UI / app layer (owned by main agent)
`main.lua`, `conf.lua`, `src/app/game.lua`, `src/app/render/*.lua`,
`src/app/fx.lua`, `src/app/audio.lua`, `src/app/i18n.lua`, `locales/*.lua`.

## Tooling (owned by docs agent)
`sim/headless_sim.lua`, `tools/*`, `.github/workflows/*`, `README.md`,
`docs/STRATEGY.md`, `LICENSE`, `.gitignore`, `Makefile`.

## Rules
- Lua 5.1 syntax only (no `//`, no integer division operator, no `goto`).
- All tables returned by core modules are plain; no metatables with `__index`
  pointing at `love`.
- Deterministic given the same seed: no `math.random`, `os.time` inside core.
- Keep each file under ~250 lines where practical.
