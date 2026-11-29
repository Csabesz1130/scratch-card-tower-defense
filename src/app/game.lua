local C = require("src.core.config")
local Run = require("src.core.run")
local Cards = require("src.core.cards")
local I18N = require("src.app.i18n")
local FX = require("src.app.fx")
local Audio = require("src.app.audio")
local Common = require("src.app.render.common")
local Battle = require("src.app.render.battle")
local CardsView = require("src.app.render.cards")
local HUD = require("src.app.render.hud")

local Game = {
  scene = "title", run = nil, selected = 1, time = 0,
  help = false, dragging = false, toast = "", toastLife = 0,
  finished = {}, paused = false, bestWave = 0, savedBest = false,
  meta = { gold = 0, upgrades = { startgold = 0, wall = 0, discount = 0 }, achievements = {} },
  metaOpen = false,
  difficulty = "normal",
  mode = "standard",
  achievements = {
    { id = "first_blood", name = "First Blood", desc = "Defeat your first enemy." },
    { id = "wave5", name = "Survivor", desc = "Reach wave 5." },
    { id = "wave10", name = "Veteran", desc = "Reach wave 10." },
    { id = "wave20", name = "Conqueror", desc = "Clear all 20 waves." },
    { id = "relic_hoarder", name = "Relic Hoarder", desc = "Own 5 relics at once." },
    { id = "rich", name = "Deep Pockets", desc = "Hold 200 gold." },
    { id = "full_deck", name = "Full Deck", desc = "Buy 3 cards in one wave." },
    { id = "boss_slayer", name = "Boss Slayer", desc = "Defeat a boss." },
    { id = "flawless", name = "Flawless", desc = "Clear a wave with no leaks." },
    { id = "meta_max", name = "Ascended", desc = "Max out a meta upgrade." },
  },
  waveLeaksStart = 0,
}

local titleButtons = {
  start = { 490, 372, 300, 56 },
  help = { 490, 442, 300, 44 },
  meta = { 490, 500, 300, 44 },
  close = { 540, 596, 200, 44 },
}
local overButtons = {
  again = { 490, 516, 300, 52 },
  menu = { 490, 580, 300, 44 },
}

local function relicId(relic)
  if type(relic) == "string" then return relic end
  return relic and relic.id
end

local function relicCount(run, id)
  local n = 0
  for _, relic in ipairs(run.relics or {}) do if relicId(relic) == id then n = n + 1 end end
  return n
end

local function toast(text, seconds)
  Game.toast = text
  Game.toastLife = seconds or 2.2
end

function Game.quit()
  if Game.run and Game.run.wave and Game.run.wave > Game.bestWave then
    Game.bestWave = Game.run.wave
    pcall(love.filesystem.write, "bestwave.txt", tostring(Game.bestWave))
  end
end

function Game.buyMeta(id)
  local def
  for _, d in ipairs(Game.metaDefs) do if d.id == id then def = d break end end
  if not def then return end
  local level = (Game.meta.upgrades[id] or 0)
  if level >= def.max then return end
  local cost = def.costs[level + 1]
  if (Game.meta.gold or 0) < cost then toast(I18N.t("no_gold"), 1.6) return end
  Game.meta.gold = Game.meta.gold - cost
  Game.meta.upgrades[id] = level + 1
  if level + 1 >= def.max then Game.unlock("meta_max") end
  Game.saveMeta()
  toast(def.name .. " Lv" .. (level + 1), 1.8)
  Audio.play("summon", 0.5)
end

function Game.load()
  I18N.set("en")
  FX.init()
  Audio.init(true)
  CardsView.init()
  Audio.playMusic()
  Game.scene = "title"
  Game.time = 0
  Game.bestWave = 0
  Game.metaDefs = {
    { id = "startgold", name = "Starting Gold", desc = "+10 gold per level", max = 3, costs = { 20, 40, 80 } },
    { id = "wall", name = "Reinforced Wall", desc = "+20 max wall HP", max = 3, costs = { 25, 50, 100 } },
    { id = "discount", name = "Bargain Cards", desc = "-1 card price", max = 3, costs = { 30, 60, 120 } },
  }
  local ok, data = pcall(love.filesystem.read, "bestwave.txt")
  if ok and type(data) == "string" then Game.bestWave = tonumber(data) or 0 end
  local ok2, chunk = pcall(love.filesystem.load, "meta.lua")
  if ok2 and chunk then
    local ok3, d = pcall(chunk)
    if ok3 and type(d) == "table" then Game.meta = d end
  end
  Game.meta = Game.meta or { gold = 0, upgrades = {}, achievements = {} }
  Game.meta.upgrades = Game.meta.upgrades or {}
  Game.meta.achievements = Game.meta.achievements or {}
  for _, def in ipairs(Game.metaDefs) do
    Game.meta.upgrades[def.id] = Game.meta.upgrades[def.id] or 0
  end
