local C = require("src.core.config")
local Common = require("src.app.render.common")
local I18N = require("src.app.i18n")

local HUD = {}

local glyphs = {
  monocle = "O", magnet = "U", autocoin = "A",
  gilded = "G", horseshoe = "H", warmth = "W",
  spikes = "#", bounty = "$", fortify = "[]",
}

HUD.buttons = {
  buy = { 1024, 10, 116, 36 },
  wave = { 1148, 10, 116, 36 },
  lang = { 24, 676, 70, 26 },
}

local function relicId(relic)
  if type(relic) == "string" then return relic end
  return relic.id
end

local function drawRelics(run)
  local x = 838
  Common.text(I18N.t("relics"), x, 20, 12, Common.palette.dim)
  x = x + 54
  local counts = {}
  for _, relic in ipairs(run.relics or {}) do
    local id = relicId(relic)
    if id then counts[id] = (counts[id] or 0) + 1 end
  end
  local mx, my = love.mouse.getPosition()
  local tooltip = nil
  local index = 0
  for id, count in pairs(counts) do
    if index >= 6 then break end
    local cx = x + index * 32
    love.graphics.setColor(0.20, 0.18, 0.27)
    love.graphics.circle("fill", cx + 11, 28, 13)
    love.graphics.setColor(Common.palette.gold)
    love.graphics.circle("line", cx + 11, 28, 13)
    Common.text(glyphs[id] or "?", cx, 18, 15, Common.palette.gold, "center", 22)
    if count > 1 then Common.text("x" .. count, cx + 16, 34, 10, Common.palette.text) end
    if mx >= cx - 2 and mx <= cx + 24 and my >= 12 and my <= 44 then
      tooltip = { id = id, x = x - 60 }
    end
    index = index + 1
  end
  if tooltip then
    Common.panel(tooltip.x, 48, 300, 52, { 0.10, 0.10, 0.15, 0.96 })
    Common.text(I18N.relicName(tooltip.id), tooltip.x + 10, 54, 15, Common.palette.gold)
    Common.text(I18N.relicDesc(tooltip.id), tooltip.x + 10, 74, 12, Common.palette.text, nil, 280)
  end
end

function HUD.draw(run, price, time)
  love.graphics.setColor(0.085, 0.09, 0.13)
  love.graphics.rectangle("fill", 0, 0, C.W, 54)
  love.graphics.setColor(Common.palette.border)
  love.graphics.line(0, 54, C.W, 54)

  Common.text(I18N.t("title"), 20, 8, 27, Common.palette.gold)
  Common.text(I18N.t("subtitle"), 21, 37, 11, Common.palette.dim)

  Common.text(I18N.t("gold"), 244, 9, 12, Common.palette.dim)
  Common.text(tostring(run.gold), 244, 24, 22, Common.palette.gold)
  Common.text(I18N.t("wave"), 344, 9, 12, Common.palette.dim)
  Common.text(tostring(run.wave), 344, 24, 22, Common.palette.text)
  if (run.combat.enrage or 0) > 0 then
    Common.text(I18N.t("rage") .. " +" .. math.floor(run.combat.enrage * 100) .. "%",
      444, 24, 16, Common.palette.danger)
  end

  Common.text(I18N.t("wall"), 578, 9, 12, Common.palette.dim)
  Common.bar(578, 30, 220, 10, (run.combat.wallHP or 0) / (run.combat.maxWallHP or 100),
    run.combat.wallHP / run.combat.maxWallHP < 0.35 and Common.palette.danger or Common.palette.good)
  Common.text(math.max(0, math.ceil(run.combat.wallHP or 0)) .. " / " .. (run.combat.maxWallHP or 100),
    802, 27, 12, Common.palette.text)

  drawRelics(run)

  Common.button(HUD.buttons.buy, I18N.t("buy_card") .. " " .. price .. "g", {
    disabled = run.phase == "gameover" or run.gold < price or #run.cards >= 3,
    accent = { 0.34, 0.26, 0.12 }, size = 15, hint = I18N.t("buy_hint"),
  })
  Common.button(HUD.buttons.wave,
    run.phase == "wave" and I18N.t("wave_running") or I18N.t("start_wave"), {
    disabled = run.phase == "wave" or run.phase == "gameover",
    accent = { 0.14, 0.32, 0.24 }, size = 15, hint = I18N.t("start_hint"),
  })
  Common.button(HUD.buttons.lang, I18N.code:upper(), { size = 13 })
end

return HUD
