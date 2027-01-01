-- For the word games. tools/make_catalog.py copies this file into them, because
-- an app is a single file. It picks a puzzle for each game, keeps the game and
-- the score, and draws the keyboard.
local words = {}
do
  local used = {} -- the puzzles played since the list last ran out, by number
  local current, mark, text -- the last game: its puzzle, "p" playing, "w" won or "l" lost, and what was played
  local played, won, streak = 0, 0, 0
  local best = 0 -- the longest run of wins
  local wins_in = {} -- wins by the number of tries, for games that count them
  local areas = {}

  -- Version 1.0.0 had a puzzle a day: a mark for each, then what was played
  local function load_days(saved)
    local marks, rest = saved:match("^1 ([%.wlp]*)\n(.*)$")
    if not marks then return end
    for i = 1, #marks do
      local m = marks:sub(i, i)
      if m == "w" or m == "l" then
        used[i], played = true, played + 1
        if m == "w" then won = won + 1 end
      end
    end
    for day, moves in rest:gmatch("(%d+) (%S*)\n") do
      day = math.tointeger(tonumber(day))
      if day and marks:sub(day, day) == "p" then current, mark, text = day, "p", moves end
    end
    if current then used[current] = true end
  end

  function words.load()
    used, current, mark, text = {}, nil, nil, nil
    played, won, streak, best, wins_in = 0, 0, 0, 0, {}
    local saved = lobly.load() or ""
    -- Version 3 adds the longest run and the wins by tries to version 2
    local a, b, c, n, m, bits, moves = saved:match("^2 (%d+) (%d+) (%d+) (%d+) ([plw])\n(%x*)\n(%l*)$")
    local top, tries
    if not a then
      a, b, c, top, n, m, tries, bits, moves =
        saved:match("^3 (%d+) (%d+) (%d+) (%d+) (%d+) ([plw]) ([%d,]*)\n(%x*)\n(%l*)$")
    end
    if not a then return load_days(saved) end
    played, won, streak = math.tointeger(tonumber(a)), math.tointeger(tonumber(b)), math.tointeger(tonumber(c))
    best = math.max(streak, math.tointeger(tonumber(top or "0")) or 0)
    for count in (tries or ""):gmatch("%d+") do wins_in[#wins_in + 1] = math.tointeger(tonumber(count)) end
    current, mark, text = math.tointeger(tonumber(n)), m, moves
    for i = 1, #bits do
      local four = tonumber(bits:sub(i, i), 16)
      for k = 0, 3 do
        if four & 1 << k ~= 0 then used[(i - 1) * 4 + k + 1] = true end
      end
    end
  end

  local function save()
    local last = 0
    for i in pairs(used) do last = math.max(last, i) end
    local bits = {}
    for i = 1, last, 4 do
      local four = 0
      for k = 0, 3 do
        if used[i + k] then four = four | 1 << k end
      end
      bits[#bits + 1] = string.format("%x", four)
    end
    local counts = {}
    for i = 1, #wins_in do counts[i] = tostring(wins_in[i] or 0) end
    lobly.save(string.format("3 %d %d %d %d %d %s %s\n%s\n%s", played, won, streak, best, current, mark,
      table.concat(counts, ","), table.concat(bits), text:sub(1, 7000)))
  end

  -- The game that was left unfinished: its puzzle and what was played, or nil
  function words.unfinished(count)
    if mark == "p" and current >= 1 and current <= count then return current, text end
  end

  -- A random puzzle of `count`. None comes back before all were played.
  function words.pick(count)
    local free = {}
    for i = 1, count do
      if not used[i] then free[#free + 1] = i end
    end
    if #free == 0 then
      used = {}
      for i = 1, count do
        if i ~= current then free[#free + 1] = i end
      end
    end
    current, mark, text = free[math.random(#free)], "p", ""
    used[current] = true
    save()
    return current
  end

  -- After each move. `state` is "play", "won" or "lost"; `tries`, for a win, how many it took.
  function words.keep(state, moves, tries)
    if mark == "p" and state ~= "play" then
      played = played + 1
      won = won + (state == "won" and 1 or 0)
      streak = state == "won" and streak + 1 or 0
      best = math.max(best, streak)
      if state == "won" and tries then
        for i = #wins_in + 1, tries do wins_in[i] = 0 end
        wins_in[tries] = wins_in[tries] + 1
      end
    end
    mark, text = state == "won" and "w" or state == "lost" and "l" or "p", moves
    save()
  end

  -- For a page of numbers: played, won, the current and the longest run, the wins by tries,
  -- and how many of `count` puzzles have not come up since the list last ran out
  function words.stats(count)
    local seen = 0
    for i in pairs(used) do
      if i <= count then seen = seen + 1 end
    end
    return { played = played, won = won, streak = streak, best = best, wins_in = wins_in, left = count - seen }
  end

  function words.score()
    return string.format("Played %d   Won %d   In a row %d", played, won, streak)
  end

  -- Tap areas, for the game too
  function words.clear() areas = {} end
  function words.area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end
  function words.tap(x, y)
    for i = #areas, 1, -1 do
      local a = areas[i]
      if x >= a[1] and x < a[1] + a[3] and y >= a[2] and y < a[2] + a[4] then
        a[5]()
        return true
      end
    end
    return false
  end

  function words.button(label, x, y, w, h, action, filled, font)
    font = font or "medium"
    if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
    local _, text_h = lobly.text_size(label, font)
    lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
    words.area(x, y, w, h, action)
  end

  -- A line drawn with round dots, in any color
  local function stroke(x1, y1, x2, y2, r, color)
    local steps = math.max(math.abs(x2 - x1), math.abs(y2 - y1)) // 2 + 1
    for k = 0, steps do
      lobly.circle(x1 + (x2 - x1) * k // steps, y1 + (y2 - y1) * k // steps, r, color)
    end
  end

  -- A key beside the letters: { label, action [, "enter" or "delete"] }
  local function side_key(key, x, y, w, h)
    if key[3] == "enter" then
      -- Black, with a white tick
      lobly.rect(x, y, w, h, "black", 8)
      local cx, cy = x + w // 2, y + h // 2
      stroke(cx - 13, cy + 1, cx - 4, cy + 10, 3, "white")
      stroke(cx - 4, cy + 10, cx + 13, cy - 10, 3, "white")
      words.area(x, y, w, h, key[2])
    elseif key[3] == "delete" then
      -- A backspace key: a label pointing left, with a cross in it
      lobly.frame(x, y, w, h, 2, 8)
      local cx, cy = x + w // 2, y + h // 2
      local l, r, t, b = cx - 19, cx + 17, cy - 12, cy + 12
      lobly.line(l, cy, l + 11, t, 3)
      lobly.line(l, cy, l + 11, b, 3)
      lobly.line(l + 11, t, r, t, 3)
      lobly.line(l + 11, b, r, b, 3)
      lobly.line(r, t, r, b, 3)
      lobly.line(cx - 3, cy - 6, cx + 9, cy + 6, 3)
      lobly.line(cx - 3, cy + 6, cx + 9, cy - 6, 3)
      words.area(x, y, w, h, key[2])
    else
      words.button(key[1], x, y, w, h, key[2], false, "small")
    end
  end

  -- `style(letter)` is "hit", "near", "miss" or nothing. `left` and `right` are keys for side_key().
  function words.keyboard(y, on_key, style, left, right)
    local w = lobly.size()
    local key_w, gap, key_h = 43, 4, 60
    for r, letters in ipairs({ "qwertyuiop", "asdfghjkl", "zxcvbnm" }) do
      local row_y = y + (r - 1) * (key_h + gap)
      local x = (w - #letters * (key_w + gap) + gap) // 2
      if r == 3 then
        if left then side_key(left, 7, row_y, x - gap - 7, key_h) end
        local after = x + #letters * (key_w + gap)
        if right then side_key(right, after, row_y, w - 7 - after, key_h) end
      end
      for letter in letters:gmatch(".") do
        local kind = style and style(letter)
        local color = "black"
        if kind == "hit" then
          lobly.rect(x, row_y, key_w, key_h, "black", 8)
          color = "white"
        elseif kind == "near" then
          lobly.frame(x, row_y, key_w, key_h, 5, 8)
        elseif kind == "miss" then
          -- Not in the word: small and gray, with no key around it
          color = "gray"
        else
          lobly.frame(x, row_y, key_w, key_h, 1, 8)
        end
        local font = kind == "miss" and "small" or "large"
        local _, text_h = lobly.text_size(letter, font)
        lobly.text(letter:upper(), x + key_w // 2, row_y + (key_h - text_h) // 2, font, "center", color)
        words.area(x, row_y, key_w + gap, key_h + gap, function() on_key(letter) end)
        x = x + key_w + gap
      end
    end
  end
end
