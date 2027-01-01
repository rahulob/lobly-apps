-- Sudoku: pick a square, then a digit. The dark digits can't be changed.
-- The clock runs while the puzzle is on the screen; the home page keeps the times.

-- Made by tools/make_sudoku.py. Each letter is the solution's digit: a to i are
-- shown from the start, A to I are left to find. Every new game shuffles one of
-- these into a different puzzle.
local PUZZLES = {
  easy = {
    "IAEcGbhDFCHBfdaEigfgDheIbcaHFGiAcDeBEdAgBHCfIbCiEFdGaHgbFaCeiHdAiCdhgFBedehBIfAGC",
    "cfgAEdBIhhiDBCFGeAEABHigDfCfBCEdIAhgadegFHcBIghIcABeDfbEhigCFadIcFdbAhgedGAFHeICb",
    "IEGDAchfBbdHFIGeacCafHBeDgIAIbcEDFHgfhDiGaCBEegcBfhiDAgBIehFAcdHcaGdibEfDfeaCBgIH",
    "GiHEFDAcBAbCighDfeFeDbcAihgcHgfdibEAIDeaBCFGHBafgheCDiHGbCIfEAddCaHEBGifEFiDaghbC",
    "FHDAiBGCEacbefGdHiiegHDcfBaHGIBEfAdCbaCGHdieFEdfICahGBcbAfghEiDDiHcaEbfggFEDBiCaH",
    "cgafiEDBhdbEaHGcIfiFhbCdgEaHCbDeIafGGAicfHEdbEdFGABIHCfeGIbAHcDaHcEdfbGIbIdhGCfAE",
    "BDagCIehfEFhAdBICGiCgEHFbdahBciegfADGifbaDcEhAeDHFCGbiCabFGhdIEDGEciAHfBfhiDBeAgc",
    "GIEBFaChDCDbgEhaifaHFCiDeGBiGAFcebDHbfCDHigEahedABGiFCdahiGcfbEEBIhAfDcgFCgeDbhAi",
    "EIhdFBCAgdCAhgIEfBbGfecaidHFAeCiGHbdHDcAbeGIfIBgfDHAEcgeIbhDfcacHDiAFbGeAfBgeCDhI",
    "IdHGCbaefEgbFdAHIcacfiHEbgDGHdcifEAbCBeAGdifHFAIEBHcdghEADFcgbiBFghaiDCeDIcbEGfHA",
    "gFdHbAeIcbihgEcdaFeCAFDihbgCHeDiBgfAfABecgiHDDgIaHFbCEiecBAdfgHHBGcFEaDIaDfIGhCEB",
    "CAfeGdhbiDiGFhbcEAbhEcIADFgfEAIdGbcHGDcbFhAiEhBIaeCGdFecbHaFIGDafdGBiEhCIGhdcEFab",
    "BfdcIgHaEIeGhfaCbDaHCBdeFGicDBEHfGiagAhIbcdEFEIFGaDbcHDCAfebiHghBedGiaFcfgiACHEDB",
    "BaiDHgEFcfeGibCdAhhDcfeAIGbgCFbDiahEdhecAfGbiaIbHgEFCdiGHeFBCDAebaGcdHiFCFDAIhBEG",
    "eigbDCFAHBCHEFagDIfDaGiHEcBGbCihFaEDdefacBiHgHAiDgEBfcIhDfagcbeCFbheIdGAAGeCbDhIf",
    "FDeacgihBHAcEbidfgIgBdHFaCedeACihGbfCBIfGaedHghFbedCIAEIGHfCbADAchGDBFeibFDIAEhgC",
  },
  medium = {
    "GACbHFdeIFHigEDAcBEdbCAiGHFhFaDgeIBCIgdFcbHaEBCEAIHfGdaIFeBGcDHCbHIdAefGDeGHfCBia",
    "DbHICeFGaEFIdgABhCaGcfHBEIDiABEDgHcFceGHAFiDBfhdCBiaEGGCeafHdbIBIaGeDcFhhDFBiCGAE",
    "aBCdiFGHEhGebACDIffIdHEGAbcdAfCHbEGIIHBAGeFcDCeGiFDhabBFhGdICEaECAFBHidgGdiEcABFh",
    "GEaihCbFDBFHDaeicgdiCgbfEHaACifEbGDHEbDHGaCIFhGFCiDABeFAbeDIHGCIdGACHfEBcHEBFgdaI",
    "fIBDEhaGcCAGIBFEdHdEHcagFBIEcfhDbiAGHbIGFACEDaGdeIcbHFgHAfcEdiBIfEBgdHCaBDCAHIgfE",
    "CdeFBAhGigFHicEBDaaBiGDHEcfbeDCAGIFhIAFehDCbGHCGBfiDAEFIaDECghBehCaGbFidDGBHIfAEc",
    "GEDcIAbhFiCbhfgdAeHFadbEgCIfICedBhGADBgAhFiECeAhGCiFDBCgFbaHeIDAHIfEDCBGBdEIGCaFH",
    "AIFBGdChehCgiaEfDBDBEfChgaIcFHDiBAegGdbAeCHIFIeaHFgBCdbGdCHieFAFHiEbADGceACGDFIBH",
    "eHIGDcbFABaGeHFIDccdFAibGheFCADgIhebiBHfeADCGGedCBhAIfDFbIcGEaHhICBAeFGDAgEhfDCBI",
    "BCGeiAdHFFIhCgDebADEAbHfgICIdbFEHAcGAHEGDcBFiGfCiABhDECaFDbGIEhhbIaFeCGdegDHcIfAb",
    "CeiADBHgFFAGIHCdbEhBDFeGAIcEdFbCIGaHIHaGFDcEBGCBHaeIfddiecBAFHgbghDIfeCAaFCeGHBdi",
    "AcIbfDEhGdFGHAEbICeHBgIcADFgDHeciFBaCaEFHBDGiiBfaDGhCeHGaCBfIEDBICdEagfHFeDiGHcAb",
    "CDHEGAiFbaGEIbFcdHiFbcHdgAEbaDgEHFIcFHIBDCAegGeCfaibHDEiahCBDGFDBgaFEHCIhcFDIGebA",
    "dbaCEFIhGfGeHdIaCBICHAGbfDehaIGfEcbDBecIHDGFAGDFBCaEIHefGDihbaCCHbFAgDEIaIdeBcHGF",
    "IGBdeHCAfeHaFgCBidCFdAIBeghAbecfIhDGgCHEaDIfBFDIhBgaCebAFgCeDHIDiCBHFGEAheGIDaFBC",
    "GbFcHIEaDCEdgfAIhbAIHEbdCGFBfAiDhGcEEhGACBFDIIdCfgEabHHgEDafBICfcbhIGDEADaIbeCHfG",
  },
  hard = {
    "FabeHCIDGcHEGdIBfAgdIABFHECdIFcgAeHbHGABfECIDEBCHIdGAFICgDAHFbeAEhFcBdgIBFDieGAch",
    "CBhgAFeDIEGACIdhBfDFiBEHAGCBHCfDaGIeIDgeCBFhAaEfIHGDCbgIBDFeCAHFADHBciEGHceAgibfD",
    "BegHDaCIffcHIBGadEIADeCFHbGABFGIcEHDDhEAfBIGCCGIdeHfaBgDCfHIBEAHFAbGEDcIEiBcAdgFh",
    "FEAgHDiCBGbCEFIdHahdICABGFEBGhICeADFDAfBGheiCCiEAdfbGHAfBDIcHEGeCdHBgfaIIHGFeACbD",
    "GciABDHEfaHDFeIGCBbfEhGcDAIDGCEibAfhHBFCDAIGEeIagHFCbDIEhBcGFDACAbDfhEigfdGIAEBHC",
    "FchiBDagEiGDeaHBFCABegCFHIddIGAfECbhEHFBiCGDACABHdGfEiGFicEADHbBDaFHIEcgHeCDGBIAF",
    "EiACGfbHDFCbaDHeGIdGHIBECaFiHgBCDFEaceDgFAhIBaBFheIGDChFEdIBacgBDCeAGIFHGAIFhCdBE",
    "EHADBFGiCDcIaHgfBEGFbiCeDHaiGDeACBFHFbEhIDCAgCaHGfBeDIAegBdIHcFbICFGHAeDHdfCEaIGB",
    "GFACdbIHedeHIGFbCABIcaHEDGFHCFBeDgaIABigFcedHEDGHiAFBcCADFBiheGfHBEaGCiDIgEdCHAFB",
    "DFiGHaCEBABEDcIGHfGHCFEbdIACgAeiFHbDfdBhAGIcEEIHCbDfAGIAGBFHEdChedAGCbFIBcFideAgH",
    "eGfcHAdIBIdhBEfGCAABCDiGFHeHcEFGDabiFIdeABcGHGaBiCHEDFCEghFIbaDBfIAdCHEgdHAGBEIFC",
    "fEgIAcBdHDIHFGbcEABCAEhdIfGHGfBcEAIDEbCaDIHGFiADHfGeBCgdECIAfHBCFiDBHGaEAhbgeFDcI",
    "fdGAbECHICHefiGADBBIaCHdeGFEgdIAhBFCHFCeDBgiAIABGFcDEhgcFbEIHAdDbIHGAFcEAeHdCFibG",
    "BDEiFHgCaIfACGEDBhcHgBdAiEFDECGHiafbFAieBCHGDHgbFADCIEECdHIFbAGaBFDcgEhIGiHaEbFDC",
    "CHFBiDEgAIDEhgaBFCGbAcFeDIHfIDGECAHbAgHIdBcEFBeCAHFIdGDaiFCHgbEefBdaGHCIhcGEBIfAD",
    "hEFAIcDgbDAgfBhIEccbIDGEfHaBIAeCGHFDFGCHDABiEEdhBfIcAGIhDgaBECFGCbIEFADHAfEChdgBI",
  },
}
local LEVELS = { "easy", "medium", "hard" }
local NAMES = { easy = "Easy", medium = "Medium", hard = "Hard" }

