-- Minesweeper: tap to open a square, hold it to put a flag.
-- Tapping an open number with all its flags set opens the squares around it.

local COLUMNS, ROWS, MINES = 10, 12, 18
local CELLS = COLUMNS * ROWS
local mines, open, flags = {}, {}, {} -- true per cell
local placed = false -- the mines are placed after the first tap, so that it is always safe
local state = "play" -- play, won or lost
local hit -- the mine that ended the game
local flag_mode = false
local buttons = {}
local cell, left, top_y

local function around(i)
  local list = {}
  local column, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
  for r = math.max(0, row - 1), math.min(ROWS - 1, row + 1) do
    for c = math.max(0, column - 1), math.min(COLUMNS - 1, column + 1) do
      local other = r * COLUMNS + c + 1
      if other ~= i then list[#list + 1] = other end
    end
  end
  return list
end

local function count(set, cells)
  local n = 0
  for _, i in ipairs(cells) do
    if set[i] then n = n + 1 end
  end
  return n
end

local function new_game()
  mines, open, flags = {}, {}, {}
  placed, state, hit, flag_mode = false, "play", nil, false
end

local function place_mines(first)
  local safe = { [first] = true }
  for _, i in ipairs(around(first)) do safe[i] = true end
  local free = {}
  for i = 1, CELLS do
    if not safe[i] then free[#free + 1] = i end
  end
  for _ = 1, MINES do
    mines[table.remove(free, math.random(#free))] = true
  end
  placed = true
end

local function open_cell(first)
  local waiting = { first }
  while #waiting > 0 do
    local i = table.remove(waiting)
    if not open[i] and not flags[i] then
      if mines[i] then
        state, hit = "lost", i
        return
      end
      open[i] = true
      local near = around(i)
      if count(mines, near) == 0 then table.move(near, 1, #near, #waiting + 1, waiting) end
    end
  end
  local opened = 0
  for i = 1, CELLS do
    if open[i] then opened = opened + 1 end
  end
  if opened == CELLS - MINES then state = "won" end
end

local function toggle_flag(i)
  if not open[i] then flags[i] = not flags[i] or nil end
end

local function choose(i)
  if open[i] then
    local near = around(i)
    local number = count(mines, near)
    if number == 0 or count(flags, near) ~= number then return end
    for _, other in ipairs(near) do
      if state == "play" then open_cell(other) end
    end
  elseif flag_mode then
    toggle_flag(i)
  elseif not flags[i] then
    if not placed then place_mines(i) end
    open_cell(i)
  end
end

-- One digit per cell: 1 mine, 2 open, 4 flag, added up
local function save()
  if state ~= "play" or not placed then
    lobly.save("1 new")
    return
  end
  local cells = {}
  for i = 1, CELLS do
    cells[i] = (mines[i] and 1 or 0) + (open[i] and 2 or 0) + (flags[i] and 4 or 0)
  end
  lobly.save("1 " .. table.concat(cells))
end

local function restore()
  local cells = (lobly.load() or ""):match("^1 ([0-7]+)$")
  if not cells or #cells ~= CELLS then return end
  new_game()
  for i = 1, CELLS do
    local value = cells:byte(i) - 48
    mines[i] = value & 1 ~= 0 or nil
    open[i] = value & 2 ~= 0 or nil
    flags[i] = value & 4 ~= 0 or nil
  end
  placed = true
end

local function cell_at(x, y)
  if not cell or x < left or y < top_y then return nil end
  local column, row = (x - left) // cell, (y - top_y) // cell
  if column >= COLUMNS or row >= ROWS then return nil end
  return row * COLUMNS + column + 1
end

local function play(action, i)
  action(i)
  if state == "won" then
    lobly.beep(2000, 120)
    lobly.beep(2600, 200)
  elseif state == "lost" then
    lobly.beep(300, 400)
  end
  save()
  lobly.redraw()
end

local function draw_flag(x, y)
  local cx, cy = x + cell // 2, y + cell // 2
  lobly.rect(cx - 7, cy - 13, 3, 26)
  for k = 0, 14 do lobly.rect(cx - 4, cy - 13 + k, 2 * math.min(k, 14 - k) + 2, 1) end
  lobly.rect(cx - 12, cy + 11, 13, 3)
end

local function draw_mine(x, y, color)
  local cx, cy = x + cell // 2, y + cell // 2
  lobly.circle(cx, cy, 10, color)
  lobly.rect(cx - 14, cy - 1, 28, 3, color)
  lobly.rect(cx - 1, cy - 14, 3, 28, color)
end

local function button(label, x, y, w, h, filled, action)
  if filled then lobly.rect(x, y, w, h, "black", 12) else lobly.frame(x, y, w, h, 3, 12) end
  local _, text_h = lobly.text_size(label, "large")
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, "large", "center", filled and "white" or "black")
  buttons[#buttons + 1] = { x = x, y = y, w = w, h = h, action = action }
end

local app = {}

app.start = restore

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header()
  buttons = {}
  cell = (w - 20) // COLUMNS
  left = (w - cell * COLUMNS) // 2
  top_y = top + 50

  local flagged = 0
  for i = 1, CELLS do
    if flags[i] then flagged = flagged + 1 end
  end
  local message = (MINES - flagged) .. " mines left"
  if state == "won" then message = "You found them all!" elseif state == "lost" then message = "That was a mine" end
  lobly.text(message, w // 2, top + 12, "large", "center")

  for i = 1, CELLS do
    local x, y = left + (i - 1) % COLUMNS * cell, top_y + (i - 1) // COLUMNS * cell
    if open[i] then
      local number = count(mines, around(i))
      lobly.frame(x, y, cell, cell, 1)
      if number > 0 then lobly.big(tostring(number), x + cell // 2, y + cell // 2 - 14, 1, "center") end
    elseif i == hit then
      lobly.rect(x, y, cell, cell)
      draw_mine(x, y, "white")
    else
      lobly.rect(x, y, cell, cell, "light")
      lobly.frame(x, y, cell, cell, 2)
      if flags[i] then
        draw_flag(x, y)
        if state == "lost" and not mines[i] then lobly.line(x + 6, y + 6, x + cell - 6, y + cell - 6, 3) end
      elseif state ~= "play" and mines[i] then
        draw_mine(x, y, "black")
      end
    end
  end

  local half = (w - 48 - 12) // 2
  button("New game", 24, h - 76, half, 60, false, function()
    new_game()
    save()
    lobly.redraw(true)
  end)
  button(flag_mode and "Flags: on" or "Flags: off", 24 + half + 12, h - 76, half, 60, flag_mode, function()
    flag_mode = not flag_mode
    lobly.redraw()
  end)
end

function app.tap(x, y)
  for _, b in ipairs(buttons) do
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      b.action()
      return
    end
  end
  local i = cell_at(x, y)
  if i and state == "play" then play(choose, i) end
end

function app.hold(x, y)
  local i = cell_at(x, y)
  if i and state == "play" and not open[i] then
    lobly.beep(2400, 30)
    play(toggle_flag, i)
  end
end

app.stop = save

return app
