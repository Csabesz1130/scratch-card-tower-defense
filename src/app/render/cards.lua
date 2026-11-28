local C = require("src.core.config")
local Cards = require("src.core.cards")
local Common = require("src.app.render.common")
local FX = require("src.app.fx")
local I18N = require("src.app.i18n")
local Audio = require("src.app.audio")

local CardsView = {}

local CARD_W, CARD_H = 210, 264
local GRID_X, GRID_Y, CELL, GAP = 18, 48, 54, 6
local views = {}
local foilShader

local hasRelic

local function cellRect(cardX, cardY, i)
  local col = (i - 1) % 3
  local row = math.floor((i - 1) / 3)
  return { cardX + GRID_X + col * (CELL + GAP), cardY + GRID_Y + row * (CELL + GAP), CELL, CELL }
end

function CardsView.init()
  views = {}
  if not foilShader then
    local ok, shader = pcall(love.graphics.newShader, [[
      extern number time;
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        vec4 c = Texel(tex, tc);
        float shine = 0.5 + 0.5 * sin(tc.x * 14.0 + tc.y * 7.0 + time * 2.7);
        return vec4(c.rgb * (0.82 + 0.32 * shine), c.a);
      }
    ]])
    if ok then foilShader = shader end
  end
end

function CardsView.layout(i)
  return { 280 + (i - 1) * 255, 424, CARD_W, CARD_H }
end

function CardsView.gridRect(i)
  local r = CardsView.layout(i)
  return { r[1] + GRID_X, r[2] + GRID_Y, CELL * 3 + GAP * 2, CELL * 3 + GAP * 2 }
end

function CardsView.buttons(i)
  local r = CardsView.layout(i)
  return {
    cash = { r[1] + 10, r[2] + 230, 120, 26 },
    discard = { r[1] + 136, r[2] + 230, 64, 26 },
  }
end

function CardsView.cardAt(x, y)
  for i = 1, 3 do
    if Common.inside(x, y, CardsView.layout(i)) then return i end
  end
  return nil
end

function CardsView.actionAt(x, y)
  for i = 1, 3 do
    local b = CardsView.buttons(i)
    if Common.inside(x, y, b.cash) then return "cash", i end
    if Common.inside(x, y, b.discard) then return "discard", i end
  end
  return nil
end

local function makeMask()
  local canvas = love.graphics.newCanvas(CELL * 3 + GAP * 2, CELL * 3 + GAP * 2)
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setColor(0.62, 0.65, 0.72, 1)
  love.graphics.rectangle("fill", 0, 0, canvas:getWidth(), canvas:getHeight(), 6, 6)
  for i = 0, 40 do
    local shade = 0.45 + (i % 4) * 0.07
    love.graphics.setColor(shade, shade + 0.03, shade + 0.08, 0.7)
    love.graphics.line(i * 6 - 20, 0, i * 6 + 40, canvas:getHeight())
  end
  love.graphics.setColor(0.95, 0.96, 1, 0.65)
  love.graphics.setFont(Common.font(15))
  love.graphics.printf("SCRATCH", 0, 76, canvas:getWidth(), "center")
  love.graphics.setCanvas()
  return canvas
end

