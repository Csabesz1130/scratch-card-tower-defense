-- Run progression: economy, cards, relic shop and wave bookkeeping.
local function core(name)
  local ok, mod = pcall(require, "core." .. name)
  if ok then return mod end
  return require("src.core." .. name)
end

local C = core("config")
local RNG = core("rng")
local Cards = core("cards")
local Combat = core("combat")

local DIFFICULTY = {
  easy = { reward = 1.25 },
  normal = { reward = 1.00 },
  hard = { reward = 0.85 },
}

local Run = {}

local function addLog(run, text)
  run.log[#run.log + 1] = text
end

-- Offers are distinct relic ids the player does not own yet.
local function rollShop(run)
  local owned, available = {}, {}
  for i = 1, #run.relics do owned[run.relics[i]] = true end
  for i = 1, #C.RELICS do
    local relic = C.RELICS[i]
    if not owned[relic.id] then available[#available + 1] = relic.id end
  end
  run.rng:shuffle(available)
  run.shop = {}
  for i = 1, math.min(3, #available) do
    local relic = C.RELIC_BY_ID[available[i]]
    run.shop[i] = {
      id = relic.id, name = relic.name, desc = relic.desc,
      glyph = relic.glyph, price = relic.price,
    }
  end
end

function Run.new(seed, meta, difficulty, mode)
  meta = meta or {}
  difficulty = difficulty or "normal"
  mode = mode or "standard"
  local upgrades = meta.upgrades or {}
  local startGold = 36 + 10 * (upgrades.startgold or 0)
  local wallHP = 100 + 20 * (upgrades.wall or 0)
  local combat = Combat.new()
  combat.wallHP = wallHP
  combat.maxWallHP = wallHP
  local run = {
    rng = RNG.new(seed),
    gold = startGold, wave = 1, phase = "prep",
    cards = {}, relics = {}, shop = {},
    combat = combat,
    meta = meta,
    difficulty = difficulty,
    mode = mode,
    stats = {
      waves = 0, kills = 0, leaks = 0, goldEarned = 0,
      cardBuys = 0, relicBuys = 0, heat = 0,
    },
    log = {}, cardsBought = 0,
  }
  rollShop(run)
  addLog(run, "Wave 1: prepare your cards.")
  return run
end

function Run.cardPrice(run)
  local discount = 0
  if run.meta and run.meta.upgrades then
    discount = run.meta.upgrades.discount or 0
  end
  return math.max(8, C.COSTS.card + C.COSTS.cardStep * (run.cardsBought or 0) - discount)
end

function Run.buyCard(run)
  if run.phase == "gameover" or #run.cards >= 3 then return false end
  local price = Run.cardPrice(run)
  if run.gold < price then return false end
  run.gold = run.gold - price
  run.cards[#run.cards + 1] = Cards.new(run.rng, { relics = run.relics })
  run.cardsBought = run.cardsBought + 1
  run.stats.cardBuys = run.stats.cardBuys + 1
  addLog(run, "Bought a card for " .. price .. " gold.")
  local card = run.cards[#run.cards]
  if Cards.countRelic(run.relics, "monocle") > 0 then Cards.peek(card, run.rng) end
  return true
end

function Run.buyRelic(run, id)
  if run.phase == "gameover" then return false end
  local index
  for i = 1, #run.shop do
    if run.shop[i].id == id then index = i break end
  end
  if not index then return false end
  local offer = run.shop[index]
  if run.gold < offer.price then return false end
  run.gold = run.gold - offer.price
  run.relics[#run.relics + 1] = id
  table.remove(run.shop, index)
  run.stats.relicBuys = run.stats.relicBuys + 1
  addLog(run, "Bought relic: " .. tostring(offer.name or id) .. ".")
  if id == "monocle" then
    for i = 1, #run.cards do
      if run.cards[i].state == "active" then Cards.peek(run.cards[i], run.rng) end
    end
  elseif id == "fortify" then
    run.combat.maxWallHP = run.combat.maxWallHP + 20
    run.combat.wallHP = math.min(run.combat.maxWallHP, run.combat.wallHP + 20)
  end
  return true
end

function Run.cashOut(run, cardIndex)
  local result = { ok = false, events = {}, combatEvents = {} }
  if run.phase == "gameover" then return result end
  local card = run.cards[cardIndex]
  if type(card) ~= "table" or card.state ~= "active" then return result end

  local resolved = Cards.resolve(card, run.relics, run.rng)
  card.matched = resolved.matchedCells
  card.state = "cashed" -- resolved and awaiting UI removal/scrub
  for i = 1, #resolved.events do
    local e = resolved.events[i]
    if e.type == "gold" then
      run.gold = run.gold + (e.amount or 0)
      run.stats.goldEarned = run.stats.goldEarned + (e.amount or 0)
    elseif e.type == "enrage" then
      run.stats.heat = run.stats.heat + (e.amount or 0)
    end
  end
  result.events = resolved.events
  result.combatEvents = Combat.applyRewards(run.combat, resolved.events, run.rng)
  addLog(run, "Cashed out a card (" .. #resolved.events .. " effects).")
  result.ok = true
  return result
end

function Run.scrubCards(run)
  for i = #run.cards, 1, -1 do
    local state = run.cards[i].state
    if state == "cashed" or state == "done" then table.remove(run.cards, i) end
  end
end

function Run.rerollShop(run, cost)
  cost = cost or 15
  if run.phase == "gameover" or run.gold < cost then return false end
  run.gold = run.gold - cost
  rollShop(run)
  addLog(run, "Rerolled the relic shop for " .. cost .. " gold.")
  return true
end

function Run.startWave(run)
  if run.phase ~= "prep" then return false end
  run.phase = "wave"
  run.combat.difficulty = run.difficulty or "normal"
  Combat.startWave(run.combat, run.wave, run.rng)
  run.combat.leakReduction = 3 * Cards.countRelic(run.relics, "spikes")
  addLog(run, "Wave " .. run.wave .. " started.")
  return true
end

function Run.update(run, dt)
  if run.phase ~= "wave" then return {} end
  local events = Combat.update(run.combat, dt, run.rng)
  for i = 1, #events do
    local e = events[i]
    if e.type == "kill" then
      run.stats.kills = run.stats.kills + 1
      local bounty = 2 * Cards.countRelic(run.relics, "bounty")
      if bounty > 0 then
        run.gold = run.gold + bounty
        run.stats.goldEarned = run.stats.goldEarned + bounty
      end
    elseif e.type == "leak" then
      run.stats.leaks = run.stats.leaks + 1
    elseif e.type == "waveEnd" then
      local diff = DIFFICULTY[run.difficulty or "normal"] or DIFFICULTY.normal
      local reward = math.floor(C.waveSpec(run.wave).reward * (diff.reward or 1))
      run.gold = run.gold + reward
      run.stats.goldEarned = run.stats.goldEarned + reward
      run.stats.waves = run.stats.waves + 1
      local stacks = Cards.countRelic(run.relics, "warmth")
      if stacks > 0 then
        local before = run.combat.wallHP
        run.combat.wallHP = math.min(run.combat.maxWallHP, before + 12 * stacks)
        addLog(run, "Warmth restored " .. (run.combat.wallHP - before) .. " wall HP.")
      end
      addLog(run, "Wave " .. run.wave .. " cleared: +" .. reward .. " gold.")
      run.wave = run.wave + 1
      run.cardsBought = 0
      rollShop(run)
      run.phase = "prep"
    end
  end
  Run.isOver(run)
  return events
end

function Run.isOver(run)
  if run.combat.wallHP <= 0 then
    if run.phase ~= "gameover" then
      run.phase = "gameover"
      addLog(run, "The wall has fallen.")
    end
    return true
  end
  return false
end

-- Brute-force scratch strokes over every cell centre (autocoin / simulator).
function Run.autoScratch(run, cardIndex)
  local card = run.cards[cardIndex]
  if type(card) ~= "table" or card.state ~= "active" then return {} end
  local found, out = {}, {}
  for row = 1, 3 do
    for col = 1, 3 do
      found = Cards.brush(card, (col - 0.5) / 3, (row - 0.5) / 3, 0.16, 1)
      for i = 1, #found do out[#out + 1] = found[i] end
    end
  end
  return out
end

return Run
