-- Deterministic tower-defense simulation. No rendering, no love, no wall clock.
local okLoad, C = pcall(require, "core.config")
if not okLoad then C = require("src.core.config") end

local Combat = {}

-- rate = attacks per second; it grows slightly with level.
local DIFFICULTY = {
  easy = { hp = 0.75, speed = 0.85, reward = 1.25 },
  normal = { hp = 1.00, speed = 1.00, reward = 1.00 },
  hard = { hp = 1.35, speed = 1.15, reward = 0.85 },
}

local KINDS = {
  grunt = { hp = 1.00, speed = 1.00, leak = 1.00, radius = 13, glyph = "g" },
  runner = { hp = 0.55, speed = 1.55, leak = 0.80, radius = 10, glyph = "r" },
  brute = { hp = 1.90, speed = 0.68, leak = 1.60, radius = 17, glyph = "b" },
  boss = { hp = 4.20, speed = 0.48, leak = 3.00, radius = 22, glyph = "B" },
}

local BASE = {
  knight      = { damage = 11, rate = 1.15, range = 165 },
  ranger      = { damage = 8,  rate = 1.7,  range = 270 },
  mage        = { damage = 15, rate = 0.9,  range = 200 },
  guardian    = { damage = 9,  rate = 1.0,  range = 135 },
  necromancer = { damage = 7,  rate = 1.4,  range = 215 },
}
local ENRAGE_CAP = 2.5

function Combat.new()
  return {
    difficulty = "normal",
    wallHP = 100, maxWallHP = 100, wave = 0,
    enemies = {}, heroes = {}, projectiles = {},
    enrage = 0, time = 0, waveActive = false,
    spawnQueue = {}, spawnTimer = 0, nextEnemyID = 0,
    kills = 0, leaks = 0, goldEarned = 0, broken = false,
    leakReduction = 0,
  }
end

local function heroStats(kind, level)
  local b = BASE[kind] or BASE.knight
  local lv = math.max(1, math.min(8, math.floor(level or 1)))
  return b.damage * (1 + 0.6 * (lv - 1)), b.rate * (1 + 0.06 * (lv - 1)), b.range
end

function Combat.startWave(state, wave, rng)
  state.wave = math.max(1, math.floor(wave or 1))
  local spec = C.waveSpec(state.wave)
  local diff = DIFFICULTY[state.difficulty or "normal"] or DIFFICULTY.normal
  state.enemies, state.projectiles, state.spawnQueue = {}, {}, {}
  for i = 1, spec.count do
    local kind = "grunt"
    if state.wave % 5 == 0 and i == spec.count then kind = "boss"
    elseif state.wave >= 3 and i % 4 == 0 then kind = "brute"
    elseif state.wave >= 2 and i % 3 == 0 then kind = "runner" end
    state.spawnQueue[i] = {
      x = 180 + rng:float() * (C.W - 360),
      baseHP = spec.hp * diff.hp,
      baseSpeed = spec.speed * diff.speed,
      kind = kind,
    }
  end
  state.spawnTimer = 0
  state.waveActive = true
  state.broken = false
  return state.spawnQueue
end

