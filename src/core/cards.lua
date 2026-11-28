-- Scratch-card logic. Cards are plain tables; all randomness comes from RNG.
local okLoad, C = pcall(require, "core.config")
if not okLoad then C = require("src.core.config") end

local Cards = {}

local LINES = {
  { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 },
  { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 },
  { 1, 5, 9 }, { 3, 5, 7 },
}

-- Relics may be an id array, an id->bool map, or an id->stacks map.
function Cards.countRelic(relics, id)
  if type(relics) ~= "table" then return 0 end
  local n = 0
  for k, v in pairs(relics) do
    if k == id then
      if type(v) == "number" then n = n + v elseif v then n = n + 1 end
    elseif v == id then
      n = n + 1
    elseif type(v) == "table" and v.id == id then
      n = n + 1
    end
  end
  return n
end

local function centre(i)
  local col = ((i - 1) % 3) + 1
  local row = math.floor((i - 1) / 3) + 1
  return (col - 0.5) / 3, (row - 0.5) / 3
end

function Cards.new(rng, opts)
  opts = opts or {}
  local weights = {}
  -- Horseshoe favours unit symbols and makes skulls rarer.
  local factor = 1 + 0.3 * math.min(4, Cards.countRelic(opts.relics, "horseshoe"))
  for i = 1, #C.SYMBOLS do
    local s = C.SYMBOLS[i]
    local w = s.weight
    if s.kind == "unit" then w = w * factor end
    if s.id == "skull" then w = w / factor end
    weights[s.id] = w
  end

  local grid = {}
  for i = 1, 9 do grid[i] = rng:weighted(weights) or "coin" end

  local foil, revealed = {}, {}
  for i = 1, 9 do foil[i], revealed[i] = 1, false end
  return {
    grid = grid,
    foil = foil,
    revealed = revealed,
    state = "active",
    scratches = 0, -- number of brush strokes (UI may render its own marks)
    matched = {},
  }
end

function Cards.brush(card, nx, ny, radius, strength)
  local found = {}
  if type(card) ~= "table" or card.state ~= "active" then return found end
  local reach = (radius or 0.16) + 0.12
  local power = strength or 0.5
  for i = 1, 9 do
    if not card.revealed[i] then
      local cx, cy = centre(i)
      local dx, dy = nx - cx, ny - cy
      if dx * dx + dy * dy <= reach * reach then
        card.foil[i] = math.max(0, card.foil[i] - power)
        if card.foil[i] <= 0 then
          card.revealed[i] = true
          found[#found + 1] = i
        end
      end
    end
  end
  card.scratches = card.scratches + 1
  return found
end

function Cards.reveal(card, i)
  if type(card) ~= "table" or type(i) ~= "number" then return false end
  i = math.floor(i)
  if i < 1 or i > 9 or card.revealed[i] then return false end
  card.revealed[i] = true
  card.foil[i] = 0
  return true
end

function Cards.lines()
  local copy = {}
  for i = 1, #LINES do
    copy[i] = { LINES[i][1], LINES[i][2], LINES[i][3] }
  end
  return copy
end

-- Resolves revealed cells only. rng is accepted for API symmetry; payouts are
-- fixed so results stay reproducible for a given card/relic set.
function Cards.resolve(card, relics, rng)
  local result = { events = {}, matchedCells = {}, skullCount = 0, heat = 0 }
  if type(card) ~= "table" or card.state ~= "active" then return result end

  local counts, cellsById = {}, {}
  for i = 1, 9 do
    if card.revealed[i] then
      local id = card.grid[i]
      counts[id] = (counts[id] or 0) + 1
      cellsById[id] = cellsById[id] or {}
      cellsById[id][#cellsById[id] + 1] = i
      if id == "skull" then result.skullCount = result.skullCount + 1 end
    end
  end

  for s = 1, #C.SYMBOLS do
    local sym = C.SYMBOLS[s]
    local n = counts[sym.id] or 0
    if n >= 3 then
      for j = 1, #cellsById[sym.id] do
        result.matchedCells[#result.matchedCells + 1] = cellsById[sym.id][j]
      end
      if sym.kind == "unit" then
        result.events[#result.events + 1] =
          { type = "summon", unit = C.UNIT_NAMES[sym.id], level = 1 }
      elseif sym.kind == "gold" then
        result.events[#result.events + 1] = { type = "gold", amount = 10 * n }
      elseif sym.kind == "heal" then
        result.events[#result.events + 1] = { type = "heal", amount = 8 * n }
      end
    end
  end

  -- Magnet converts only the first 2*stacks skulls; the rest still enrage.
  local limit = 2 * Cards.countRelic(relics, "magnet")
  local converted = 0
  for i = 1, 9 do
    if card.revealed[i] and card.grid[i] == "skull" then
      if converted < limit then
        result.events[#result.events + 1] =
          { type = "summon", unit = "necromancer", level = 1 }
        converted = converted + 1
      else
        result.events[#result.events + 1] = { type = "enrage", amount = 0.18 }
        result.heat = result.heat + 0.18
      end
    end
  end

  card.state = "done" -- a card can never be resolved twice
  return result
end

function Cards.peek(card, rng)
  local found = {}
  local corners = { 1, 3, 7, 9 }
  for i = 1, #corners do
    if Cards.reveal(card, corners[i]) then found[#found + 1] = corners[i] end
  end
  return found
end

return Cards
