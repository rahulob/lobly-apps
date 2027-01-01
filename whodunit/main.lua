-- Whodunit: every suspect was in one place with one object. Read the clues,
-- rule things out in the table, and accuse. Each case has exactly one answer.
-- The cases are numbered: the same number is always the same case.

-- The levels, each with a hundred cases
local LEVELS = {
  { name = "Noob", kind = "Easy", icon = "noob", n = 3, note = "3 suspects" },
  { name = "Nosy", kind = "Medium", icon = "nosy", n = 4, note = "4 suspects" },
  { name = "Sleuth", kind = "Hard", icon = "sleuth", n = 4, liars = true, note = "4 suspects, and the culprit lies" },
  { name = "Mastermind", kind = "Expert", icon = "mastermind", n = 4, liars = true, vague = true,
    note = "The culprit lies, and no clue is plain" },
}
local PER_LEVEL = 100
local CASES = #LEVELS * PER_LEVEL
local SUSPECTS = { "Ada", "Bruno", "Cleo", "Dev", "Edith", "Felix", "Greta", "Hugo", "Iris", "Jonas", "Kira", "Leo",
  "Mina", "Nils", "Opal", "Rosa" }
local WEARING = { "a red scarf", "a top hat", "round glasses", "white gloves", "a long coat", "muddy boots" }
local OBJECTS = { { "Rope", "the rope" }, { "Knife", "the knife" }, { "Vase", "the vase" }, { "Poker", "the poker" },
  { "Lamp", "the lamp" }, { "Cane", "the cane" }, { "Spade", "the spade" }, { "Brick", "the brick" },
  { "Flask", "the flask of poison" } }
local PLACES = { { "Attic", "in the attic" }, { "Study", "in the study" }, { "Porch", "on the porch" },
  { "Barn", "in the barn" }, { "Pier", "on the pier" }, { "Crypt", "in the crypt" }, { "Tower", "in the tower" },
  { "Hall", "in the hall" }, { "Lodge", "in the lodge" } }
local VICTIMS = { "Lord Ashby", "Madame Fleur", "Captain Brine", "Doctor Quill", "Judge Marrow", "Baron Holt",
  "Professor Tweed", "Lady Winter" }

local number = 0 -- the open case, 0 before the first
local case
local marks = {} -- of the table squares: "x" or "o"
local solved_cases = {} -- by number
local view = "home" -- "home", "cases", "case" or "accuse"
local tab = "clues" -- on a case: "clues" or "table"
local shown_level = 1 -- on the list of cases
local wrong = 0
local picked = {} -- the accusation: suspect, object, place
local message
local areas = {}

