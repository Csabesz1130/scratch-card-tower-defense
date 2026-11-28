-- Deterministic generator: Park-Miller minstd, using only Lua 5.1 arithmetic.
-- (Multiplier 16807 keeps every product well below 2^53, so it is exact in
-- both Lua 5.1 doubles and Lua 5.3's mixed number model.)
local RNG = {}
local MODULUS = 2147483647
local MULTIPLIER = 16807

local function normaliseSeed(seed)
  local n = tonumber(seed) or 1
  if n ~= n or n == math.huge or n == -math.huge then n = 1 end
  n = math.floor(math.abs(n)) % (MODULUS - 1)
  if n < 1 then n = 1 end
  return n
end

function RNG.new(seed)
  local r = { state = normaliseSeed(seed) }

  function r:float()
    self.state = (MULTIPLIER * self.state) % MODULUS
    return (self.state - 1) / MODULUS
  end

  function r:random(a, b)
    if a == nil then return self:random(1, MODULUS - 1) end
    if b == nil then a, b = 1, a end
    a, b = math.floor(a), math.floor(b)
    if b < a then a, b = b, a end
    local value = a + math.floor(self:float() * (b - a + 1))
    if value > b then value = b end
    return value
  end

  function r:pick(list)
    if type(list) ~= "table" or #list == 0 then return nil end
    return list[self:random(1, #list)]
  end

  function r:chance(p)
    return self:float() < (p or 0)
  end

  function r:shuffle(list)
    if type(list) ~= "table" then return list end
    for i = #list, 2, -1 do
      local j = self:random(1, i)
      list[i], list[j] = list[j], list[i]
    end
    return list
  end

  -- Sort keys so the sampling order is identical in Lua 5.1 and Lua 5.3
  -- (pairs() order is not a reliable source of determinism).
  function r:weighted(weights)
    if type(weights) ~= "table" then return nil end
    local keys = {}
    for key in pairs(weights) do
      if type(weights[key]) == "number" and weights[key] > 0 then
        keys[#keys + 1] = key
      end
    end
    if #keys == 0 then return nil end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)

    local total = 0
    for i = 1, #keys do total = total + weights[keys[i]] end
    local ticket = self:float() * total
    for i = 1, #keys do
      ticket = ticket - weights[keys[i]]
      if ticket < 0 then return keys[i] end
    end
    return keys[#keys] -- guard against floating-point rounding
  end

  return r
end

return RNG
