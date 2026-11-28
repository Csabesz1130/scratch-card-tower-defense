local C = require("src.core.config")
local Common = require("src.app.render.common")

local Battle = {}

local unitColor = {}
for _, symbol in ipairs(C.SYMBOLS or {}) do
  local unit = C.UNIT_NAMES and C.UNIT_NAMES[symbol.id]
  if unit then unitColor[unit] = symbol.color end
end
unitColor.necromancer = { 0.72, 0.36, 0.90 }

local function drawWall(hp, maxHp, enrage)
  local x, y, w, h = 96, C.WALL_Y, C.W - 192, 20
  love.graphics.setColor(0.34, 0.33, 0.38)
  love.graphics.rectangle("fill", x, y, w, h, 4, 4)
  love.graphics.setColor(0.45, 0.44, 0.49)
  for i = 0, 24 do
    local bx = x + i * (w / 25)
    love.graphics.rectangle("fill", bx + 2, y + 3, w / 25 - 4, 5)
    love.graphics.rectangle("fill", bx + 6, y + 11, w / 25 - 8, 5)
  end
  if hp / maxHp < 0.45 then
    love.graphics.setColor(0.18, 0.17, 0.20, 0.75)
    love.graphics.line(x + w * 0.3, y, x + w * 0.33, y + h)
    love.graphics.line(x + w * 0.68, y, x + w * 0.66, y + h)
  end
  if enrage and enrage > 0 then
    love.graphics.setColor(0.9, 0.2, 0.25, 0.18 + 0.12 * math.sin(love.timer.getTime() * 6))
    love.graphics.rectangle("fill", x, y - 3, w, h + 6, 5, 5)
  end
  Common.bar(x + 340, y + 26, 600, 7, hp / maxHp,
    hp / maxHp < 0.35 and Common.palette.danger or Common.palette.good)
end

local enemyColor = {
  grunt = { 0.76, 0.25, 0.28 },
  runner = { 0.92, 0.52, 0.24 },
  brute = { 0.58, 0.30, 0.72 },
  boss = { 0.95, 0.78, 0.26 },
}
local function drawEnemy(e, enrage)
  local x, y = e.x or 0, e.y or 0
  local r = e.radius or 14
  local color = enemyColor[e.kind] or enemyColor.grunt
  love.graphics.push("all")
  love.graphics.translate(x, y)
  if enrage and enrage > 0 then
    love.graphics.setColor(0.95, 0.22, 0.24, 0.18)
    love.graphics.circle("fill", 0, 0, r + 8)
  end
  love.graphics.setColor(color[1] * 0.55, color[2] * 0.30, color[3] * 0.35)
  love.graphics.circle("fill", 0, 0, r)
  love.graphics.setColor(color)
  love.graphics.arc("fill", 0, 0, r, math.pi * 0.1, math.pi * 0.9)
  love.graphics.setColor(0.16, 0.05, 0.08)
  love.graphics.circle("fill", -r * 0.35, -r * 0.1, 2.5)
  love.graphics.circle("fill", r * 0.35, -r * 0.1, 2.5)
  love.graphics.setColor(0.9, 0.82, 0.7)
  love.graphics.line(-r * 0.65, -r * 0.6, -r * 0.95, -r * 1.25)
  love.graphics.line(r * 0.65, -r * 0.6, r * 0.95, -r * 1.25)
  if e.kind == "boss" then
    love.graphics.setColor(0.95, 0.78, 0.26)
    love.graphics.polygon("fill", -r * 0.7, -r * 0.8, -r * 0.3, -r * 1.35, 0, -r * 0.9,
      r * 0.3, -r * 1.35, r * 0.7, -r * 0.8)
  end
  love.graphics.pop()
  local ratio = (e.hp or 1) / (e.maxHP or e.maxHp or 1)
  Common.bar(x - 15, y - r - 12, 30, 4, ratio, Common.palette.danger)
end

local function drawHero(h)
  local x, y = h.x or 0, h.y or 0
  local color = unitColor[h.kind] or { 0.6, 0.6, 0.7 }
  love.graphics.push("all")
  love.graphics.setColor(color[1] * 0.25, color[2] * 0.25, color[3] * 0.25, 0.5)
  love.graphics.circle("line", x, y, (h.range or 120) * 0.35)
  love.graphics.setColor(color[1], color[2], color[3], 0.16)
  love.graphics.circle("fill", x, y, 26)
  love.graphics.setColor(color[1] * 0.45, color[2] * 0.45, color[3] * 0.45)
  love.graphics.rectangle("fill", x - 15, y - 15, 30, 30, 6, 6)
  love.graphics.setColor(color)
  love.graphics.rectangle("fill", x - 12, y - 12, 24, 24, 5, 5)
  love.graphics.setColor(1, 1, 1, 0.85)
  love.graphics.circle("fill", x, y, 4)
  local level = h.level or 1
  for i = 1, math.min(level, 8) do
    love.graphics.setColor(Common.palette.gold)
    love.graphics.rectangle("fill", x - 15 + (i - 1) * 4, y + 18, 3, 3)
  end
  love.graphics.pop()
end

function Battle.draw(run, time)
  local top = C.BATTLE_H or 390
  love.graphics.setColor(Common.palette.bg[1], Common.palette.bg[2], Common.palette.bg[3])
  love.graphics.rectangle("fill", 0, 0, C.W, top)
  for i = 0, 12 do
    local y = 56 + i * ((top - 56) / 12)
    love.graphics.setColor(0.12 + i * 0.004, 0.13 + i * 0.004, 0.20 + i * 0.005, 0.55)
    love.graphics.rectangle("fill", 0, y, C.W, (top - 56) / 12 + 1)
  end
  love.graphics.setColor(0.55, 0.52, 0.68, 0.10)
  for i = 1, 7 do
    local x = i * (C.W / 8)
    love.graphics.line(x, 100, x, top - 10)
  end
  for i = 1, 26 do
    local x = ((i * 197 + 41) % C.W)
    local y = 110 + ((i * 83 + math.floor(time * (6 + i % 5))) % 250)
    love.graphics.setColor(0.85, 0.82, 1, 0.10 + 0.06 * math.sin(time * 2 + i))
    love.graphics.circle("fill", x, y, 1.3)
  end

  drawWall(run.combat.wallHP or 100, run.combat.maxWallHP or 100, run.combat.enrage or 0)

  for _, p in ipairs(run.combat.projectiles or {}) do
    local alpha = math.max(0, math.min(1, (p.life or 0.18) / 0.18))
    local color = unitColor[p.kind] or { 1, 0.9, 0.5 }
    love.graphics.setColor(color[1], color[2], color[3], alpha * 0.8)
    love.graphics.line(p.x or 0, p.y or 0, p.tx or 0, p.ty or 0)
    love.graphics.circle("fill", p.tx or 0, p.ty or 0, 3)
  end

  for _, h in ipairs(run.combat.heroes or {}) do drawHero(h) end
  for _, e in ipairs(run.combat.enemies or {}) do drawEnemy(e, run.combat.enrage or 0) end

  if run.wave and run.wave % 5 == 0 then
    Common.text("!! BOSS WAVE " .. run.wave .. " !!", 0, 96, 24,
      Common.palette.danger, "center", C.W)
  end
  if run.phase ~= "wave" then
    Common.text("YOUR HEROES GUARD THE WALL - PREPARE YOUR DECK", 0, C.BATTLE_H - 30,
      15, Common.palette.dim, "center", C.W)
  end
end

return Battle
