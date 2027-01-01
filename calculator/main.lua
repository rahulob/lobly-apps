-- Calculator: type a sum and press =. × and ÷ go before + and −.

local MAX_DIGITS = 12
local KEYS = {
  { "C", "±", "%", "÷" },
  { "7", "8", "9", "×" },
  { "4", "5", "6", "−" },
  { "1", "2", "3", "+" },
  { "0", ".", "Del", "=" },
}
local OPERATORS = { ["+"] = true, ["−"] = true, ["×"] = true, ["÷"] = true }

local tokens = {} -- number, operator, number, operator ...
local entry = "0" -- the number being typed, or nil after an operator
local result -- set after =, until the next key
local history = ""
local problem
local key_w, key_h, keys_y

local function show(value)
  if value == 0 then return "0" end -- also turns -0 into 0
  return (string.format("%.10g", value):gsub("e%+?(%-?)0*(%d)", "e%1%2"))
end

local function calculate(list)
  -- × and ÷ first, leaving a plain row of + and −
  local sums = { list[1] }
  for i = 2, #list, 2 do
    local operator, value = list[i], list[i + 1]
    if operator == "×" then
      sums[#sums] = sums[#sums] * value
    elseif operator == "÷" then
      if value == 0 then return nil, "Can't divide by 0" end
      sums[#sums] = sums[#sums] / value
    else
      sums[#sums + 1] = operator == "−" and -value or value
    end
  end
  local total = 0.0
  for _, value in ipairs(sums) do total = total + value end
  if total ~= total or math.abs(total) > 1e99 then return nil, "Too large" end
  return total
end

local function expression()
  local parts = {}
  for _, token in ipairs(tokens) do
    parts[#parts + 1] = type(token) == "number" and show(token) or token
  end
  return table.concat(parts, " ")
end

local function clear()
  tokens, entry, result, history, problem = {}, "0", nil, "", nil
end

local function push_entry()
  tokens[#tokens + 1] = result or tonumber(entry) + 0.0 -- a result keeps its hidden digits
  entry = nil
end

local function press(key)
  if problem then clear() end
  if key == "C" then
    clear()
  elseif key == "=" then
    if #tokens == 0 then
      result = result or tonumber(entry) + 0.0
      return
    end
    if entry then push_entry() else tokens[#tokens] = nil end
    history = expression() .. " ="
    result, problem = calculate(tokens)
    tokens = {}
    entry = result and show(result) or "0"
  elseif OPERATORS[key] then
    if entry then
      push_entry()
      tokens[#tokens + 1] = key
    else
      tokens[#tokens] = key
    end
    result = nil
  elseif key == "±" then
    if entry and entry ~= "0" then
      entry = entry:sub(1, 1) == "-" and entry:sub(2) or "-" .. entry
      result = nil
    end
  elseif key == "%" then
    if entry then
      entry = show(tonumber(entry) / 100)
      result = nil
    end
  elseif key == "Del" then
    if result then
      clear()
    elseif entry then
      entry = entry:find("e") and "0" or entry:sub(1, -2)
      if entry == "" or entry == "-" then entry = "0" end
    end
  else -- a digit or the point
    if result or not entry or entry:find("e") then entry, result = "0", nil end
    if #tokens == 0 then history = "" end
    local _, digits = entry:gsub("%d", "")
    if key == "." then
      if not entry:find(".", 1, true) then entry = entry .. "." end
    elseif entry == "0" then
      entry = key
    elseif entry == "-0" then
      entry = "-" .. key
    elseif digits < MAX_DIGITS then
      entry = entry .. key
    end
  end
  if key ~= "=" and not result then history = expression() end
end

-- The largest scale that fits, drawn around the middle of its box
local function fitted(text, x, y, max_w, max_scale, align, color)
  local scale = max_scale
  while scale > 1 and lobly.text_size(text, scale) > max_w do scale = scale - 1 end
  lobly.big(text, x, y - scale * 57 // 4, scale, align, color)
end

local app = {}

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header()
  local margin, gap = 16, 10
  keys_y = top + 200
  key_w = (w - margin * 2 + gap) // 4
  key_h = (h - margin - keys_y + gap) // 5

  local line = history
  while lobly.text_size(line, "large") > w - margin * 2 do line = line:sub((utf8.offset(line, 2))) end
  lobly.text(line, w - margin, top + 30, "large", "right")
  local shown = problem or entry or show(tokens[#tokens - 1])
  fitted(shown:gsub("^-", "−", 1), w - margin, top + 125, w - margin * 2, problem and 2 or 5, "right")

  for row, keys in ipairs(KEYS) do
    for column, key in ipairs(keys) do
      local x = margin + (column - 1) * key_w
      local y = keys_y + (row - 1) * key_h
      local bw, bh = key_w - gap, key_h - gap
      local dark = key == "="
      if dark then
        lobly.rect(x, y, bw, bh, "black", 12)
      else
        if OPERATORS[key] then lobly.rect(x, y, bw, bh, "light", 12) end
        lobly.frame(x, y, bw, bh, 2, 12)
      end
      fitted(key, x + bw // 2, y + bh // 2, bw - 10, 2, "center", dark and "white" or "black")
    end
  end
end

function app.tap(x, y)
  if not keys_y or y < keys_y or x < 16 then return end
  local row = KEYS[(y - keys_y) // key_h + 1]
  local key = row and row[(x - 16) // key_w + 1]
  if key then
    press(key)
    lobly.redraw()
  end
end

return app
