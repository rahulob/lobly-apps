-- 2048: swipe to slide the tiles. Equal tiles that meet become one.

local SIZE = 4
local board = {} -- 16 numbers, 0 is empty
local score, best = 0, 0
local previous -- the board and score before the last move, for Undo
local over, won, told = false, false, false
local buttons = {}

local function save()
  lobly.save(string.format("1 %d %d %d %s", score, best, told and 1 or 0, table.concat(board, ",")))
end

local function add_tile()
  local empty = {}
  for i = 1, SIZE * SIZE do
    if board[i] == 0 then empty[#empty + 1] = i end
  end
  if #empty > 0 then board[empty[math.random(#empty)]] = math.random(10) == 1 and 4 or 2 end
end

local function can_move()
  for i = 1, SIZE * SIZE do
    if board[i] == 0 then return true end
    if i % SIZE ~= 0 and board[i] == board[i + 1] then return true end
    if i <= SIZE * (SIZE - 1) and board[i] == board[i + SIZE] then return true end
  end
  return false
end

local function new_game()
  for i = 1, SIZE * SIZE do board[i] = 0 end
  score, previous, over, won, told = 0, nil, false, false, false
  add_tile()
  add_tile()
end

-- The cells of one row or column, starting at the side the tiles move to
local function lane(direction, n)
  local cells = {}
  for k = 1, SIZE do
    local along = (direction == "left" or direction == "up") and k or SIZE + 1 - k
    if direction == "left" or direction == "right" then
      cells[k] = (n - 1) * SIZE + along
    else
      cells[k] = (along - 1) * SIZE + n
    end
  end
  return cells
end

local function move(direction)
  local before = table.move(board, 1, SIZE * SIZE, 1, {})
  local gained, changed = 0, false
  for n = 1, SIZE do
    local cells, row, joined = lane(direction, n), {}, false
    for _, cell in ipairs(cells) do
      local value = before[cell]
      if value ~= 0 then
        if row[#row] == value and not joined then
          row[#row] = value * 2
          gained = gained + value * 2
          joined = true
          if value * 2 == 2048 and not told then won, told = true, true end
        else
          row[#row + 1] = value
          joined = false
        end
      end
    end
    for k, cell in ipairs(cells) do
      board[cell] = row[k] or 0
      if board[cell] ~= before[cell] then changed = true end
    end
  end
  if not changed then return false end
  previous = { board = before, score = score }
  score = score + gained
  best = math.max(best, score)
  add_tile()
  over = not can_move()
  return true
end

local function undo()
  if not previous then return end
  board, score, previous = previous.board, previous.score, nil
  over, won = false, false
end

local function restore()
  local s, b, t, cells = (lobly.load() or ""):match("^1 (%d+) (%d+) (%d) ([%d,]+)$")
  if not s then return false end
  local loaded = {}
  for value in cells:gmatch("%d+") do loaded[#loaded + 1] = math.tointeger(tonumber(value)) end
  if #loaded ~= SIZE * SIZE then return false end
  board, score, best, told = loaded, math.tointeger(tonumber(s)), math.tointeger(tonumber(b)), t == "1"
  over = not can_move()
  return true
end

local function button(label, x, y, w, h, action)
  lobly.frame(x, y, w, h, 3, 12)
  local _, text_h = lobly.text_size(label, "large")
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, "large", "center")
  buttons[#buttons + 1] = { x = x, y = y, w = w, h = h, action = action }
end

local app = {}

function app.start()
  if not restore() then new_game() end
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header()
  buttons = {}

  lobly.text("Score", 24, top + 16, "medium")
  lobly.big(tostring(score), 24, top + 38, 2)
  lobly.text("Best", w - 24, top + 16, "medium", "right")
  lobly.big(tostring(best), w - 24, top + 38, 2, "right")

  local gap, left = 8, 24
  local cell = (w - left * 2 - gap * (SIZE - 1)) // SIZE
  local y0 = top + 112
  for i = 1, SIZE * SIZE do
    local x = left + (i - 1) % SIZE * (cell + gap)
    local y = y0 + (i - 1) // SIZE * (cell + gap)
    local value = board[i]
    if value >= 128 then
      lobly.rect(x, y, cell, cell, "black", 10)
    else
      if value >= 8 then lobly.rect(x, y, cell, cell, "light", 10) end
      lobly.frame(x, y, cell, cell, value == 0 and 1 or 3, 10)
    end
    if value > 0 then
      local text = tostring(value)
      local scale = #text > 3 and 2 or 3
      if #text > 4 then scale = 1 end
      lobly.big(text, x + cell // 2, y + cell // 2 - scale * 57 // 4, scale, "center", value >= 128 and "white" or "black")
    end
  end

  local y = y0 + SIZE * (cell + gap) + 8
  local message = "Swipe to slide the tiles"
  if over then message = "No moves left" elseif won then message = "You made 2048!" end
  lobly.text(message, w // 2, y, "large", "center")

  local half = (w - left * 2 - 12) // 2
  button("New game", left, h - 84, half, 60, function()
    new_game()
    lobly.redraw(true)
  end)
  button("Undo", left + half + 12, h - 84, half, 60, function()
    undo()
    lobly.redraw()
  end)
end

function app.swipe(direction)
  if over then return end
  won = false
  if move(direction) then
    if over or won then lobly.beep(won and 2600 or 400, 200) end
    save()
    lobly.redraw()
  end
end

function app.tap(x, y)
  for _, b in ipairs(buttons) do
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      b.action()
      save()
      return
    end
  end
end

app.stop = save

return app
