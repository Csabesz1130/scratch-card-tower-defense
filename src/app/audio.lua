-- Zero-asset procedural arcade audio. Everything is synthesized at load time.
local Audio = {}

local RATE = 22050
local banks = {}
local lastPlayed = {}
local clock = 0
local musicSource = nil
local muted = false

local function clamp(v) return math.max(-1, math.min(1, v)) end

local function make(duration, fn)
  local count = math.floor(duration * RATE)
  local data = love.sound.newSoundData(count, RATE, 16, 1)
  for i = 0, count - 1 do
    data:setSample(i, clamp(fn(i / RATE, i)))
  end
  return data
end

local function envelope(t, duration, power)
  return math.pow(math.max(0, 1 - t / duration), power or 2)
end

local function build()
  banks.scratch = make(0.14, function(t)
    return (math.random() * 2 - 1) * envelope(t, 0.14, 1.4) * 0.36
  end)

  banks.reveal = make(0.24, function(t)
    local e = envelope(t, 0.24, 3)
    return (math.sin(2 * math.pi * 880 * t) * 0.6 + math.sin(2 * math.pi * 1320 * t) * 0.25) * e * 0.38
  end)

  banks.coin = make(0.32, function(t)
    local f = t < 0.09 and 1180 or 1760
    local e = envelope(t, 0.32, 4)
    return math.sin(2 * math.pi * f * t) * e * 0.42
  end)

  banks.summon = make(0.42, function(t)
    local f = 330 + 220 * math.floor(t / 0.12)
    local e = envelope(t, 0.42, 2.2)
    return (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t)) * e * 0.3
  end)

  banks.skull = make(0.55, function(t)
    local e = envelope(t, 0.55, 1.6)
    return (math.sin(2 * math.pi * 72 * t) * 0.5 + (math.random() * 2 - 1) * 0.35) * e * 0.5
  end)

  banks.hit = make(0.12, function(t)
    return (math.random() * 2 - 1) * envelope(t, 0.12, 5) * 0.45
  end)

  banks.wall = make(0.26, function(t)
    return (math.sin(2 * math.pi * 110 * t) * 0.6 + (math.random() * 2 - 1) * 0.4) * envelope(t, 0.26, 2) * 0.5
  end)

  banks.wave = make(0.5, function(t)
    local f = 180 + 160 * t
    return (math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 1.5 * t)) * envelope(t, 0.5, 1.6) * 0.26
  end)

  banks.boss = make(0.7, function(t)
    local f = 110 + 40 * math.sin(t * 6)
    return (math.sin(2 * math.pi * f * t) + 0.5 * math.sin(2 * math.pi * f * 2 * t)) * envelope(t, 0.7, 1.3) * 0.4
  end)

  banks.cash = make(0.28, function(t)
    local f = 1400 - 500 * t
    return math.sin(2 * math.pi * f * t) * envelope(t, 0.28, 3) * 0.32
  end)

  banks.music = make(12, function(t)
    local beat = math.floor(t * 2) % 4
    local notes = { 220, 277, 330, 277 }
    local f = notes[beat + 1]
    local melody = math.sin(2 * math.pi * f * t) * 0.18
    local bass = math.sin(2 * math.pi * (f / 2) * t) * 0.12
    local pulse = (math.sin(2 * math.pi * 4 * t) > 0) and 1 or 0.6
    return (melody + bass) * pulse * envelope(t % 0.5, 0.5, 1) * 0.5 + (melody + bass) * 0.35
  end)

  banks.ui = make(0.07, function(t)
    return math.sin(2 * math.pi * 950 * t) * envelope(t, 0.07, 4) * 0.22
  end)
end

function Audio.init(enabled)
  banks = {}
  lastPlayed = {}
  if enabled == false then return end
  local ok = pcall(build)
  if not ok then banks = {} end
end

function Audio.play(name, volume, pitch, throttle)
  if muted then return end
  local data = banks[name]
  if not data then return end
  local now = love.timer.getTime()
  if throttle and lastPlayed[name] and now - lastPlayed[name] < throttle then return end
  lastPlayed[name] = now
  local source = love.audio.newSource(data, "static")
  source:setVolume(volume or 0.7)
  source:setPitch(pitch or 1)
  source:play()
end

function Audio.scratch()
  Audio.play("scratch", 0.28, 0.92 + math.random() * 0.16, 0.045)
end

function Audio.playMusic()
  if muted then return end
  if musicSource then return end
  local data = banks.music
  if not data then return end
  musicSource = love.audio.newSource(data, "static")
  musicSource:setLooping(true)
  musicSource:setVolume(0.35)
  musicSource:play()
end

function Audio.stopMusic()
  if musicSource then musicSource:stop(); musicSource = nil end
end

function Audio.toggleMute()
  muted = not muted
  if musicSource then musicSource:setVolume(muted and 0 or 0.35) end
  return muted
end

function Audio.isMuted()
  return muted
end

function Audio.update(dt)
  clock = clock + dt
end

return Audio
