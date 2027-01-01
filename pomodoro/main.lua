-- Pomodoro: 25 minutes of focus, then a 5 minute break. Every 4th break is 15 minutes.
-- The time changes every second; each square of the grid is one minute. Quick
-- refreshes leave ghosts, so once a minute the screen gets a clean one.

local PHASES = {
  focus = { label = "Focus", minutes = 25, next_hint = "Time to focus" },
  short = { label = "Short break", minutes = 5, next_hint = "Time for a break" },
  long = { label = "Long break", minutes = 15, next_hint = "Time for a long break" },
}
local ROUNDS = 4

local phase = "focus"
local done = 0 -- focus rounds finished in this set of 4
local running = false
local left_ms = PHASES.focus.minutes * 60000 -- as of started_at while running
local started_at = 0
local shown_seconds
local hint = "Ready when you are"
local buttons = {}

local function remaining()
  if not running then return left_ms end
  return math.max(0, left_ms - (lobly.millis() - started_at))
end

local function seconds_left()
  return (remaining() + 999) // 1000
end

-- Kept on the card, so that closing the app does not lose the timer. While it
-- runs, the end time is kept instead when the clock is set.
local function save()
  local seconds = remaining() // 1000
  local now = lobly.time()
  if running and now then
    lobly.save(string.format("1 %s %d end %d", phase, done, now + seconds))
  else
    lobly.save(string.format("1 %s %d left %d", phase, done, seconds))
  end
end

local function set_phase(name)
  phase = name
  running = false
  left_ms = PHASES[name].minutes * 60000
  hint = PHASES[name].next_hint
  lobly.keep_awake(false)
end

local function next_phase()
  if phase == "focus" then
    done = done + 1
    set_phase(done >= ROUNDS and "long" or "short")
  else
    if phase == "long" then done = 0 end
    set_phase("focus")
  end
end

local function run()
  started_at = lobly.millis()
  running = true
  lobly.keep_awake(true)
end

local function toggle()
  if running then
    left_ms = seconds_left() * 1000 -- whole seconds, as shown
    running = false
    hint = "Paused"
    lobly.keep_awake(false)
  else
    run()
  end
  lobly.beep(2400, 40)
  save()
  lobly.redraw()
end

local function reset()
  set_phase(phase)
  hint = "Ready when you are"
  save()
  lobly.redraw(true)
end

local function skip()
  next_phase()
  save()
  lobly.redraw(true)
end

local function finish_phase()
  next_phase()
  for _ = 1, 3 do
    lobly.beep(2000, 150)
    lobly.beep(0, 80)
    lobly.beep(2600, 250)
    lobly.beep(0, 400)
  end
  save()
  lobly.redraw(true)
end

local function restore()
  local name, count, kind, value = (lobly.load() or ""):match("^1 (%a+) (%d+) (%a+) (%d+)$")
  if not PHASES[name] then return end
  set_phase(name)
  done = math.min(math.tointeger(tonumber(count)) or 0, ROUNDS)
  value = math.tointeger(tonumber(value)) or 0
  local full = PHASES[name].minutes * 60
  if kind == "end" then
    local now = lobly.time()
    local seconds = now and value - now or full
    if seconds <= 0 then
      next_phase() -- it ended while the app was closed
    elseif seconds <= full then
      left_ms = seconds * 1000
      if now then run() end
    end
  elseif value > 0 and value < full then
    left_ms = value * 1000
    hint = "Paused"
  else
    hint = "Ready when you are"
  end
end

-- A minute that has begun counts as left
local function minutes_of(seconds)
  return (seconds + 59) // 60
end

-- "24:59" as large as fits. Every character keeps its own cell, so that only
-- the digits that change are redrawn on the panel.
local function draw_time(seconds, center, y, height, max_width)
  local scale, digit_w, colon_w, text_h = 9
  repeat
    scale = scale - 1
    digit_w, text_h = lobly.text_size("0", scale)
    digit_w = digit_w + scale
    colon_w = lobly.text_size(":", scale) + scale
  until digit_w * 4 + colon_w <= max_width or scale == 1
  local x = center - (digit_w * 4 + colon_w) // 2
  y = y + (height - text_h) // 2
  for char in string.format("%02d:%02d", seconds // 60, seconds % 60):gmatch(".") do
    local cell = char == ":" and colon_w or digit_w
    lobly.big(char, x + cell // 2, y, scale, "center")
    x = x + cell
  end
end

local function button(label, x, y, w, h, action, filled)
  if filled then
    lobly.rect(x, y, w, h, "black", 12)
  else
    lobly.frame(x, y, w, h, 3, 12)
  end
  local _, text_h = lobly.text_size(label, "large")
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, "large", "center", filled and "white" or "black")
  buttons[#buttons + 1] = { x = x, y = y, w = w, h = h, action = action }
end

local app = {}

function app.start()
  restore()
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header()
  local info = PHASES[phase]
  local seconds = seconds_left()
  local minutes = minutes_of(seconds)
  local center = w // 2
  shown_seconds = seconds
  buttons = {}

  lobly.text(info.label, center, top + 20, "large", "center")

  -- One dot per focus round in this set
  for i = 1, ROUNDS do
    local x = center + (i * 2 - ROUNDS - 1) * 15
    lobly.circle(x, top + 66, 8)
    if i > done then lobly.circle(x, top + 66, 5, "white") end
  end

  draw_time(seconds, center, top + 84, 176, w - 64)
  local y = top + 272 -- under the digits
  lobly.text(running and "Time left" or hint, center, y, "large", "center")

  -- Buttons sit at the bottom, and the grid is centred in the room between
  local margin, gap, button_h = 24, 12, 64
  local row2 = h - margin - button_h
  local row1 = row2 - gap - button_h
  button(running and "Pause" or "Start", margin, row1, w - margin * 2, button_h, toggle, true)
  local half = (w - margin * 2 - gap) // 2
  button("Reset", margin, row2, half, button_h, reset)
  button("Skip", margin + half + gap, row2, half, button_h, skip)

  local cell, space = 32, 8
  local rows = info.minutes // 5
  local grid_w = 5 * cell + 4 * space
  local grid_h = rows * cell + (rows - 1) * space
  local room_top = y + 32
  local gx, gy = center - grid_w // 2, room_top + (row1 - room_top - grid_h) // 2
  for i = 0, info.minutes - 1 do
    local x, cy = gx + i % 5 * (cell + space), gy + i // 5 * (cell + space)
    if i < info.minutes - minutes then
      lobly.rect(x, cy, cell, cell, "black", 4)
    else
      lobly.frame(x, cy, cell, cell, 2, 4)
    end
  end
end

function app.tap(x, y)
  for _, b in ipairs(buttons) do
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      b.action()
      return
    end
  end
end

function app.button(name)
  if name == "confirm" then toggle() end
end

function app.tick()
  if not running then return end
  if remaining() <= 0 then
    finish_phase()
    return
  end
  local seconds = seconds_left()
  if seconds ~= shown_seconds then
    lobly.redraw(shown_seconds ~= nil and minutes_of(seconds) ~= minutes_of(shown_seconds))
  end
end

function app.stop()
  save()
end

return app
