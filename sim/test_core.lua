-- Plain-Lua smoke test for the Foilbound core. Run from the repo root:
--   lua sim/test_core.lua
package.path = "src/?.lua;src/?/init.lua;" .. package.path

local C = require("core.config")
local RNG = require("core.rng")
local Cards = require("core.cards")
local Combat = require("core.combat")
local Run = require("core.run")

local function eq(actual, expected, label)
  if actual ~= expected then
    error((label or "value") .. ": expected " .. tostring(expected) ..
      ", got " .. tostring(actual), 2)
  end
end

local function ok(value, label)
  if not value then error("assertion failed: " .. (label or "?"), 2) end
end

local function near(a, b, label)
  if math.abs(a - b) > 1e-9 then
    error((label or "value") .. ": expected ~" .. tostring(b) ..
      ", got " .. tostring(a), 2)
  end
end

local function testConfig()
  eq(C.W, 1280, "W")
  eq(C.H, 720, "H")
  eq(C.GRID, 3, "GRID")
  eq(C.MAX_HEROES, 5, "MAX_HEROES")
  eq(#C.SYMBOLS, 7, "symbol count")
  eq(#C.RELICS, 6, "relic count")
  eq(C.UNIT_NAMES.sword, "knight", "sword unit")
  eq(C.UNIT_NAMES.bow, "ranger", "bow unit")
  eq(C.UNIT_NAMES.staff, "mage", "staff unit")
  eq(C.UNIT_NAMES.shield, "guardian", "shield unit")
  local w1 = C.waveSpec(1)
  eq(w1.count, 6, "wave 1 count")
  eq(w1.hp, 24, "wave 1 hp")
  eq(w1.speed, 13, "wave 1 speed")
  near(w1.interval, 0.85, "wave 1 interval")
  eq(w1.reward, 31, "wave 1 reward")
  local w2 = C.waveSpec(2)
  eq(w2.count, 7, "wave 2 count")
  eq(w2.hp, 27, "wave 2 hp")
  near(w2.speed, 13.9, "wave 2 speed")
end

local function testRNG()
  local a, b = RNG.new(1234), RNG.new(1234)
  for i = 1, 40 do eq(a:float(), b:float(), "rng determinism") end
  eq(RNG.new(0):float(), RNG.new(0):float(), "zero seed normalised")
  local r = RNG.new(77)
  for i = 1, 100 do
    local f = r:float()
    ok(f >= 0 and f < 1, "float range")
    local v = r:random(3, 7)
    ok(v >= 3 and v <= 7, "random inclusive range")
  end
  local list = { 1, 2, 3, 4, 5 }
  local out = r:shuffle(list)
  eq(out, list, "shuffle returns same table")
  eq(#list, 5, "shuffle length")
  for i = 1, 5 do ok(list[i] >= 1 and list[i] <= 5, "shuffle permutation") end
  local key = r:weighted({ a = 1, b = 0, c = 3 })
  ok(key == "a" or key == "c", "weighted skips zero")
end

local function testCards()
  local card = Cards.new(RNG.new(5), {})
  eq(#card.grid, 9, "card grid size")
  eq(card.state, "active", "card state")
  eq(card.scratches, 0, "card scratches")
  for i = 1, 9 do
    eq(card.foil[i], 1, "foil covered")
    eq(card.revealed[i], false, "cell hidden")
    ok(C.SYMBOL_BY_ID[card.grid[i]] ~= nil, "valid symbol id")
  end
  eq(#Cards.lines(), 8, "winning lines")
  local found = Cards.brush(card, 1 / 6, 1 / 6, 0.16, 1)
  eq(#found, 1, "brush reveals centred cell")
  eq(card.scratches, 1, "brush stroke counted")
  eq(Cards.reveal(card, 1), false, "reveal is idempotent")

  local peeked = Cards.new(RNG.new(6), {})
  eq(#Cards.peek(peeked, RNG.new(1)), 4, "monocle peeks four corners")
  for _, i in ipairs({ 1, 3, 7, 9 }) do
    eq(peeked.revealed[i], true, "corner revealed")
  end

  local coins = Cards.new(RNG.new(11), {})
  for i = 1, 9 do coins.grid[i] = "coin" end
  for i = 1, 3 do Cards.reveal(coins, i) end
  local resolved = Cards.resolve(coins, {}, RNG.new(1))
  eq(#resolved.events, 1, "one coin match")
  eq(resolved.events[1].type, "gold", "coin event type")
  eq(resolved.events[1].amount, 30, "coin payout")
  eq(#resolved.matchedCells, 3, "matched cells")
  eq(coins.state, "done", "card resolved once")
  eq(#Cards.resolve(coins, {}, RNG.new(1)).events, 0, "no double resolve")

  local skulls = Cards.new(RNG.new(12), {})
  for i = 1, 9 do skulls.grid[i] = "skull" end
  for i = 1, 4 do Cards.reveal(skulls, i) end
  local skullResult = Cards.resolve(skulls, { magnet = true }, RNG.new(2))
  eq(skullResult.skullCount, 4, "skull count")
  local summons, enrages = 0, 0
  for i = 1, #skullResult.events do
    if skullResult.events[i].type == "summon" then summons = summons + 1 end
    if skullResult.events[i].type == "enrage" then enrages = enrages + 1 end
  end
  eq(summons, 2, "one magnet stack converts two skulls")
  eq(enrages, 2, "remaining skulls enrage")
  near(skullResult.heat, 0.36, "heat")
end

local function testCombat()
  local s = Combat.new()
  eq(s.wallHP, 100, "initial wall hp")
  Combat.startWave(s, 1, RNG.new(21))
  eq(#s.spawnQueue, 6, "spawn queue")
  Combat.update(s, 0.05, RNG.new(21))
  ok(#s.enemies >= 1, "enemy spawned")
  local enemy = s.enemies[1]
  local speedBefore = enemy.speed
  local hero = Combat.addHero(s, "knight", 1)
  eq(hero.type, "summon", "hero summon")
  eq(hero.hero.x, 180, "first hero slot x")
  eq(hero.hero.y, 270, "hero y")
  local upgrade = Combat.addHero(s, "knight", 1)
  eq(upgrade.type, "upgrade", "hero upgrade")
  eq(upgrade.level, 2, "upgraded level")
  Combat.addHero(s, "ranger", 1)
  Combat.addHero(s, "mage", 1)
  Combat.addHero(s, "guardian", 1)
  Combat.addHero(s, "necromancer", 1)
  eq(#s.heroes, 5, "hero slots")
  eq(Combat.addHero(s, "knight", 1).type, "upgrade", "lowest hero upgraded")

  Combat.applyRewards(s, { { type = "enrage", amount = 0.18 } }, RNG.new(1))
  near(s.enrage, 0.18, "enrage amount")
  near(enemy.speed, speedBefore * 1.18, "enemy speed scales")
  Combat.applyRewards(s, { { type = "enrage", amount = 100 } }, RNG.new(1))
  near(s.enrage, 2.5, "enrage clamp")
end

local function testRun()
  local run = Run.new(101)
  eq(run.gold, 36, "starting gold")
  eq(run.wave, 1, "starting wave")
  eq(run.phase, "prep", "starting phase")
  ok(#run.shop >= 2 and #run.shop <= 3, "shop size")
  eq(Run.cardPrice(run), 12, "base card price")
  ok(Run.buyCard(run), "buy card")
  eq(run.gold, 24, "gold after card")
  eq(Run.cardPrice(run), 14, "card price grows")

  run.gold = 60 -- relics cost more than the 24 gold left after one card
  local offer = run.shop[1]
  local before = run.gold
  ok(Run.buyRelic(run, offer.id), "buy relic")
  eq(run.gold, before - offer.price, "relic price")
  eq(#run.relics, 1, "relic owned")
  local stillOffered = false
  for i = 1, #run.shop do
    if run.shop[i].id == offer.id then stillOffered = true end
  end
  eq(stillOffered, false, "bought offer removed")

  eq(#Run.autoScratch(run, 1), 9, "auto scratch reveals all cells")
  local cash = Run.cashOut(run, 1)
  ok(cash.ok, "cash out succeeds")
  eq(run.cards[1].state, "cashed", "cashed state")
  eq(Run.cashOut(run, 1).ok, false, "cash out twice rejected")
  Run.scrubCards(run)
  eq(#run.cards, 0, "scrub removes card")

  ok(Run.startWave(run), "start wave")
  eq(run.phase, "wave", "wave phase")
  eq(run.combat.wave, 1, "combat wave")
  local steps = 0
  while run.phase == "wave" and steps < 20000 do
    Run.update(run, 0.05)
    steps = steps + 1
  end
  ok(steps < 20000, "wave terminates")
  eq(run.phase, "prep", "wave 1 cleared")
  eq(run.wave, 2, "wave advanced")
  ok(run.gold > 0, "reward granted")
  eq(run.cardsBought, 0, "card purchases reset")

  local rich = Run.new(9)
  rich.gold = 100
  for i = 1, 3 do ok(Run.buyCard(rich), "card " .. i) end
  eq(Run.buyCard(rich), false, "card limit")

  local fixed = Run.new(5)
  ok(Run.buyCard(fixed), "fixed card bought")
  local card = fixed.cards[1]
  for i = 1, 9 do card.grid[i] = "coin" end
  for i = 1, 3 do Cards.reveal(card, i) end
  local goldBefore = fixed.gold
  local result = Run.cashOut(fixed, 1)
  ok(result.ok, "fixed cash out")
  eq(fixed.gold, goldBefore + 30, "gold event paid")

  local doomed = Run.new(3)
  doomed.combat.wallHP = 1
  ok(Run.startWave(doomed), "doomed wave")
  local guard = 0
  while doomed.phase == "wave" and guard < 20000 do
    Run.update(doomed, 0.05)
    guard = guard + 1
  end
  eq(doomed.phase, "gameover", "wall break ends run")
  eq(Run.isOver(doomed), true, "isOver")
end

local function testDeterminism()
  local function play(seed)
    local run = Run.new(seed)
    run.gold = 80
    Run.buyCard(run)
    Run.autoScratch(run, 1)
    Run.cashOut(run, 1)
    Run.startWave(run)
    for _ = 1, 100 do Run.update(run, 0.05) end
    return run.gold, run.combat.kills, run.combat.leaks, run.combat.wallHP
  end
  local a = { play(4242) }
  local b = { play(4242) }
  for i = 1, #a do eq(a[i], b[i], "run determinism") end
end

local function main()
  testConfig()
  testRNG()
  testCards()
  testCombat()
  testRun()
  testDeterminism()
end

local handler = debug and debug.traceback or function(err) return err end
local passed, err = xpcall(main, handler)
if not passed then
  print("FAIL: " .. tostring(err))
  os.exit(1)
end
print("OK")