-- Pictures of 16 by 16 squares, drawn from runs of "#"
local ICONS = {
  suspect = {
    "......####......", ".....######.....", "....########....", "....########....", "....########....",
    ".....######.....", "......####......", "................", "...##########...", "..############..",
    ".##############.", ".##############.", ".##############.", ".##############.", ".##############." },
  victim = {
    ".....######.....", "...##########...", "..############..", ".##############.", ".###...##...###.",
    ".###...##...###.", ".###...##...###.", ".######..######.", "..#####..#####..", "...##########...",
    "....#.#..#.#....", "....########....", "....#.#..#.#....", ".....######....." },
  clue = {
    "...######.......", "..########......", ".##......##.....", "##........##....", "##........##....",
    "##........##....", "##........##....", "##........##....", ".##......##.....", "..#########.....",
    "...######.###...", "..........####..", "...........####.", "............####", ".............###",
    "..............#." },
  says = {
    "..############..", ".##############.", "##............##", "##.##########.##", "##............##",
    "##.#######....##", "##............##", ".##############.", "..############..", "....###.........",
    "....##..........", "....#..........." },
  solved = {
    "..............##", ".............###", "............###.", "...........###..", "##........###...",
    "###......###....", ".###....###.....", "..###..###......", "...######.......", "....####........",
    ".....##........." },
  accuse = {
    "......##........", ".....####.......", "....######......", "...########.....", "..##########....",
    "...##########...", "....#####.###...", ".....###...###..", "......#.....###.", ".............###",
    "..............##", "................", ".########.......", "##########......", "##########......" },
  clues_tab = {
    "..############..", "..#..........#..", "..#.########.#..", "..#..........#..", "..#.########.#..",
    "..#..........#..", "..#.######...#..", "..#..........#..", "..#.########.#..", "..#..........#..",
    "..#.####.....#..", "..#..........#..", "..############.." },
  table_tab = {
    "################", "#....#....#....#", "#.#.##.##.#....#", "#..#.#..#.#....#", "#.#.##.##.#....#",
    "#....#....#....#", "################", "#....#....#....#", "#....#.##.#.#.##", "#....##..##..#.#",
    "#....#.##.#.#.##", "#....#....#....#", "################" },
  noob = {
    "...######.......", "..########......", ".##......##.....", "##........##....", "##........##....",
    "##........##....", "##........##....", "##........##....", ".##......##.....", "..#########.....",
    "...######.###...", "..........####..", "...........####.", "............####", ".............###",
    "..............#." },
  nosy = {
    "................", "................", ".....######.....", "...##########...", "..###......###..",
    ".##....##....##.", "##....####....##", "##...######...##", "##...######...##", "##....####....##",
    ".##....##....##.", "..###......###..", "...##########...", ".....######....." },
  sleuth = {
    "................", "................", ".....######.....", "....########....", "....########....",
    "....########....", "....########....", "...##########...", "...##########...", "...#........#...",
    "...##########...", "################", "################", ".##############." },
  mastermind = {
    "................", "................", "..#....##....#..", "..##..####..##..", "..###.####.###..",
    "..############..", "..############..", "..############..", "..##.##..##.##..", "..############..",
    "..############.." },
  -- What the suspects wear
  ["a red scarf"] = {
    "................", "...##########...", "..###......###..", "..###......###..", "..###......###..",
    "...##########...", ".........###....", ".........####...", ".........####...", ".........####...",
    ".........####...", ".........#.#.#..", ".........#.#.#.." },
  ["a top hat"] = {
    "................", "....########....", "....########....", "....########....", "....########....",
    "....########....", "....########....", "....########....", "....#......#....", "....########....",
    "################", "################" },
  ["round glasses"] = {
    "................", "................", "................", "................", "..####....####..",
    ".##..##..##..##.", "##....####....##", "##....#..#....##", ".##..##..##..##.", "..####....####.." },
  ["white gloves"] = {
    "...##.##.##.....", "...##.##.##.##..", "...##.##.##.##..", "...##.##.##.##..", "...##########...",
    "...###########..", "...##########...", "...#########....", "....#######.....", "....#######.....",
    "....#.....#.....", "....#######....." },
  ["a long coat"] = {
    "....###..###....", "...####..####...", "..#####..#####..", "..####.##.####..", "..####.##.####..",
    "..####.##.####..", "..####.##.####..", "..####.##.####..", "..####.##.####..", "..####.##.####..",
    "..####.##.####..", "..####....####.." },
  ["muddy boots"] = {
    "....######......", "....######......", "....######......", "....######......", "....######......",
    "....#######.....", "....#########...", "....##########..", "....###########.", "....###########.",
    "....###########.", "..#..#...#..#..." },
  -- The objects
  Rope = {
    "....########....", "..###......###..", ".##..######..##.", "##..##....##..##", "##.##..##..##.##",
    "##.##.#..#.##.##", "##.##..##..##.##", "##..##....##..##", ".##..######..##.", "..###......###..",
    "....#########...", "............##..", ".............##.", "..............##" },
  Knife = {
    "..............##", ".............###", "............###.", "...........###..", "..........###...",
    ".........###....", "........###.....", ".......###......", "......###.......", "....##.##.......",
    "...####.........", "..####..........", ".####...........", "####............", "###............." },
  Vase = {
    ".....######.....", "......####......", "......####......", ".....######.....", "....########....",
    "...##########...", "..############..", "..############..", "..############..", "..############..",
    "...##########...", "....########....", ".....######.....", "....########...." },
  Poker = {
    ".............##.", "............##.#", "...........##..#", "..........##....", ".........##.....",
    "........##......", ".......##.......", "......##........", ".....##.........", "....##..........",
    "..####..........", ".######.........", ".##..##.........", "..####.........." },
  Lamp = {
    "....########....", "...##########...", "..############..", ".##############.", "################",
    ".......##.......", ".......##.......", ".......##.......", ".......##.......", ".......##.......",
    ".....######.....", "...##########..." },
  Cane = {
    "..######........", ".########.......", "##......##......", "#........##.....", "..........##....",
    "..........##....", "..........##....", "..........##....", "..........##....", "..........##....",
    "..........##....", "..........##....", "..........##....", "..........###..." },
  Spade = {
    "......####......", "......#..#......", "......####......", ".......##.......", ".......##.......",
    ".......##.......", ".......##.......", "....########....", "....########....", "....########....",
    "....########....", ".....######.....", "......####......", ".......##......." },
  Brick = {
    "................", "################", "#......#.......#", "#......#.......#", "################",
    "#...#.......#..#", "#...#.......#..#", "################", "#......#.......#", "#......#.......#",
    "################" },
  Flask = {
    "......####......", "......####......", ".......##.......", ".......##.......", "......####......",
    ".....#....#.....", "....#......#....", "...#........#...", "..##..#..#..##..", "..##...##...##..",
    "..##..#..#..##..", "..##........##..", "..############.." },
  -- The places
  Attic = {
    ".......##.......", "......####......", ".....##..##.....", "....##....##....", "...##.####.##...",
    "..##..#..#..##..", ".##...####...##.", "##............##", ".##############.", ".#............#.",
    ".#............#.", ".##############." },
  Study = {
    "................", ".######..######.", "#......##......#", "#.####.##.####.#", "#......##......#",
    "#.####.##.####.#", "#......##......#", "#.####.##.####.#", "#......##......#", ".######..######.",
    ".......##......." },
  Porch = {
    ".......##.......", ".....######.....", "...##########...", ".##############.", "################",
    ".#..#......#..#.", ".#..#......#..#.", ".#..#......#..#.", ".#..#......#..#.", "################" },
  Barn = {
    ".....######.....", "...##########...", ".##############.", "###..........###", "##.##......##.##",
    "##..##....##..##", "##...##..##...##", "##....####....##", "##....####....##", "##...##..##...##",
    "##..##....##..##", "##.##......##.##", "################" },
  Pier = {
    "................", "################", "################", ".##....##....##.", ".##....##....##.",
    ".##....##....##.", "#..##..##..##..#", ".##..##..##..##.", ".##....##....##.", "#..##..##..##..#",
    ".##..##..##..##." },
  Crypt = {
    ".....######.....", "...##########...", "..#####..#####..", ".######..######.", ".###........###.",
    ".###........###.", ".######..######.", ".######..######.", ".######..######.", ".##############.",
    ".##############.", "################", "################" },
  Tower = {
    "..##..##..##..##", "..############..", "..############..", "...##########...", "...###..#####...",
    "...###..#####...", "...##########...", "...##########...", "...#####..###...", "...#####..###...",
    "...##########...", "..############.." },
  Hall = {
    "....########....", "..###......###..", ".##..........##.", ".#....####....#.", "##...##..##...##",
    "##..##....##..##", "##..#......#..##", "##..#......#..##", "##..#......#..##", "##..#......#..##",
    "##..#......#..##", "################" },
  Lodge = {
    ".......##.......", "......####......", ".....######.....", "....########....", "......####......",
    ".....######.....", "....########....", "...##########...", ".....######.....", "....########....",
    "...##########...", "..############..", ".......##.......", ".......##......." },
}

