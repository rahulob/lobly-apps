-- Flashcards: studies the .apkg decks that Anki exports, with Anki's spaced repetition.
--
-- A deck file is a zip with an SQLite database. The database is unpacked once to <slot>.db and
-- then read in place, so a card is laid out only when it is shown. <slot>.idx holds the progress:
-- a 64-byte header, then one record per card in the order of the card ids.

local unpack, pack = string.unpack, string.pack

-- SQLite, read only. https://www.sqlite.org/fileformat.html

local MAX_ROW = 300 * 1024 -- an app has 1 MB of memory; what is beyond this is cut off

local function varint(s, p)
  local b = s:byte(p)
  if b < 128 then return b, p + 1 end
  local v = 0.0 -- ids need more than 32 bits
  for _ = 1, 8 do
    b = s:byte(p)
    p = p + 1
    v = v * 128 + (b & 127)
    if b < 128 then return math.tointeger(v) or v, p end
  end
  return v * 256 + s:byte(p), p + 1
end

local function big_integer(high, low)
  if low < 0 then low = low + 4294967296.0 end
  local v = high * 4294967296.0 + low
  return math.tointeger(v) or v
end

local SIZES = { [0] = 0, 1, 2, 3, 4, 6, 8, 8, 0, 0 }

-- The first `last` columns of a row
local function columns(s, last)
  local head, p = varint(s, 1)
  local at, out = head + 1, {}
  for i = 1, last do
    if p > head then break end
    local kind
    kind, p = varint(s, p)
    if kind >= 12 then
      local size = (kind - 12) // 2
      out[i] = s:sub(at, at + size - 1)
      at = at + size
    else
      if kind >= 1 and kind <= 4 then
        out[i] = unpack(">i" .. kind, s, at)
      elseif kind == 5 then
        out[i] = big_integer(unpack(">i2i4", s, at))
      elseif kind == 6 then
        out[i] = big_integer(unpack(">i4i4", s, at))
      elseif kind == 7 then
        out[i] = unpack(">d", s, at)
      elseif kind >= 8 then
        out[i] = kind - 8
      end
      at = at + SIZES[kind]
    end
  end
  return out
end

local function page(db, n)
  local data = db.pages[n]
  if data then return data end
  data = lobly.read(db.file, (n - 1) * db.size, db.size)
  if not data or #data < db.size then error("the deck's file is damaged", 0) end
  if db.cached >= 24 then db.pages, db.cached = {}, 0 end
  db.pages[n] = data
  db.cached = db.cached + 1
  return data
end

local function node(db, n)
  local s = page(db, n)
  local head = n == 1 and 101 or 1
  local kind, count = s:byte(head), unpack(">I2", s, head + 3)
  if kind <= 5 then return s, kind, count, head + 12, unpack(">I4", s, head + 8) end
  return s, kind, count, head + 8
end

local function cell(s, first, i) return unpack(">I2", s, first + 2 * i) + 1 end