end

function Game.unlock(id)
  if not Game.meta.achievements then Game.meta.achievements = {} end
  if Game.meta.achievements[id] then return end
  Game.meta.achievements[id] = true
  Game.saveMeta()
  for _, def in ipairs(Game.achievements) do
    if def.id == id then toast("Achievement: " .. def.name, 2.4); Audio.play("summon", 0.7) end
  end
end

function Game.saveMeta()
  local u = Game.meta.upgrades or {}
  local ach = Game.meta.achievements or {}
  local parts = {}
  for id, v in pairs(ach) do if v then parts[#parts + 1] = id .. " = true" end end
  local achStr = "achievements = { " .. table.concat(parts, ", ") .. " }"
  local content = string.format("return { gold = %d, upgrades = { startgold = %d, wall = %d, discount = %d }, %s }",
    Game.meta.gold or 0, u.startgold or 0, u.wall or 0, u.discount or 0, achStr)
  pcall(love.filesystem.write, "meta.lua", content)
end

function Game.newRun()
  local seed = (os.time() * 1000 + math.floor(love.timer.getTime() * 1000)) % 2147483647 + 1
  Game.run = Run.new(seed, Game.meta, Game.difficulty, Game.mode)
  Game.selected = 1
  Game.finished = {}
  Game.dragging = false
  Game.paused = false
  Game.savedBest = false
  CardsView.init()
  CardsView.sync(Game.run)
  Game.scene = "play"
  toast(I18N.t("select_hint"), 3.5)
  Audio.play("wave", 0.5)
end

local function finishCard(index)
  local run = Game.run
  local card = run.cards[index]
  if not card or card.state ~= "active" then return end
  local rect = CardsView.layout(index)
  local result = Run.cashOut(run, index) or {}
  local events = result.events or {}
  local hadReward = false
  for _, event in ipairs(events) do
    hadReward = true
    if event.type == "summon" then
      FX.text(rect[1] + 105, rect[2] + 80, "+ " .. tostring(event.unit), { 0.55, 0.9, 0.7 })
      Audio.play("summon", 0.6)
    elseif event.type == "gold" then
      FX.text(rect[1] + 105, rect[2] + 80, I18N.t("reward", event.amount or 0), Common.palette.gold)
      Audio.play("coin", 0.5)
    elseif event.type == "heal" then
      FX.text(rect[1] + 105, rect[2] + 80, "+" .. tostring(event.amount or 0) .. " HP", Common.palette.good)
      Audio.play("reveal", 0.5)
    elseif event.type == "enrage" then
      FX.text(rect[1] + 105, rect[2] + 80,
        I18N.t("enrage", math.floor((event.amount or 0) * 100)), Common.palette.danger)
      FX.shake(0.3)
      Audio.play("skull", 0.7)
    end
  end
  if not hadReward then
    run.gold = run.gold + 2
    FX.text(rect[1] + 105, rect[2] + 80, I18N.t("no_match"), Common.palette.dim)
  end
  Audio.play("cash", 0.4)
  Game.finished[card] = 0.9
  FX.burst(rect[1] + 105, rect[2] + 120, 18, Common.palette.gold,
    { speed = 180, life = 0.7, size = 3, gravity = 190 })
end

local function checkCardComplete(index)
  local card = Game.run and Game.run.cards[index]
  if not card or card.state ~= "active" then return end
  for i = 1, 9 do
    if not card.revealed[i] then return end
  end
  finishCard(index)
end

local function buyCard()
  local run = Game.run
  local ok = Run.buyCard(run)
  if not ok then
    toast(#run.cards >= 3 and I18N.t("card_limit") or I18N.t("no_gold"), 1.8)
    return
  end
  Game.selected = #run.cards
  CardsView.sync(run)
  if #run.cards >= 3 then Game.unlock("full_deck") end
  Audio.play("coin", 0.45)
  if relicCount(run, "autocoin") > 0 then
    Run.autoScratch(run, #run.cards)
    CardsView.revealVisual(run, #run.cards)
    checkCardComplete(#run.cards)
  end
end

local function buyRelic(id)
  local ok = Run.buyRelic(Game.run, id)
  if not ok then return end
  Audio.play("summon", 0.6)
  toast(I18N.relicName(id), 2)
  if #(Game.run.relics or {}) >= 5 then Game.unlock("relic_hoarder") end
  if id == "monocle" then
    for i = 1, #Game.run.cards do CardsView.peek(Game.run, i) end
  elseif id == "autocoin" then
    for i = 1, #Game.run.cards do
      Run.autoScratch(Game.run, i)
      CardsView.revealVisual(Game.run, i)
      checkCardComplete(i)
    end
  end
end

local function handleCombatEvents(events)
  for _, event in ipairs(events or {}) do
    if event.type == "attack" then
      FX.burst(event.tx or 0, event.ty or 0, 2, { 1, 0.85, 0.5 },
        { speed = 60, life = 0.2, size = 2, gravity = 0 })
    elseif event.type == "kill" then
      Game.unlock("first_blood")
      if event.kind == "boss" then Game.unlock("boss_slayer") end
      FX.burst(event.x or 0, event.y or 0, 14, { 0.85, 0.28, 0.3 },
        { speed = 150, life = 0.6, size = 3, gravity = 120 })
      Audio.play("hit", 0.28, 1, 0.06)
    elseif event.type == "leak" then
      FX.shake(0.4)
      FX.text(640, 120, "-" .. tostring(event.damage or 8) .. " HP", Common.palette.danger)
      Audio.play("wall", 0.6, 1, 0.1)
    elseif event.type == "waveEnd" then
      Audio.play("cash", 0.6)
      toast(I18N.t("wave_clear", Game.run.wave), 2.4)
      if (Game.run.stats.leaks or 0) == (Game.waveLeaksStart or 0) then Game.unlock("flawless") end
      local w = Game.run.stats.waves or 0
      if w >= 5 then Game.unlock("wave5") end
      if w >= 10 then Game.unlock("wave10") end
    end
  end
end

function Game.update(dt)
  Game.time = Game.time + dt
  FX.update(dt)
  Audio.update(dt)
  if Game.toastLife > 0 then Game.toastLife = Game.toastLife - dt end

  if Game.paused then return end

  if Game.scene ~= "play" or not Game.run then return end
  local run = Game.run
  CardsView.sync(run)

  for card, timer in pairs(Game.finished) do
    local remaining = timer - dt
    if remaining <= 0 then
      Game.finished[card] = nil
      Run.scrubCards(run)
      CardsView.sync(run)
      if Game.selected > #run.cards then Game.selected = math.max(1, #run.cards) end
    else
      Game.finished[card] = remaining
    end
  end

  if run.phase == "wave" then
    handleCombatEvents(Run.update(run, dt))
  end
  if run.gold >= 200 then Game.unlock("rich") end
  if Run.isOver(run) then
    Game.scene = "gameover"
    FX.shake(1)
    Audio.play("wall", 0.9)
    if not Game.savedBest and run.wave > Game.bestWave then
      Game.bestWave = run.wave
      pcall(love.filesystem.write, "bestwave.txt", tostring(Game.bestWave))
    end
    if not Game.savedBest then
      Game.meta.gold = (Game.meta.gold or 0) + (run.wave or 0)
      if (run.wave or 0) >= 21 then Game.unlock("wave20") end
      Game.saveMeta()
    end
    Game.savedBest = true
  end
end

function Game.mousepressed(x, y, button)
  if button ~= 1 then return end
  Audio.play("ui", 0.3)

  if Game.scene == "title" then
    if Game.metaOpen then
      if Common.inside(x, y, titleButtons.close) then Game.metaOpen = false return end
      for i, def in ipairs(Game.metaDefs) do
        local rect = { 400, 250 + (i - 1) * 74, 480, 60 }
        if Common.inside(x, y, rect) then Game.buyMeta(def.id) return end
      end
      return
    end
    if Game.help then
      if Common.inside(x, y, titleButtons.close) then Game.help = false end
    elseif Common.inside(x, y, titleButtons.start) then Game.newRun()
    elseif Common.inside(x, y, titleButtons.help) then Game.help = true
    elseif Common.inside(x, y, titleButtons.meta) then Game.metaOpen = true
    elseif Common.inside(x, y, { 360, 560, 120, 36 }) then Game.difficulty = "easy"
    elseif Common.inside(x, y, { 490, 560, 120, 36 }) then Game.difficulty = "normal"
    elseif Common.inside(x, y, { 620, 560, 120, 36 }) then Game.difficulty = "hard"
    elseif Common.inside(x, y, { 490, 606, 300, 36 }) then
      Game.mode = Game.mode == "standard" and "endless" or "standard" end
    return
  end

  if Game.scene == "gameover" then
    if Common.inside(x, y, overButtons.again) then Game.newRun()
    elseif Common.inside(x, y, overButtons.menu) then Game.scene = "title" end
    return
  end

  local run = Game.run
  if Common.inside(x, y, HUD.buttons.buy) then buyCard() return end
  if Common.inside(x, y, HUD.buttons.wave) and run.phase == "prep" then
    Run.startWave(run)
    Game.waveLeaksStart = run.stats.leaks or 0
    if run.wave % 5 == 0 then Audio.play("boss", 0.8) else Audio.play("wave", 0.7) end
    toast(I18N.t("wave_running"), 1.5)
    return
  end
  if Common.inside(x, y, HUD.buttons.lang) then I18N.cycle() return end

  local action, index = CardsView.actionAt(x, y)
  if action == "cash" and index then finishCard(index) return end
  if action == "discard" and index then
    local card = run.cards[index]
    if card and card.state == "active" then
      card.state = "done"
      Game.finished[card] = 0.35
      Audio.play("ui", 0.4)
    end
    return
  end

  for slot = 1, 3 do
    local rect = { 32, 470 + (slot - 1) * 64, 216, 54 }
    if slot <= #(run.shop or {}) and Common.inside(x, y, rect) then
      buyRelic(relicId(run.shop[slot]))
      return
    end
  end
  if Common.inside(x, y, { 32, 658, 216, 24 }) then
    if Run.rerollShop(run, 15) then
      toast("Shop rerolled", 1.5)
      Audio.play("ui", 0.4)
    else
      toast(I18N.t("no_gold"), 1.5)
    end
    return
  end

  local cardIndex = CardsView.cardAt(x, y)
  if cardIndex then
    Game.selected = cardIndex
    Game.dragging = true
    CardsView.scratchAt(Game.run, x, y, 1, relicCount(run, "gilded"))
    checkCardComplete(cardIndex)
  end
end

function Game.mousemoved(x, y, dx, dy)
  if Game.scene ~= "play" or not Game.dragging then return end
  local index, revealed = CardsView.scratchAt(Game.run, x, y, 1, relicCount(Game.run, "gilded"))
  if #revealed > 0 then checkCardComplete(index) end
end

function Game.mousereleased()
  Game.dragging = false
end

function Game.keypressed(key)
  if key == "p" and Game.scene == "play" then Game.paused = not Game.paused; return end
  if key == "f11" then
    local fs = love.window.getFullscreen()
    love.window.setFullscreen(not fs)
    return
  end
  if key == "f12" then
    love.graphics.captureScreenshot("screenshot.png")
    toast("Screenshot saved", 1.4)
    return
  end
  if key == "m" then
    local muted = Audio.toggleMute()
    toast(muted and "Muted" or "Unmuted", 1.2)
  end
  if key == "escape" and Game.scene ~= "title" then Game.scene = "title" return end
  if Game.scene == "title" and (key == "return" or key == "space") then Game.newRun() return end
  if Game.scene == "gameover" and (key == "r" or key == "return") then Game.newRun() return end
  if Game.scene ~= "play" then return end
  if key == "b" then buyCard()
  elseif key == "space" and Game.run.phase == "prep" then
    Run.startWave(Game.run)
    Game.waveLeaksStart = Game.run.stats.leaks or 0
    if Game.run.wave % 5 == 0 then Audio.play("boss", 0.8) else Audio.play("wave", 0.7) end
  elseif key == "c" then finishCard(Game.selected)
  elseif key == "1" or key == "2" or key == "3" then Game.selected = tonumber(key)
  end
end

local function drawShop(run)
  Common.panel(20, 424, 236, 264, { 0.10, 0.11, 0.16 })
  Common.text(I18N.t("relics") .. " SHOP", 32, 436, 16, Common.palette.gold)
  for slot, offer in ipairs(run.shop or {}) do
    if slot > 3 then break end
    local id = relicId(offer)
    local price = type(offer) == "table" and (offer.price or offer.cost) or nil
    local rect = { 32, 470 + (slot - 1) * 64, 216, 54 }
    local affordable = price == nil or run.gold >= price
    Common.button(rect, I18N.relicName(id) .. (price and ("  " .. price .. "g") or ""), {
      disabled = not affordable, size = 14, accent = { 0.22, 0.18, 0.32 },
    })
    Common.text(I18N.relicDesc(id), 36, rect[2] + 32, 10, Common.palette.dim, nil, 208)
  end
  if #(run.shop or {}) == 0 then
    Common.text(I18N.t("sold_out"), 32, 500, 14, Common.palette.dim, "center", 212)
  end
  Common.button({ 32, 658, 216, 24 }, "REROLL 15g", {
    disabled = run.gold < 15, size = 13, accent = { 0.20, 0.18, 0.28 } })
end

local function drawTitle()
  love.graphics.setColor(Common.palette.bg)
  love.graphics.rectangle("fill", 0, 0, C.W, C.H)
  for i = 0, 30 do
    local shade = 0.10 + (i % 5) * 0.015
    love.graphics.setColor(shade, shade + 0.01, shade + 0.05, 0.35)
    love.graphics.line(i * 60 - 200 + math.sin(Game.time + i) * 12, 0, i * 60 + 260, C.H)
  end
  Common.text(I18N.t("title"), 0, 150, 96, Common.palette.gold, "center", C.W)
  Common.text(I18N.t("subtitle"), 0, 268, 24, Common.palette.text, "center", C.W)
  Common.button(titleButtons.start, I18N.t("start"), { accent = { 0.28, 0.38, 0.24 }, size = 22 })
  Common.button(titleButtons.meta, "META SHOP  " .. (Game.meta.gold or 0) .. "g", { size = 18,
    accent = { 0.30, 0.22, 0.12 } })
  Common.button(titleButtons.help, I18N.t("how_to_play"), { size = 18 })
  Common.text("DIFFICULTY", 0, 532, 14, Common.palette.dim, "center", C.W)
  for i, name in ipairs({ "easy", "normal", "hard" }) do
    local rect = { 360 + (i - 1) * 130, 560, 120, 36 }
    Common.button(rect, name:upper(), {
      accent = Game.difficulty == name and { 0.34, 0.42, 0.24 } or { 0.16, 0.16, 0.22 },
      size = 14,
    })
  end
  Common.button({ 490, 606, 300, 36 }, "MODE: " .. Game.mode:upper(), {
    accent = Game.mode == "endless" and { 0.34, 0.24, 0.34 } or { 0.16, 0.16, 0.22 }, size = 14 })
  Common.text("LÖVE + Lua  |  v0.1  |  100% procedural art & audio", 0, 660, 13,
    Common.palette.dim, "center", C.W)
  if Game.bestWave > 0 then
    Common.text("BEST WAVE " .. Game.bestWave, 0, 626, 16, Common.palette.gold, "center", C.W)
  end
  if Game.metaOpen then
    love.graphics.setColor(0, 0, 0, 0.84)
    love.graphics.rectangle("fill", 0, 0, C.W, C.H)
    Common.panel(300, 150, 680, 460, { 0.11, 0.11, 0.17 })
    Common.text("META PROGRESSION", 330, 180, 30, Common.palette.gold)
    Common.text("Meta gold: " .. (Game.meta.gold or 0), 330, 216, 18, Common.palette.text)
    for i, def in ipairs(Game.metaDefs) do
      local level = Game.meta.upgrades[def.id] or 0
      local cost = level < def.max and def.costs[level + 1] or nil
      local rect = { 400, 250 + (i - 1) * 74, 480, 60 }
      Common.panel(rect[1], rect[2], rect[3], rect[4], { 0.16, 0.16, 0.22 })
      Common.text(def.name .. "  Lv" .. level .. "/" .. def.max, rect[1] + 12, rect[2] + 8, 18, Common.palette.gold)
      Common.text(def.desc, rect[1] + 12, rect[2] + 34, 13, Common.palette.dim)
      Common.text(cost and (cost .. "g") or "MAX", rect[1] + rect[3] - 74, rect[2] + 20, 16,
        cost and (Game.meta.gold >= cost and Common.palette.text or Common.palette.danger) or Common.palette.good)
    end
    Common.text("ACHIEVEMENTS", 330, 470, 18, Common.palette.gold)
    local ax = 330
    local ay = 500
    for i, def in ipairs(Game.achievements) do
      local unlocked = Game.meta.achievements and Game.meta.achievements[def.id]
      Common.text((unlocked and "[x] " or "[ ] ") .. def.name, ax, ay + (i - 1) * 18, 12,
        unlocked and Common.palette.good or Common.palette.dim)
      if i == 5 then ax = 650; ay = 482 end
    end
    Common.button(titleButtons.close, I18N.t("close"), { size = 16 })
  elseif Game.help then
    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", 0, 0, C.W, C.H)
    Common.panel(330, 110, 620, 540, { 0.11, 0.11, 0.17 })
    Common.text(I18N.t("how_to_play"), 360, 140, 30, Common.palette.gold)
    for i = 1, 7 do
      Common.text(I18N.t("help_" .. i), 360, 200 + (i - 1) * 42, 17, Common.palette.text)
    end
    Common.button(titleButtons.close, I18N.t("close"), { size = 16 })
  end
end

local function drawGameover()
  love.graphics.setColor(0, 0, 0, 0.72)
  love.graphics.rectangle("fill", 0, 0, C.W, C.H)
  Common.panel(400, 330, 480, 300, { 0.13, 0.10, 0.14 })
  Common.text(I18N.t("game_over"), 420, 360, 34, Common.palette.danger, "center", 440)
  Common.text(I18N.t("reached_wave", Game.run and Game.run.wave or 1), 420, 408, 19,
    Common.palette.text, "center", 440)
  if Game.bestWave > 0 then
    Common.text("BEST WAVE " .. Game.bestWave, 420, 436, 16, Common.palette.gold, "center", 440)
  end
  if Game.run and Game.run.stats then
    local s = Game.run.stats
    Common.text("Kills " .. (s.kills or 0) .. "   Leaks " .. (s.leaks or 0) ..
      "   Gold " .. (s.goldEarned or 0), 420, 466, 14, Common.palette.dim, "center", 440)
  end
  Common.button(overButtons.again, I18N.t("play_again"), { accent = { 0.28, 0.38, 0.24 }, size = 19 })
  Common.button(overButtons.menu, I18N.t("menu"), { size = 16 })
end

function Game.draw()
  if Game.scene == "title" then
    drawTitle()
    FX.drawTop()
    return
  end

  local run = Game.run
  love.graphics.push()
  local ox, oy = FX.offset()
  love.graphics.translate(ox, oy)
  Battle.draw(run, Game.time)
  CardsView.draw(run, Game.selected, Game.time)
  drawShop(run)
  love.graphics.pop()

  HUD.draw(run, Run.cardPrice(run), Game.time)
  FX.draw()
  FX.drawTop()

  if Game.paused then
    love.graphics.setColor(0, 0, 0, 0.58)
    love.graphics.rectangle("fill", 0, 0, C.W, C.H)
    Common.text("PAUSED", 0, C.H / 2 - 34, 54, Common.palette.gold, "center", C.W)
    Common.text("Press P to resume", 0, C.H / 2 + 26, 18, Common.palette.dim, "center", C.W)
  end

  if Game.toastLife > 0 then
    local alpha = math.min(1, Game.toastLife / 0.4)
    love.graphics.setColor(0.06, 0.06, 0.09, 0.9 * alpha)
    love.graphics.rectangle("fill", 440, 62, 400, 34, 8, 8)
    Common.text(Game.toast, 440, 70, 16, { Common.palette.text[1], Common.palette.text[2],
      Common.palette.text[3], alpha }, "center", 400)
  end

  if Game.scene == "gameover" then drawGameover() end
end

return Game
