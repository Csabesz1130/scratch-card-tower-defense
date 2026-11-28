function love.conf(t)
  t.identity = "foilbound"
  t.version = "11.5"
  t.window.title = "Foilbound - Scratch-Card Tower Defense"
  t.window.width = 1280
  t.window.height = 720
  t.window.resizable = false
  t.window.vsync = true
  t.window.highdpi = false
  t.modules.joystick = false
  t.modules.video = false
  t.modules.thread = false
  t.console = false
end