local function viewFor(run, i)
  local card = run.cards[i]
  if not card then return nil end
  for _, view in ipairs(views) do
    if view.card == card then return view end
  end
  local view = { card = card, mask = makeMask(), glow = 0 }
  views[#views + 1] = view
  if hasRelic(run, "monocle") then CardsView.peek(run, i) end
  return view
end

hasRelic = function(run, id)
  for _, relic in ipairs(run.relics or {}) do
    if relic.id == id or relic == id then return true end
  end
  return false
end

function CardsView.sync(run)
  local live = {}
  for _, card in ipairs(run.cards or {}) do live[card] = true end
  for i = #views, 1, -1 do
    if not live[views[i].card] then table.remove(views, i) end
  end
  for i = 1, #run.cards do viewFor(run, i) end
end

local function eraseCircle(view, x, y, radius, alpha)
  love.graphics.setCanvas(view.mask)
  love.graphics.setBlendMode("destroy")
  love.graphics.setColor(0, 0, 0, alpha or 0.6)
  love.graphics.circle("fill", x, y, radius)
  love.graphics.setBlendMode("alpha")
  love.graphics.setCanvas()
end

local function eraseCell(view, i)
  local col = (i - 1) % 3
  local row = math.floor((i - 1) / 3)
  eraseCircle(view, col * (CELL + GAP) + CELL / 2, row * (CELL + GAP) + CELL / 2,
    CELL * 0.78, 1)
end

function CardsView.revealVisual(run, i)
  local card, view = run.cards[i], viewFor(run, i)
  if not card or not view then return end
  for cell = 1, 9 do
    if card.revealed[cell] then eraseCell(view, cell) end
  end
end

function CardsView.peek(run, i)
  local card = run.cards[i]
  if not card then return end
  for _, idx in ipairs(Cards.peek(card) or {}) do
    CardsView.revealVisual(run, i)
  end
end

function CardsView.scratchAt(run, x, y, strength, brushScale)
  local i = CardsView.cardAt(x, y)
  local card = run.cards[i]
  if not card or card.state ~= "active" then return i, {} end
  local grid = CardsView.gridRect(i)
  if not Common.inside(x, y, grid) then return i, {} end
  local view = viewFor(run, i)
  local nx = (x - grid[1]) / grid[3]
  local ny = (y - grid[2]) / grid[4]
  local radius = (0.13 + 0.045 * (brushScale or 0)) * (strength or 1)
  local revealed = Cards.brush(card, nx, ny, 0.16 + 0.05 * (brushScale or 0), 0.55)
  eraseCircle(view, x - grid[1], y - grid[2], 16 + 6 * (brushScale or 0), 0.55)
  FX.burst(x, y, 3, { 0.82, 0.85, 0.92 }, { speed = 85, life = 0.36, size = 3, gravity = 240 })
  Audio.scratch()
  if #revealed > 0 then
    for _, idx in ipairs(revealed) do
      eraseCell(view, idx)
      local r = cellRect(CardsView.layout(i)[1], CardsView.layout(i)[2], idx)
      local symbol = C.SYMBOL_BY_ID[card.grid[idx]]
      FX.burst(r[1] + CELL / 2, r[2] + CELL / 2, 10, symbol and symbol.color or { 1, 1, 1 },
        { speed = 130, life = 0.55, size = 3.5, gravity = 80 })
      FX.text(r[1] + CELL / 2, r[2] - 6, I18N.symbol(card.grid[idx]), symbol and symbol.color or { 1, 1, 1 })
      Audio.play("reveal", 0.32, 0.9 + idx * 0.02)
    end
    view.glow = 0.45
  end
  return i, revealed
end

local function drawSymbol(id, cx, cy, size)
  local symbol = C.SYMBOL_BY_ID[id] or { color = { 1, 1, 1 } }
  love.graphics.setColor(symbol.color[1], symbol.color[2], symbol.color[3])
  love.graphics.setLineWidth(3)
  if id == "sword" then
    love.graphics.line(cx - size * 0.35, cy + size * 0.4, cx + size * 0.35, cy - size * 0.4)
    love.graphics.line(cx - size * 0.32, cy + size * 0.05, cx + size * 0.05, cy + size * 0.4)
  elseif id == "bow" then
    love.graphics.arc("line", cx - size * 0.1, cy, size * 0.48, -1.2, 1.2)
    love.graphics.line(cx + size * 0.23, cy - size * 0.45, cx + size * 0.23, cy + size * 0.45)
    love.graphics.line(cx + size * 0.23, cy, cx - size * 0.42, cy)
  elseif id == "staff" then
    love.graphics.line(cx, cy + size * 0.45, cx, cy - size * 0.2)
    love.graphics.circle("line", cx, cy - size * 0.32, size * 0.2)
  elseif id == "shield" then
    love.graphics.polygon("line", cx, cy - size * 0.42, cx + size * 0.36, cy - size * 0.2,
      cx + size * 0.28, cy + size * 0.36, cx, cy + size * 0.5, cx - size * 0.28, cy + size * 0.36,
      cx - size * 0.36, cy - size * 0.2)
  elseif id == "coin" then
    love.graphics.circle("line", cx, cy, size * 0.4)
    love.graphics.circle("fill", cx, cy, size * 0.14)
  elseif id == "heart" then
    love.graphics.circle("fill", cx - size * 0.18, cy - size * 0.12, size * 0.2)
    love.graphics.circle("fill", cx + size * 0.18, cy - size * 0.12, size * 0.2)
    love.graphics.polygon("fill", cx - size * 0.36, cy, cx + size * 0.36, cy, cx, cy + size * 0.46)
  elseif id == "skull" then
    love.graphics.circle("fill", cx, cy - size * 0.08, size * 0.35)
    love.graphics.rectangle("fill", cx - size * 0.2, cy + size * 0.1, size * 0.4, size * 0.22)
    love.graphics.setColor(0.12, 0.05, 0.09)
    love.graphics.circle("fill", cx - size * 0.14, cy - size * 0.1, size * 0.08)
    love.graphics.circle("fill", cx + size * 0.14, cy - size * 0.1, size * 0.08)
  end
end

function CardsView.draw(run, selected, time)
  love.graphics.setColor(0.075, 0.08, 0.12)
  love.graphics.rectangle("fill", 0, C.BATTLE_H, C.W, C.H - C.BATTLE_H)
  Common.text(I18N.t("deck") .. "  -  " .. I18N.t("select_hint"), 280, 400, 16, Common.palette.dim)

  for i = 1, 3 do
    local card = run.cards[i]
    local r = CardsView.layout(i)
    if not card then
      Common.panel(r[1], r[2], r[3], r[4], { 0.09, 0.095, 0.13 }, 10)
      Common.text("+ " .. I18N.t("buy_hint"), r[1], r[2] + 118, 15, Common.palette.dim, "center", r[3])
    else
      local view = viewFor(run, i)
      local border = selected == i and Common.palette.gold or Common.palette.border
      view.glow = math.max(0, view.glow - 0.012)
      Common.panel(r[1], r[2], r[3], r[4],
        card.state == "active" and { 0.14, 0.15, 0.21 } or { 0.11, 0.16, 0.14 }, 10)
      love.graphics.setColor(border[1], border[2], border[3], 0.75 + view.glow)
      love.graphics.setLineWidth(selected == i and 3 or 1.5)
      love.graphics.rectangle("line", r[1], r[2], r[3], r[4], 10, 10)
      Common.text("CARD " .. i .. "  " .. math.ceil((card.scratches or 0) / 8) .. "x",
        r[1] + 12, r[2] + 10, 15, Common.palette.gold)
      Common.text(I18N.t(card.state == "active" and "cash_out" or "card_cleared"),
        r[1] + 12, r[2] + 28, 12, Common.palette.dim)

      for cell = 1, 9 do
        local cr = cellRect(r[1], r[2], cell)
        local revealed = card.revealed[cell]
        local symbol = C.SYMBOL_BY_ID[card.grid[cell]] or { color = { 1, 1, 1 } }
        love.graphics.setColor(revealed and 0.22 or 0.16, revealed and 0.23 or 0.17,
          revealed and 0.30 or 0.21)
        love.graphics.rectangle("fill", cr[1], cr[2], cr[3], cr[4], 5, 5)
        if revealed then
          local matched = false
          for _, m in ipairs(card.matched or {}) do if m == cell then matched = true end end
          if matched then
            love.graphics.setColor(symbol.color[1], symbol.color[2], symbol.color[3], 0.22)
            love.graphics.rectangle("fill", cr[1] - 2, cr[2] - 2, cr[3] + 4, cr[4] + 4, 6, 6)
          end
          drawSymbol(card.grid[cell], cr[1] + CELL / 2, cr[2] + CELL / 2 - 3, CELL * 0.72)
          Common.text(I18N.symbol(card.grid[cell]), cr[1], cr[2] + CELL - 16, 9,
            { 0.95, 0.94, 0.98, 0.7 }, "center", CELL)
        end
      end

      local grid = CardsView.gridRect(i)
      love.graphics.setColor(1, 1, 1)
      if foilShader then
        foilShader:send("time", time or 0)
        love.graphics.setShader(foilShader)
      end
      love.graphics.draw(view.mask, grid[1], grid[2])
      love.graphics.setShader()

      local b = CardsView.buttons(i)
      local active = card.state == "active"
      Common.button(b.cash, I18N.t("cash_out"), { disabled = not active, size = 14,
        accent = { 0.18, 0.36, 0.25 } })
      Common.button(b.discard, I18N.t("discard"), { disabled = not active, size = 13,
        accent = { 0.30, 0.17, 0.19 } })
    end
  end
end

return CardsView
