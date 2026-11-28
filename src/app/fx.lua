local FX = {}

local particles = {}
local texts = {}
local trauma = 0
local font

local function rgba(c, a)
  love.graphics.setColor(c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1, a or c[4] or c.a or 1)
end

function FX.init()
  particles = {}
  texts = {}
  trauma = 0
  font = love.graphics.newFont(17)
end

function FX.clear()
  FX.init()
end

function FX.shake(amount)
  trauma = math.min(1, trauma + (amount or 0.2))
end

function FX.offset()
  local power = trauma * trauma
  return (math.random() * 2 - 1) * 10 * power, (math.random() * 2 - 1) * 10 * power
end

function FX.burst(x, y, count, color, opts)
  opts = opts or {}
  for _ = 1, (count or 8) do
    local angle = math.random() * math.pi * 2
    local speed = (opts.speed or 120) * (0.35 + math.random() * 0.9)
    local life = (opts.life or 0.5) * (0.6 + math.random() * 0.8)
    particles[#particles + 1] = {
      x = x, y = y,
      vx = math.cos(angle) * speed,
      vy = math.sin(angle) * speed - (opts.lift or 0),
      life = life, maxLife = life,
      size = (opts.size or 3) * (0.6 + math.random() * 0.8),
      color = color or { 0.85, 0.86, 0.9 },
      gravity = opts.gravity or 140,
      spin = (math.random() * 2 - 1) * 8,
      angle = math.random() * math.pi,
    }
  end
end

function FX.text(x, y, text, color, opts)
  opts = opts or {}
  texts[#texts + 1] = {
    x = x, y = y, text = tostring(text),
    color = color or { 1, 1, 1 },
    life = opts.life or 1.1, maxLife = opts.life or 1.1,
    vy = opts.vy or -38,
  }
end

function FX.update(dt)
  trauma = math.max(0, trauma - dt * 1.9)
  for i = #particles, 1, -1 do
    local p = particles[i]
    p.life = p.life - dt
    if p.life <= 0 then
      table.remove(particles, i)
    else
      p.vy = p.vy + p.gravity * dt
      p.x = p.x + p.vx * dt
      p.y = p.y + p.vy * dt
      p.angle = p.angle + p.spin * dt
    end
  end
  for i = #texts, 1, -1 do
    local t = texts[i]
    t.life = t.life - dt
    if t.life <= 0 then
      table.remove(texts, i)
    else
      t.y = t.y + t.vy * dt
    end
  end
end

function FX.draw()
  love.graphics.push("all")
  for _, p in ipairs(particles) do
    local alpha = math.max(0, p.life / p.maxLife)
    rgba(p.color, alpha)
    love.graphics.push()
    love.graphics.translate(p.x, p.y)
    love.graphics.rotate(p.angle)
    love.graphics.rectangle("fill", -p.size / 2, -p.size / 2, p.size, p.size * 0.65)
    love.graphics.pop()
  end
  love.graphics.pop()
end

function FX.drawTop()
  love.graphics.push("all")
  love.graphics.setFont(font)
  love.graphics.setLineWidth(3)
  for _, t in ipairs(texts) do
    local alpha = math.min(1, t.life / (t.maxLife * 0.45))
    rgba(t.color, alpha)
    love.graphics.printf(t.text, t.x - 160, t.y, 320, "center")
  end
  love.graphics.pop()
end

return FX
