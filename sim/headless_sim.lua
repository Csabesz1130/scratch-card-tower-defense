#!/usr/bin/env lua
-- Foilbound headless balance simulator
-- Usage: lua sim/headless_sim.lua [runs] [seed]
-- Runs without LÖVE. Writes balance_report.csv to repo root.

local unpack_fn = table.unpack or unpack

local function script_dir()
  local src = arg and arg[0] or ""
  local dir = src:match("^(.*[\\/])")
  if dir and dir ~= "" then return dir end
  return "./"
end

local DIR = script_dir()
local ROOT = DIR .. ".." .. package.config:sub(1, 1)
package.path = table.concat({
  ROOT .. "?.lua",
  ROOT .. "?/init.lua",
  ROOT .. "src/?.lua",
  ROOT .. "src/?/init.lua",
  DIR .. "?.lua",
  package.path,
}, ";")

local ok_run, Run = pcall(require, "core.run")
if not ok_run then
  io.stderr:write("Failed to require core.run: " .. tostring(Run) .. "\n")
  io.stderr:write("Ensure src/core modules exist and package.path includes repo root.\n")
  os.exit(1)
end

local ok_cfg, Config = pcall(require, "core.config")
if not ok_cfg then Config = nil end

local runs = tonumber(arg and arg[1]) or 1000
local base_seed = tonumber(arg and arg[2]) or 1
if runs < 1 then runs = 1 end

local function csv_escape(v)
  local s = tostring(v == nil and "" or v)
  if s:find('[",\n\r]') then
    s = '"' .. s:gsub('"', '""') .. '"'
  end
  return s
end

