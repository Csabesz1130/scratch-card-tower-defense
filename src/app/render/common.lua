local Common = {}

local fonts = {}

Common.palette = {
  bg = { 0.055, 0.06, 0.095 },
  panel = { 0.10, 0.11, 0.16 },
  panelLight = { 0.15, 0.16, 0.23 },
  border = { 0.31, 0.28, 0.39 },
  gold = { 1.0, 0.78, 0.29 },
  text = { 0.93, 0.92, 0.96 },
  dim = { 0.62, 0.61, 0.70 },
  danger = { 0.92, 0.28, 0.30 },
  good = { 0.36, 0.86, 0.54 },
}

function Common.font(size)
  if not fonts[size] then fonts[size] = love.graphics.newFont(size) end
  return fonts[size]
end

function Common.text(str, x, y, size, color, align, width)
  love.graphics.push("all")
  love.graphics.setFont(Common.font(size))
  love.graphics.setColor((color or Common.palette.text)[1], (color or Common.palette.text)[2],
    (color or Common.palette.text)[3], (color or Common.palette.text)[4] or 1)
  if align then love.graphics.printf(str, x, y, width or 200, align) else love.graphics.print(str, x, y) end
  love.graphics.pop()
end

function Common.panel(x, y, w, h, color, radius)
  love.graphics.setColor((color or Common.palette.panel)[1], (color or Common.palette.panel)[2],
    (color or Common.palette.panel)[3], (color or Common.palette.panel)[4] or 1)
  love.graphics.rectangle("fill", x, y, w, h, radius or 10, radius or 10)
  love.graphics.setColor(Common.palette.border)
  love.graphics.setLineWidth(1.5)
  love.graphics.rectangle("line", x, y, w, h, radius or 10, radius or 10)
end

function Common.inside(x, y, rect)
  return x >= rect[1] and x <= rect[1] + rect[3] and y >= rect[2] and y <= rect[2] + rect[4]
end

function Common.button(rect, label, opts)
  opts = opts or {}
  local mx, my = love.mouse.getPosition()
  local hover = Common.inside(mx, my, rect) and not opts.disabled
  local base = opts.accent or Common.palette.panelLight
  local color = opts.disabled and { 0.13, 0.13, 0.17 } or (hover and {
    math.min(1, base[1] + 0.12), math.min(1, base[2] + 0.12), math.min(1, base[3] + 0.12)
  } or base)
  Common.panel(rect[1], rect[2], rect[3], rect[4], color, 8)
  local textColor = opts.disabled and Common.palette.dim or Common.palette.text
  Common.text(label, rect[1], rect[2] + (rect[4] - (opts.size or 18)) / 2 - 1,
    opts.size or 18, textColor, "center", rect[3])
  if hover and opts.hint then
    Common.text(opts.hint, rect[1] + rect[3] / 2 - 130, rect[2] + rect[4] + 4, 13,
      Common.palette.dim, "center", 260)
  end
  return hover
end

function Common.bar(x, y, w, h, ratio, color, bg)
  ratio = math.max(0, math.min(1, ratio))
  love.graphics.setColor((bg or { 0.18, 0.17, 0.22 })[1], (bg or { 0.18, 0.17, 0.22 })[2],
    (bg or { 0.18, 0.17, 0.22 })[3])
  love.graphics.rectangle("fill", x, y, w, h, 3, 3)
  love.graphics.setColor(color[1], color[2], color[3])
  love.graphics.rectangle("fill", x, y, w * ratio, h, 3, 3)
end

return Common
