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

-- The word games: no puzzle comes back before all were played, and saves carry over
for id, count in pairs({ dailyword = 1942, ladder = 2000 }) do
  local app = open(id)
  local words = find(app, "words")
  saved = nil
  words.load()
  for _ = 1, 2 do
    local seen, last = {}, nil
    for _ = 1, count do
      last = words.pick(count)
      assert(last >= 1 and last <= count and not seen[last], "a puzzle came back")
      seen[last] = true
      words.keep("won", "")
      if math.random(20) == 1 then words.load() end
    end
  end
  same(words.score(), string.format("Played %d   Won %d   In a row %d", 2 * count, 2 * count, 2 * count), "score")

  saved = "1 wl.p\n2 cranecrane\n4 " .. (id == "ladder" and find(app, "solution_of")(4)[1] or "crane") .. "\n"
  app = open(id, true)
  same(find(app, "puzzle"), 4, "the open day of 1.0.0 goes on")
  same(#(find(app, id == "ladder" and "steps" or "tries")), 1, "with its words")
  same(find(app, "words").score(), "Played 2   Won 1   In a row 0", "the score of 1.0.0")
  find(app, "give_up")()
  same(find(app, "words").score(), "Played 3   Won 1   In a row 0", "giving up")
  app.draw()
  app = open(id, true)
  same(find(app, "state"), "play", "a finished game makes way for a new one")
  assert(find(app, "puzzle") ~= 1 and find(app, "puzzle") ~= 2 and find(app, "puzzle") ~= 4, "played in 1.0.0")
  local before = find(app, "puzzle")
  same(find(open(id, true), "puzzle"), before, "an unfinished game stays")
end

-- Word Guess
do
  local app = open("dailyword")
  local judge, is_word, answer_of = find(app, "judge"), find(app, "is_word"), find(app, "answer_of")
  local press, enter = find(app, "press"), find(app, "enter")
  same(table.concat(judge("speed", "erase"), " "), "near miss near near miss", "double letter")
  same(table.concat(judge("allay", "llama"), " "), "near hit near near miss", "used up letter")
  local seen = {}
  for number = 1, 1942 do
    local answer = answer_of(number)
    assert(is_word(answer) and not seen[answer], answer)
    seen[answer] = true
  end
  same(is_word("zzzzz"), false, "no word")
  local function play(word)
    for letter in word:gmatch(".") do press(letter) app.draw() end
    enter()
    app.draw()
  end
  for game = 1, 1000 do
    local answer = find(app, "answer")
    play("zzzzz")
    same(#find(app, "tries"), 0, "not a word")
    for _ = 1, 5 do find(app, "delete")() end
    play(answer == "crane" and "abide" or "crane")
    if game % 3 == 0 then
      for _ = 1, 5 do play(answer == "crane" and "abide" or "crane") end
      same(find(app, "state"), "lost", "lost")
    else
      play(answer)
      same(find(app, "state"), "won", "won")
    end
    find(app, "new_game")()
    same(find(app, "state"), "play", "new game")
  end
end

-- Word Ladder
do
  local app = open("ladder")
  local open_puzzle, is_word = find(app, "open_puzzle"), find(app, "is_word")
  for number = 1, 2000 do
    open_puzzle(number, "")
    local way = find(app, "solution")
    assert(#way >= 5 and #way <= 7, "length")
    for i = 2, #way do
      assert(is_word(way[i]), way[i])
      for place = 1, 4 do
        if way[i]:sub(place, place) ~= way[i - 1]:sub(place, place) then
          set(app, "selected", place)
          find(app, "press")(way[i]:sub(place, place))
          break
        end
      end
      if number % 50 == 0 then app.draw() end
      same(find(app, "steps")[i], way[i], "step")
    end
    same(find(app, "state"), "won", "won")
  end
end

-- Whodunit: one answer, no clue too many, and the same case from the same seed
for level = 1, 3 do
  for _ = 1, 150 do
    local app = open("whodunit")
    find(app, "new_case")(level)
    app.draw()
    local case = find(app, "case")
    assert(#case.clues <= 12, "clues") -- 14 lines fit, and two are not clues
    local before = saved
    local again = open("whodunit", true)
    for i, clue in ipairs(case.clues) do same(find(again, "case").clues[i][1], clue[1], "clue") end
    same(saved, before, "whodunit restores")
    local truth = case.truth
    local picked, accuse = find(app, "picked"), find(app, "accuse")
    picked[1], picked[2], picked[3] = truth.culprit, truth.objects[truth.culprit], truth.places[truth.culprit]
    accuse()
    same(find(app, "solved"), true, "solved")
    app.draw()
  end
end

-- Flashcards: the two decks are the same one, exported by Anki 25.9 in its current and its older format
do
  local cards_dir, clock, files, unpacked = os.tmpname(), 1798826000, {}, nil
  os.remove(cards_dir)
  lobly.time = function() return clock, 19800 end
  lobly.files = function() return files end
  lobly.unpack = function(name, entry, target)
    if entry ~= unpacked then return false, "missing" end
    local from, to = assert(io.open("tests/decks/" .. name:gsub("apkg$", "db"), "rb")), assert(io.open(cards_dir .. target, "wb"))
    to:write(from:read("a"))
    from:close()
    to:close()
    return true
  end
  lobly.read = function(name, offset, length)
    local f = io.open(cards_dir .. name, "rb")
    if not f then return nil end
    f:seek("set", offset)
    local s = f:read(length)
    f:close()
    return s
  end
  lobly.write = function(name, offset, s)
    local f = io.open(cards_dir .. name, offset == 0 and not io.open(cards_dir .. name) and "w+b" or "r+b")
    f:seek("set", offset)
    f:write(s)
    f:close()
    return true
  end
  lobly.remove = function(name) os.remove(cards_dir .. name) return true end

  local function open_deck(app)
    find(app, "open_deck")(find(app, "decks")[1])
    for _ = 1, 100 do
      if find(app, "view") == "deck" then return find(app, "scan") end
      app.tick()
      app.draw()
    end
    error("the deck does not open: " .. tostring(find(app, "message_text")))
  end
  local want = {
    { "What is the capital of France?", "Paris" },
    { "Name three <primary> colours & say why", "• Red\n• Yellow\n• Blue\nThey mix into the rest." },
    { "der Hund", "the dog" }, { "the dog", "der Hund" }, { "uno", "one" }, { "7 × 8", "56" },
    { "\1[...]\2 are the powerhouse of the cell", "\1Mitochondria\2 are the powerhouse of the cell\nBiology, chapter 2" },
    { "Mitochondria are the \1[role]\2 of the cell", "Mitochondria are the \1powerhouse\2 of the cell\nBiology, chapter 2" },
    { "Which flag? [image]", "Norway" }, { "水はどこですか", "Where is the water?" }, { "नमस्ते", "Hello (Hindi)" },
  }
  for name, entry in pairs({ new = "collection.anki21b", old = "collection.anki21" }) do
    unpacked = entry
    files = { { name = name .. ".apkg", size = 10, modified = 1 } }
    local app = open("flashcards")
    local scan = open_deck(app)
    -- Anki's own progress comes along: one review due, one later, one card suspended
    same(scan.new_today .. " " .. scan.learn .. " " .. scan.due_today .. " " .. scan.started, "9 0 1 2", "counts")
    find(app, "start_study")()
    local load_card = find(app, "load_card")
    for i, texts in ipairs(want) do
      local card = load_card(i - 1)
      same(card.question, texts[1], "question " .. i)
      same(card.answer, texts[2], "answer " .. i)
    end
    local function record(i) return find(app, "write_record")((find(app, "record_at")(i))) end
    for choice = 1, 4 do
      local i = find(app, "study").card.i
      local before = record(i)
      find(app, "answer")(choice)
      assert(record(i) ~= before, "an answer is saved")
      find(app, "undo")()
      same(find(app, "study").card.i, i, "undo shows the card again")
      same(record(i), before, "undo")
    end
    local answers = 0
    while find(app, "view") == "card" do
      app.draw()
      app.button("confirm")
      app.draw()
      app.button("confirm")
      clock = clock + 15
      answers = answers + 1
    end
    same(answers, 19, "9 new cards twice and one review")
    app.draw()
    -- The next day, and with a newer export of the same deck
    clock = clock + 86400
    files[1].size = 11
    app = open("flashcards", true)
    scan = open_deck(app)
    same(scan.new_today .. " " .. scan.due_today .. " " .. scan.started, "0 9 11", "a new export keeps the progress")
    clock = 1798826000
  end

  -- The four answers, as Anki gives them for its usual settings
  local app = open("flashcards")
  local function waits(state, step, interval, due)
    local out = {}
    local card = { state = state, step = step, interval = interval, ease = 2500, due = due or 0 }
    for i, c in ipairs(find(app, "choices")(card, 100)) do out[i] = find(app, "wait_text")(c) end
    return table.concat(out, ", ")
  end
  same(waits(0, 0, 0), "1 min, 6 min, 10 min, 4 days", "new")
  same(waits(1, 1, 0), "1 min, 10 min, 1 day, 4 days", "second step")
  same(waits(2, 0, 10, 100), "10 min, 12 days, 25 days, 1.1 mo", "review")
  same(waits(2, 0, 1, 100), "10 min, 2 days, 3 days, 4 days", "first review")
  same(waits(3, 0, 1), "10 min, 15 min, 1 day, 2 days", "relearning")
  for _, name in ipairs({ "1.db", "1.idx", "2.db", "2.idx" }) do os.remove(cards_dir .. name) end
  files = {}
end

-- Every app: taps, holds and swipes anywhere never fail
for _, id in ipairs({ "pomodoro", "calculator", "2048", "minesweeper", "sudoku", "dice", "dailyword", "ladder", "whodunit", "flashcards" }) do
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