local level = "easy"
local solution, given = {}, {} -- per cell
local digits, notes = {}, {} -- the player's digit (0 is empty) and a bit per pencilled digit
local selected = 41
local note_mode, checked, solved = false, false, false
local zones = {}
local cell, left, grid_y
local view = "home" -- "home" or "game"
-- For each level: puzzles solved, the best time and all the time, in seconds
local scores = { easy = { 0, 0, 0 }, medium = { 0, 0, 0 }, hard = { 0, 0, 0 } }
local elapsed_ms = 0 -- on this puzzle
local mark_ms, last_input_ms = 0, 0
local IDLE_MS = 5 * 60 * 1000 -- with no tap for this long, the clock stops
local new_best = false
local shown_minute = -1

local function running() return view == "game" and not solved end

-- Adds the time since the last call to the puzzle's, if it was on the screen and in use
local function clock()
  local now = lobly.millis()
  if running() then
    local until_ms = math.min(now, last_input_ms + IDLE_MS)
    if until_ms > mark_ms then elapsed_ms = elapsed_ms + (until_ms - mark_ms) end
  end
  mark_ms = now
end

local function seconds() return elapsed_ms // 1000 end

local function duration(total)
  if total >= 3600 then return string.format("%d:%02d:%02d", total // 3600, total // 60 % 60, total % 60) end
  return string.format("%d:%02d", total // 60, total % 60)
end

local function shuffled(list)
  for i = #list, 2, -1 do
    local j = math.random(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- An order of the 9 rows (or columns) that keeps the 3x3 boxes whole
local function line_order()
  local order = {}
  for _, band in ipairs(shuffled({ 0, 1, 2 })) do
    for _, line in ipairs(shuffled({ 0, 1, 2 })) do order[#order + 1] = band * 3 + line end
  end
  return order
end

local function new_game()
  local list = PUZZLES[level]
  local source = list[math.random(#list)]
  local rows, columns = line_order(), line_order()
  local swap = shuffled({ 1, 2, 3, 4, 5, 6, 7, 8, 9 })
  local turned = math.random(2) == 1
  for i = 1, 81 do
    local r, c = rows[(i - 1) // 9 + 1], columns[(i - 1) % 9 + 1]
    if turned then r, c = c, r end
    local code = source:byte(r * 9 + c + 1)
    given[i] = code >= 97
    solution[i] = swap[code >= 97 and code - 96 or code - 64]
    digits[i] = given[i] and solution[i] or 0
    notes[i] = 0
  end
  selected, note_mode, checked, solved = 41, false, false, false
  elapsed_ms, new_best = 0, false
end

local function save()
  local cells = {}
  for i = 1, 81 do
    cells[i] = string.format("%d%d%d%03x", solution[i], given[i] and 1 or 0, digits[i], notes[i])
  end
  local kept = {}
  for _, name in ipairs(LEVELS) do kept[#kept + 1] = table.concat(scores[name], " ") end
  -- Version 2 adds the times to version 1
  lobly.save(string.format("2 %s %d %s %s", level, seconds(), table.concat(kept, " "), table.concat(cells)))
end

local function restore()
  local saved = lobly.load() or ""
  local name, cells = saved:match("^1 (%a+) (%x+)$")
  if not name then
    local time, numbers
    name, time, numbers, cells = saved:match("^2 (%a+) (%d+) ([%d ]+) (%x+)$")
    if not name then return false end
    local list = {}
    for n in numbers:gmatch("%d+") do list[#list + 1] = math.tointeger(tonumber(n)) end
    if #list == 9 then
      for k, level_name in ipairs(LEVELS) do scores[level_name] = { list[k * 3 - 2], list[k * 3 - 1], list[k * 3] } end
    end
    elapsed_ms = (math.tointeger(tonumber(time)) or 0) * 1000
  end
  if not NAMES[name] or #cells ~= 81 * 6 then return false end
  level = name
  for i = 1, 81 do
    local s, g, d, n = cells:sub(i * 6 - 5, i * 6):match("^([1-9])([01])(%d)(%x%x%x)$")
    if not s then return false end
    solution[i], given[i], digits[i] = math.tointeger(tonumber(s)), g == "1", math.tointeger(tonumber(d))
    notes[i] = tonumber(n, 16)
  end
  solved = table.concat(digits) == table.concat(solution)
  return true
end

local function same_unit(a, b)
  local ra, ca, rb, cb = (a - 1) // 9, (a - 1) % 9, (b - 1) // 9, (b - 1) % 9
  return ra == rb or ca == cb or (ra // 3 == rb // 3 and ca // 3 == cb // 3)
end

local function enter(digit)
  if given[selected] or solved then return end
  checked = false
  if note_mode and digit > 0 then
    if digits[selected] == 0 then notes[selected] = notes[selected] ~ (1 << (digit - 1)) end
    return
  end
  if digit == 0 and digits[selected] == 0 then notes[selected] = 0 end
  digits[selected] = digits[selected] ~= digit and digit or 0
  if digits[selected] == 0 then return end
  notes[selected] = 0
  for i = 1, 81 do
    if same_unit(i, selected) then notes[i] = notes[i] & ~(1 << (digit - 1)) end
  end
  for i = 1, 81 do
    if digits[i] ~= solution[i] then return end
  end
  clock()
  solved = true
  local score, time = scores[level], math.max(1, seconds())
  new_best = score[2] == 0 or time < score[2]
  score[1], score[3] = score[1] + 1, score[3] + time
  if new_best then score[2] = time end
  lobly.beep(2000, 120)
  lobly.beep(2600, 200)
end

-- A line of round dots, in any color
local function slash(x1, y1, x2, y2, color)
  local count = math.max(math.abs(x2 - x1), math.abs(y2 - y1)) // 2 + 1
  for k = 0, count do lobly.circle(x1 + (x2 - x1) * k // count, y1 + (y2 - y1) * k // count, 2, color) end
end

-- A small stopwatch: a ring, a button on top and one hand
local function stopwatch(x, y)
  lobly.circle(x + 11, y + 13, 10)
  lobly.circle(x + 11, y + 13, 7, "white")
  lobly.rect(x + 8, y, 7, 3, "black")
  lobly.rect(x + 10, y + 7, 2, 7, "black")
end

local function button(label, x, y, w, h, filled, action, font)
  font = font or "large"
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local _, text_h = lobly.text_size(label, font)
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
  zones[#zones + 1] = { x = x, y = y, w = w, h = h, action = action }
end

local function show(name)
  clock()
  view = name
  mark_ms = lobly.millis()
  lobly.redraw(true)
end

local function start_level(name)
  level = name
  new_game()
  show("game")
end

local function left_to_fill()
  local empty = 0
  for i = 1, 81 do
    if digits[i] ~= solution[i] then empty = empty + 1 end
  end
  return empty
end

-- A small sudoku box for the top of the home page: a 3 by 3 block with a few digits
local function emblem(x, y, size)
  local third = size // 3
  lobly.frame(x, y, size, size, 4, 6)
  for k = 1, 2 do
    lobly.rect(x + k * third - 1, y + 4, 2, size - 8)
    lobly.rect(x + 4, y + k * third - 1, size - 8, 2)
  end
  for i, digit in pairs({ [1] = "5", [5] = "3", [9] = "7", [3] = "1" }) do
    local cx, cy = x + (i - 1) % 3 * third + third // 2, y + (i - 1) // 3 * third + third // 2
    lobly.text(digit, cx, cy - 12, "medium", "center")
  end
end

-- Home: the puzzle to go back to, and for each level how many were solved and how fast
local function draw_home(top)
  local w, h = lobly.size()
  local y = top + 20
  emblem(24, y, 72)
  local solved_all, time_all = 0, 0
  for _, name in ipairs(LEVELS) do
    solved_all, time_all = solved_all + scores[name][1], time_all + scores[name][3]
  end
  lobly.text(solved_all == 1 and "1 puzzle solved" or string.format("%d puzzles solved", solved_all), 112, y + 2, "large")
  lobly.text(string.format("%s spent solving them", duration(time_all)), 112, y + 40, "small")
  y = y + 100

  if not solved then
    local label = string.format("Resume %s   ·   %s", NAMES[level], duration(seconds()))
    button(label, 24, y, w - 48, 64, true, function() show("game") end)
    lobly.text(string.format("%d squares left. The clock stops while you are away.", left_to_fill()), w // 2, y + 72,
      "small", "center")
    y = y + 110
  else
    lobly.text("Pick a level for a new puzzle", w // 2, y + 20, "medium", "center")
    y = y + 70
  end

  local card_h = (h - 24 - y) // 3 - 12
  for _, name in ipairs(LEVELS) do
    local score = scores[name]
    lobly.frame(24, y, w - 48, card_h, 2, 12)
    lobly.text(NAMES[name], 44, y + 16, "large")
    local facts = {
      { tostring(score[1]), "Solved" },
      { score[2] > 0 and duration(score[2]) or "-", "Best" },
      { score[1] > 0 and duration(score[3] // score[1]) or "-", "Average" },
    }
    local col_w = (w - 48 - 40 - 130) // 3
    for k, fact in ipairs(facts) do
      local x = 44 + (k - 1) * col_w
      lobly.text(fact[1], x, y + card_h - 66, "large")
      lobly.text(fact[2], x, y + card_h - 34, "small")
    end
    button("New", w - 24 - 20 - 110, y + (card_h - 56) // 2, 110, 56, false, function() start_level(name) end)
    y = y + card_h + 12
  end
end

local app = {}

function app.start()
  if not restore() then new_game() end
  view = "home"
  mark_ms, last_input_ms = lobly.millis(), lobly.millis()
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header("Sudoku")
  zones = {}
  if view == "home" then
    cell = nil
    draw_home(top)
    return
  end
  cell = 50
  left, grid_y = (w - cell * 9) // 2, top + 14

  local placed, wrong, empty = {}, 0, 0
  -- The digit of the chosen square, shown black wherever it stands
  local same = digits[selected] or 0
  for i = 1, 81 do
    local x, y = left + (i - 1) % 9 * cell, grid_y + (i - 1) // 9 * cell
    local digit = digits[i]
    local lit = same > 0 and digit == same and not solved
    if lit then
      lobly.rect(x, y, cell, cell, "black")
    elseif given[i] then
      lobly.rect(x, y, cell, cell, "light")
    end
    if digit > 0 then
      placed[digit] = (placed[digit] or 0) + 1
      lobly.big(tostring(digit), x + cell // 2, y + cell // 2 - 14, 1, "center", lit and "white" or "black")
      if digit ~= solution[i] then
        wrong = wrong + 1
        if checked then slash(x + 8, y + cell - 8, x + cell - 8, y + 8, lit and "white" or "black") end
      end
    else
      empty = empty + 1
      for d = 1, 9 do
        if notes[i] & (1 << (d - 1)) ~= 0 then
          lobly.text(tostring(d), x + 10 + (d - 1) % 3 * 15, y + 1 + (d - 1) // 3 * 15, "small", "center")
        end
      end
    end
  end
  for k = 0, 9 do
    local thick = k % 3 == 0 and 4 or 1
    lobly.rect(left + k * cell - thick // 2, grid_y, thick, cell * 9)
    lobly.rect(left - 2, grid_y + k * cell - thick // 2, cell * 9 + 4, thick)
  end
  if not solved then
    local sx, sy = left + (selected - 1) % 9 * cell, grid_y + (selected - 1) // 9 * cell
    lobly.frame(sx, sy, cell, cell, 5)
    if same > 0 then
      -- A black square needs a white ring inside to show that it is the chosen one
      local a, t = 7, 3
      lobly.rect(sx + a, sy + a, cell - 2 * a, t, "white")
      lobly.rect(sx + a, sy + cell - a - t, cell - 2 * a, t, "white")
      lobly.rect(sx + a, sy + a, t, cell - 2 * a, "white")
      lobly.rect(sx + cell - a - t, sy + a, t, cell - 2 * a, "white")
    end
  end

  local y = grid_y + cell * 9 + 8
  shown_minute = seconds() // 60
  -- The clock, at the right end of the title row
  local clock_text = solved and duration(seconds()) or string.format("%d min", shown_minute)
  local clock_w = lobly.text_size(clock_text, "large")
  lobly.text(clock_text, w - 18, top - 46, "large", "right")
  stopwatch(w - 18 - clock_w - 30, top - 43)
  local message = string.format("%s   ·   %d left", NAMES[level], empty)
  if solved then
    message = string.format(new_best and "Solved in %s, a new best!" or "Solved in %s", duration(seconds()))
  elseif checked then
    message = wrong == 0 and "No mistakes so far" or wrong == 1 and "1 mistake" or wrong .. " mistakes"
  end
  lobly.text(message, w // 2, y, "large", "center")

  y = y + 36
  for d = 1, 9 do
    local x = left + (d - 1) * cell
    if (placed[d] or 0) < 9 then
      button(tostring(d), x + 2, y, cell - 4, 54, false, function() enter(d) end)
    end
  end
  local third = (w - 30 - 16) // 3
  y = y + 62
  button(note_mode and "Notes: on" or "Notes", 15, y, third, 50, note_mode, function() note_mode = not note_mode end)
  button("Erase", 15 + third + 8, y, third, 50, false, function() enter(0) end)
  button("Check", 15 + (third + 8) * 2, y, third, 50, false, function() checked = not checked end)
  y = y + 58
  local half = (w - 30 - 8) // 2
  if solved then
    button("Stats", 15, y, half, 50, false, function() show("home") end)
    button("New " .. NAMES[level], 15 + half + 8, y, half, 50, true, function() start_level(level) end)
  else
    button("Pause and stats", 15, y, w - 30, 50, false, function() show("home") end)
  end
end

function app.tap(x, y)
  clock()
  last_input_ms = lobly.millis()
  if cell and x >= left and x < left + cell * 9 and y >= grid_y and y < grid_y + cell * 9 then
    selected = (y - grid_y) // cell * 9 + (x - left) // cell + 1
    lobly.redraw()
    return
  end
  for _, z in ipairs(zones) do
    if x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then
      z.action()
      save()
      lobly.redraw()
      return
    end
  end
end

function app.tick()
  clock()
  if running() and seconds() // 60 ~= shown_minute then lobly.redraw() end
end

function app.button(name)
  clock()
  last_input_ms = lobly.millis()
  if name == "confirm" and view == "home" then
    if solved then start_level(level) else show("game") end
  end
end

function app.stop()
  clock()
  save()
end

return app
