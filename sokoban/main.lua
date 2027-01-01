-- Sokoban: push every box onto a marked spot. You can push one box at a time,
-- never pull. tools/make_sokoban.py makes the levels and checks that each one can
-- be solved; the number after each is its fewest pushes.

-- Walls #, floor space, spots ., boxes $, boxes on spots *, you @, you on a spot +
local LEVELS = [[
#######/# .  .#/#     #/#@$  ##/##$#  #/ #    #/ ###### 8
######/#@  .#/#$ # #/#    #/# $  #/#.  ##/##### 8
#######/#.@$ .#/# # $##/#     #/#     #/####### 8
#######/#  .$+#/#  $ ##/##  ###/#     #/####### 8
#######/#+$   #/# #$  #/#     #/#  #. #/####### 8
 #####/##   #/#.   #/#.   #/# $$ #/# #@ #/###### 8
#####/#   ##/#.#$ #/#. $@#/#    #/#    #/###### 8
 ####/##  ##/#  ..#/#    #/# $$ #/# @# #/###### 8
#######/#  ## #/#. .  #/#@$ $ #/# ##  #/##### #/    ### 8
#######/#  .  #/#   $ #/#. #@ #/# # $##/#     #/####### 8
#######/# @#  #/##$   #/#  $# #/#    ##/#  . .#/####### 8
#####/#.. ##/#    #/#    #/# $$ #/# @  #/###### 8
######/# . @#/#   $##/#  $  #/# #  .#/#  #  #/####### 8
#######/#  $+ #/#     #/#   $##/#.#   #/#   # #/####### 9
#######/#. .  #/#     #/#     #/#  $$ #/#   @ #/####### 9
#######/#   @ #/# #$$##/# #   #/#     #/#.   .#/####### 9
######/# .  #/#+ # #/#$$  #/#  ###/#    #/###### 9
######/#. @ #/## $##/#.  ##/#  $ #/#    #/###### 10
####/# .####/#  @# #/#  $  #/#   # #/#   $.#/####### 10
#######/#   . #/#     #/#.  # #/#$  $ #/#@ ## #/####### 10
########/# # # .#/#@$   $#/# #.   #/##  #  #/#  $  .#/######## 14
 ######/##@#  ##/#.$ . .#/#$    ##/#  $# ##/#   #  #/## #   #/ ####### 14
########/# #   .#/# $    #/# # $# #/# #$+.##/#      #/######## 14
#######/# #   ##/#  # $@#/# $   ##/#      #/##$.  ##/ #  .. #/ ####### 14
#######/#     #/#  #$##/#.  $ #/#     #/# . $ #/#.##@##/###### 14
 #####/##.$ ###/# $@$  #/#  #   #/#      #/#  ..###/###### 14
#######/#  .#@##/#  . $.#/#   $  #/#  # $##/#     #/####### 14
#######/#  ## #/#  .$+#/# $ $ #/#  ## #/#.# ###/#   #/##### 14
########/#   .$@#/#   # ##/# $###.#/# $    #/#    . #/#     ##/####### 15
########/#..@$  #/##  $  #/#   $  #/#  ##  #/## # . #/#   # ##/####### 15
#### ###/#  ### #/#.$##  #/#  #   #/#.  $ ##/#    $+#/######## 15
#######/#     #/# $$  #/# #   #/#@$  .#/##   ##/ #.  .#/ ###### 15
########/#   .#+#/#    #$#/# $  $ #/#   #  #/#    . #/#     ##/####### 15
########/#  #   #/##  ## #/#  $ . #/#.@$ $ #/#.  #  #/######## 15
  ######/ ## #. #/ #     #/##$    #/# $  # #/#@$.#  #/## .# ##/ ###### 15
########/# .  $@#/#  $$ ##/#   ###/#.  #.##/#      #/##     #/ ####### 16
########/# #.## #/#  +$  #/#.  $  #/##  $  #/ ####  #/    #### 16
#######/#..   ##/#      #/# $    #/# ## $ #/###+$  #/  ###### 16
#######/#    .#/#     #/##  $ #/#.$#$##/# @   #/# .   #/####### 16
 #######/##@ .  #/# $    #/#$ $#  #/# #  # #/# #  # #/#.   #.#/######## 24
#########/#     # #/##   .# #/# $ # . #/##@$#   #/# $$.. ##/#       #/######### 20
 #######/##     #/#. ## ##/#  #+$##/# #.$$ #/#      #/#   $  #/#.  ## #/######## 20
##### ###/# #.### #/# #  #  #/#@$. . ##/# $ $  ##/### .$# #/  ##    #/   ###### 20
########/#  #  .#/## $ $ #/#   $. #/#    # #/##.. #$#/#    #@#/######## 20
 ########/##      #/# # # $ #/#    #@##/##.  #$ #/#   #  ##/# . $.  #/## $  . #/ ######## 20
########/# . .  #/#  #   #/# #    #/# #$ # #/#.$@$  #/#  $.# #/######## 20
#########/#    #  #/#.  $$$ #/##   #  #/##    $@#/# .   ###/## . #  #/ ###.   #/   ###### 21
 ########/ #.     #/ ###  .##/## $    #/#   #  .#/## $#$  #/#@$  .  #/######### 21
########/#    # #/#  $ $ #/#.$ #  #/#      #/#$  .  #/#@# ..##/####### 21
########/#+ $ # ##/#$#  $  #/#.#  $  #/#  ##   #/#  #  . #/#    #. #/######### 21
#########/# #@ ## #/# #$. $ #/# $ ##  #/#    .  #/#  .    #/#  .$   #/######### 22
#########/# . #   #/##    # #/#    #.##/##.  #  #/#  $$$  #/##    $+#/ ######## 22
#########/#   #@  #/#  # $###/#   $   #/# #    ##/#..$$.###/#  #  . #/######### 22
#######/#  .$+##/# .$#  #/#    ###/# $    #/###.$  #/#   #  #/#  ### #/#### ### 23
  ######/###@##.#/#  $ #.#/# $   .#/# $  . #/# #  $ #/#   # ##/####### 23
########/# .#   #/##  .  #/##.$   #/# ##   #/# $ $  #/#+$    #/######## 23
########/# . .# #/# $  $@#/#   #  #/# #  $##/#.     #/##   $##/#  .   #/######## 25
######/#@   ###/#$ #.# #/#.$ $# #/#.##   #/#   $  #/#.   ###/#      #/######## 26
 ########/ # $   .#/## .    #/#   . ###/#.  # $@#/###  $$ #/  ####  #/     ## #/      ### 28
########/#  #   #/#.   ..#/#    # #/# $ #@##/#  .$$ #/## $   #/ ## #  #/  ###### 28
]]