-- Runs of each row, worked out once: { row, first column, length }
local runs = {}
local function runs_of(name)
  if runs[name] then return runs[name] end
  local list = {}
  for row, line in ipairs(ICONS[name] or {}) do
    local at = 1
    while true do
      local first, last = line:find("#+", at)
      if not first then break end
      list[#list + 1] = { row - 1, first - 1, last - first + 1 }
      at = last + 1
    end
  end
  runs[name] = list
  return list
end

-- The picture called `name`, `scale` pixels to a square, its top left at x, y
local function icon(name, x, y, scale, color)
  for _, r in ipairs(runs_of(name)) do
    lobly.rect(x + r[2] * scale, y + r[1] * scale, r[3] * scale, scale, color or "black")
  end
end

-- Random numbers that the seed repeats, so that only the seed has to be kept
local state
local function random(n)
  local high, low = state // 44488, state % 44488
  state = 48271 * low - 3399 * high
  if state <= 0 then state = state + 2147483647 end
  return state % n + 1
end

local function shuffle(list)
  for i = #list, 2, -1 do
    local j = random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

local function some(list, n)
  local copy = { table.unpack(list) }
  shuffle(copy)
  return { table.unpack(copy, 1, n) }
end

local function orders(n)
  local all, current, used = {}, {}, {}
  local function add(i)
    if i > n then
      all[#all + 1] = { table.unpack(current) }
      return
    end
    for k = 1, n do
      if not used[k] then
        used[k], current[i] = true, k
        add(i + 1)
        used[k] = false
      end
    end
  end
  add(1)
  return all
end

-- A way things may have been: objects[s] and places[s] for suspect s, and who did it
local function possible(n, known_kind, known)
  local all, list = orders(n), {}
  for _, objects in ipairs(all) do
    for _, places in ipairs(all) do
      local culprit
      for s = 1, n do
        if (known_kind == "place" and places or objects)[s] == known then culprit = s end
      end
      list[#list + 1] = { objects = objects, places = places, culprit = culprit }
    end
  end
  return list
end

local function other(n, i)
  local k = random(n - 1)
  return k >= i and k + 1 or k
end

-- A clue is { text, test(way) }. All of them are true of the truth.
-- On the expert level no clue says plainly where an object was.
local VAGUE = { 1, 2, 5, 6, 7 }
local function make_clue(c, truth)
  local n = c.n
  local s = random(n)
  local object, place = truth.objects[s], truth.places[s]
  local who = c.suspects[s]
  if random(2) == 1 then who = "The suspect with " .. c.wearing[s] end
  local kind = c.vague and VAGUE[random(#VAGUE)] or random(7)
  if kind == 1 then
    local no = other(n, object)
    return { who .. " never touched " .. c.objects[no][2] .. ".", function(w) return w.objects[s] ~= no end }
  elseif kind == 2 then
    local no = other(n, place)
    return { who .. " was not " .. c.places[no][2] .. ".", function(w) return w.places[s] ~= no end }
  elseif kind == 3 or kind == 4 then
    local text = c.objects[object][2]
    return { text:sub(1, 1):upper() .. text:sub(2) .. " was " .. c.places[place][2] .. ".", function(w)
      for i = 1, n do
        if w.objects[i] == object then return w.places[i] == place end
      end
    end }
  elseif kind == 5 then
    local no = other(n, object)
    local a, b = math.min(no, object), math.max(no, object)
    return { string.format("%s had %s or %s.", who, c.objects[a][2], c.objects[b][2]),
      function(w) return w.objects[s] == a or w.objects[s] == b end }
  elseif kind == 6 then
    local no = other(n, place)
    local a, b = math.min(no, place), math.max(no, place)
    return { string.format("%s was %s or %s.", who, c.places[a][2], c.places[b][2]),
      function(w) return w.places[s] == a or w.places[s] == b end }
  end
  local no = other(n, place)
  local text = c.objects[object][2]
  return { text:sub(1, 1):upper() .. text:sub(2) .. " was not " .. c.places[no][2] .. ".", function(w)
    for i = 1, n do
      if w.objects[i] == object then return w.places[i] ~= no end
    end
  end }
end

-- On the hard level everyone says one thing, and only the culprit lies
local function make_statements(c, truth)
  local tests = {}
  c.statements = {}
  for s = 1, c.n do
    local lies = s == truth.culprit
    local about_place = random(2) == 1
    local real = (about_place and truth.places or truth.objects)[s]
    local claim = lies and other(c.n, real) or real
    local key = about_place and "places" or "objects"
    c.statements[s] = string.format("%s: \"I %s %s.\"", c.suspects[s], about_place and "was" or "had",
      (about_place and c.places or c.objects)[claim][2])
    tests[s] = function(w) return w[key][s] == claim end
  end
  return function(w)
    for s = 1, c.n do
      if tests[s](w) == (s == w.culprit) then return false end
    end
    return true
  end
end

local function keep_if(ways, test)
  local left = {}
  for _, way in ipairs(ways) do
    if test(way) then left[#left + 1] = way end
  end
  return left
end

local function level_of(n) return (n - 1) // PER_LEVEL + 1 end

local function build(n_case)
  local level = LEVELS[level_of(n_case)]
  -- A fixed start for each number, so that case 7 is always the same
  state = n_case * 48271 % 2147483646 + 1
  for _ = 1, 3 + n_case % 7 do random(2) end
  local n = level.n
  local c = { n = n, suspects = some(SUSPECTS, n), wearing = some(WEARING, n), objects = some(OBJECTS, n),
    places = some(PLACES, n), victim = VICTIMS[random(#VICTIMS)], clues = {}, vague = level.vague }
  c.known_kind = random(2) == 1 and "place" or "object"
  c.known = random(n)
  local ways = possible(n, c.known_kind, c.known)
  local truth = ways[random(#ways)]
  c.truth = truth
  local all = ways
  if level.liars then
    local test = make_statements(c, truth)
    all = keep_if(ways, test)
  end
  local left = all
  while #left > 1 do
    local clue = make_clue(c, truth)
    local fewer = keep_if(left, clue[2])
    if #fewer < #left then
      left = fewer
      c.clues[#c.clues + 1] = clue
    end
  end
  -- Leave out the clues that the others already cover
  for i = #c.clues, 1, -1 do
    local rest = all
    for k, clue in ipairs(c.clues) do
      if k ~= i then rest = keep_if(rest, clue[2]) end
    end
    if #rest == 1 then table.remove(c.clues, i) end
  end
  return c
end

local function solved_count(level)
  local from, to = 1, CASES
  if level then from, to = (level - 1) * PER_LEVEL + 1, level * PER_LEVEL end
  local count = 0
  for i = from, to do
    if solved_cases[i] then count = count + 1 end
  end
  return count
end

-- Version 2: the open case, its wrong accusations and its table, then the solved cases as bits
local function save()
  local text = {}
  if case then
    for i = 1, 4 * case.n * case.n do text[i] = marks[i] or "." end
  end
  local bits = {}
  for i = 1, CASES, 4 do
    local four = 0
    for k = 0, 3 do
      if solved_cases[i + k] then four = four | 1 << k end
    end
    bits[#bits + 1] = string.format("%x", four)
  end
  lobly.save(string.format("2 %d %d %s\n%s", number, wrong, table.concat(text), table.concat(bits)))
end

local function load()
  local saved = lobly.load() or ""
  local n, errors, grid, bits = saved:match("^2 (%d+) (%d+) ([%.xo]*)\n(%x*)$")
  if not n then return end -- the single random case of version 1 is not kept
  for i = 1, #bits do
    local four = tonumber(bits:sub(i, i), 16)
    for k = 0, 3 do
      if four & 1 << k ~= 0 then solved_cases[(i - 1) * 4 + k + 1] = true end
    end
  end
  n = math.tointeger(tonumber(n))
  if n and n >= 1 and n <= CASES then
    number, wrong, case = n, math.tointeger(tonumber(errors)) or 0, build(n)
    shown_level = level_of(n)
    for i = 1, #grid do
      local kind = grid:sub(i, i)
      marks[i] = kind ~= "." and kind or nil
    end
  end
end

local function show(name)
  return function()
    view, message = name, nil
    lobly.redraw(true)
  end
end

local function open_case(n)
  if n ~= number then
    number, case, marks, wrong = n, build(n), {}, 0
    save()
  end
  shown_level = level_of(n)
  view, tab, picked, message = "case", "clues", {}, nil
  picked[case.known_kind == "place" and 3 or 2] = case.known
  lobly.redraw(true)
end

-- The first unsolved case from `n` on, or nil
local function next_unsolved(n)
  for i = n, CASES do
    if not solved_cases[i] then return i end
  end
  for i = 1, n - 1 do
    if not solved_cases[i] then return i end
  end
end

-- Blank, then crossed out, then certain
local function mark(i)
  marks[i] = marks[i] == nil and "x" or marks[i] == "x" and "o" or nil
  save()
  lobly.redraw()
end

local function accuse()
  local culprit = case.truth.culprit
  if not (picked[1] and picked[2] and picked[3]) then
    message = "Choose one of each"
  elseif picked[1] == culprit and picked[2] == case.truth.objects[culprit] and picked[3] == case.truth.places[culprit] then
    solved_cases[number], message, view = true, nil, "case"
    lobly.beep(2000, 100)
    lobly.beep(2600, 180)
  else
    wrong = wrong + 1
    message = "That does not fit the clues"
  end
  save()
  lobly.redraw(solved_cases[number])
end

local function area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end

-- A button with an optional picture before its label
local function button(label, x, y, w, h, action, filled, font, picture)
  font = font or "medium"
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local color = filled and "white" or "black"
  local text_w, text_h = lobly.text_size(label, font)
  local scale = h >= 56 and 2 or 1
  local pic = picture and 16 * scale + 10 or 0
  local left = x + (w - text_w - pic) // 2
  if picture then icon(picture, left, y + (h - 16 * scale) // 2, scale, color) end
  lobly.text(label, left + pic + text_w // 2, y + (h - text_h) // 2, font, "center", color)
  area(x, y, w, h, action)
end

local function wrap(text, font, width)
  local lines, line = {}, ""
  for word in text:gmatch("%S+") do
    local longer = line == "" and word or line .. " " .. word
    if lobly.text_size(longer, font) > width and line ~= "" then
      lines[#lines + 1] = line
      line = word
    else
      line = longer
    end
  end
  lines[#lines + 1] = line
  return lines
end

local function intro()
  local where = case.known_kind == "place" and "was found " .. case.places[case.known][2]
    or "was killed with " .. case.objects[case.known][2]
  return case.victim .. " " .. where .. "."
end

local function progress_bar(x, y, w, h, done, total)
  lobly.frame(x, y, w, h, 2, h // 2)
  if done > 0 then lobly.rect(x + 3, y + 3, math.max(h - 6, (w - 6) * done // total), h - 6, "black", (h - 6) // 2) end
end

-- Home: how far each level has got, and a way back into the open case
local function draw_home(top)
  local w, h = lobly.size()
  local y = top + 18
  icon("victim", 24, y, 3)
  lobly.text("Casebook", 88, y, "large")
  local total = solved_count()
  lobly.text(string.format("%d of %d cases solved", total, CASES), 88, y + 30, "small")
  progress_bar(88, y + 56, w - 88 - 24, 14, total, CASES)
  y = y + 96
  if number > 0 and not solved_cases[number] then
    button(string.format("Go on with case %d", number), 24, y, w - 48, 60, function() open_case(number) end, true,
      "large", "clue")
  else
    local n = next_unsolved(number > 0 and number or 1)
    if n then button(string.format("Start case %d", n), 24, y, w - 48, 60, function() open_case(n) end, true, "large", "clue") end
  end
  y = y + 80
  local card_h = (h - y - 16) // #LEVELS - 10
  for i, level in ipairs(LEVELS) do
    local first = (i - 1) * PER_LEVEL + 1
    lobly.frame(24, y, w - 48, card_h, 2, 12)
    icon(level.icon, 40, y + (card_h - 48) // 2, 3)
    lobly.text(level.name, 104, y + 14, "large")
    local name_w = lobly.text_size(level.name, "large")
    lobly.text(string.format("%s · cases %d to %d", level.kind, first, first + PER_LEVEL - 1), 104 + name_w + 12,
      y + 20, "small")
    lobly.text(level.note, 104, y + 46, "small")
    local done = solved_count(i)
    progress_bar(104, y + card_h - 30, w - 48 - 80 - 96, 12, done, PER_LEVEL)
    lobly.text(string.format("%d/%d", done, PER_LEVEL), w - 40, y + card_h - 36, "medium", "right")
    area(24, y, w - 48, card_h, function()
      shown_level = i
      show("cases")()
    end)
    y = y + card_h + 10
  end
end

-- One level's cases as numbered squares; any of them can be opened
local function draw_cases(top)
  local w, h = lobly.size()
  local level = LEVELS[shown_level]
  button("Levels", 16, top + 8, 104, 44, show("home"), false, "medium")
  icon(level.icon, w // 2 - 80, top + 14, 2)
  lobly.text(level.name, w // 2 - 40, top + 18, "large")
  lobly.text(string.format("%d/%d", solved_count(shown_level), PER_LEVEL), w - 24, top + 22, "medium", "right")
  local cell, gap = 40, 5
  local left = (w - 10 * cell - 9 * gap) // 2
  local y0 = top + 70
  local first = (shown_level - 1) * PER_LEVEL + 1
  for k = 0, PER_LEVEL - 1 do
    local n = first + k
    local x, y = left + k % 10 * (cell + gap), y0 + k // 10 * (cell + gap)
    local color = "black"
    if solved_cases[n] then
      lobly.rect(x, y, cell, cell, "black", 6)
      color = "white"
    elseif n == number then
      lobly.frame(x, y, cell, cell, 4, 6)
    else
      lobly.frame(x, y, cell, cell, 1, 6)
    end
    local label = tostring(n)
    local _, text_h = lobly.text_size(label, "small")
    lobly.text(label, x + cell // 2, y + (cell - text_h) // 2, "small", "center", color)
    area(x, y, cell, cell, function() open_case(n) end)
  end
  local y = y0 + 10 * (cell + gap) + 8
  lobly.rect(left, y, 22, 22, "black", 4)
  lobly.text("Solved", left + 30, y + 1, "small")
  lobly.frame(left + 130, y, 22, 22, 4, 4)
  lobly.text("Open", left + 160, y + 1, "small")
  lobly.text(level.note, w // 2, y + 44, "small", "center")
  local n = next_unsolved(first)
  if n and level_of(n) == shown_level then
    button(string.format("Next unsolved: case %d", n), 24, h - 84, w - 48, 64, function() open_case(n) end, true,
      "large", "clue")
  end
end

-- The story, the statements and the clues, each with its picture
local function draw_clues(y, bottom, w)
  local items = { { "victim", intro() } }
  if case.statements then
    items[#items + 1] = { nil, "Only the culprit lies:", true }
    for _, statement in ipairs(case.statements) do items[#items + 1] = { "says", statement } end
  end
  for _, clue in ipairs(case.clues) do items[#items + 1] = { "clue", clue[1] } end
  for _, font in ipairs({ "medium", "small" }) do
    local _, line_h = lobly.text_size("A", font)
    local lines, height = {}, 0
    for _, item in ipairs(items) do
      local wrapped = wrap(item[2], font, w - 16 - 40 - 16)
      lines[#lines + 1] = { item, wrapped }
      height = height + math.max(#wrapped * line_h, item[1] and 32 or 0) + 8
    end
    if y + height <= bottom or font == "small" then
      for _, entry in ipairs(lines) do
        local item, wrapped = entry[1], entry[2]
        if item[1] then icon(item[1], 16, y + 2, 2) end
        for i, line in ipairs(wrapped) do
          lobly.text(line, 16 + 40, y + (i - 1) * line_h + (#wrapped == 1 and 6 or 0), item[3] and "medium" or font)
        end
        y = y + math.max(#wrapped * line_h, item[1] and 32 or 0) + 8
      end
      return
    end
  end
end

-- Who wears what is needed for the clues, so it stands under the table
local function draw_table(y, bottom)
  local w = lobly.size()
  local n = case.n
  local cell = n == 3 and 60 or 44
  local name_w = 100
  local left = w - 12 - 2 * n * cell
  -- Pictures and names over the columns
  for k = 1, n do
    for half, list in ipairs({ case.objects, case.places }) do
      local cx = left + ((half - 1) * n + k - 1) * cell + cell // 2
      icon(list[k][1], cx - 16, y, 2)
      lobly.text(list[k][1], cx, y + 36, "small", "center")
    end
  end
  y = y + 60
  local _, text_h = lobly.text_size("A", "medium")
  for row = 1, 2 * n do
    local cy = y + (row - 1) * cell
    if row <= n then
      icon("suspect", 8, cy + (cell - 32) // 2, 2)
      lobly.text(case.suspects[row], 44, cy + (cell - text_h) // 2, "medium")
    else
      local place = case.places[row - n][1]
      icon(place, 8, cy + (cell - 32) // 2, 2)
      lobly.text(place, 44, cy + (cell - text_h) // 2, "medium")
    end
    for column = 1, row <= n and 2 * n or n do
      local x = left + (column - 1) * cell
      local i = (row - 1) * 2 * n + column
      lobly.frame(x, cy, cell + 1, cell + 1, 1)
      local cx, my = x + cell // 2, cy + cell // 2
      if marks[i] == "x" then
        lobly.line(cx - 9, my - 9, cx + 9, my + 9, 3)
        lobly.line(cx - 9, my + 9, cx + 9, my - 9, 3)
      elseif marks[i] == "o" then
        lobly.circle(cx, my, 13)
      end
      if not solved_cases[number] then area(x, cy, cell, cell, function() mark(i) end) end
    end
  end
  lobly.rect(left - 1, y, 3, 2 * n * cell)
  lobly.rect(left + n * cell - 1, y, 3, 2 * n * cell)
  lobly.rect(left, y + n * cell - 1, 2 * n * cell, 3)
  -- What each suspect wears, in the free corner and below
  local x0, y0 = left + n * cell + 10, y + n * cell + 10
  for s = 1, n do
    local wear = case.wearing[s]
    local yy = y0 + (s - 1) * 40
    icon(wear, x0, yy, 2)
    lobly.text(case.suspects[s], x0 + 38, yy + 1, "small")
    lobly.text((wear:gsub("^an? ", "")), x0 + 38, yy + 18, "small")
  end
  lobly.text("Tap a square: once for no, twice for yes", w // 2, bottom - 22, "small", "center")
end

local function draw_case(top)
  local w, h = lobly.size()
  local level = LEVELS[level_of(number)]
  button("Cases", 16, top + 8, 96, 44, function()
    shown_level = level_of(number)
    show("cases")()
  end)
  icon(level.icon, w // 2 - 70, top + 14, 2)
  lobly.text(string.format("Case %d", number), w // 2 - 30, top + 18, "large")
  lobly.text(level.name, w - 20, top + 22, "small", "right")
  -- Two tabs: the clues, and the table to work them out on
  local tab_y, tab_w = top + 62, (w - 32) // 2
  for k, t in ipairs({ { "clues", "Clues", "clues_tab" }, { "table", "Table", "table_tab" } }) do
    local x = 16 + (k - 1) * tab_w
    local on = tab == t[1]
    if on then lobly.rect(x, tab_y, tab_w, 48, "black", 10) else lobly.frame(x, tab_y, tab_w, 48, 2, 10) end
    local color = on and "white" or "black"
    local text_w, text_h = lobly.text_size(t[2], "large")
    local start = x + (tab_w - text_w - 42) // 2
    icon(t[3], start, tab_y + 8, 2, color)
    lobly.text(t[2], start + 42, tab_y + (48 - text_h) // 2, "large", "left", color)
    area(x, tab_y, tab_w, 48, function()
      tab = t[1]
      lobly.redraw(true)
    end)
  end
  local from, to = tab_y + 64, h - 84
  if tab == "table" then draw_table(from, to) else draw_clues(from, to, w) end
  if solved_cases[number] then
    lobly.rect(16, h - 72, w - 32, 60, "black", 10)
    icon("solved", 32, h - 58, 2, "white")
    local culprit = case.truth.culprit
    lobly.text("Solved! " .. case.suspects[culprit] .. " did it.", w // 2 + 16, h - 56, "large", "center", "white")
    local n = next_unsolved(number)
    if n then area(16, h - 72, w - 32, 60, function() open_case(n) end) end
  else
    button("Accuse", 16, h - 72, w - 32, 60, show("accuse"), true, "large", "accuse")
  end
end

local function draw_accuse(top)
  local w, h = lobly.size()
  local n = case.n
  local y = top + 16
  for _, line in ipairs(wrap(intro(), "medium", w - 32)) do
    lobly.text(line, 16, y, "medium")
    y = y + 26
  end
  y = y + 16
  local gap = 8
  local item_w = (w - 32 - (n - 1) * gap) // n
  for row, title in ipairs({ "Who?", "With what?", "Where?" }) do
    lobly.text(title, 16, y, "large")
    for k = 1, n do
      local name = row == 1 and case.suspects[k] or (row == 2 and case.objects or case.places)[k][1]
      local x, by = 16 + (k - 1) * (item_w + gap), y + 36
      local on = picked[row] == k
      if on then lobly.rect(x, by, item_w, 92, "black", 10) else lobly.frame(x, by, item_w, 92, 2, 10) end
      local color = on and "white" or "black"
      icon(row == 1 and "suspect" or name, x + item_w // 2 - 16, by + 12, 2, color)
      lobly.text(name, x + item_w // 2, by + 56, "medium", "center", color)
      area(x, by, item_w, 92, function()
        picked[row], message = k, nil
        lobly.redraw()
      end)
    end
    y = y + 146
  end
  local note = message or wrong > 0 and string.format("Wrong accusations: %d", wrong)
  if note then lobly.text(note, w // 2, y - 4, "medium", "center") end
  button("Accuse", 16, h - 142, w - 32, 58, accuse, true, "large", "accuse")
  button("Back to the case", 16, h - 70, w - 32, 54, show("case"))
end

local app = {}

function app.start()
  load()
  view = "home"
end

function app.draw()
  local top = lobly.header("Whodunit")
  areas = {}
  if view == "accuse" and case then
    draw_accuse(top)
  elseif view == "case" and case then
    draw_case(top)
  elseif view == "cases" then
    draw_cases(top)
  else
    draw_home(top)
  end
end

function app.tap(x, y)
  for i = #areas, 1, -1 do
    local a = areas[i]
    if x >= a[1] and x < a[1] + a[3] and y >= a[2] and y < a[2] + a[4] then
      a[5]()
      return
    end
  end
end

return app
