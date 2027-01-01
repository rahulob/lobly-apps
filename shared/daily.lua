-- For games with a puzzle a day. tools/make_catalog.py copies this file into
-- them, because an app is a single file. Day 1 is 1 January 2026.
local daily = {}
do
  local EPOCH = 20454 -- 1 January 2026, in days since 1970
  local NO_CLOCK_DAY = 366 -- 1 January 2027, when the clock is not set
  local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December" }
  local WEEK = { "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su" }

  local records = {} -- by day: { mark, text }
  local touched = {} -- days with a text, last played at the end
  local areas = {}
  local shown_year, shown_month

  function daily.date(day)
    local z = day - 1 + EPOCH + 719468
    local era = z // 146097
    local doe = z - era * 146097
    local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
    local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
    local mp = (5 * doy + 2) // 153
    local month = mp < 10 and mp + 3 or mp - 9
    return yoe + era * 400 + (month <= 2 and 1 or 0), month, doy - (153 * mp + 2) // 5 + 1
  end

  function daily.day(year, month, date)
    local y = month <= 2 and year - 1 or year
    local era = y // 400
    local yoe = y - era * 400
    local doy = (153 * (month > 2 and month - 3 or month + 9) + 2) // 5 + date - 1
    return era * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468 - EPOCH + 1
  end

  -- The day, and whether the clock knows it
  function daily.today()
    local now, offset = lobly.time()
    if not now then return NO_CLOCK_DAY, false end
    return math.max(1, (now + (offset or 0)) // 86400 - EPOCH + 1), true
  end

  function daily.label(day)
    local year, month, date = daily.date(day)
    return string.format("%d %s %d", date, MONTHS[month]:sub(1, 3), year)
  end

  -- One mark per day: "w" won, "l" lost, "p" begun. The text is what was
  -- played; the days played longest ago lose it when the file is full.
  function daily.load()
    records, touched = {}, {}
    local saved = lobly.load() or ""
    local marks, rest = saved:match("^1 ([%.wlp]*)\n(.*)$")
    if not marks then return end
    for day = 1, #marks do
      local mark = marks:sub(day, day)
      if mark ~= "." then records[day] = { mark = mark } end
    end
    for day, text in rest:gmatch("(%d+) (%S*)\n") do
      day = math.tointeger(tonumber(day))
      if records[day] then
        records[day].text = text
        touched[#touched + 1] = day
      end
    end
  end

  function daily.save()
    local last = 0
    for day in pairs(records) do last = math.max(last, day) end
    local marks = {}
    for day = 1, last do marks[day] = records[day] and records[day].mark or "." end
    local room = 8000 - last
    local lines = {}
    for i = #touched, 1, -1 do
      local day = touched[i]
      local line = day .. " " .. records[day].text .. "\n"
      room = room - #line
      if room < 0 then break end
      table.insert(lines, 1, line)
    end
    lobly.save("1 " .. table.concat(marks) .. "\n" .. table.concat(lines))
  end

  function daily.get(day)
    local record = records[day]
    return record and record.mark, record and record.text
  end

  function daily.set(day, mark, text)
    records[day] = { mark = mark, text = text }
    for i = #touched, 1, -1 do
      if touched[i] == day then table.remove(touched, i) end
    end
    touched[#touched + 1] = day
    daily.save()
  end

  -- Played, won, and the days won in a row up to today
  function daily.score()
    local played, won, streak = 0, 0, 0
    for _, record in pairs(records) do
      if record.mark ~= "p" then played = played + 1 end
      if record.mark == "w" then won = won + 1 end
    end
    local day = daily.today()
    if not (records[day] and records[day].mark == "w") then day = day - 1 end
    while records[day] and records[day].mark == "w" do
      streak, day = streak + 1, day - 1
    end
    return played, won, streak
  end

  -- Tap areas, for the game too
  function daily.clear() areas = {} end
  function daily.area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end
  function daily.tap(x, y)
    for i = #areas, 1, -1 do
      local a = areas[i]
      if x >= a[1] and x < a[1] + a[3] and y >= a[2] and y < a[2] + a[4] then
        a[5]()
        return true
      end
    end
    return false
  end

  function daily.button(label, x, y, w, h, action, filled, font)
    font = font or "medium"
    if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
    local _, text_h = lobly.text_size(label, font)
    lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
    daily.area(x, y, w, h, action)
  end

  -- `style(letter)` is "hit", "near", "miss" or nothing. `extra` is a list of { label, action }.
  function daily.keyboard(y, on_key, style, left, right)
    local w = lobly.size()
    local key_w, gap, key_h = 43, 4, 60
    for r, letters in ipairs({ "qwertyuiop", "asdfghjkl", "zxcvbnm" }) do
      local row_y = y + (r - 1) * (key_h + gap)
      local x = (w - #letters * (key_w + gap) + gap) // 2
      if r == 3 then
        if left then daily.button(left[1], 7, row_y, x - gap - 7, key_h, left[2], false, "small") end
        local after = x + #letters * (key_w + gap)
        if right then daily.button(right[1], after, row_y, w - 7 - after, key_h, right[2], false, "small") end
      end
      for letter in letters:gmatch(".") do
        local kind = style and style(letter)
        local color = "black"
        if kind == "hit" then
          lobly.rect(x, row_y, key_w, key_h, "black", 8)
          color = "white"
        elseif kind == "near" then
          lobly.frame(x, row_y, key_w, key_h, 5, 8)
        elseif kind ~= "miss" then
          lobly.frame(x, row_y, key_w, key_h, 1, 8)
        end
        local font = kind == "miss" and "small" or "large"
        local _, text_h = lobly.text_size(letter, font)
        lobly.text(letter:upper(), x + key_w // 2, row_y + (key_h - text_h) // 2, font, "center", color)
        daily.area(x, row_y, key_w + gap, key_h + gap, function() on_key(letter) end)
        x = x + key_w + gap
      end
    end
  end

  function daily.open_calendar(day)
    shown_year, shown_month = daily.date(day)
  end

  local function turn(months)
    local index = shown_year * 12 + shown_month - 1 + months
    shown_year, shown_month = index // 12, index % 12 + 1
    lobly.redraw()
  end

  -- Calls choose(day) for a tapped day
  function daily.draw_calendar(y, current, choose)
    local w = lobly.size()
    local today, clock = daily.today()
    local first = daily.day(shown_year, shown_month, 1)
    local next_first = shown_month == 12 and daily.day(shown_year + 1, 1, 1) or daily.day(shown_year, shown_month + 1, 1)
    if first > 1 then daily.button("<", 16, y, 60, 52, function() turn(-1) end, false, "large") end
    if next_first <= today then daily.button(">", w - 76, y, 60, 52, function() turn(1) end, false, "large") end
    lobly.text(MONTHS[shown_month] .. " " .. shown_year, w // 2, y + 12, "large", "center")

    local cell = 62
    local left = (w - 7 * cell) // 2
    y = y + 70
    for i, name in ipairs(WEEK) do lobly.text(name, left + (i - 1) * cell + cell // 2, y, "small", "center") end
    y = y + 26
    local column = (first + EPOCH - 1 + 3) % 7 -- 1 January 1970 was a Thursday
    for day = first, next_first - 1 do
      local date = day - first
      local slot = column + date
      local x, cy = left + slot % 7 * cell, y + slot // 7 * cell
      local mark = daily.get(day)
      local color = "black"
      local open = day >= 1 and day <= today
      if mark == "w" then
        lobly.rect(x + 4, cy + 4, cell - 8, cell - 8, "black", 10)
        color = "white"
      elseif open then
        lobly.frame(x + 4, cy + 4, cell - 8, cell - 8, day == current and 4 or 1, 10)
      end
      if mark == "l" then lobly.line(x + 12, cy + cell - 12, x + cell - 12, cy + 12, 2) end
      if mark == "p" then lobly.circle(x + cell // 2, cy + cell - 13, 3) end
      local _, text_h = lobly.text_size("0", "medium")
      lobly.text(tostring(date + 1), x + cell // 2, cy + (cell - text_h) // 2, open and "medium" or "small", "center", color)
      if open then daily.area(x, cy, cell, cell, function() choose(day) end) end
    end

    y = y + 6 * cell + 10
    local played, won, streak = daily.score()
    lobly.text(string.format("Played %d   Won %d   In a row %d", played, won, streak), w // 2, y, "medium", "center")
    lobly.text(clock and "Black: won.  Struck out: lost.  Dot: begun." or "Connect to Wi-Fi once to set the date.",
      w // 2, y + 32, "small", "center")
    daily.button("Today", 24, y + 66, w - 48, 56, function() choose(today) end, true, "large")
  end
end
