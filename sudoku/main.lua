-- Sudoku: pick a square, then a digit. The dark digits can't be changed.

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
end

local function save()
  local cells = {}
  for i = 1, 81 do
    cells[i] = string.format("%d%d%d%03x", solution[i], given[i] and 1 or 0, digits[i], notes[i])
  end
  lobly.save("1 " .. level .. " " .. table.concat(cells))
end

local function restore()
  local name, cells = (lobly.load() or ""):match("^1 (%a+) (%x+)$")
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
  solved = true
  lobly.beep(2000, 120)
  lobly.beep(2600, 200)
end

local function button(label, x, y, w, h, filled, action)
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local _, text_h = lobly.text_size(label, "large")
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, "large", "center", filled and "white" or "black")
  zones[#zones + 1] = { x = x, y = y, w = w, h = h, action = action }
end

local app = {}

function app.start()
  if not restore() then new_game() end
end

function app.draw()
  local w = lobly.size()
  local top = lobly.header()
  zones = {}
  cell = 50
  left, grid_y = (w - cell * 9) // 2, top + 14

  local placed, wrong, empty = {}, 0, 0
  for i = 1, 81 do
    local x, y = left + (i - 1) % 9 * cell, grid_y + (i - 1) // 9 * cell
    local digit = digits[i]
    if given[i] then lobly.rect(x, y, cell, cell, "light") end
    if digit > 0 then
      placed[digit] = (placed[digit] or 0) + 1
      lobly.big(tostring(digit), x + cell // 2, y + cell // 2 - 14, 1, "center")
      if digit ~= solution[i] then
        wrong = wrong + 1
        if checked then lobly.line(x + 8, y + cell - 8, x + cell - 8, y + 8, 3) end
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
    lobly.frame(left + (selected - 1) % 9 * cell, grid_y + (selected - 1) // 9 * cell, cell, cell, 5)
  end

  local y = grid_y + cell * 9 + 8
  local message = NAMES[level] .. ", " .. empty .. " left"
  if solved then
    message = "Solved!"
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
  lobly.text("New:", 18, y + 11, "large")
  local level_w = (w - 30 - 66 - 16) // 3
  for i, name in ipairs(LEVELS) do
    button(NAMES[name], 81 + (level_w + 8) * (i - 1), y, level_w, 50, false, function()
      level = name
      new_game()
      lobly.redraw(true)
    end)
  end
end

function app.tap(x, y)
  if not cell then return end
  if x >= left and x < left + cell * 9 and y >= grid_y and y < grid_y + cell * 9 then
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

app.stop = save

return app
