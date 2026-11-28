package.path = "./?.lua;./?/init.lua;" .. package.path

local Game = require("src.app.game")

function love.load()
  Game.load()
end

function love.update(dt)
  Game.update(math.min(dt, 0.05))
end

function love.draw()
  Game.draw()
end

function love.mousepressed(x, y, button, isTouch)
  Game.mousepressed(x, y, button, isTouch)
end

function love.mousemoved(x, y, dx, dy)
  Game.mousemoved(x, y, dx, dy)
end

function love.mousereleased(x, y, button)
  Game.mousereleased(x, y, button)
end

function love.keypressed(key, scancode, isrepeat)
  Game.keypressed(key, scancode, isrepeat)
end

function love.quit()
  if Game.quit then Game.quit() end
end

function love.errorhandler(msg)
  local f = io.open("error.log", "w")
  if f then f:write(tostring(msg) .. "\n" .. debug.traceback("", 2)); f:close() end
  return love.errhand and love.errhand(msg) or nil
end
