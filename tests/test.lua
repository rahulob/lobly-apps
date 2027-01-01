-- Tests for the app logic. Run from the repository's root: lua tests/test.lua

local saved
local noop = function() end
lobly = setmetatable({
  size = function() return 480, 800 end,
  header = function() return 92 end,
  text_size = function(s, font) return #s * (type(font) == "number" and font * 12 or 12), 24 end,
  save = function(s) assert(#s <= 8192) saved = s return true end,
  load = function() return saved end,
  millis = function() return 0 end,
  time = function() return 1800000000 end,
}, { __index = function() return noop end })

-- A local variable that the app's functions use, by name
local function find(app, name)
  local seen = {}
  local function search(f)
    if seen[f] then return nil end
    seen[f] = true
    for i = 1, 200 do
      local key, value = debug.getupvalue(f, i)
      if not key then return nil end
      if key == name then return value, f, i end
      if type(value) == "function" and debug.getinfo(value).what == "Lua" then
        local found, owner, index = search(value)
        if owner then return found, owner, index end
      end
    end
  end
  for _, f in pairs(app) do
    local value, owner, index = search(f)
    if owner then return value, owner, index end
  end
  error("no local named " .. name)
end
local function set(app, name, value)
  local _, owner, index = find(app, name)
  debug.setupvalue(owner, index, value)
end
local function open(id, keep)
  if not keep then saved = nil end
  local app = dofile(id .. "/main.lua")
  if app.start then app.start() end
  app.draw()
  return app
end
local function same(got, want, what)
  if got ~= want then error(string.format("%s: got %s, want %s", what, got, want), 2) end
end

-- Calculator
do
  local app = open("calculator")
  local press = find(app, "press")
  local function result(keys)
    press("C")
    for key in keys:gmatch("%S+") do press(key) app.draw() end
    return find(app, "problem") or find(app, "entry")
  end
  for keys, want in pairs({
    ["1 + 2 × 3 ="] = "7", ["8 ÷ 4 ÷ 2 ="] = "1", [". 1 + . 2 ="] = "0.3", ["5 ÷ 0 ="] = "Can't divide by 0",
    ["9 − 1 2 ="] = "-3", ["2 + × 4 ="] = "8", ["5 + ="] = "5", ["2 × 3 = + 1 ="] = "7", ["2 × 3 = 4"] = "4",
    ["5 0 %"] = "0.5", ["1 2 Del"] = "1", ["7 ± × 2 ="] = "-14", ["1 ÷ 3 ="] = "0.3333333333",
    ["9 9 9 9 9 9 9 9 9 9 9 9 9 9"] = "999999999999", ["1 . 5 . 2"] = "1.52", ["0 0 7"] = "7", ["="] = "0",
    ["9 9 9 9 9 9 × 9 9 9 9 9 9 ="] = "9.99998e11", ["5 − 5 ="] = "0", ["3 = 5 + 1 ="] = "6",
    ["1 2 3 4 5 6 7 8 + 1 ="] = "12345679", ["1 ÷ 0 = 4 + 4 ="] = "8", ["1 ÷ 3 = × 3 ="] = "1",
  }) do
    same(result(keys), want, keys)
  end
end

-- 2048
do
  local app = open("2048")
  local move = find(app, "move")
  local function slide(direction, cells)
    set(app, "board", cells)
    set(app, "add_tile", noop)
    move(direction)
    return table.concat(find(app, "board"), ",")
  end
  same(slide("left", { 2, 2, 2, 2, 0, 4, 0, 4, 2, 0, 2, 4, 8, 4, 2, 0 }), "4,4,0,0,8,0,0,0,4,4,0,0,8,4,2,0", "left")
  same(slide("right", { 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }), "0,0,2,4,0,0,0,0,0,0,0,0,0,0,0,0", "right")
  same(slide("up", { 2, 0, 0, 0, 2, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0 }), "4,0,0,0,4,0,0,0,0,0,0,0,0,0,0,0", "up")
  same(slide("down", { 2, 0, 0, 0, 2, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0 }), "0,0,0,0,0,0,0,0,4,0,0,0,4,0,0,0", "down")
  for _ = 1, 30 do
    app = open("2048")
    for _ = 1, 2000 do
      app.swipe(({ "left", "up", "right", "down" })[math.random(4)])
      app.draw()
      if find(app, "over") then break end
    end
    assert(find(app, "over"), "a random game ends")
    local board = table.concat(find(app, "board"), ",")
    app.stop()
    same(table.concat(find(open("2048", true), "board"), ","), board, "2048 restores")
  end
end

-- Minesweeper
for _ = 1, 200 do
  local app = open("minesweeper")
  local choose = find(app, "choose")
  choose(math.random(120))
  local mines = find(app, "mines")
  local n = 0
  for _ in pairs(mines) do n = n + 1 end
  same(n, 18, "mines")
  same(find(app, "state") ~= "lost", true, "the first tap is safe")
  find(app, "toggle_flag")(next(mines))
  app.draw()
  app.stop()
  if find(app, "state") == "play" then
    local again = open("minesweeper", true)
    for i = 1, 120 do
      same(find(again, "mines")[i], mines[i], "mine restores")
      same(find(again, "open")[i], find(app, "open")[i], "open restores")
      same(find(again, "flags")[i], find(app, "flags")[i], "flag restores")
    end
  end
  for i = 1, 120 do
    if not mines[i] then choose(i) end
  end
  same(find(app, "state"), "won", "opening every safe square wins")
  app.draw()
end

-- Sudoku
for _, level in ipairs({ "easy", "medium", "hard" }) do
  for _ = 1, 100 do
    local app = open("sudoku")
    set(app, "level", level)
    find(app, "new_game")()
    local solution, given, digits = find(app, "solution"), find(app, "given"), find(app, "digits")
    for unit = 0, 8 do
      local row, column, box = 0, 0, 0
      for k = 0, 8 do
        row = row | 1 << solution[unit * 9 + k + 1]
        column = column | 1 << solution[k * 9 + unit + 1]
        box = box | 1 << solution[(unit // 3 * 3 + k // 3) * 9 + unit % 3 * 3 + k % 3 + 1]
      end
      same(row, 1022, "row") same(column, 1022, "column") same(box, 1022, "box")
    end
    app.stop()
    local before = saved
    open("sudoku", true).stop()
    same(saved, before, "sudoku restores")
    local enter = find(app, "enter")
    for i = 1, 81 do
      if not given[i] then
        set(app, "selected", i)
        enter(solution[i])
        same(digits[i], solution[i], "digit")
      end
    end
    same(find(app, "solved"), true, "solved")
    app.draw()
  end
end

-- Every app: taps, holds and swipes anywhere never fail
for _, id in ipairs({ "pomodoro", "calculator", "2048", "minesweeper", "sudoku", "dice" }) do
  for _ = 1, 20 do
    local app = open(id)
    for _ = 1, 300 do
      local x, y = math.random(0, 479), math.random(0, 799)
      local action = math.random(10)
      if action == 1 and app.hold then
        app.hold(x, y)
      elseif action == 2 and app.swipe then
        app.swipe("left")
      elseif action == 3 and app.button then
        app.button("confirm")
      elseif app.tap then
        app.tap(x, y)
      end
      if app.tick then app.tick() end
      app.draw()
    end
    if app.stop then app.stop() end
    open(id, true)
  end
end
print("All tests passed")