local function payload(db, s, p, size, is_table)
  local usable = db.usable
  local most = is_table and usable - 35 or (usable - 12) * 64 // 255 - 23
  if size <= most then return s:sub(p, p + size - 1) end
  local least = (usable - 12) * 32 // 255 - 23
  local keep = least + (size - least) % (usable - 4)
  if keep > most then keep = least end
  local parts, left = { s:sub(p, p + keep - 1) }, math.min(size, MAX_ROW) - keep
  local following = unpack(">I4", s, p + keep)
  while left > 0 and following > 0 do
    local more = lobly.read(db.file, (following - 1) * db.size, usable)
    if not more or #more < 5 then error("the deck's file is damaged", 0) end
    parts[#parts + 1] = more:sub(5, 4 + math.min(left, usable - 4))
    left = left - (usable - 4)
    following = unpack(">I4", more)
  end
  return table.concat(parts)
end

-- The row with this id in an ordinary table
local function lookup(db, root, id)
  local n = root
  while true do
    local s, kind, count, first, right = node(db, n)
    local low, high = 0, count
    while low < high do
      local middle = (low + high) // 2
      local p = cell(s, first, middle)
      if kind == 5 then p = p + 4 else _, p = varint(s, p) end
      if varint(s, p) < id then low = middle + 1 else high = middle end
    end
    if kind == 5 then
      n = low < count and unpack(">I4", s, cell(s, first, low)) or right
    else
      if low == count then return nil end
      local size, p = varint(s, cell(s, first, low))
      local found
      found, p = varint(s, p)
      return found == id and payload(db, s, p, size, true) or nil
    end
  end
end

-- Walks a whole table: each call returns the next row and its id, then nil.
-- Ordinary tables come in the order of their ids.
local function walk(db, root)
  return { db = db, { n = root, i = 0 } }
end
local function step(stack)
  local db = stack.db
  while #stack > 0 do
    local top = stack[#stack]
    local s, kind, count, first, right = node(db, top.n)
    local i = top.i
    top.i = i + 1
    if i < count then
      local p = cell(s, first, i)
      if kind == 13 then
        local size, id
        size, p = varint(s, p)
        id, p = varint(s, p)
        return payload(db, s, p, size, true), id
      elseif kind == 5 then
        stack[#stack + 1] = { n = unpack(">I4", s, p), i = 0 }
      else
        if kind == 2 then
          stack[#stack + 1] = { n = unpack(">I4", s, p), i = 0 }
          p = p + 4
        end
        local size
        size, p = varint(s, p)
        return payload(db, s, p, size, false)
      end
    elseif i == count and right then
      stack[#stack + 1] = { n = right, i = 0 }
    else
      stack[#stack] = nil
    end
  end
end

local function open_db(file)
  local head = lobly.read(file, 0, 100)
  if not head or head:sub(1, 15) ~= "SQLite format 3" then return nil end
  local size = unpack(">I2", head, 17)
  if size == 1 then size = 65536 end
  local db = { file = file, size = size, usable = size - head:byte(21), pages = {}, cached = 0, roots = {} }
  local schema = walk(db, 1)
  while true do
    local row = step(schema)
    if not row then break end
    local c = columns(row, 4)
    if c[1] == "table" then db.roots[c[2]] = c[4] end
  end
  return db.roots.cards and db.roots.notes and db.roots.col and db or nil
end

-- Note types. Older files keep them as JSON in one row, newer ones in tables.

local function skip_string(s, p)
  p = p + 1
  while true do
    p = s:find('["\\]', p)
    if not p then error("a note type of this deck cannot be read", 0) end
    if s:byte(p) == 34 then return p + 1 end
    p = p + 2
  end
end

local ESCAPES = { n = "\n", t = "\t", r = "\r", b = "", f = "" }
local function json_string(s, p)
  local after = skip_string(s, p)
  local text = s:sub(p + 1, after - 2)
  if text:find("\\", 1, true) then
    text = text:gsub("\\(.)(%x?%x?%x?%x?)", function(c, hex)
      if c == "u" then return utf8.char(tonumber(hex, 16) or 32) end
      return (ESCAPES[c] or c) .. hex
    end)
  end
  return text, after
end

local function skip_value(s, p)
  local c = s:sub(p, p)
  if c == '"' then return skip_string(s, p) end
  if c ~= "{" and c ~= "[" then return s:find("[,%]}]", p) or #s + 1 end
  local depth = 0
  while true do
    p = s:find('["{}%[%]]', p)
    if not p then error("a note type of this deck cannot be read", 0) end
    c = s:sub(p, p)
    if c == '"' then
      p = skip_string(s, p)
    else
      depth = depth + ((c == "{" or c == "[") and 1 or -1)
      p = p + 1
      if depth == 0 then return p end
    end
  end
end

-- `wanted(key)` picks the object keys to read; the rest is skipped without using memory
local function json_value(s, p, wanted)
  p = s:find("%S", p) or #s + 1
  local c = s:sub(p, p)
  if c == '"' then return json_string(s, p) end
  if c ~= "{" and c ~= "[" then
    local after = s:find("[,%]}%s]", p) or #s + 1
    return tonumber(s:sub(p, after - 1)), after
  end
  local out, close = {}, c == "{" and "}" or "]"
  p = s:find("%S", p + 1)
  while p and s:sub(p, p) ~= close do
    local key = #out + 1
    if close == "}" then
      key, p = json_string(s, p)
      p = s:find("%S", s:find(":", p, true) + 1)
    end
    if close == "]" or wanted(key) then
      out[key], p = json_value(s, p, wanted)
    else
      p = skip_value(s, p)
    end
    p = s:find("[^%s,]", p)
  end
  if not p then error("a note type of this deck cannot be read", 0) end
  return out, p + 1
end

local MODEL_KEYS = { type = true, flds = true, tmpls = true, name = true, ord = true, qfmt = true, afmt = true }

local function old_note_type(db, id)
  local row = columns(step(walk(db, db.roots.col)), 10)
  local key = string.format("%.0f", id)
  local models = json_value(row[10], 1, function(k) return k == key or MODEL_KEYS[k] end)
  local model = models[key]
  if not model then return nil end
  local out = { cloze = model.type == 1, fields = {}, templates = {} }
  for i, f in ipairs(model.flds) do out.fields[f.name] = (f.ord or i - 1) + 1 end
  for i, t in ipairs(model.tmpls) do out.templates[t.ord or i - 1] = { t.qfmt, t.afmt } end
  return out
end

-- The fields of a protobuf message, by number
local function message(s)
  local out, p = {}, 1
  while p <= #s do
    local key
    key, p = varint(s, p)
    local number, kind = key >> 3, key & 7
    if kind == 0 then
      out[number], p = varint(s, p)
    elseif kind == 2 then
      local size
      size, p = varint(s, p)
      out[number] = s:sub(p, p + size - 1)
      p = p + size
    else
      p = p + (kind == 1 and 8 or 4)
    end
  end
  return out
end

local function new_note_type(db, id)
  local row = lookup(db, db.roots.notetypes, id)
  if not row then return nil end
  local out = { cloze = message(columns(row, 5)[5])[1] == 1, fields = {}, templates = {} }
  for name, last in pairs({ fields = 3, templates = 6 }) do
    local rows = walk(db, db.roots[name])
    while true do
      local r = step(rows)
      if not r then break end
      local c = columns(r, last)
      if c[1] == id then
        if name == "fields" then
          out.fields[c[3]] = c[2] + 1
        else
          local config = message(c[6])
          out.templates[c[2]] = { config[1] or "", config[2] or "" }
        end
      end
    end
  end
  return out
end

-- Cards as text

local function cloze(s, number, answer)
  local function inner(p, nested)
    local out = {}
    while true do
      local a, b, numbers = s:find("{{c([%d,]+)::", p)
      local close = nested and s:find("}}", p, true)
      if close and (not a or close < a) then
        out[#out + 1] = s:sub(p, close - 1)
        return table.concat(out), close + 2
      end
      if not a then
        out[#out + 1] = s:sub(p)
        return table.concat(out), #s + 1
      end
      out[#out + 1] = s:sub(p, a - 1)
      local body, hint
      body, p = inner(b + 1, true)
      local text, rest = body:match("^(.-)::(.*)$")
      if text then body, hint = text, rest end
      if ("," .. numbers .. ","):find("," .. number .. ",", 1, true) then
        -- \1 and \2 mark what is underlined
        body = "\1" .. (answer and body or "[" .. (hint or "...") .. "]") .. "\2"
      end
      out[#out + 1] = body
    end
  end
  return (inner(1, false))
end

local RUBY = " ?([^ >%[%]]+)%[([^%]]*)%]"
local function filter(name, text, card, answer, field)
  if name == "cloze" then return cloze(text, card.ord + 1, answer) end
  if name == "type" then return answer and text or "" end
  if name == "hint" then return (answer or text == "") and text or "[" .. field .. "]" end
  if name == "furigana" then return (text:gsub(RUBY, "%1(%2)")) end
  if name == "kanji" then return (text:gsub(RUBY, "%1")) end
  if name == "kana" then return (text:gsub(RUBY, "%2")) end
  if name:sub(1, 3) == "tts" then return "" end
  return text
end

local function is_filled(text)
  return text:gsub("</?[bdBD][rRiI][vV]?%s*/?>", ""):find("[^%s]") ~= nil
end

-- \3 stands for the question inside an answer
local function fill(format, card, answer)
  local function value(tag)
    local colon = tag:match("^.*():")
    local field = tag:sub((colon or 0) + 1):match("^%s*(.-)%s*$")
    if field == "FrontSide" then return answer and "\3" or "" end
    local index = card.type.fields[field]
    local text = index and card.fields[index]
    if not text then text = field == "Tags" and card.tags or field == "Deck" and card.deck or "" end
    local filters = colon and tag:sub(1, colon - 1) or ""
    while filters ~= "" do
      local rest, name = filters:match("^(.*):([^:]*)$")
      if not rest then rest, name = "", filters end
      text = filter(name:match("^%s*(.-)%s*$"), text, card, answer, field)
      filters = rest
    end
    return text
  end
  local function part(p, nested)
    local out = {}
    while true do
      local a, b, tag = format:find("{{%s*(.-)%s*}}", p)
      if not a then
        out[#out + 1] = format:sub(p)
        return table.concat(out), #format + 1
      end
      out[#out + 1] = format:sub(p, a - 1)
      p = b + 1
      local kind, name = tag:match("^([#^/])%s*(.*)$")
      if kind == "/" then
        if nested then return table.concat(out), p end
      elseif kind then
        local text
        text, p = part(p, true)
        if is_filled(value(name)) == (kind == "#") then out[#out + 1] = text end
      else
        out[#out + 1] = value(tag)
      end
    end
  end
  return (part(1, false))
end

local ENTITIES = {
  nbsp = " ", lt = "<", gt = ">", amp = "&", quot = '"', apos = "'", hellip = "…", ndash = "–", mdash = "—",
  times = "×", divide = "÷", plusmn = "±", deg = "°", middot = "·", bull = "•", rarr = "→", larr = "←", harr = "↔",
  uarr = "↑", darr = "↓", ne = "≠", le = "≤", ge = "≥", infin = "∞", radic = "√", lsquo = "‘", rsquo = "’",
  ldquo = "“", rdquo = "”", laquo = "«", raquo = "»", euro = "€", pound = "£", copy = "©", ensp = " ", emsp = " ",
  thinsp = " ", zwnj = "", shy = "",
}
local BLOCKS = {}
for name in ("div p li tr ul ol table h1 h2 h3 h4 h5 h6 blockquote section pre dl dt dd"):gmatch("%S+") do
  BLOCKS[name] = "\4"
end

local function to_text(html)
  local text = html:gsub("<!%-%-.-%-%->", ""):gsub("<style.-</style>", ""):gsub("<script.-</script>", "")
  text = text:gsub("<rp>.-</rp>", ""):gsub("%[sound:.-%]", ""):gsub("%[anki:tts.-%[/anki:tts%]", "")
  text = text:gsub("<pre.-</pre>", function(s) return (s:gsub("\n", "<br>")) end)
  text = text:gsub("\\[%(%)%[%]]", ""):gsub("%[/?latex%]", ""):gsub("%[/?%$+%]", "")
  text = text:gsub("%s+", " ")
  text = text:gsub("<(/?)(%w+)[^>]*>", function(close, name)
    name = name:lower()
    if name == "br" or name == "hr" then return "\n" end
    if name == "img" then return "[image]" end
    if name == "li" and close == "" then return "\4• " end
    if name == "rt" then return close == "" and "(" or ")" end
    if name == "td" or name == "th" then return close == "" and "" or "  " end
    return BLOCKS[name] or ""
  end)
  text = text:gsub("&(#?)([xX]?)(%w+);", function(number, hex, name)
    if number == "" then return ENTITIES[hex .. name] end
    local code = tonumber(name, hex ~= "" and 16 or 10)
    return code and code >= 32 and code < 0x110000 and utf8.char(math.tointeger(code)) or ""
  end)
  text = text:gsub("\u{A0}", " ")
  text = text:gsub(" *\4[ \4]*", "\4"):gsub("\4", "\n"):gsub(" *\n *", "\n"):gsub("\n\n\n+", "\n\n")
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The two texts of a card, and whether the question stays in view above the answer
local function card_texts(card)
  local template = card.type.templates[card.type.cloze and 0 or card.ord]
  if not template then return "(This card has no template.)", "", true end
  local question = to_text(fill(template[1], card, false))
  local answer = fill(template[2], card, true)
  local keeps = answer:find("\3", 1, true) ~= nil
  local _, rule = answer:find("<hr[^>]-id=[\"']?answer[\"']?[^>]*>")
  if rule then answer, keeps = answer:sub(rule + 1), true end -- what comes before repeats the question
  if question == "" then question = "(Nothing to show: this side has only sound.)" end
  return question, to_text((answer:gsub("\3", ""))), keeps
end

-- Progress

local NEW, LEARN, REVIEW, RELEARN, SUSPENDED = 0, 1, 2, 3, 4
local RECORD, RECORD_SIZE = "<ddHBBi4HHHHi4", 36
local HEADER, HEADER_SIZE = "<c4i4i4HHHH", 64
local REVIEWS_PER_DAY = 200 -- as in Anki
local LEARN_AHEAD = 20 * 60
local STEPS = { [LEARN] = { [0] = 60, 600 }, [RELEARN] = { [0] = 600 } }

local function read_record(s, p)
  local r = {}
  r.cid, r.nid, r.ord, r.state, r.step, r.due, r.interval, r.ease, r.reps, r.lapses, r.position = unpack(RECORD, s, p)
  return r
end
local function write_record(r)
  return pack(RECORD, r.cid, r.nid, r.ord, r.state, r.step, r.due, r.interval, r.ease, r.reps, r.lapses, r.position)
end

local function read_header(slot)
  local s = lobly.read(slot .. ".idx", 0, HEADER_SIZE)
  if not s or #s < HEADER_SIZE or s:sub(1, 4) ~= "FC1\n" then return nil end
  local h = {}
  _, h.count, h.day, h.new_done, h.reviews_done, h.per_day, h.extra = unpack(HEADER, s)
  return h
end
local function write_header(slot, h)
  local s = pack(HEADER, "FC1\n", h.count, h.day, h.new_done, h.reviews_done, h.per_day, h.extra)
  return lobly.write(slot .. ".idx", 0, s .. ("\0"):rep(HEADER_SIZE - #s))
end

-- As in Anki, a day starts at 4 in the morning
local function day_of(seconds, offset) return (seconds + offset - 4 * 3600) // 86400 end
local function today()
  local now, offset = lobly.time()
  return now and day_of(now, offset or 0)
end

local function start_day(h)
  local day = today()
  if h.day ~= day then h.day, h.new_done, h.reviews_done, h.extra = day, 0, 0, 0 end
end
local function new_left(h) return math.max(0, h.per_day + h.extra - h.new_done) end
local function reviews_left(h) return math.max(0, REVIEWS_PER_DAY - h.reviews_done) end

local function days(n) return math.tointeger(math.min(36500, math.max(1, n // 1))) end

-- What each of the four answers would do to a card: Again, Hard, Good, Easy
local function choices(r, day)
  local function learning(state, at, seconds, interval, ease)
    return { state = state, step = at, wait = seconds, interval = interval, ease = ease }
  end
  local function review(interval, ease) return { state = REVIEW, step = 0, interval = days(interval), ease = ease } end
  if r.state == REVIEW then
    local late = math.max(0, day - r.due)
    local hard = math.max(r.interval + 1, r.interval * 1.2)
    local good = math.max(hard // 1 + 1, (r.interval + late / 2) * r.ease / 1000)
    local easy = math.max(good // 1 + 1, (r.interval + late) * r.ease / 1000 * 1.3)
    return {
      learning(RELEARN, 0, STEPS[RELEARN][0], 1, math.max(1300, r.ease - 200)),
      review(hard, math.max(1300, r.ease - 150)),
      review(good, r.ease),
      review(easy, math.min(9999, r.ease + 150)),
    }
  end
  local state = r.state == RELEARN and RELEARN or LEARN
  local steps = STEPS[state]
  local at = r.state == NEW and 0 or math.min(r.step, #steps)
  local following = steps[at + 1]
  local hard = at == 0 and (steps[1] and (steps[0] + steps[1]) // 2 or steps[0] * 3 // 2) or steps[at]
  local interval = state == RELEARN and math.max(1, r.interval) or 1
  return {
    learning(state, 0, steps[0], r.interval, r.ease),
    learning(state, at, hard, r.interval, r.ease),
    following and learning(state, at + 1, following, r.interval, r.ease) or review(interval, r.ease),
    review(state == RELEARN and interval + 1 or 4, r.ease),
  }
end

local function wait_text(c)
  if c.wait then return (c.wait + 30) // 60 .. " min" end
  if c.interval < 30 then return c.interval == 1 and "1 day" or c.interval .. " days" end
  if c.interval < 365 then return string.format("%.1f mo", c.interval / 30.4) end
  return string.format("%.1f yr", c.interval / 365)
end

-- Reads every record in slices. Counts the cards, and with `collect` also picks today's.
local function start_scan(slot, collect)
  local header = read_header(slot)
  if not header then return nil end
  start_day(header)
  return { slot = slot, header = header, collect = collect, i = 0, new = 0, learn = 0, due = 0, started = 0,
           new_cards = {}, learn_cards = {}, due_cards = {} }
end
local function run_scan(scan, until_ms)
  local count, day = scan.header.count, scan.header.day
  local most_new = new_left(scan.header)
  while scan.i < count do
    if lobly.millis() > until_ms then return false end
    local s = lobly.read(scan.slot .. ".idx", HEADER_SIZE + scan.i * RECORD_SIZE, 200 * RECORD_SIZE)
    if not s then error("the progress of this deck cannot be read", 0) end
    for p = 1, #s - RECORD_SIZE + 1, RECORD_SIZE do
      local state, _, due, _, _, _, _, position = unpack("<BBi4HHHHi4", s, p + 18)
      if state == NEW then
        scan.new = scan.new + 1
        -- Keeps the first `most_new` in deck order
        local list = scan.new_cards
        if scan.collect and most_new > 0 and (#list < most_new or position < list[#list].at) then
          local k = #list
          while k > 0 and list[k].at > position do k = k - 1 end
          table.insert(list, k + 1, { i = scan.i, at = position })
          list[most_new + 1] = nil
        end
      elseif state == LEARN or state == RELEARN then
        scan.learn = scan.learn + 1
        if scan.collect then table.insert(scan.learn_cards, { i = scan.i, at = due }) end
      elseif state == REVIEW and due <= day then
        scan.due = scan.due + 1
        if scan.collect and #scan.due_cards < 3000 then table.insert(scan.due_cards, { i = scan.i, at = due }) end
      end
      if state ~= NEW and state ~= SUSPENDED then scan.started = scan.started + 1 end
      scan.i = scan.i + 1
    end
  end
  scan.new_today = math.min(scan.new, most_new)
  scan.due_today = math.min(scan.due, reviews_left(scan.header))
  return true
end

-- Deck files. The save lists them: slot, size, time of change and name.

local decks, view, page_at, message_text = {}, "list", 0, nil
local deck, job, scan, study -- the open deck, the import, the count under way, the study session

local function save_list()
  local lines = { "1" }
  for _, d in ipairs(decks) do
    if d.slot then lines[#lines + 1] = string.format("%d\t%.0f\t%.0f\t%s", d.slot, d.size, d.modified, d.name) end
  end
  local text = table.concat(lines, "\n")
  return #text <= 8192 and lobly.save(text)
end

local function read_list()
  local known = {}
  for slot, size, modified, name in (lobly.load() or ""):gmatch("(%d+)\t([%-%d]+)\t([%-%d]+)\t([^\n]+)") do
    known[name] = { slot = math.tointeger(tonumber(slot)), size = tonumber(size), modified = tonumber(modified) }
  end
  decks = {}
  for _, f in ipairs(lobly.files()) do
    local title = f.name:match("^(.*)%.[aA][pP][kK][gG]$") or f.name:match("^(.*)%.[cC][oO][lL][pP][kK][gG]$")
    if title then
      local old = known[f.name]
      known[f.name] = nil
      decks[#decks + 1] = {
        name = f.name, title = title, slot = old and old.slot, file_size = f.size, file_modified = f.modified,
        size = old and old.size or -1, modified = old and old.modified or -1,
      }
    end
  end
  -- A deck whose file is gone keeps its progress, in case the file comes back
  for name, old in pairs(known) do
    if old.size ~= -1 then lobly.remove(old.slot .. ".db") end
    decks[#decks + 1] = { name = name, slot = old.slot, size = -1, modified = -1, gone = true }
  end
  table.sort(decks, function(a, b)
    if (a.gone or false) ~= (b.gone or false) then return not a.gone end
    return a.name:lower() < b.name:lower()
  end)
  save_list()
end

local function is_current(d) return d.slot and d.size == d.file_size and d.modified == d.file_modified end

local function show(name, quick)
  view = name
  lobly.redraw(not quick)
end

-- Opening a deck for the first time, or again after its file changed

local BATCH = 100

local function start_import(d)
  local slot = 1
  for _, other in ipairs(decks) do
    if other.slot and other.slot >= slot then slot = other.slot + 1 end
  end
  job = { deck = d, slot = slot, phase = "wait", done = 0 }
  lobly.keep_awake(true)
  show("import")
end

local function end_import(problem)
  local d = job.deck
  lobly.keep_awake(false)
  if problem then
    lobly.remove(job.slot .. ".db")
    lobly.remove(job.slot .. ".idx")
    job, message_text = nil, problem
    show("list")
    return
  end
  local old = { d.slot, d.size, d.modified }
  d.slot, d.size, d.modified = job.slot, d.file_size, d.file_modified
  if not save_list() then
    d.slot, d.size, d.modified = old[1], old[2], old[3]
    end_import("There are too many decks. Remove one from the card.")
    return
  end
  if old[1] then
    lobly.remove(old[1] .. ".db")
    lobly.remove(old[1] .. ".idx")
  end
  job, d.counts = nil, nil
  return true
end

-- The next record of the earlier progress. Both are in the order of the card ids.
local function next_old()
  local old = job.old
  if not old then return nil end
  if old.at > #old.data then
    if old.i >= old.count then
      job.old = nil
      return nil
    end
    old.data = lobly.read(old.slot .. ".idx", HEADER_SIZE + old.i * RECORD_SIZE, BATCH * RECORD_SIZE) or ""
    old.at = 1
    if #old.data < RECORD_SIZE then error("the progress of this deck cannot be read", 0) end
  end
  local r = read_record(old.data, old.at)
  old.at, old.i = old.at + RECORD_SIZE, old.i + 1
  return r
end

-- Anki's own progress, when the deck was exported with its scheduling
local function from_anki(c, id, now)
  local state, queue, due, interval, ease = c[7] or 0, c[8] or 0, c[9] or 0, c[10] or 0, c[11] or 0
  if (c[16] or 0) ~= 0 then due = c[15] end -- lent to a filtered deck
  local r = { cid = id, nid = c[2], ord = c[4], step = 0, due = 0, interval = 0, ease = 2500,
              reps = math.min(c[12] or 0, 65535), lapses = math.min(c[13] or 0, 65535), position = 0 }
  if ease >= 1300 then r.ease = math.min(ease, 9999) end
  if queue == -1 then
    r.state = SUSPENDED
  elseif state == 2 and interval > 0 then
    r.state, r.interval, r.due = REVIEW, days(interval), math.tointeger(job.first_day + due)
  elseif state == 1 or state == 3 then
    r.state, r.due = state == 1 and LEARN or RELEARN, now
    r.interval = state == 3 and days(interval) or 0
  else
    r.state, r.position = NEW, math.tointeger(math.min(due, 2000000000)) or 0
  end
  return r
end

local function import_step()
  if job.phase == "wait" then -- lets the screen show first
    job.phase = "unpack"
  elseif job.phase == "unpack" then
    lobly.remove(job.slot .. ".idx")
    local ok, why
    for _, entry in ipairs({ "collection.anki21b", "collection.anki21", "collection.anki2" }) do
      ok, why = lobly.unpack(job.deck.name, entry, job.slot .. ".db")
      if ok or why ~= "missing" then break end
    end
    if not ok then
      return end_import(why == "missing" and "This file is not an Anki deck."
        or "This deck could not be unpacked. The file may be damaged, or the SD card full.")
    end
    job.phase = "open"
  elseif job.phase == "open" then
    job.db = open_db(job.slot .. ".db")
    if not job.db then return end_import("This file is not an Anki deck.") end
    local created = columns(step(walk(job.db, job.db.roots.col)), 2)[2]
    local now, offset = lobly.time()
    job.first_day = day_of(created + 3600, offset or 0)
    job.now = now
    job.cards = walk(job.db, job.db.roots.cards)
    job.header = { count = 0, day = 0, new_done = 0, reviews_done = 0, per_day = 20, extra = 0 }
    local d = job.deck
    local before = d.slot and read_header(d.slot)
    if before then
      job.header = before
      job.old = { slot = d.slot, count = before.count, i = 0, at = 1, data = "" }
      job.old_record = next_old()
    end
    if not write_header(job.slot, job.header) then return end_import("The SD card could not be written.") end
    job.phase = "cards"
  else
    local until_ms = lobly.millis() + 900
    while lobly.millis() < until_ms do
      local batch, ended = {}, false
      while #batch < BATCH do
        local row, id = step(job.cards)
        if not row then
          ended = true
          break
        end
        local r = from_anki(columns(row, 16), id, job.now)
        while job.old_record and job.old_record.cid < id do job.old_record = next_old() end
        local old = job.old_record
        if old and old.cid == id and old.state ~= NEW then
          old.nid, old.ord, old.position = r.nid, r.ord, r.position
          r = old
        end
        batch[#batch + 1] = write_record(r)
      end
      if #batch > 0 and not lobly.write(job.slot .. ".idx", HEADER_SIZE + job.done * RECORD_SIZE, table.concat(batch)) then
        return end_import("The SD card is full or could not be written.")
      end
      job.done = job.done + #batch
      if ended then
        if job.done == 0 then return end_import("This deck has no cards.") end
        job.header.count = job.done
        if not write_header(job.slot, job.header) then return end_import("The SD card could not be written.") end
        return end_import()
      end
    end
    lobly.redraw()
  end
end

-- Studying

local function open_deck(d)
  message_text = nil
  if not today() then
    message_text = "The clock is not set. Connect to Wi-Fi once, so that reviews get the right day."
    lobly.redraw(true)
  elseif not is_current(d) then
    start_import(d)
  else
    deck = { info = d, slot = d.slot, types = {} }
    scan = start_scan(d.slot, true)
    if not scan then -- its progress is missing: make it again
      d.size = -1
      start_import(d)
      return
    end
    show("loading")
  end
end

local function record_at(i)
  local s = lobly.read(deck.slot .. ".idx", HEADER_SIZE + i * RECORD_SIZE, RECORD_SIZE)
  if not s or #s < RECORD_SIZE then error("the progress of this deck cannot be read", 0) end
  return read_record(s, 1), s
end

local function load_card(i)
  local r = record_at(i)
  local card = { i = i, record = r, ord = r.ord, deck = deck.info.title }
  local row = lookup(deck.db, deck.db.roots.notes, r.nid)
  if not row then
    card.question, card.answer, card.keeps = "(The note of this card is missing.)", "", true
    return card
  end
  local c = columns(row, 7)
  card.tags, card.fields = (c[6] or ""):gsub("^%s+", ""):gsub("%s+$", ""), {}
  for field in (c[7] .. "\31"):gmatch("(.-)\31") do card.fields[#card.fields + 1] = field end
  local id = c[3]
  if not deck.types[id] then
    deck.types[id] = (deck.db.roots.notetypes and new_note_type or old_note_type)(deck.db, id)
  end
  card.type = deck.types[id]
  if card.type then
    card.question, card.answer, card.keeps = card_texts(card)
  else
    card.question, card.answer, card.keeps = "(The note type of this card is missing.)", "", true
  end
  return card
end

-- Cards in learning that are due come first, then new cards spread among the reviews
local function next_card()
  study.answer_shown, study.lines, study.top = false, nil, 0
  local i = table.remove(study.front)
  if not i then
    local now = lobly.time()
    local learn = study.learn
    table.sort(learn, function(a, b) return a.at < b.at end)
    if learn[1] and learn[1].at <= now then
      i = table.remove(learn, 1).i
    elseif #study.main > 0 then
      i = table.remove(study.main)
    elseif learn[1] and learn[1].at <= now + LEARN_AHEAD then
      i = table.remove(learn, 1).i
    end
  end
  study.card = i and load_card(i)
  show(i and "card" or "done", i and study.answered % 10 ~= 0) -- a clean screen now and then
end

local function start_study()
  local main = {}
  table.sort(scan.due_cards, function(a, b) return a.at < b.at end)
  for k = #scan.due_cards, scan.due_today + 1, -1 do scan.due_cards[k] = nil end
  for k = #scan.due_cards, 2, -1 do -- shuffled, as the order would give answers away
    local other = math.random(k)
    scan.due_cards[k], scan.due_cards[other] = scan.due_cards[other], scan.due_cards[k]
  end
  local reviews, news = #scan.due_cards, #scan.new_cards
  local r, n = 0, 0
  while r < reviews or n < news do
    if n * reviews <= r * news and n < news or r == reviews then
      n = n + 1
      main[#main + 1] = scan.new_cards[n].i
    else
      r = r + 1
      main[#main + 1] = scan.due_cards[r].i
    end
  end
  for k = 1, #main // 2 do main[k], main[#main + 1 - k] = main[#main + 1 - k], main[k] end -- taken from the end
  study = { main = main, learn = scan.learn_cards, front = {}, header = scan.header, left_new = news, left_due = reviews,
            answered = 0 }
  scan = nil
  if not deck.db then deck.db = open_db(deck.slot .. ".db") end
  if not deck.db then error("the deck's file is damaged", 0) end
  next_card()
end

local function put_record(i, r)
  if not lobly.write(deck.slot .. ".idx", HEADER_SIZE + i * RECORD_SIZE, write_record(r)) then
    error("the SD card could not be written, so this answer is not saved", 0)
  end
end

local function answer(choice)
  local card, h = study.card, study.header
  local r = card.record
  local now = lobly.time()
  local before = { i = card.i, record = record_at(card.i), new_done = h.new_done, reviews_done = h.reviews_done,
                   left_new = study.left_new, left_due = study.left_due }
  local c = choices(r, h.day)[choice]
  if r.state == NEW then
    h.new_done, study.left_new = h.new_done + 1, study.left_new - 1
  elseif r.state == REVIEW then
    h.reviews_done, study.left_due = h.reviews_done + 1, study.left_due - 1
    if choice == 1 then r.lapses = math.min(r.lapses + 1, 65535) end
  end
  r.state, r.step, r.interval, r.ease = c.state, c.step, c.interval, math.tointeger(c.ease)
  r.reps = math.min(r.reps + 1, 65535)
  r.due = c.wait and now + c.wait or h.day + c.interval
  put_record(card.i, r)
  write_header(deck.slot, h)
  if c.wait then table.insert(study.learn, { i = card.i, at = r.due }) end
  study.undo, study.answered = before, study.answered + 1
  deck.info.counts = nil
  next_card()
end

local function undo()
  local u, h = study.undo, study.header
  if not u then return end
  put_record(u.i, u.record)
  h.new_done, h.reviews_done, study.left_new, study.left_due = u.new_done, u.reviews_done, u.left_new, u.left_due
  write_header(deck.slot, h)
  for k = #study.learn, 1, -1 do
    if study.learn[k].i == u.i then table.remove(study.learn, k) end
  end
  if study.card then table.insert(study.front, study.card.i) end
  table.insert(study.front, u.i)
  study.undo, study.answered = nil, study.answered - 1
  next_card()
end

local function to_list()
  deck, study, scan = nil, nil, nil
  show("list")
end

local function change_per_day(by)
  local h = scan and scan.header or study.header
  h.per_day = math.max(0, math.min(200, h.per_day + by))
  write_header(deck.slot, h)
  deck.info.counts = nil
  scan = start_scan(deck.slot, true)
  show("loading")
end

local function more_new()
  study.header.extra = study.header.extra + 10
  write_header(deck.slot, study.header)
  deck.info.counts = nil
  scan, study = start_scan(deck.slot, true), nil
  scan.go = true
  show("loading")
end

-- Screens

local areas = {}
local function area(x, y, w, h, action) areas[#areas + 1] = { x, y, w, h, action } end

local function button(label, x, y, w, h, action, filled, font)
  font = font or "medium"
  if filled then lobly.rect(x, y, w, h, "black", 10) else lobly.frame(x, y, w, h, 2, 10) end
  local _, text_h = lobly.text_size(label, font)
  lobly.text(label, x + w // 2, y + (h - text_h) // 2, font, "center", filled and "white" or "black")
  area(x, y, w, h, action)
end

local widths, width_count = {}, 0
local function text_width(s, font)
  local key = font .. s
  local w = widths[key]
  if not w then
    if width_count > 400 then widths, width_count = {}, 0 end
    w = lobly.text_size(s, font)
    widths[key] = w
    width_count = width_count + 1
  end
  return w
end

-- How far a word moves what follows it: text_size() leaves out the space at the end of a text
local function advance(s, font) return text_width(s .. "|", font) - text_width("|", font) end

-- Breaks a text into lines, and keeps what is between \1 and \2 to underline it
local function wrap(text, font, most)
  local lines, space, marked = {}, advance("n n", font) - advance("nn", font), false
  for paragraph in (text .. "\n"):gmatch("(.-)\n") do
    local parts, x, marks = {}, 0, {}
    local function flush()
      lines[#lines + 1] = { text = table.concat(parts), width = x, marks = marks }
      parts, x, marks = {}, 0, {}
    end
    local function put(piece, gap)
      local w = advance(piece, font)
      if x > 0 and x + gap + w > most then
        flush()
        gap = 0
      end
      if x == 0 then gap = 0 end
      if gap > 0 then parts[#parts + 1] = " " end
      local from = x + gap
      parts[#parts + 1] = piece
      x = from + w
      if marked then
        local last = marks[#marks]
        if last and last[2] >= from - gap then last[2] = x else marks[#marks + 1] = { from, x } end
      end
    end
    for word in paragraph:gmatch("%S+") do
      local gap = space
      for before, mark in (word .. "\5"):gmatch("([^\1\2\5]*)([\1\2\5])") do
        if before ~= "" then
          -- Chinese and Japanese have no spaces, and some words are longer than a line
          if #before > 3 and before:find("[\xE3-\xE9]") or #before > 12 and advance(before, font) > most then
            for c in before:gmatch(utf8.charpattern) do
              put(c, gap)
              gap = 0
            end
          else
            put(before, gap)
          end
          gap = 0
        end
        if mark == "\1" then marked = true elseif mark == "\2" then marked = false end
      end
    end
    flush()
  end
  return lines
end

local MAX_TEXT = 8000
local function shorten(text)
  if #text <= MAX_TEXT then return text end
  local last = MAX_TEXT
  while (text:byte(last + 1) or 0) & 0xC0 == 0x80 do last = last - 1 end
  return text:sub(1, last) .. "…"
end

-- Short texts are centred like in Anki; long ones read better from the left
local function lay_out(text, most, into)
  text = shorten(text)
  lobly.text_size((text:gsub("%c", " ")), "book") -- loads all its letters at once, if the font is on the card
  local lines = wrap(text, "book", most)
  local left = #lines > 5 or text:find("•", 1, true)
  for _, line in ipairs(lines) do
    line.left = left
    into[#into + 1] = line
  end
end

local function card_lines(most)
  local card, lines = study.card, {}
  if card.keeps or not study.answer_shown then lay_out(card.question, most, lines) end
  if study.answer_shown then
    if card.keeps then lines[#lines + 1] = { rule = true } end
    study.answer_line = #lines
    lay_out(card.answer == "" and "(The answer is empty.)" or card.answer, most, lines)
  end
  return lines
end

local function reveal()
  study.answer_shown, study.lines = true, nil
  lobly.redraw()
end

local function scroll(by)
  local most = study.lines and #study.lines - study.visible or 0
  local top = math.max(0, math.min(most, study.top + by * (study.visible - 1)))
  if top ~= study.top then
    study.top = top
    lobly.redraw()
  end
end

local CHOICES = { "Again", "Hard", "Good", "Easy" }

-- A label with an arrow that points up or down
local function more(y, up)
  local w = lobly.size()
  lobly.rect(w // 2 - 50, y - 2, 100, 24, "white")
  lobly.text("more", w // 2 + 10, y, "small", "center")
  for i = 0, 6 do lobly.rect(w // 2 - 28 - i, y + (up and 4 + i or 10 - i), 2 * i + 1, 1) end
end

local function draw_card(top)
  local w, h = lobly.size()
  button("Decks", 16, top + 8, 92, 40, to_list)
  if study.undo then button("Undo", w - 108, top + 8, 92, 40, undo) end
  lobly.text(string.format("%d new   %d learning   %d due", study.left_new,
    #study.learn + (study.card.record.state % 2 == 1 and 1 or 0), study.left_due), w // 2, top + 20, "small", "center")
  local from, to = top + 64, h - 104
  local margin = 24
  local _, line_h = lobly.text_size("Ag", "book")
  study.visible = math.max(1, (to - from) // line_h)
  if not study.lines then
    study.lines = card_lines(w - 2 * margin)
    study.top = 0
    -- A long card opens at its answer; the question is one swipe back
    if study.answer_shown and #study.lines > study.visible then
      study.top = math.max(0, math.min(study.answer_line - 1, #study.lines - study.visible))
    end
  end
  local lines = study.lines
  local y = from
  if #lines <= study.visible then y = from + (to - from - #lines * line_h) // 2 end
  for k = study.top + 1, math.min(#lines, study.top + study.visible) do
    local line = lines[k]
    if line.rule then
      lobly.rect(margin, y + line_h // 2, w - 2 * margin, 2, "gray")
    else
      local x = line.left and margin or (w - line.width) // 2
      if line.text ~= "" then lobly.text(line.text, x, y, "book") end
      for _, m in ipairs(line.marks) do lobly.rect(x + m[1], y + line_h - 4, m[2] - m[1], 2) end
    end
    y = y + line_h
  end
  if study.top > 0 then
    more(from - 12, true)
    area(0, from - 20, w, 60, function() scroll(-1) end)
  end
  if study.top + study.visible < #lines then
    more(to - 4, false)
    area(0, to - 50, w, 64, function() scroll(1) end)
  end
  if not study.answer_shown then
    button("Show answer", 16, h - 80, w - 32, 64, reveal, true, "large")
    return
  end
  local gap = 8
  local bw = (w - 32 - 3 * gap) // 4
  for k, c in ipairs(choices(study.card.record, study.header.day)) do
    local x = 16 + (k - 1) * (bw + gap)
    local filled = k == 3
    if filled then lobly.rect(x, h - 84, bw, 72, "black", 10) else lobly.frame(x, h - 84, bw, 72, 2, 10) end
    local color = filled and "white" or "black"
    lobly.text(CHOICES[k], x + bw // 2, h - 76, "large", "center", color)
    lobly.text(wait_text(c), x + bw // 2, h - 42, "small", "center", color)
    area(x, h - 84, bw, 72, function() answer(k) end)
  end
end

local function paragraph(text, x, y, most, font, centred)
  local _, line_h = lobly.text_size("A", font)
  for _, line in ipairs(wrap(text, font, most)) do
    lobly.text(line.text, centred and x + (most - line.width) // 2 or x, y, font)
    y = y + line_h + 4
  end
  return y
end

local function shown_title(title, font, most)
  if text_width(title, font) <= most then return title end
  local last
  for p in utf8.codes(title, true) do
    if text_width(title:sub(1, p - 1) .. "…", font) > most then break end
    last = p - 1
  end
  return title:sub(1, last or 0) .. "…"
end

local function draw_deck(top)
  local w, h = lobly.size()
  button("Decks", 16, top + 8, 92, 40, to_list)
  local y = paragraph(deck.info.title, 24, top + 84, w - 48, "large", true) + 20
  for k, item in ipairs({ { scan.new_today, "new" }, { scan.learn, "learning" }, { scan.due_today, "due" } }) do
    local x = w * (2 * k - 1) // 6
    lobly.big(tostring(item[1]), x, y, 2, "center")
    lobly.text(item[2], x, y + 62, "medium", "center")
  end
  y = y + 118
  lobly.text(string.format("%d of %d cards started", scan.started, scan.header.count), w // 2, y, "small", "center")
  y = y + 56
  if scan.new_today + scan.learn + scan.due_today > 0 then
    button("Study", 40, y, w - 80, 72, start_study, true, "large")
  else
    lobly.text("Nothing left for today", w // 2, y + 22, "large", "center")
  end
  y = y + 120
  lobly.text("New cards a day", 40, y + 14, "medium")
  button("−", w - 212, y, 52, 48, function() change_per_day(-5) end, false, "large")
  lobly.text(tostring(scan.header.per_day), w - 126, y + 10, "large", "center")
  button("+", w - 92, y, 52, 48, function() change_per_day(5) end, false, "large")
end

local function draw_done(top)
  local w, h = lobly.size()
  button("Decks", 16, top + 8, 92, 40, to_list)
  if study.undo then button("Undo", w - 108, top + 8, 92, 40, undo) end
  lobly.text("Done for today", w // 2, h // 2 - 130, "large", "center")
  lobly.text(study.answered == 1 and "1 answer" or study.answered .. " answers", w // 2, h // 2 - 90, "medium", "center")
  button("Learn 10 more new cards", 40, h // 2 - 20, w - 80, 64, more_new)
  button("Back to the decks", 40, h // 2 + 64, w - 80, 64, to_list, true)
end

-- The font of the cards. Lobly OS 0.5.0 lets an app pick one; before that, cards use the reading font.
local FONT_FILE = "font.txt"
local font_name -- nil: the reading font
local font_page = 0
local FONT_ROWS = 7

local function apply_font(name)
  if not lobly.book_font then return end
  if not (name and lobly.book_font(name)) then
    name = nil
    lobly.book_font(nil)
  end
  font_name = name
  widths, width_count = {}, 0
  if study then study.lines = nil end
end

local function load_font()
  if not lobly.book_font then return end
  local saved = lobly.read(FONT_FILE, 0, 200)
  if saved and saved ~= "" then apply_font(saved) end
end

local function choose_font(name)
  apply_font(name)
  lobly.remove(FONT_FILE)
  if font_name then lobly.write(FONT_FILE, 0, font_name) end
  lobly.redraw(true)
end

local function draw_fonts(top)
  local w, h = lobly.size()
  button("Decks", 16, top + 8, 92, 40, to_list)
  lobly.text("Font for the cards", w // 2 + 40, top + 16, "large", "center")
  local choices = { { nil, "Reading font", "The font you read books in" } }
  for _, name in ipairs(lobly.fonts()) do choices[#choices + 1] = { name, name } end
  local pages = (#choices + FONT_ROWS - 1) // FONT_ROWS
  font_page = math.min(font_page, pages - 1)
  local y = top + 64
  for k = font_page * FONT_ROWS + 1, math.min(#choices, (font_page + 1) * FONT_ROWS) do
    local c = choices[k]
    local on = c[1] == font_name
    lobly.circle(44, y + 30, 14)
    lobly.circle(44, y + 30, 11, "white")
    if on then lobly.circle(44, y + 30, 7) end
    lobly.text(c[2], 72, y + (c[3] and 8 or 18), "large")
    if c[3] then lobly.text(c[3], 72, y + 36, "small") end
    lobly.rect(24, y + 60, w - 48, 1, "gray")
    area(0, y, w, 60, function() choose_font(c[1]) end)
    y = y + 62
  end
  if pages > 1 then
    if font_page > 0 then
      button("Previous", 16, y + 8, 120, 44, function() font_page = font_page - 1 lobly.redraw(true) end)
    end
    lobly.text(string.format("%d of %d", font_page + 1, pages), w // 2, y + 20, "small", "center")
    if font_page + 1 < pages then
      button("Next", w - 136, y + 8, 120, 44, function() font_page = font_page + 1 lobly.redraw(true) end)
    end
  end
  -- How a card looks in it
  local from = h - 150
  lobly.rect(16, from - 12, w - 32, 2, "gray")
  lobly.text("How cards look", 24, from, "small")
  local sample = "Aa Bb Cc 123  あお 青  ¿Qué?"
  lobly.text_size(sample, "book")
  paragraph(sample, 24, from + 34, w - 48, "book", true)
end

local ROWS, ROW_H = 7, 76

local function shown_decks()
  local n = 0
  for _, d in ipairs(decks) do
    if not d.gone then n = n + 1 end
  end
  return n
end

local function turn_page(by)
  local last = math.max(0, (shown_decks() - 1) // ROWS)
  local to = math.max(0, math.min(last, page_at + by))
  if to ~= page_at then
    page_at = to
    lobly.redraw(true)
  end
end

local function draw_list(top)
  local w, h = lobly.size()
  local y = top + 12
  if lobly.fonts then
    button("Font", w - 108, top + 8, 92, 40, function() show("fonts") end)
    y = top + 60
  end
  if message_text then
    y = paragraph(message_text, 24, y + 4, w - 48, "medium") + 12
  end
  local n = shown_decks()
  if n == 0 then
    lobly.text("No decks yet", w // 2, h // 2 - 190, "large", "center")
    y = h // 2 - 130
    for _, text in ipairs({
      "1. In Anki on your computer, choose File, then Export, and save the deck as an .apkg file.",
      "2. Copy that file into the flashcards folder on the SD card, with a card reader or with File Transfer on the home screen.",
      "3. Open Flashcards again.",
    }) do
      y = paragraph(text, 32, y, w - 64, "medium") + 14
    end
    return
  end
  for k = page_at * ROWS + 1, math.min(n, (page_at + 1) * ROWS) do
    local d = decks[k]
    lobly.text(shown_title(d.title, "large", w - 64), 24, y + 10, "large")
    local note
    if not d.slot then
      note = "Tap to open"
    elseif not is_current(d) then
      note = "New file: tap to update, your progress stays"
    elseif d.counts then
      note = d.counts
    else
      note = "…"
    end
    lobly.text(note, 24, y + 44, "small")
    lobly.rect(24, y + ROW_H - 2, w - 48, 1, "gray")
    area(0, y, w, ROW_H, function() open_deck(d) end)
    y = y + ROW_H
  end
  if n > ROWS then
    local pages = (n + ROWS - 1) // ROWS
    if page_at > 0 then button("Previous", 16, h - 60, 120, 44, function() turn_page(-1) end) end
    lobly.text(string.format("%d of %d", page_at + 1, pages), w // 2, h - 48, "small", "center")
    if page_at + 1 < pages then button("Next", w - 136, h - 60, 120, 44, function() turn_page(1) end) end
  end
end

-- Counts one deck of the page after the other, and shows them together
local function count_decks()
  for k = page_at * ROWS + 1, math.min(shown_decks(), (page_at + 1) * ROWS) do
    local d = decks[k]
    if is_current(d) and not d.counts then
      if not scan or scan.slot ~= d.slot then scan = today() and start_scan(d.slot, false) end
      if scan and not run_scan(scan, lobly.millis() + 500) then return end
      if not scan then
        d.counts = today() and "Tap to open" or "The clock is not set"
      elseif scan.new_today + scan.learn + scan.due_today == 0 then
        d.counts = "Done for today"
      else
        d.counts = string.format("%d new   %d learning   %d due", scan.new_today, scan.learn, scan.due_today)
      end
      scan = nil
      lobly.redraw()
      return
    end
  end
end

local function draw_import(top)
  local w, h = lobly.size()
  paragraph(job.deck.title, 24, h // 2 - 120, w - 48, "large", true)
  lobly.text(job.done > 0 and string.format("%d cards", job.done) or "Opening the deck", w // 2, h // 2 - 20, "medium", "center")
  lobly.text("Only the first time. A big deck can take a minute.", w // 2, h // 2 + 20, "small", "center")
end

local app = {}

function app.start()
  load_font()
  read_list()
end

function app.draw()
  local top = lobly.header("Flashcards")
  areas = {}
  if view == "card" then
    draw_card(top)
  elseif view == "deck" then
    draw_deck(top)
  elseif view == "done" then
    draw_done(top)
  elseif view == "import" then
    draw_import(top)
  elseif view == "fonts" then
    draw_fonts(top)
  elseif view == "loading" then
    local w, h = lobly.size()
    lobly.text("Loading…", w // 2, h // 2 - 20, "medium", "center")
  else
    draw_list(top)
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
  -- Anywhere on a question shows the answer
  if view == "card" and not study.answer_shown then reveal() end
end

function app.swipe(direction)
  local by = direction == "up" and 1 or direction == "down" and -1
  if not by then return end
  if view == "card" then scroll(by) elseif view == "list" then turn_page(by) end
end

function app.button(name)
  if view == "deck" and name == "confirm" and scan.new_today + scan.learn + scan.due_today > 0 then
    start_study()
  elseif view == "list" and name ~= "confirm" then
    turn_page(name == "next" and 1 or -1)
  elseif view == "card" then
    if name ~= "confirm" then
      scroll(name == "next" and 1 or -1)
    elseif study.answer_shown then
      answer(3)
    else
      reveal()
    end
  end
end

function app.tick()
  if view == "import" then
    local d = job.deck
    local ok, ready = pcall(import_step)
    if not ok then end_import("This deck could not be opened: " .. tostring(ready)) elseif ready then open_deck(d) end
  elseif view == "loading" then
    if not run_scan(scan, lobly.millis() + 900) then return end
    if scan.go then start_study() else show("deck") end
  elseif view == "list" then
    count_decks()
  end
end

return app
