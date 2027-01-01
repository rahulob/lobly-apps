-- Whodunit: every suspect was in one place with one object. Read the clues,
-- rule things out in the grid, and accuse. Each case has exactly one answer.

local LEVELS = { { name = "Easy", n = 3 }, { name = "Medium", n = 4 }, { name = "Hard", n = 4, liars = true } }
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

local level = 1
local seed = 1
local case
local marks = {} -- of the grid squares: "x" or "o"
local view = "case" -- "case", "accuse" or "level"
local solved = false
local wrong = 0
local picked = {} -- the accusation: suspect, object, place
local message
local areas = {}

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
local function make_clue(c, truth)
  local n = c.n
  local s = random(n)
  local object, place = truth.objects[s], truth.places[s]
  local who = c.suspects[s]
  if random(2) == 1 then who = "The suspect with " .. c.wearing[s] end
  local kind = random(7)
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

local function build()
  state = seed
  for _ = 1, 3 do random(2) end
  local n = LEVELS[level].n
  local c = { n = n, suspects = some(SUSPECTS, n), wearing = some(WEARING, n), objects = some(OBJECTS, n),
    places = some(PLACES, n), victim = VICTIMS[random(#VICTIMS)], clues = {} }
  c.known_kind = random(2) == 1 and "place" or "object"
  c.known = random(n)
  local ways = possible(n, c.known_kind, c.known)
  local truth = ways[random(#ways)]
  c.truth = truth
  local all = ways
  if LEVELS[level].liars then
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

-- The grid has a block of suspects by objects, one of suspects by places, and
-- under the first one places by objects. Squares count row by row, 2n wide.
local function save()
  local text = {}
  for i = 1, 4 * case.n * case.n do text[i] = marks[i] or "." end
  lobly.save(string.format("1 %d %d %d %d %s", level, seed, solved and 1 or 0, wrong, table.concat(text)))
end

local function open_case()
  case = build()
  view, picked, message = "case", {}, nil
  picked[case.known_kind == "place" and 3 or 2] = case.known
end

local function new_case(new_level)
  level = new_level
  seed = math.random(1, 2147483646)
  marks, solved, wrong = {}, false, 0
  open_case()
  save()
  lobly.redraw(true)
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
    solved, message, view = true, nil, "case"
    lobly.beep(2000, 100)
    lobly.beep(2600, 180)
  else
    wrong = wrong + 1
    message = "That does not fit the clues"
  end
  save()
  lobly.redraw(solved)
end

local function area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end

local function button(label, x, y, w, h, action, filled, font)
  font = font or "medium"
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local _, text_h = lobly.text_size(label, font)
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
  area(x, y, w, h, action)
end

local function show(name)
  return function()
    view, message = name, nil
    lobly.redraw(true)
  end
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

local function story()
  local texts = { intro() }
  if case.statements then
    texts[#texts + 1] = "Only the culprit lies:"
    for _, statement in ipairs(case.statements) do texts[#texts + 1] = statement end
  end
  for _, clue in ipairs(case.clues) do texts[#texts + 1] = "- " .. clue[1] end
  return texts
end

local function draw_story(y, room, width)
  for _, font in ipairs({ "medium", "small" }) do
    local _, line_h = lobly.text_size("A", font)
    local lines = {}
    for _, text in ipairs(story()) do
      for i, line in ipairs(wrap(text, font, width - 14)) do
        lines[#lines + 1] = { line, i > 1 and text:sub(1, 1) == "-" and 14 or 0 }
      end
    end
    if #lines * line_h <= room or font == "small" then
      for i, line in ipairs(lines) do lobly.text(line[1], 16 + line[2], y + (i - 1) * line_h, font) end
      return
    end
  end
end

-- Who wears what is needed for the clues, so it stands beside the names
local function draw_grid(y)
  local w = lobly.size()
  local n = case.n
  local cell_w, cell_h = n == 3 and 56 or 46, 32
  local left = w - 8 - 2 * n * cell_w
  for k = 1, n do
    lobly.text(case.objects[k][1], left + (k - 1) * cell_w + cell_w // 2, y, "small", "center")
    lobly.text(case.places[k][1], left + (n + k - 1) * cell_w + cell_w // 2, y, "small", "center")
  end
  local _, text_h = lobly.text_size("A", "medium")
  y = y + 22
  for row = 1, 2 * n do
    local cy = y + (row - 1) * cell_h
    local name = row <= n and case.suspects[row] or case.places[row - n][1]
    lobly.text(name, 10, cy + (cell_h - text_h) // 2, "medium")
    for column = 1, row <= n and 2 * n or n do
      local x = left + (column - 1) * cell_w
      local i = (row - 1) * 2 * n + column
      lobly.frame(x, cy, cell_w + 1, cell_h + 1, 1)
      if marks[i] == "x" then
        local cx, my = x + cell_w // 2, cy + cell_h // 2
        lobly.line(cx - 7, my - 7, cx + 7, my + 7, 2)
        lobly.line(cx - 7, my + 7, cx + 7, my - 7, 2)
      elseif marks[i] == "o" then
        lobly.circle(x + cell_w // 2, cy + cell_h // 2, 11)
      end
      if not solved then area(x, cy, cell_w, cell_h, function() mark(i) end) end
    end
  end
  lobly.rect(left - 1, y, 3, 2 * n * cell_h)
  lobly.rect(left + n * cell_w - 1, y, 3, 2 * n * cell_h)
  lobly.rect(left, y + n * cell_h - 1, 2 * n * cell_w, 3)
  return left + n * cell_w, y + n * cell_h
end

local function draw_case(top)
  local w, h = lobly.size()
  local n = case.n
  button("New case", w - 134, top + 8, 118, 40, show("level"))
  lobly.text(LEVELS[level].name, 16, top + 18, "large")
  local grid_y = h - 74 - (22 + 2 * n * 32) - 8
  draw_story(top + 58, grid_y - top - 66, w - 16)
  local x, y = draw_grid(grid_y)
  for s = 1, n do
    lobly.text(case.suspects[s] .. ": " .. case.wearing[s]:gsub("^a ", ""), x + 10, y + 10 + (s - 1) * 24, "small")
  end
  if solved then
    lobly.rect(16, h - 70, w - 32, 58, "black", 10)
    local culprit = case.truth.culprit
    lobly.text("Solved! " .. case.suspects[culprit] .. " did it.", w // 2, h - 54, "large", "center", "white")
    area(16, h - 70, w - 32, 58, show("level"))
  else
    button("Accuse", 16, h - 70, w - 32, 58, show("accuse"), true, "large")
  end
end

local function draw_accuse(top)
  local w, h = lobly.size()
  local n = case.n
  for _, line in ipairs(wrap(intro(), "medium", w - 32)) do
    lobly.text(line, 16, top + 20, "medium")
    top = top + 26
  end
  local y = top + 30
  local gap = 8
  local item_w = (w - 32 - (n - 1) * gap) // n
  for row, title in ipairs({ "Who?", "With what?", "Where?" }) do
    lobly.text(title, 16, y, "large")
    for k = 1, n do
      local name = row == 1 and case.suspects[k] or (row == 2 and case.objects or case.places)[k][1]
      button(name, 16 + (k - 1) * (item_w + gap), y + 36, item_w, 64, function()
        picked[row], message = k, nil
        lobly.redraw()
      end, picked[row] == k)
    end
    y = y + 136
  end
  local note = message or wrong > 0 and string.format("Wrong accusations: %d", wrong)
  if note then lobly.text(note, w // 2, y, "medium", "center") end
  button("Accuse", 16, h - 142, w - 32, 58, accuse, true, "large")
  button("Back to the clues", 16, h - 70, w - 32, 54, show("case"))
end

local function draw_levels(top)
  local w, h = lobly.size()
  lobly.text("New case", w // 2, top + 40, "large", "center")
  local notes = { "3 suspects", "4 suspects", "4 suspects, and the culprit lies" }
  for i, l in ipairs(LEVELS) do
    local y = top + 96 + (i - 1) * 112
    button(l.name, 40, y, w - 80, 60, function() new_case(i) end, i == level, "large")
    lobly.text(notes[i], w // 2, y + 68, "small", "center")
  end
  button("Back to this case", 16, h - 70, w - 32, 54, show("case"))
end

local app = {}

function app.start()
  local l, s, done, errors, grid = (lobly.load() or ""):match("^1 (%d) (%d+) (%d) (%d+) ([%.xo]+)$")
  l = math.tointeger(tonumber(l))
  s = math.tointeger(tonumber(s))
  if not (l and LEVELS[l] and s and s > 0) then
    new_case(1)
    return
  end
  level, seed, solved, wrong = l, s, done == "1", math.tointeger(tonumber(errors)) or 0
  open_case()
  for i = 1, #grid do
    local kind = grid:sub(i, i)
    marks[i] = kind ~= "." and kind or nil
  end
end

function app.draw()
  local top = lobly.header("Whodunit")
  areas = {}
  if view == "accuse" then draw_accuse(top) elseif view == "level" then draw_levels(top) else draw_case(top) end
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
