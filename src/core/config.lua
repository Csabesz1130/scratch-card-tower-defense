-- Pure gameplay constants. No LÖVE, no filesystem, no time/random sources.
local C = {}

C.W = 1280
C.H = 720
C.GRID = 3
C.WALL_Y = 64
C.SPAWN_Y = 372
C.BATTLE_H = 390
C.MAX_HEROES = 5

-- weight is the base draw weight used by Cards.new.
C.SYMBOLS = {
  { id = "sword",  name = "Sword",  kind = "unit", color = { 0.85, 0.88, 0.95 }, weight = 20 },
  { id = "bow",    name = "Bow",    kind = "unit", color = { 0.42, 0.78, 0.52 }, weight = 18 },
  { id = "staff",  name = "Staff",  kind = "unit", color = { 0.62, 0.48, 0.92 }, weight = 14 },
  { id = "shield", name = "Shield", kind = "unit", color = { 0.52, 0.72, 0.95 }, weight = 14 },
  { id = "coin",   name = "Coin",   kind = "gold", color = { 0.96, 0.78, 0.28 }, weight = 16 },
  { id = "heart",  name = "Heart",  kind = "heal", color = { 0.94, 0.42, 0.48 }, weight = 8 },
  { id = "skull",  name = "Skull",  kind = "skull", color = { 0.42, 0.42, 0.48 }, weight = 10 },
}

C.SYMBOL_BY_ID = {}
for i = 1, #C.SYMBOLS do
  C.SYMBOL_BY_ID[C.SYMBOLS[i].id] = C.SYMBOLS[i]
end

C.UNIT_NAMES = {
  sword = "knight",
  bow = "ranger",
  staff = "mage",
  shield = "guardian",
}

C.RELICS = {
  { id = "monocle",   name = "Monocle",   desc = "Peek the four corners of every card.", price = 22, glyph = "@" },
  { id = "magnet",    name = "Magnet",    desc = "Skulls summon necromancers.", price = 28, glyph = "U" },
  { id = "autocoin",  name = "Autocoin",  desc = "Auto-scratch rewarding patterns.", price = 34, glyph = "~" },
  { id = "gilded",    name = "Gilded",    desc = "Wider scratch brush.", price = 26, glyph = "*" },
  { id = "horseshoe", name = "Horseshoe", desc = "Better symbol odds.", price = 24, glyph = "^" },
  { id = "warmth",    name = "Warmth",    desc = "Heal the wall 12 per wave.", price = 26, glyph = "+" },
  { id = "spikes",    name = "Spikes",    desc = "Wall hits leak for 3 less damage each.", price = 24, glyph = "#" },
  { id = "bounty",    name = "Bounty",    desc = "Each kill grants 2 gold.", price = 30, glyph = "$" },
  { id = "fortify",   name = "Fortify",   desc = "Raise max wall HP by 20.", price = 34, glyph = "[]" },
}

C.RELIC_BY_ID = {}
for i = 1, #C.RELICS do
  C.RELIC_BY_ID[C.RELICS[i].id] = C.RELICS[i]
end

C.COSTS = { card = 12, cardStep = 2 }

-- Pure wave curve: +1 enemy, ~1.12x hp, +0.9 px/s, reward 26 + 5*wave.
-- Tuned against sim/headless_sim.lua so relics become affordable by wave 3-4.
function C.waveSpec(wave)
  local n = math.max(1, math.floor(wave or 1))
  return {
    count = 5 + n,
    hp = math.floor(24 * (1.12 ^ (n - 1)) + 0.5),
    speed = 13 + 0.9 * (n - 1),
    interval = 0.85,
    reward = 26 + 5 * n,
  }
end

return C
