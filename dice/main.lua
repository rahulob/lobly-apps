-- Dice: tap the dice to roll them.

local SIDES = { 4, 6, 8, 10, 12, 20 }
local MAX_DICE = 6
-- Which of the 3x3 dot places a six-sided die uses
local DOTS = { { 5 }, { 1, 9 }, { 1, 5, 9 }, { 1, 3, 7, 9 }, { 1, 3, 5, 7, 9 }, { 1, 3, 4, 6, 7, 9 } }

local sides, number = 6, 2
local values = {}
local zones = {}

local function roll()
  for i = 1, MAX_DICE do values[i] = math.random(sides) end
  lobly.beep(1800, 30)
  lobly.beep(0, 40)
  lobly.beep(2200, 30)
end

local function save() lobly.save(string.format("1 %d %d", sides, number)) end

local function zone(x, y, w, h, action) zones[#zones + 1] = { x = x, y = y, w = w, h = h, action = action } end

local function label(text, x, y, w, h, filled)
  if filled then lobly.rect(x, y, w, h, "black", 12) else lobly.frame(x, y, w, h, 3, 12) end
  local _, text_h = lobly.text_size(text, "large")
  lobly.text(text, x + w // 2, y + (h - text_h) // 2, "large", "center", filled and "white" or "black")
end

local app = {}

function app.start()
  local s, n = (lobly.load() or ""):match("^1 (%d+) (%d+)$")
  s, n = math.tointeger(tonumber(s or 6)), math.tointeger(tonumber(n or 2))
  for _, known in ipairs(SIDES) do
    if s == known then sides = s end
  end
  if n >= 1 and n <= MAX_DICE then number = n end
  for i = 1, MAX_DICE do values[i] = math.random(sides) end
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header()
  zones = {}

  local total = 0
  for i = 1, number do total = total + values[i] end
  lobly.big("Total " .. total, w // 2, top + 12, 2, "center")

  local controls = h - 232
  local columns = number == 1 and 1 or 2
  local rows = (number + columns - 1) // columns
  local area_y, area_h = top + 84, controls - top - 84 - 16
  local size = math.min(190, (area_h - (rows - 1) * 16) // rows)
  local y0 = area_y + (area_h - rows * size - (rows - 1) * 16) // 2
  for i = 1, number do
    local row, column = (i - 1) // columns, (i - 1) % columns
    local in_row = math.min(columns, number - row * columns)
    local x = w // 2 - (in_row * size + (in_row - 1) * 16) // 2 + column * (size + 16)
    local y = y0 + row * (size + 16)
    lobly.frame(x, y, size, size, 4, size // 7)
    if sides == 6 then
      for _, place in ipairs(DOTS[values[i]]) do
        lobly.circle(x + size * ((place - 1) % 3 + 1) // 4, y + size * ((place - 1) // 3 + 1) // 4, size // 11)
      end
    else
      local scale = math.max(2, size // 32)
      lobly.big(tostring(values[i]), x + size // 2, y + size // 2 - scale * 57 // 4, scale, "center")
    end
  end
  zone(0, top, w, controls - top, roll)

  local gap = 8
  local each = (w - 48 - gap * (#SIDES - 1)) // #SIDES
  for i, s in ipairs(SIDES) do
    local x = 24 + (i - 1) * (each + gap)
    label("d" .. s, x, controls, each, 56, s == sides)
    zone(x, controls, each, 56, function()
      sides = s
      roll()
    end)
  end
  local y = controls + 68
  label("-", 24, y, 70, 56)
  zone(24, y, 70, 56, function() number = math.max(1, number - 1) end)
  lobly.text(number == 1 and "1 die" or number .. " dice", w // 2, y + 14, "large", "center")
  label("+", w - 94, y, 70, 56)
  zone(w - 94, y, 70, 56, function() number = math.min(MAX_DICE, number + 1) end)
  label("Roll", 24, y + 68, w - 48, 64, true)
  zone(24, y + 68, w - 48, 64, roll)
end

function app.tap(x, y)
  for _, z in ipairs(zones) do
    if x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then
      z.action()
      save()
      lobly.redraw()
      return
    end
  end
end

function app.button(name)
  if name == "confirm" then
    roll()
    lobly.redraw()
  end
end

return app