local function spawnEnemy(state, entry)
  local kind = entry.kind or "grunt"
  local mult = KINDS[kind] or KINDS.grunt
  local baseHP = entry.baseHP * mult.hp
  local baseSpeed = entry.baseSpeed * mult.speed
  local enemy = {
    id = state.nextEnemyID,
    kind = kind,
    x = entry.x, y = C.SPAWN_Y,
    baseHP = baseHP, baseSpeed = baseSpeed,
    hp = baseHP * (1 + 0.5 * state.enrage),
    speed = baseSpeed * (1 + state.enrage),
    leakDamageMult = mult.leak,
    radius = mult.radius,
  }
  enemy.maxHP = enemy.hp
  state.nextEnemyID = state.nextEnemyID + 1
  state.enemies[#state.enemies + 1] = enemy
end

function Combat.update(state, dt, rng)
  local events = {}
  if type(dt) ~= "number" or dt <= 0 then return events end
  dt = math.min(dt, 0.05) -- never advance far enough to tunnel past the wall
  state.time = state.time + dt

  if state.waveActive and not state.broken then
    state.spawnTimer = state.spawnTimer - dt
    local interval = C.waveSpec(state.wave).interval
    while #state.spawnQueue > 0 and state.spawnTimer <= 0 do
      spawnEnemy(state, table.remove(state.spawnQueue, 1))
      state.spawnTimer = state.spawnTimer + interval
    end
  end

  for i = #state.enemies, 1, -1 do
    local e = state.enemies[i]
    e.y = e.y - e.speed * dt
    if e.y <= C.WALL_Y + 12 then
      table.remove(state.enemies, i)
      if not state.broken then
        local damage = math.max(1, math.floor((5 + math.floor(state.wave * 0.6)) *
          (e.leakDamageMult or 1) - (state.leakReduction or 0)))
        state.wallHP = math.max(0, state.wallHP - damage)
        state.leaks = state.leaks + 1
        events[#events + 1] = { type = "leak", x = e.x, y = e.y, damage = damage }
        if state.wallHP <= 0 then
          state.broken = true
          state.waveActive = false
          events[#events + 1] = { type = "wallBreak" }
        end
      end
    end
  end
  if state.broken then return events end

  for h = 1, #state.heroes do
    local hero = state.heroes[h]
    hero.cooldown = hero.cooldown - dt
    if hero.cooldown <= 0 then
      local damage, rate, range = heroStats(hero.kind, hero.level)
      local best, bestDist = nil, range * range
      for e = 1, #state.enemies do
        local enemy = state.enemies[e]
        local dx, dy = enemy.x - hero.x, enemy.y - hero.y
        local d2 = dx * dx + dy * dy
        if d2 <= bestDist then best, bestDist = enemy, d2 end
      end
      if best then
        events[#events + 1] = {
          type = "attack", x = hero.x, y = hero.y,
          tx = best.x, ty = best.y, kind = hero.kind,
        }
        state.projectiles[#state.projectiles + 1] = {
          x = hero.x, y = hero.y, tx = best.x, ty = best.y,
          kind = hero.kind, life = 0.18,
        }
        best.hp = best.hp - damage
        if best.hp <= 0 then
          for e = #state.enemies, 1, -1 do
            if state.enemies[e] == best then
              table.remove(state.enemies, e)
              break
            end
          end
          state.kills = state.kills + 1
          events[#events + 1] = { type = "kill", x = best.x, y = best.y, kind = best.kind }
        end
        hero.cooldown = 1 / rate
      else
        hero.cooldown = 0 -- fire immediately once a target enters range
      end
    end
  end

  for p = #state.projectiles, 1, -1 do
    state.projectiles[p].life = state.projectiles[p].life - dt
    if state.projectiles[p].life <= 0 then table.remove(state.projectiles, p) end
  end

  if state.waveActive and #state.spawnQueue == 0 and #state.enemies == 0 then
    state.waveActive = false
    events[#events + 1] = { type = "waveEnd" }
  end
  return events
end

function Combat.addHero(state, kind, level)
  local unit = BASE[kind] and kind or "knight"
  local lv = math.max(1, math.min(8, math.floor(level or 1)))

  for i = 1, #state.heroes do
    local hero = state.heroes[i]
    if hero.kind == unit then
      if hero.level >= 8 then return { type = "full", hero = hero, level = 8 } end
      hero.level = hero.level + 1
      return { type = "upgrade", hero = hero, level = hero.level }
    end
  end

  if #state.heroes < C.MAX_HEROES then
    local used = {}
    for i = 1, #state.heroes do used[state.heroes[i].slot] = true end
    local slot = 0
    while used[slot] do slot = slot + 1 end
    local hero = {
      kind = unit, level = lv, slot = slot,
      x = 180 + slot * 180, y = 270, cooldown = 0,
    }
    state.heroes[#state.heroes + 1] = hero
    return { type = "summon", hero = hero, level = lv }
  end

  -- No free slot: improve the weakest hero instead.
  local target = state.heroes[1]
  for i = 2, #state.heroes do
    if state.heroes[i].level < target.level then target = state.heroes[i] end
  end
  if target.level >= 8 then return { type = "full", hero = target, level = 8 } end
  target.level = target.level + 1
  return { type = "upgrade", hero = target, level = target.level }
end

function Combat.applyRewards(state, events, rng)
  local out = {}
  if type(events) ~= "table" then return out end
  local oldEnrage = state.enrage
  local pending = 0
  for i = 1, #events do
    local e = events[i]
    if e.type == "summon" then
      out[#out + 1] = Combat.addHero(state, e.unit or e.kind, e.level or 1)
    elseif e.type == "upgrade" then
      out[#out + 1] = Combat.addHero(state, e.unit or e.kind, (e.level or 1) + 1)
    elseif e.type == "gold" then
      state.goldEarned = state.goldEarned + (e.amount or 0)
      out[#out + 1] = { type = "gold", amount = e.amount or 0 }
    elseif e.type == "heal" then
      local before = state.wallHP
      state.wallHP = math.min(state.maxWallHP, state.wallHP + (e.amount or 0))
      out[#out + 1] = { type = "heal", amount = state.wallHP - before }
    elseif e.type == "enrage" then
      pending = pending + (e.amount or 0)
    end
  end
  if pending > 0 then
    state.enrage = math.min(ENRAGE_CAP, state.enrage + pending)
    local hpRatio = (1 + 0.5 * state.enrage) / (1 + 0.5 * oldEnrage)
    local speedRatio = (1 + state.enrage) / (1 + oldEnrage)
    for i = 1, #state.enemies do
      local e = state.enemies[i]
      e.maxHP, e.hp = e.maxHP * hpRatio, e.hp * hpRatio
      e.speed = e.speed * speedRatio
    end
    out[#out + 1] = { type = "enrage", amount = state.enrage - oldEnrage, value = state.enrage }
  end
  return out
end

function Combat.isWaveOver(state)
  if not state.waveActive then return true end
  return #state.spawnQueue == 0 and #state.enemies == 0
end

return Combat