local TIERS = {
  { name = "Warm-up", note = "2 boxes", from = 1, to = 20 },
  { name = "Tricky", note = "3 boxes", from = 21, to = 40 },
  { name = "Tough", note = "4 boxes", from = 41, to = 60 },
}
local STEPS = { u = { 0, -1 }, r = { 1, 0 }, d = { 0, 1 }, l = { -1, 0 } }

local levels = {} -- each { rows, pushes }
for line in LEVELS:gmatch("[^\n]+") do
  local rows, pushes = line:match("^(.*) (%d+)$")
  local list = {}
  for row in rows:gmatch("[^/]+") do list[#list + 1] = row end
  levels[#levels + 1] = { rows = list, pushes = math.tointeger(tonumber(pushes)) }
end

local number = 0 -- the open level, 0 before the first
local width, height = 0, 0
local wall, spot = {}, {} -- by cell index
local box = {} -- by cell index
local px, py -- you
local moves = "" -- u, r, d, l; a capital letter for a move that pushed a box
local best = {} -- the fewest moves of each solved level
local view = "home" -- "home" or "game"
local message
local areas = {}

local function at(x, y) return y * width + x end

local function solved()
  for i in pairs(box) do
    if not spot[i] then return false end
  end
  return true
end

local function pushes()
  local count = 0
  for c in moves:gmatch("%u") do count = count + 1 end
  return count
end

local function solved_count()
  local count = 0
  for i = 1, #levels do
    if best[i] then count = count + 1 end
  end
  return count
end

local function first_unsolved(from)
  for i = from, #levels do
    if not best[i] then return i end
  end
  for i = 1, from - 1 do
    if not best[i] then return i end
  end
end

-- Version 1: the open level and its moves, then the best of each level
local function save()
  local list = {}
  for i = 1, #levels do list[i] = tostring(best[i] or 0) end
  lobly.save(string.format("1 %d %s\n%s", number, moves:sub(1, 6000), table.concat(list, ",")))
end

-- One move; false when the way is blocked
local function step(letter)
  local d = STEPS[letter]
  local nx, ny = px + d[1], py + d[2]
  local next_cell = at(nx, ny)
  if wall[next_cell] then return false end
  if box[next_cell] then
    local beyond = at(nx + d[1], ny + d[2])
    if wall[beyond] or box[beyond] then return false end
    box[next_cell], box[beyond] = nil, true
    moves = moves .. letter:upper()
  else
    moves = moves .. letter
  end
  px, py = nx, ny
  return true
end

local function load_level(n, played)
  number, message = n, nil
  local rows = levels[n].rows
  width, height = 0, #rows
  for _, row in ipairs(rows) do width = math.max(width, #row) end
  wall, spot, box, moves = {}, {}, {}, ""
  for y, row in ipairs(rows) do
    for x = 1, width do
      local c = row:sub(x, x)
      local i = at(x - 1, y - 1)
      if c == "#" then wall[i] = true end
      if c == "." or c == "*" or c == "+" then spot[i] = true end
      if c == "$" or c == "*" then box[i] = true end
      if c == "@" or c == "+" then px, py = x - 1, y - 1 end
    end
  end
  -- Outside the walls counts as wall, so nothing can walk off the level
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      if (rows[y + 1]:sub(x + 1, x + 1) or "") == "" then wall[at(x, y)] = true end
    end
  end
  for letter in (played or ""):gmatch("%a") do
    if not step(letter:lower()) then break end
  end
end

local function load()
  local saved = lobly.load() or ""
  local n, played, list = saved:match("^1 (%d+) (%a*)\n([%d,]*)$")
  if not n then return end
  local i = 0
  for value in list:gmatch("%d+") do
    i = i + 1
    local v = math.tointeger(tonumber(value))
    if v and v > 0 and i <= #levels then best[i] = v end
  end
  n = math.tointeger(tonumber(n))
  if n and n >= 1 and n <= #levels then load_level(n, played) end
end

local function show(name)
  return function()
    view, message = name, nil
    lobly.redraw(true)
  end
end

local function open_level(n)
  if n ~= number then
    load_level(n)
    save()
  end
  view = "game"
  lobly.redraw(true)
end

local function finish_move()
  if solved() then
    local count = #moves
    if not best[number] or count < best[number] then best[number] = count end
    lobly.beep(2000, 100)
    lobly.beep(2600, 180)
  end
  save()
  lobly.redraw(solved())
end

local function move(letter)
  if view ~= "game" or solved() then return end
  if step(letter) then finish_move() end
end

local function undo()
  if view ~= "game" or moves == "" then return end
  local played = moves:sub(1, -2)
  load_level(number, played)
  save()
  lobly.redraw()
end

local function restart()
  if moves == "" then return end
  load_level(number)
  save()
  lobly.redraw(true)
end

-- A walk to a free cell without pushing anything, the shortest one
local function walk_to(tx, ty)
  local goal = at(tx, ty)
  if wall[goal] or box[goal] then return false end
  local start = at(px, py)
  local from = { [start] = "" }
  local queue, head = { { px, py } }, 1
  while head <= #queue do
    local x, y = queue[head][1], queue[head][2]
    head = head + 1
    local here = at(x, y)
    if here == goal then
      local path = {}
      while here ~= start do
        local letter = from[here]
        table.insert(path, 1, letter)
        local d = STEPS[letter]
        x, y = x - d[1], y - d[2]
        here = at(x, y)
      end
      for _, letter in ipairs(path) do step(letter) end
      return true
    end
    for letter, d in pairs(STEPS) do
      local nx, ny = x + d[1], y + d[2]
      local n = at(nx, ny)
      if nx >= 0 and ny >= 0 and nx < width and ny < height and not wall[n] and not box[n] and from[n] == nil then
        from[n] = letter
        queue[#queue + 1] = { nx, ny }
      end
    end
  end
  return false
end

local function area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end

local function button(label, x, y, w, h, action, filled, font)
  font = font or "medium"
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local _, text_h = lobly.text_size(label, font)
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
  area(x, y, w, h, action)
end

-- A line of round dots, in any color
local function stroke(x1, y1, x2, y2, r, color)
  local count = math.max(math.abs(x2 - x1), math.abs(y2 - y1)) // 2 + 1
  for k = 0, count do lobly.circle(x1 + (x2 - x1) * k // count, y1 + (y2 - y1) * k // count, r, color) end
end

-- The pieces, each in a square of `s` with its top left at x, y
local function draw_wall(x, y, s)
  -- Gray, so that the boxes and you stand out
  lobly.rect(x, y, s, s, "gray")
  -- Mortar between bricks
  local half = s // 2
  lobly.rect(x, y + half - 1, s, 2, "white")
  lobly.rect(x + s // 3, y + 2, 2, half - 4, "white")
  lobly.rect(x + 2 * s // 3, y + half + 2, 2, half - 4, "white")
end

local function draw_spot(x, y, s)
  local cx, cy = x + s // 2, y + s // 2
  lobly.circle(cx, cy, s // 6)
  lobly.circle(cx, cy, s // 6 - 3, "white")
end

local function draw_box(x, y, s, on_spot)
  local inset = math.max(3, s // 12)
  local bx, by, bs = x + inset, y + inset, s - 2 * inset
  if on_spot then
    -- Done: filled, with a white tick
    lobly.rect(bx, by, bs, bs, "black", 4)
    local pen = math.max(2, s // 16)
    stroke(bx + bs // 4, by + bs // 2, bx + bs * 2 // 5, by + bs * 3 // 4 - 2, pen, "white")
    stroke(bx + bs * 2 // 5, by + bs * 3 // 4 - 2, bx + bs * 3 // 4, by + bs // 4 + 2, pen, "white")
  else
    -- A crate: a frame with a cross of boards
    lobly.frame(bx, by, bs, bs, 3, 4)
    local b = math.max(4, bs // 6)
    lobly.frame(bx + b, by + b, bs - 2 * b, bs - 2 * b, 2, 2)
    lobly.line(bx + b, by + b, bx + bs - b, by + bs - b, 2)
    lobly.line(bx + b, by + bs - b, bx + bs - b, by + b, 2)
  end
end

local function draw_player(x, y, s)
  local cx, cy, r = x + s // 2, y + s // 2, s * 9 // 25
  lobly.circle(cx, cy, r)
  local eye = math.max(2, s // 14)
  lobly.circle(cx - r // 3, cy - r // 5, eye, "white")
  lobly.circle(cx + r // 3, cy - r // 5, eye, "white")
  lobly.rect(cx - r // 3, cy + r // 3, 2 * (r // 3), math.max(2, s // 20), "white", 1)
end

-- A small level picture: a wall, a crate and a spot
local function emblem(x, y, s)
  draw_wall(x, y, s)
  draw_box(x + s, y, s)
  draw_spot(x + 2 * s, y, s)
end

-- Home: how far each part has got, the level to go back to, and every level
local function draw_home(top)
  local w, h = lobly.size()
  local y = top + 20
  emblem(24, y, 32)
  lobly.text(string.format("%d of %d levels solved", solved_count(), #levels), 136, y + 4, "large")
  y = y + 56
  if number > 0 and not solved() then
    local label = moves == "" and string.format("Play level %d", number)
      or string.format("Resume level %d   ·   %d moves", number, #moves)
    button(label, 24, y, w - 48, 60, function() open_level(number) end, true, "large")
  else
    local n = first_unsolved(number > 0 and number or 1)
    if n then
      button(string.format("Play level %d", n), 24, y, w - 48, 60, function() open_level(n) end, true, "large")
    else
      lobly.text("Every level solved!", w // 2, y + 16, "large", "center")
    end
  end
  y = y + 84
  local cell, gap = 40, 5
  local left = (w - 10 * cell - 9 * gap) // 2
  for _, tier in ipairs(TIERS) do
    local done = 0
    for i = tier.from, tier.to do
      if best[i] then done = done + 1 end
    end
    lobly.text(tier.name, left, y, "large")
    local name_w = lobly.text_size(tier.name, "large")
    lobly.text(tier.note, left + name_w + 12, y + 7, "small")
    lobly.text(string.format("%d/%d", done, tier.to - tier.from + 1), w - left, y + 4, "medium", "right")
    y = y + 38
    for i = tier.from, tier.to do
      local k = i - tier.from
      local x, cy = left + k % 10 * (cell + gap), y + k // 10 * (cell + gap)
      local color = "black"
      if best[i] then
        lobly.rect(x, cy, cell, cell, "black", 6)
        color = "white"
      elseif i == number then
        lobly.frame(x, cy, cell, cell, 4, 6)
      else
        lobly.frame(x, cy, cell, cell, 1, 6)
      end
      local label = tostring(i)
      local _, text_h = lobly.text_size(label, "small")
      lobly.text(label, x + cell // 2, cy + (cell - text_h) // 2, "small", "center", color)
      area(x, cy, cell, cell, function() open_level(i) end)
    end
    y = y + 2 * (cell + gap) + 14
  end
  lobly.rect(left, y, 22, 22, "black", 4)
  lobly.text("Solved", left + 30, y + 1, "small")
  lobly.frame(left + 120, y, 22, 22, 4, 4)
  lobly.text("Open", left + 150, y + 1, "small")
end

local board = { x = 0, y = 0, s = 0 }

local function draw_game(top)
  local w, h = lobly.size()
  button("Levels", 16, top + 8, 104, 44, show("home"))
  lobly.text(string.format("Level %d", number), w // 2, top + 16, "large", "center")
  if best[number] then lobly.text(string.format("Best %d", best[number]), w - 20, top + 22, "small", "right") end

  -- The board, as large as fits
  local room_top, room_h = top + 64, h - 250 - (top + 64)
  local s = math.min(56, (w - 24) // width, room_h // height)
  local bx, by = (w - s * width) // 2, room_top + (room_h - s * height) // 2
  board = { x = bx, y = by, s = s }
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      local i, cx, cy = at(x, y), bx + x * s, by + y * s
      local inside = (levels[number].rows[y + 1]:sub(x + 1, x + 1) or "") ~= ""
      if wall[i] and inside then
        draw_wall(cx, cy, s)
      elseif not wall[i] then
        if spot[i] and not box[i] then draw_spot(cx, cy, s) end
        if box[i] then draw_box(cx, cy, s, spot[i]) end
      end
    end
  end
  draw_player(bx + px * s, by + py * s, s)

  local y = h - 244
  if solved() then
    local text = string.format("Solved in %d moves", #moves)
    if best[number] == #moves then text = text .. ", your best" end
    lobly.text(text, w // 2, y, "large", "center")
    local n = first_unsolved(number)
    local half = (w - 48 - 12) // 2
    button("Play again", 24, h - 88, half, 64, restart, false, "large")
    if n and n ~= number then
      button("Next level", 24 + half + 12, h - 88, half, 64, function() open_level(n) end, true, "large")
    else
      button("Levels", 24 + half + 12, h - 88, half, 64, show("home"), true, "large")
    end
    return
  end
  lobly.text(message or string.format("Moves %d   ·   Pushes %d   ·   Fewest pushes %d", #moves, pushes(),
    levels[number].pushes), w // 2, y + 4, "small", "center")

  -- A cross of arrows, with Undo and Restart beside it
  local key, gap = 64, 6
  local cx, top_y = w // 2, h - 3 * key - 2 * gap - 14
  local function arrow(letter, x, y)
    lobly.frame(x, y, key, key, 2, 10)
    local m, q = key // 2, key // 5
    local ax, ay = x + m, y + m
    local d = STEPS[letter]
    -- The point, then the two sides of the head
    local tipx, tipy = ax + d[1] * q, ay + d[2] * q
    local side1x, side1y = ax - d[1] * q + d[2] * q, ay - d[2] * q + d[1] * q
    local side2x, side2y = ax - d[1] * q - d[2] * q, ay - d[2] * q - d[1] * q
    lobly.line(tipx, tipy, side1x, side1y, 4)
    lobly.line(tipx, tipy, side2x, side2y, 4)
    area(x, y, key, key, function() move(letter) end)
  end
  arrow("u", cx - key // 2, top_y)
  arrow("l", cx - key // 2 - key - gap, top_y + key + gap)
  arrow("r", cx + key // 2 + gap, top_y + key + gap)
  arrow("d", cx - key // 2, top_y + 2 * (key + gap))
  local side_w = cx - key // 2 - key - gap - 24 - 12
  button("Undo", 24, top_y + key + gap, side_w, key, undo, false, "large")
  button("Restart", w - 24 - side_w, top_y + key + gap, side_w, key, restart, false, "medium")
end

local app = {}

function app.start()
  load()
  view = "home"
end

function app.draw()
  local top = lobly.header("Sokoban")
  areas = {}
  if view == "game" and number > 0 then draw_game(top) else draw_home(top) end
end

function app.tap(x, y)
  for i = #areas, 1, -1 do
    local a = areas[i]
    if x >= a[1] and x < a[1] + a[3] and y >= a[2] and y < a[2] + a[4] then
      a[5]()
      return
    end
  end
  -- On the board: next to you is a step or a push, further away a walk there
  if view == "game" and number > 0 and not solved() and board.s > 0 then
    local gx, gy = (x - board.x) // board.s, (y - board.y) // board.s
    if x < board.x or y < board.y or gx >= width or gy >= height then return end
    local dx, dy = gx - px, gy - py
    if math.abs(dx) + math.abs(dy) == 1 then
      move(dx == 1 and "r" or dx == -1 and "l" or dy == 1 and "d" or "u")
    elseif walk_to(gx, gy) then
      finish_move()
    end
  end
end

function app.swipe(direction)
  move(({ left = "l", right = "r", up = "u", down = "d" })[direction])
end

function app.button(name)
  if view ~= "game" then return end
  if name == "previous" then
    undo()
  elseif name == "confirm" and solved() then
    local n = first_unsolved(number)
    if n then open_level(n) end
  end
end

return app
