local I18N = {}

I18N.code = "en"
I18N.available = { "en", "hu", "de", "fr", "es", "pt", "it", "ru", "tr", "ja", "ko", "zh", "pl", "nl" }
I18N.strings = {}

local function loadLocale(code)
  local ok, data = pcall(require, "locales." .. code)
  if ok and type(data) == "table" then return data end
  return nil
end

function I18N.set(code)
  if not loadLocale(code) then return false end
  I18N.code = code
  I18N.strings = loadLocale(code)
  return true
end

function I18N.t(key, ...)
  local value = I18N.strings[key]
  if value == nil then
    local en = loadLocale("en")
    value = en and en[key] or key
  end
  if select("#", ...) > 0 then
    local ok, formatted = pcall(string.format, value, ...)
    if ok then return formatted end
  end
  return value
end

function I18N.symbol(id)
  return I18N.t("sym_" .. id)
end

function I18N.relicName(id)
  return I18N.t("relic_" .. id .. "_name")
end

function I18N.relicDesc(id)
  return I18N.t("relic_" .. id .. "_desc")
end

function I18N.cycle()
  local index = 1
  for i, code in ipairs(I18N.available) do
    if code == I18N.code then index = i % #I18N.available + 1 break end
  end
  I18N.set(I18N.available[index])
end

I18N.set("en")

return I18N