local function relic_ids(run)
  local ids = {}
  if type(run.relics) == "table" then
    for k, v in pairs(run.relics) do
      if type(k) == "string" and v then
        ids[#ids + 1] = k
      elseif type(v) == "string" then
        ids[#ids + 1] = v
      elseif type(v) == "table" and type(v.id) == "string" then
        ids[#ids + 1] = v.id
      end
    end
  end
  table.sort(ids)
  return table.concat(ids, "|")
end

local function buy_affordable_relics(run, reserve)
  reserve = reserve or 0
  local guard = 0
  while guard < 20 do
    guard = guard + 1
    local bought = false
    local shop = run.shop or {}
    for i = 1, #shop do
      local offer = shop[i]
      local id = type(offer) == "table" and offer.id or offer
      local price = type(offer) == "table" and tonumber(offer.price) or nil
      if not price and Config and Config.RELIC_BY_ID and Config.RELIC_BY_ID[id] then
        price = Config.RELIC_BY_ID[id].price
      end
      if id and price and run.gold - price >= reserve then
        if Run.buyRelic(run, id) then
          bought = true
          break
        end
      end
    end
    if not bought then break end
  end
end

local function play_card(run, idx)
  if Run.autoScratch then
    Run.autoScratch(run, idx)
  else
    -- Fallback: attempt to reveal via Cards.brush if available.
    local ok_cards, Cards = pcall(require, "core.cards")
    local card = run.cards and run.cards[idx]
    if ok_cards and card then
      for y = 1, 3 do
        for x = 1, 3 do
          local nx = (x - 0.5) / 3
          local ny = (y - 0.5) / 3
          Cards.brush(card, nx, ny, 0.2, 1)
        end
      end
    end
  end
  local result = Run.cashOut(run, idx) or {}
  -- The live game grants a 2-gold consolation for an empty card; model it here.
  if #(result.events or {}) == 0 then run.gold = run.gold + 2 end
  if Run.scrubCards then Run.scrubCards(run) end
end

local function prep_phase(run)
  -- Heroes come from cards, so secure at least two cards before shopping relics.
  local guard = 0
  while #(run.cards or {}) < 2 and run.gold >= Run.cardPrice(run) and guard < 20 do
    guard = guard + 1
    if not Run.buyCard(run) then break end
    play_card(run, #run.cards)
  end
  -- Two cards are secured; spend the rest on odds-rigging relics.
  buy_affordable_relics(run)
  guard = 0
  while run.gold >= Run.cardPrice(run) and #(run.cards or {}) < 3 and guard < 20 do
    guard = guard + 1
    if not Run.buyCard(run) then break end
    play_card(run, #run.cards)
  end
  -- Resolve any leftover active cards conservatively.
  local i = #(run.cards or {})
  while i >= 1 do
    local card = run.cards[i]
    if card and card.state == "active" then
      play_card(run, i)
    end
    i = i - 1
  end
  if Run.scrubCards then Run.scrubCards(run) end
end

local function simulate_one(seed)
  local run = Run.new(seed)
  local max_steps = 200000
  local steps = 0

  while not Run.isOver(run) and (run.wave or 1) <= 20 and steps < max_steps do
    steps = steps + 1
    if run.phase == "prep" then
      prep_phase(run)
      if Run.isOver(run) then break end
      if (run.wave or 1) > 20 then break end
      local started = Run.startWave(run)
      if not started then
        -- If wave cannot start, avoid hard lock.
        Run.update(run, 0.05)
        if run.phase == "prep" then break end
      end
    elseif run.phase == "wave" then
      local before_wave = run.wave
      local before_phase = run.phase
      Run.update(run, 0.05)
      if Run.isOver(run) then break end
      -- Run.update should transition back to prep on wave end.
      if run.phase == "wave" and before_wave == run.wave and before_phase == run.phase then
        -- Safety for unexpected stalls; combat may be over.
        if run.combat and run.combat.waveActive == false then
          break
        end
      end
    else
      -- gameover or unknown phase
      Run.update(run, 0.05)
      if run.phase ~= "prep" and run.phase ~= "wave" then break end
    end
  end

  local result = "loss"
  if not Run.isOver(run) and (run.wave or 1) > 20 then
    result = "win"
  elseif Run.isOver(run) then
    result = "loss"
  else
    result = "stopped"
  end

  local wave_reached = tonumber(run.wave) or 0
  if result == "win" then wave_reached = 20 end

  local stats = run.stats or {}
  local combat = run.combat or {}
  local gold_earned = tonumber(stats.goldEarned) or tonumber(combat.goldEarned) or 0
  local kills = tonumber(stats.kills) or tonumber(combat.kills) or 0
  local leaks = tonumber(stats.leaks) or tonumber(combat.leaks) or 0

  return {
    seed = seed,
    wave_reached = wave_reached,
    gold_earned = gold_earned,
    kills = kills,
    leaks = leaks,
    relics = relic_ids(run),
    result = result,
  }
end

local out_path = ROOT .. "balance_report.csv"
local f, err = io.open(out_path, "w")
if not f then
  io.stderr:write("Could not write " .. out_path .. ": " .. tostring(err) .. "\n")
  os.exit(1)
end

f:write("run,seed,wave_reached,gold_earned,kills,leaks,relics,result\n")

local total_wave = 0
local wins = 0
local relic_counts = {}

for i = 1, runs do
  local seed = base_seed + i - 1
  local r = simulate_one(seed)
  total_wave = total_wave + r.wave_reached
  if r.result == "win" then wins = wins + 1 end
  if r.relics ~= "" then
    for id in r.relics:gmatch("[^|]+") do
      relic_counts[id] = (relic_counts[id] or 0) + 1
    end
  end
  f:write(table.concat({
    csv_escape(i),
    csv_escape(r.seed),
    csv_escape(r.wave_reached),
    csv_escape(r.gold_earned),
    csv_escape(r.kills),
    csv_escape(r.leaks),
    csv_escape(r.relics),
    csv_escape(r.result),
  }, ",") .. "\n")
end

f:close()

local avg_wave = total_wave / runs
local win_rate = (wins / runs) * 100

local relic_list = {}
for id, count in pairs(relic_counts) do
  relic_list[#relic_list + 1] = { id = id, count = count }
end
table.sort(relic_list, function(a, b)
  if a.count == b.count then return a.id < b.id end
  return a.count > b.count
end)

print(string.format("Foilbound headless sim: %d runs, base seed %d", runs, base_seed))
print(string.format("Win rate: %.2f%% (%d/%d)", win_rate, wins, runs))
print(string.format("Average wave reached: %.2f", avg_wave))
print("Top relics:")
if #relic_list == 0 then
  print("  (none)")
else
  for i = 1, math.min(5, #relic_list) do
    local r = relic_list[i]
    print(string.format("  %d. %s - %d runs", i, r.id, r.count))
  end
end
print("Wrote " .. out_path)
