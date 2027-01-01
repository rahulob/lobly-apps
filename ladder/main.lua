-- Word Ladder: get from one word to another by changing a letter at a time.
-- Lewis Carroll thought of the puzzle in 1877. tools/make_words.py writes the
-- lists, and tools/make_catalog.py copies in shared/daily.lua.

--[[ shared/daily.lua ]]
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
--[[ end ]]

-- The shortest way of each day, from day 1, as words joined together
local LADDERS = "maskmarkmartdartdaftdeftdefy rentrantpantpaneparepure boottoottooltoiltailhail fogyfogsbogsboasboarsoarspar wordwardwarsbarsbass buryburnbarnbarkbackjack doledoseloselostlestnest racerackrockrooklookloop textteatpeatpeakpeckdeck bratboatbootbookhookhock fadefaredaredarnearn textteatteakpeakpeckpick teakteatfeatflatflaw wakewokeworesoresortsootspot furlfullfillwillwild diredimedimshimshiss cladgladgoadgoldgeldheldherd rumprampcampcamecasevase zonebonebondbandbald robelobelorelordloadroad tinttiltsiltsaltsale westpestpastpactpackpuck onusonesowesawesawedacedacid sanksandsendrendreadreap pyreporeporkcorkcook cavecovecorecornmornmoongoon awryawayswayslayslabslobsnob teenteestoestossmossmussmuse liftlifelinelanelandsand harmhardherdheedreedreef glumslumslursourdourdoor heatbeatbentbendbond lullbullballbalebabe maimmainlainloinloanleanleap copecoresoresortsootsnot lopehopeholehalehazehazy covecoreporeporkperkpeakleak skitslitslotsootrootrook borebaredaredamedamp dampcampcarpcartcurthurt furlfullbullbulkbuckyuck pinkpinepilebilebalebalm spanspatspotsoottoottook mildmilevilevisevase reambeambeatboatboot anewknewknowsnowslowslewblew riperipsribsrubsruby yardcardcarpcamprampromp goofgoodgoadloadleadleakweak skipskidsaidsandsanepane suchmuchmushmustmuttputt sailsaidsandsanesine hootlootloonloinlainrain flipslipslidsaidsandhand flogslogslopslipslidsaidraid waitwartmartmaltmolt rainraidlaidlandlanelinelife kinklinklinelonelopehope suchmuchmushmashdashdish weptwentbentbeetbeerjeer tometimelimelicelicksick socksacktacktacttart facefactfastcastcostcoatcoal stopslopslapslatseatteattest gapegalepalepacepack damesamesanesangrang gazemazemaremoremornmoon lacemacemalemoleholeholy soaksocksicksinksine loafleafdeafdealdialdillbill snotsoottoottooltolltallgall massmaskmuskduskdunkdung cramgramgrimgringainrainrail deemdeerdoerdoursour jeerseersearseatsect fistwistwiltwillbill clotslotslitslidsaidlaidlard maremartpartpertpeat thatteatpeatpestpastpass honkhookhoodmoodmoon yuckpuckpeckpeakleak huntpuntpintpinepikebike yawnlawnlawsladsladelace messlesslestlistliltlily ladyladelametametime nicedicediredirtdarttart knitknotsnotsootlootlost dietdieddeedfeedfledflex lainlawnlawslasslastlist weremeremoremolehole bearbeatbestbustrustruserise foolfoodfordforefarecare boldsoldsolesomesame baitbailballbullbulb themthenteenseensewn sandsaidpaidpairhair wailtailtalltaletametome crowchowshowshotshut laidsaidslidslitslotslog roteraterarebarebarn loselostlestbestbeatbear quipquitsuitslitslotplotploy evereveseyesayesaresareaaria thusthisthinchincoincoilcool writwaitwantwanewinedinedune widewademademaremart lovecovecomecombtomb boottoottooltoiltailpail robelobeloreworewordward filmfirmformfoamroamroarboar gallgulldullduelduet campcamefamefarefire pinthinthilthalthalf beakbeatboatboottoottoolwool savesaletaletalltellyellyelp toadtoedteedseedspedspud darnbarnbornboonbootblot ruleruserustbustbestbeatbeak sellsillmillmileminemanemany sledslidsaidsailwail soupsoapslapslopslow cluefluefleeflewslewskew dozedonedonsdoestoesteesteem citemitemilemillmallmailsail headheedhoedhoodhook pareporecorecorkcookbook smogslogslugslumslimswim deckduckbuckbulkbull goalgoatgouttouttoottrot boilbowlbowslowslawsladslady tometorecorecurecurb swanswatseatsentsendfendfond mallwallwillwilyoily spewspedseedheedheadleadlean giltgildmildmindbind vainlainloinloonlootrootrout sparspursourpourpoutpoetpoem hurtcurtcurecoreporepope dourpourpoutportpartwart gawkhawkhackhockhookhood minemiresiresuresurfturf reaprearsearseerjeer rantraftriftgiftgiltgill teamteemteedseedsped loneloreporeporkperk hungsungsangsandsaidskidskin snubsnobsnotsootlootlostlast slayslatseatsentsendfendfind merehereherdheedfeedfled junkpunkpuckpeckpeakpeal saidslidslitslotblot rainrailtailtalltillgillgild archarcsarmsaimsrimsramsramp fastpastpartparklark awryairywirywilywiltwist spatseatsentsendsand grabgrayprayplayclay thisthinthenteenbeenbean howlfowlfoolfootsootshotshod fordforeporepolepale warywardhardherdhero bassbossboasboarsoarsoapslap typetapecapecanesanesandsaid rockrookrootroutgout crowcrewchewwhewwhet rustdustduetdietdiedviedview scanscarsearsealsellsillpill lilthilthalthartwartward baudbandsandsaidskidskit fadefaredaredartdirtdiet meetmeltmaltmalemaze lobeloselostlistlisp hurlhullmullmillmilemine glumslumslimswimswig lieulieslipslapsgapsgapegate torntoretonetongtanghang rantrentrendreadrealdealdial mendfendfondfordformnorm beerbeetbentdentdeftdefy hookhonkhunkdunkdunedude raterareharehereherdheed lasspasspalspallfallfail deskduskdustmustmist licklacklacepacepage smugslugslagslatseatsentwent hurlhullhillwillwiltwist dealhealheaphemphumplumplamp wearnearneatnestlestlost stemstepstopshopshipwhipwhiz swigtwigtwinthinthenwhenwren dulydulldualdealdeanleanloan honehonkhookbookboor charchatcoatcoalfoalfoulfour zonedonedoledolldullduly stopstepseepseekpeekpeckneck gangsangsanesakecake jeerweerweedweldwild huskmuskmustmostcostcoatcoax shamseamseatmeatmoat holyholehalehallgall factfacefarecarecurecube tripgripgritgaitwaitwartmart firmfarmfarerareracerack combcomecoreforeformfoam whenthenthinthisthusthud clefchefchewchowchopcoopcook warywartdartdaftdeft combcomehomeholehale earnbarnbarkbanksank boomboosbogsfogsfogy gapegalehalehalthilt giftriftraftrantranktank jadebadebareboretore cramclamslamslimslitsuitquit amenomenovenoverever mathlathlashlastlestleft messmossmoosmoorpoor cystcostmostmootmood bytebitebitsbetsbeesseesseek lorecorecurecurthurthunt beanleanloanloinlainvain willbillbilebidebodebody stunspunspanspatseatteattext minemindbindbandbaud herdhardhandhangrangring parkpartwartwarywiry zanymanymanemalesale testlestlistlisplimplimb wavywarywartwantwentbent ragesagesanesandsendseedsped hurthuntruntrentrendread lasspasspalspallpillbill bustbestbeltbellbill pumphumphumshimsaimsairsairy rompramplamplameladejade testtenttinttingsingsung sagepagepanepantpuntputt wokewokswooswoolfoolfowl prowbrowblowblotboot akinskinskidsaidsand wagewagsbagsbegsbeesseesseen boutboatmoatmeatmeal tamecamecasecashdashdishdisc dozedoledolldillwillwilt hazehalebalebalkbulkbuck necknicksicksilksiltgilt baldboldboltjoltjiltlilt pureporeportpoutpourfour lainlawnlawsladslidsbidsbide gapegalemalemolemoltmoat goodgoadroadroarsoarsoak leerweerweeswoesnoesnodsnode sortportpostpestrest talctalltailtoilfoilfowl mikeminelinelanelandlaidlain lionloonmoonmoodmoldbold acidacedapedspedseedweedweld featmeatmoatmoltmolehole spayspasseaspeaspetsputsputt dualdullfullfillfilm freefretfeetfeatfearhearheir skipskidsaidsandsanesaletale widewisewistwestwept gnatgoatmoatmeatneatnext roperolerolltolltellcell wereherehareharkhacklack lakelikelineminemind lacemacemalemaltmoltmoat rulemulemalemadefade bellballmallmailmaid slayslatseatheatheadherd solosilosiltliltlift yellbellbeltbestbustrustrush whewchewcrewbrewbred cystcostcoltcoldsold hourpourpoutpostpasteasteasy beetbeltbellballbailmailmain beatbestbustbushgushgosh tootlootlostlastlashbash hoaxcoaxcoatcoltcultcurthurt muchmushrushruserude mailmaidsaidsandsendsentsect hilthinthunthunkbunk thudthusthisthinshinskinskid earnbarnbarkbackbuckmuck palepallballbellbeltbeetbeef clubclueglueglutgoutbout jadefadefareforesoresortsoft maskmastmostmootbootbout lathlashmashmushmuss awryawayswayswatseatheathear rakesakesanesanksunk dearsearseatslatslit roleruleruneruntrentgent burnbarnbarefarefaze charchapclapslapsnap ruderoderodsrowsbowsbowlyowl homeholeholdhoodwood wakecakecarecuresure lionloonloincoincoiltoil fastmastmustmuskhusk zanymanymanemadefade gaterateroterolerollloll quizquitsuitslitslotslopplop waxywavywavepavepacepack downdawndarndaredategate clamslamslatslotsootrootriot hoofhootbootboatbeatbeak raptrapscapscopscopycozy roomrootriotriftriferile cropcoopcooklooklocklicktick slumslimslidsaidsailpailpall weekweedweldwellwill airywirywilywillgill tidetiletalegalegaze kilttilttiletideside jerkperkparkparemaremiremile loneloreforeformfoam vendlendlensletsvetsveto moltmootmoordoordoerdeer jellfellfeelkeelkeen shutshotsootsoonnoon danksanksandsaidskidskipsnip goutpoutportpartwartwaft markmarttarttauttouttourdour linelonelorecorecorn vialdialdilltilltilttintlint walkbalkbaldboldfoldford sakesanesandsaidslidslit warmwartwaitwailsail chewchowchopcoopcooknooknoon wildwindwinklinklicklack swayswapsoapsoaksocksack bombtombtometotenote leapheapheatfeatfelt laudlaidlainrainruin riperipsrimsaimsarmsaresarea gladgoadgoatmoatmostmistmitt sanecaneconeconscooscoopchop fairfailsailsaidsandsangsong blipslipslopslotsoothoothost veryvarywarywardwandband baudbandsandsendseedseem cystcastcantcentlentlendlead gleeglueglutgoutpoutportpert dotedotsdoesdoerdourpour flawflewfledfeeddeeddieddiet waftwaitwailfailfoilfowlhowl ductduetduesruesrumsrump pollpolepokepikedike easyeastmastmaltsalt scanscarsearsealsellbell fishwishwisewinefine vanepanepantpartpert flogflagflatfeatbeatbear baitbailsailsaidskidskit silosillsellsealsearbear amenomenovenevenever citesitesitssetsseassearfear roserolerolltolltelljell drewbrewblewslewstewstemitem leadheadheatpeatpestpostposy woveworewornbornbarn bredbledsledseedseensewnsown roamroomrootriotriftriferite moatmoltmolerolerileripe ruinrainlainloinloanlean dilldolldoledonetone kneeknewknowknotsnotsootloot fussmussmosstosstonstong singsinesiresoresortfort gustbustbestbeatseatswatswab worelorelordlardlaid pompromprampramsrapsraptraft burrpurrpurelurelute shutshotshodshedseedneed ponypunypunkpuckmuck lieulieslipslapslasslastcast curlcurdcuedruedreedreek limblimelivelovecove seenbeenbeetbestvestvast chugthugthusthisthinthen fontwontwentlentleft ouchmuchmushmustrustrestpest woodmoodmootmostmist flipflapflawflewslew leerdeerdoerdoorboorbookhook ropemopemopsmoosmootsootsnot wolfwoofwoosboosboasbrasbran oathmathmatemitesitesize brimgrimgramcramclamclaw clawclamslamseamream lakecakecokecomecomb rackrocksocksoaksoarstarstag sunksunssonstonstowstown doerdoordoomroomrootriot chewchowchopcoophoophookhock wispwistwestpestpeatpealveal slumslamseamreamreadrendvend fordcordcurdcurlcullnull zanymanymanemalesalesolesold ramplamplimplimelive hunthunkhonkhookhoopcoopcrop telltolltooltootrootroof soaksockrockrackracerare livefivefilefillfellyellyelp ropehopeholehalehallhaul paidsaidslidslitslotsnotsnow pastpantpintmintmindkind moreporeportpoutgout spurspudspedapedaxedaxesaxis mikemitebitebitsbetsbeesbeef palmpallpollpoolcoolcoop sinefinefilefillfellfelt triotripgripgringainrainraid parkparepatepathmathmyth loinlainlawndawndarndart flitflatfeatfeetfeel hardbardbarnbornboonboom stewstemseemseamseatsentvent gibegivegavepaveparepark peeppeekperkparkparerare lintlinelonelosepose packpeckpeakpealrealread chicchincoinloinloanload haulhallwallwellweltwentlent slipslidsledseedseemdeem homedomedamedaredart winksinksankbankbark golfgoldboldbaldbalkbask wartwardwordfordfond grubgrabgraybraybrat looplooklocklickwick vainlainlaidlandlendfendfeud glutgouttouttauttacttack richricedicedinedonetone bendsendseedspedspewskew plumslumslimslidsaidpaidpail theythenthinshinshunstunstud pertportpoutpourtour mastcastcasecanecone sectseatbeatboatbouttout clayclamslamslumplum taketametometombbomb airywirywirewinewanecane vialdialdillmillmilemitemete seeppeeppeekpeckpackback cashcasecanemaneminemind gonebonebondbendrendreadreap staystarseartearteamteem toresoresortsootslotslatslab eveneveseyesdyesdoesdonsdone riperideruderunetunetuna damegamegalegallgillgild searseatspatspotsootsoft primpromprowcrowchow mostmootsootslotslatslay yanktanktaskmaskmusk looklocklackpackpacepate dropcropchopshopshow poutportporetoretometime wearpearpeatpertportfortfont gillgiltgistgustgushgash lilywilywirywiremiremare filmfilerilerulerusefuse chicchincoincoilfoilfowl tangtingtinstieslieslieu kilnkiltliltliftleft suitslitslatseatsealsellbell hatefatefareforefortfoot yoursoursoarroarroam bytebitemitemutemusemusk knitknotsnotslotslog sinksinedinedonedote saidsandsanesamesomehome tunatunetonetometame sentlentlestlastlashdash soiltoiltolldolldoledonedune meanmeatmeltweltwiltwily wildweldweedteedteemteam comeconeconsionsinnsinksinky bangbandbendbeadreadream themteemteedtoedtoldtollpoll maredaredartdaftdeftdefy haveeaveeaseeastfast cartpartpertperkpeakteak bragbratboatboltvolt realreamseamslamslap luckbuckbunkbunsbumsbump samesanesandsaidraidrainruin bailballbaldboldgold lamplametametaletalltail hindhinthunthurtcurt beerbeesbegsbogslogslogo menumendsendsentseatswatswam lasspasspalspallwall slowslopslipslidsaidsandsang bushmushmussmossmoosmoor raidrailwailwallwillwily moodmoonloonloinlainpain lintlinelivehivehave tongtingwingwinewise molemalemallmailmaidraid mindminemanematemath millmilemiresireside micemitebitebitsbetsbeesbeef lakebakebareborebornboon readrendfendfindfine hoseholepolepollpall loneloreporeparepart bawlbowlbowsboosboonnoon hateharehardherdheedseedseen vetovetspetspatsparsparklark dueldullfullfallfailfair tornbornbarnbarebabe fluxflexfledfeedfeel pactpacepalebalebaldbold sectsentcentcantcanecake fakefareparepartpertpest lastmastmaltsaltsale pitypitspotsrotsroterobe herdherewerewirewisewishdish clogclodcladgladgoadloadloaf soilcoilcoincorncorecarecase cutecutscatscanstanstang kisskidslidsladsladelace mendlendleadloadgoadglad areaaresayesdyesduesdueldual gushgustgistwistwisp goshgushhushhuskhunkjunk lullmullmallmaltmartwartwant sanksandsaidsailtail sacktacktalktalehalehalf mopemolemoltmeltmeat barnbardbandbanghang anewknewknowsnowsnotsootfoot cagecapecapscupscuesduesduel pramgramgrimgringainlainlaid bluefluefleeflewslewskew laidlardlarkparkperk heatseatslatslamslumglum snipsnapswapswabstabstub matemaremereherehero sealmealmeanmoanmornmoremope barkparkperkpeekseekseen pickpacktacktalktalc fistgistgustbustbusyburyburn deerdeedfeedfledbledbredbrew dutydulydullhullhallhale socksackpackpactpastlast calmbalmbaldboldbond wardwarswagshagshugshuge dartwartwarmwormnorm ridesidesiresurecurecurl firediredikedukedude knotsnotsootmootmoodwood fordfondfendfeedseedseemstem snagslagslamclamcramcrabcrib cakebakebareborebornboonnoon rumplumplimplimelinevine snotsootsortportpartdartdark swapswatseatsentrentrantrapt studspudspedsuedcuedcurdcord lushhushhuskhunkhonkhock termteemteestoesnoesnodsnode gildgiltgistlistlest fretfeetfeesfedsfadsladslade pompromprampramsratsrate tunetonehonehonkhookhood evereveseyesdyesduesdueldull spatspitsuitquitquip gaitwaitwantwentlent lordlardcardcarpcampdampdump vetovetsjetsjutsjutecute bunkbunsbutsbetsbetazeta yardbardbarsbassmassmoss malemolemoltcoltcoatchatchap movemolemulemusemushmuch lesslestlostloottoottrottrod gangtangtanktaskmask milemilldilldulldual harkharpcarpcampramp gnatgoatmoatmootsootspot maimmailwailwaitwantpantpunt pairhairheirhearsearstarstag patepacepackhackhawk slurslumslimslidsledbled wispwistwestbestbeet parkperkpeakleaklean crabcramclamslamslum skisskidsaidsandwandwind polepalepacepackrack swimswamseambeambeatbeltwelt mullmulemalematemathlath nooklooklootsootspotspatspay dunedineminemanematemath loselorecorecorncoinchin fuseruserisevisevice sagasagesamedamedampdumpdumb gentbentbendbandbard yellfellfeelfeedfendfund stepseepseedsendtend spryspaysparsoarsoursoup casecastcosthosthoot lanelandlendleadleakweak shinshipslipslopplopprop tacktalktalltellyellyelpkelp coatmoatmoanloanloinlain posypostpestpeatseatswatswab coreconecanelaneland pilepinewinewindwand weakteakteatthatchatchapchop ropepopeposepostpestpelt goatboatbootblotblowplow bredbrewbrowblowbloc spitspatseatsentsendbendbind tootlootloonloinlainpainpawn weerweedheedherdherozero spursparsearbearbeadbendbond duderuderuserustrestnestnewt kilosilosolosoleholehove darkdanksanksandsend cullcultcoltboltboatbrat blipflipflitflatfeat muttmustmostmoatgoatgnatgnaw peelpealrealreamroamroom baudbandbendbentsentseatswat yowlfowlfoolfoodfondfendsend fretfeetmeetmeltmoltmolemule salesolesoldholdhood talctalltellwellweldweeddeed costlostlootlooklocklack swayslayplayployplodprod clotslotslatseatheat withwitswetsweesweekpeek conecorecaredaredarndawn hilthinthindrindrendreed buoybusybustbestbentvent peatbeatbratbragcrag gazerazeracerackrockrooknook rookrockrackraceratehate chowshowshodshedseedteedtend patepanelanelandlendvend mallmaltmoltmoothoot teattestlestlostloselobe nextnestpestpastpact wipewisewistmistmostmoatgoat busybustbestbeatbeanmean rendlendlensletsvetsveto opusoptsoutscutscotscopscope grubgrabgraybraybratbeatbest blueblurslurspursparsear hawkharkharehatefate hosehovewovewavewavywaryvary dartpartportpoutgoutglutglue vainpainpawnpawspatspath oilywilywilldilldialvial bredbledsledslidslipship beenbeetbeltbellbull spanspatseatbeatbean leftliftlilttilttilldill dovewovewivewinewindhind slatseatmeatmeetmeekleek capegapegalepalepalm hallhalemalemanemanyzany ticknicknicevicevisevisa peelpeekpeckpuckmuckmuch whatthatteattenttintmintmink coilcoincorncoresoresire laudbaudbaldballhall huntruntrentrendreedneed joinloinloanmoanmean feudfendfindfinefivegive cultcurtcartcarecaketake weakpeakpeckpackpaceface flakflawflewfledfeedneed yarnwarnwartwantrantrunt pacepackpeckpeakpearfear whizwhipshipslipslapslabblab drawdrewcrewchewwhewwhet castcostmostmootmoonnoonnoun failpailpallpalepace wavywavewanewinewinkmink fussfuseruserisevisevile seamseassetssitssitesiredire dikebikebakebasebashdash hazemazemalemaltmeltmeat onusopusoptsoutshutshugshuge neonnoonmoonmornmoremaremark deanmeanmoanmornmoreporepure riferiftriotrootbootboordoor bodybonybondbindmind harkharehavegavegive soapsnapsnipshipshinthinthen snobsnotsootlootlostpost dankrankrantrenttentteat bustbestbeetbeenkeen cutecurecorecorncoin burpburnbarnyarnyawn poresoresiresiterite polepolltolltalltail rageraterotetotetone plodclodclogslogslugplugplus haleholehosehostcost rustruntrantwantwaitwail slimslipslopshopshoo gildgillgallpallpailpaid bumphumphempheapreap goadgoatboatbeatseat pallpollpolepokeyoke tongtangtanstarswarswary runerulemulemullhull citypitypitspiesdiesduesduet rushbushbustbestbeetbeef beerbeetbeltbelltell earnearsmarsmassmastmist roarboarboasbiasbitswitswith beetbeesbetsbatsbarsearsearl donehonehonkhookrookroof soonsootbootboatbeatbent divewivewisewistfist beanbeenseenseepstepstop linelintlistlostlootsootshot skidsaidsandbandbankbask rifewifewivewavewavywaxy takefakefareforefordfood pealsealsellbellbull plodplotblotbootbouttout looplootsootspotspatspaystay tilttinttentsentseat scabscarsoarsoaksocksackpack carpcarecorecoderode mitesitesitssetsseesteesteen bumpbumsbutsbitsbiterite tombtomehomehovehive razeravewavewavywaxy hallhaleholehopecopecopy docklocklookloongoongown maimmaidsaidsandsankyank locklacklarklardwardwary hatehareharmwarmworm mockmonkminkminthint feetfeedseedshedshodshowchow joltjilttilttinttingtangrang passbassbossbowsbowlboil softsiftsiltsilksickkick telltilltiletirehire dimedimsdiesdieddeeddeepweep slotslopstopstepseepdeep lolltolltalltalktank hoothookhonkhunkhusk roofrookrockdockduckdusk slamslatslotsoothoothoofwoof veilvealdealdearyear sagesaletaletalltoll blurslurslumslamslapclap trektreetheethenthinshin zealmealmeanmoanmornmoremode workporkperkpeakpearsearstar noderoderolepolepoll lairlaidlardlordloremore rileroleholeholdhoodhook acidacedapedspedseedseerveer baldboldboltboatbratbragcrag helmhelphemphumpdumpdumb roarboarboasbossbassbashsash pumprumprumsrunsrungringking movemolemulemullcull clueglueglutgoutgoatcoat plugslugslogslotsootmootmolt linewinewanewantwart deftdaftdartdarkbarkback lumppumppulppullpallpailsail spinspitspotsoottoottrot dealdualduelduetdiet wirewinelinelintlent mushmustmostmoatboatbratbrag termteamseamswamswimskimskis treefreefleeflewflowslow jerkperkporkporepopepipewipe hallpallpollpoolpoordoor macemalemulemulldull pertportsortsootslotclotclog cagecarecorecorncoin coolcoopchopchipshipskip miteminedinedunedunk tarttacttackticknicknice sashmashmassmossmoosmoor shooshotsootsoftsiftsiltsill headleadlendlandwand slagslogslotsoottoottouttaut testpestpostpoutpoursoursoul gridgritgaitwaitwaftdaftdeft plowflowflawflatfeatpeatpest duskdustbustbestbeetbeenteen neonnoonnookrookrock oathmathmatemalemilevile turfturntorntoremore safesanesinelinelife mashmushmuchmuckmocksock hockhookhootmootmoatmoan quitsuitslitslipclipclap skimskidsaidlaidlardlord truetreefreefleefleaplea micemirediredaredarndawn tinttentteatfeatfeetfretfree plodplotslotshotshutshunstun spryspayspasseassealsellyell knobsnobslobblobblowblewbrew bakebareborelorelordloadroad gringainlainloinloonloomboom loftlostloselovecove bustbestbeatseatswat loselonelinelinkmink blowblotbootlootlost boltboatbeatheatheal suitslitslotblotbootboor traptraybraybratboatboltvolt neonnoonloonloopcoopcrop pleafleafledfeedfendfondfold soapsoarsearhearheaphemp pangsangsandsaidsailsoilfoil suchmuchmushmustjust mythmathmatsmassmiss buoybusybustbestwestwist duskmuskmussmossmoosmood tangtanksanksinksilkmilk hidewidewisewishwashmash hivedivedinedunedungbung toreporeparepatepathlath wirywarywartwantpant rainlainloinloonloot pondbondbendbeadbearyear coaxcoalcoolwoolwood pealpeaspenspinspineline heatseatseassewssowssown duetdueldulldolltolltoil camecaveraveracerack raptrantrentrendreedreekweek pomppumppulppullhullhurl copehopeholehalehalf fourfoulfoilfailfallfullcull deepweepweeswoeswokswokewove sownsowssawspawspatspategate yearbearbeatbestbustbusy burrburnbornborebonedone tasktuskhuskhulkhullhurl cystcostpostposepoke prowplowslowslobslabstab hilthaltharthardcard darefareforefortfoothoothoof sentsendseedshedshod wilywillwallwailmailmain wattwantwanelanelame tacotacksacksocksoak baitbailballbullhullhulk slursoursoarsearsealdeal pulppullpalltalltalktank swamswatseatbeatbeltboltjolt justjesttestteatthat sanksanecanecarecurecurt foodwoodwordworewere burrburnbornborecorecove drewbrewblewflewflow weptwestlestlistlisplimplamp huskhunkhonkhonebone dirtdiretiretidetidy lairlainloinloonloot newtneatteatteamteemthem deepdeedfeedfledflee buoyburyburpbumphumphemphelp peekpeckpuckbuckbulk vealpealpeatpestlestlist surfsurelurelurklucklack rampramsrapsraptrantrentsent vasevanevinedinedike buryburnbornboonbootblotblog primprompropcropchopshopshoo oustmustmosthosthosehove barnborncorncorkcook fondfendsendsentseatswatsway mushmussmugshugshuge bytebitebitspitspetspeaspear bangsangsandsaidslidslipclip timetirefireforeformnorm smugslugslogslotsootmootmood slimslitslotsootsoonmoon pairpaidsaidslidslimswimswam mazemalepalepolepope galagallgullfullfurlfury workworncorncoincoilsoil pantpastpostpoutgoutglut meatmoatmostmossmisshiss fullbullballbalebabe skinskidsaidsandsanemanemaze napegapegatematemutemutt darnbarnbornboongoongoof daredarkdankdunkpunk markharkharehalehalo tacttackpackpeckpeakleaklean boltboldgoldgoadgladclad coltmoltmolemalemane slabslobsnobknobknowknewknee fundfondfoldholdhole routboutboltboldbondbindbird loreborebarebalehale gonelonelorelordloadroad divehivehavehalehallcall roleruleruneruntrentvent peekperkporkcorkcorecone featfeetfeelfuelfurlfury halohalehavehivelive hosehosthootsootslotslatslay livelinelanecanecant cagepagepalepallballbawl feelfeetfeatteatthatchat hillhallhalehatelate rearpearpeatpertportpoet kilosilosilksicksockrock navywavywavewivewisewishdish clefchefchewchowshowshoo dashbashbaskbalkbulkbulb winklinklintliftsift peerpearpeatseatspatspot coilfoilfoolfoodgood swigswimswumslumslursouryour fondfontfootsootsnotknot sizesirewirewirywilyoilyonly reelfeelfellfallballbalebabe sealseamslamclamclaw yowlhowlhowshewssewsseesseer tucktuskhuskhushhashwash roteroserisewisewistwest slowslotsootlootlostlosslass sentsendseedspedspew sicksocksoaksoarscarscab lucklicklinklintlent darkdaredazedozedosenose rilepilepinepinkpunkhunk mulemilevilevisevisa bashbasebalehaleholehold hirewirewisewishwashlash torecorecorkcookcoopcropdrop lilthilthalthartwartward swamswanspanspunshun booktooktooltolltallhallhaul honehonkhockmockmuck fawndawndarndarkdankdunkdune barbbarsbatsbathboth wipewiresiresuresurfturf blotbootmootmostmasteast driptriptraptraypray waftwantwentbentbeatbeam wraptraptriptrimgrim heelheedhoedhoodmoodmoon molemoltmootmoonloon lollpollpolepalepace stubstabslabslatseatpeat cramclamslamseamseassewssewn lamblampcampcarpwarp lashcashcaskcalkcallcell buckbulksulksilksiltsalt softsortsoretoretome gridgritwritwaitwantwentvent yowlhowlhowshopshopehovewove furlfuelfeelfeedfeud docksocksoaksoapslapclapclaw bragbrasbiasbinssinssinkmink pareporepolepolltolltool tactpactpastpestpeatpealmeal dockduckductduetduelfuelfurl tunetonehoneholehalehallhail martwartwantwentgent daftdartdaredamefamefumefuse luckbuckbulkbullfull licelimelimplumprumpromp shotshopstopstepstem braybratboatboutpout lostloselovelivegive slabslamseamsealsellsillpill daredarkdanksanksink posypostpestpeatpealveal backtacktacttauttouttour visevilepilepillpollpoolpoor toadloadlordlardyardyarn pintpinksinksilksilosolo leadlendfendfindfinefive blewbledfledfeedfeelfuel sorelorelurelurkluck wagewanelanelandlendlead lollrollrolerilerifelife dikedukedunedunkbunk fuelfullfillwillwiltwistwish skitskidsaidsandsankrank lamefamefareforefordfood varywarywirywirewineninenone helmheldweldwildwiltwistwish joltjiltgiltgillgull oathmathmashcashcase itemstemstepstopslopslipblip whatchatchapchopcoopcoup fumefamesamesanesandsend cellbellballbaldbard farmformfoamroamroomroof mazemaremoreforeforkfolk toiltollpollpullpulppumpdump foalfoamformfordlordlard licelinelintlentwent easeeastpastpostpouttouttour plotblotbootboutpout bungsungsunssuesshesshedshod theethemteemteamreamroam reamreadrendrentruntpuntputt armyarmsaimsrimsrumsrump whomwhimwhipchipclip hardlardlordloadgoad thisthinthenteenteemdeem skidsaidlaidlandlanelamelime thatteattestwestwistwisewive dragbragbrasboasbowssowssown keptweptwentwantwand ringsingsangsandsaid baredaredamedampdump nonelonelorelordloadroadroar kilosilosilksickticktucktusk moremiremilemillgillgirl fleafledfeedfeetfelt musemustmostmootsootslotslog wanewantwenttentteatthatthan dumphumphempheapheatseatspat hemphelpheldheeddeeddeem spunspanspatseatteattent boarboasbossbasspass matemathmashmushpush meshmushmusemulemale meltbeltbestbustoust firefilefillfellcell massmastpastpestrest spursourfourfoulfowlbowl shipchipchapchatcoatboat grabgrayprayplayployplot foodfondpondponyposyrosy poutpourfourfoulfoilfail doerdoesdonsdenslenslend lurklureloretoretone mittmintmindbindband rashrushrustdustduet wistmistmostmoothoothood deckdocklocklookloom tosslossloselovewove taskmaskmashwashwishwith mothmathmatsmadsdadsdais teattentrentrendrind peonneonnoonnookrook beatbeakpeakpeckpuck flexflewflowblowblotbootmoot heldherdhardharkmark oveneveneveseyesdyesduesduel maimmaingaingringrimgramcram maidlaidlaudloudloadgoadgoat fangsangsanksacksockmock citycitemitemilevile lieuliestiestinstinttilt dotedovewovewivewipe walkcalkcallcullcult halohallwallwellweldweedweek stemseemseamswamswayaway gashbashbasebalegale humppumppulppullpollpolo sanelaneloneloseloss mikemirefirefirmformfoam blobblotbootboltjoltjilttilt aridgridgrimprimpromprowplow licklocklookloonloinlainmain heldheadhealvealveilveinrein bragbratboatboarsoar boorbootsootshotshopship chopcoopcooscodsnodsnode stewslewsledslidsaidsailnail fakefazedazedozeooze vialdialdilldollpoll foamformfarmwarmwarpwaspwash ponypunypunkpuckyuck bikebilebalehalehalf bestlestlistlisplimplimb bodebadebaleballwall dirtdiremiremilemill archarcsarksirksiris cashmashmushmusefuse combcomecamegamegave acidacedapedspedseeddeed foulfoilfailfallfullnull pilerileriseruserust thudthusthisthinthanthaw cashcastcartdartdaft veryvarywarywarpwaspgasp notenoseloselostlootlook cullcallhallhalehazehazylazy vasevastvestbestbeetbeerseer termteamteatmeatmoatmolt mirediredinedunedunk winklinklicklocklookloomloam quizquitsuitslitslatslabscab hailsailsaidslidslimslumslug mallballbalkbacklacklock truetreefreefleeflueclue loneloselostlestzest frogflogslogslagslab baitgaitgritgridarid posyposeporeworewere citeriterileroleroll hosthootbootboorboar pastpestpeatseatswatswab weltwilttilttiletaletapetype somesoresortsoottoot roberoseruserushbush hoofhoothosthosehovehive rustdustduskdunkdank teemdeemdeerdoerdoormoor nestneatseatspatspanspun shoeshotspotspitsuitquitquiz yarnyardwardwandwindfind mealsealseamslamclam cutecitemitemilemild dockdeckpeckpeakpeatteatthat cozycopycopecapecase dunkhunkhonkhookhoottoottrot fundfindfinewinewideaide hemphelpkelpkeeppeep swumswimskimskitsuitquitquip flitslitslotsootsortsorecore talltalktackticknick coupcoopcoolpoolpollpullmull gnusonusonesowesowlsoilsoily hardhandhindrindrinkrisk wiltwistwestjestjust rushrustrestwestweltwelltell vestpestpostpoutgout rollrolemolemulemusemusk pagepacepackpeckpeekpeep yokepokepolepollpoolfoolfoul lamegamegalegallgulllull tombtometimemimemitemitt hugehugsrugsrigsridsride charchatcoatcostmostmustoust suchmuchmushmustmutt swanswamseamreamroam deskdiskdishdashlashlath sinesanesaletaletape burnbarndarndaredire prowprompramcramclam dourpourpoorpoolpollpullgull silksillsellsealseambeam whipshipslipslapslabblab dupeduneruneruserushmush factfacemacemalemallmill clapcladgladgoadgoldgildgill horncorncordcoldtold tartmartmastmustmushmuchouch slidsaidsandsanecane doomroomroamreamseamswamswum dosedomedametametake porkportpertpestbestbust peelpeerdeerdoerdoordoom pantwantwaitgaitgrit hillwillwilywiryairy larklardwardwarywavy sackpackparkparedare honkhookhoopcoopcropcrowcrew milemalemallmailhailhair verbherbherdheadhearsearspar seamslamslagslugsnug flagflatfeatfeltfellfilldill snipshipshopchopchowcrowcrew eastpastpostportpore archarcsarmsaimsairsfirsfirm tucktuskmuskmustgust landlardlordwordwoodwooltool spitspotsootmootmoltmolemile gustmustmastmarttarttaut minemilemillfillfellyell painpawnpawspewspeaspeat rarebarebalebalkbulksulk spudspedsuedsuessunssunkpunk dumbdumpdampdamedazehazehazy glumglutgoutpoutportpart lionloonmoonmoanmeanmeal baldballbullpullpulp camedamedomedoledolldilldial barbbarkbackbuckduckduct itemstemstewslewflew honeholeholdhoodgood sangsonglonglonelobe wallballbalebasebash limplimelinelanelandlard nearneatnestvestvast mushmustmastcastcant deepseepseessewssowssodssoda wadewanewantwaftdaft easyeastvastvestventdentdeny bulbbulkbunkbankbangsang lesslassbassbasebale holdgoldgildgillgirl hulkhunkhonkhonehopelope pallpillmillmildmindfind lastlistlintlinksink gongtongtonstensteesteen wagerageraterotenote triotripdripdropcropcoopcook garbbarbbardbandbendtend richriceriterotetote martmaremakesakesame waftwartcartcarecamecomecoma bellfellfeelreelreed browcrowcropchopchipwhipwhir elseeasecasecamedamedime treefreefleeflewflowplow campcamesamesalesaltsiltsilk spatspotsootsoftsiftlift muttmittmitebitebyte fillgillgiltgiftriftriot mustmistmintminenine wadeladelacelacyracy coldsoldsolesalesame walkwallpallpollpoolpoormoor caskmaskmassmossmooswooswoof quipquitsuitslitslatslabswab rilerisewisewishwashgash richriceriteratematemathmyth waxywarywardwordwoodgood gaspgashcashcastcostcoatcoal realpealpeatpestpastcastcash loadloamloomlooklock tunatuneruneruserushlush wandwanepanepacerace skipslipslopslowsnowknow handhindmindmildmilk gainlainloinloonloomdoomdoor carecurecurdcuedsuedspedspew dilldolldolepoleporepork drabcrabcramclamslamslimskim dutydulydullpullpallpalspass blurslurslumslimslipsnip domedamelamelambjamb failfoilfoolfoodfoldfolkyolk flexfledfeedheedherdherozero blobblotbootboatcoat dullbullballbaldbandhand slopslapslatseatheatheapleap fivefilefillfallcallcalk limelivelovelosehose blocblotboothoothosthosehove racyracklacklocklook trodtrottoottooltolltalltalc perkparkdarkdarnwarn vicericeriseruserushgush fretfeetfeedfendfondfont jailmailmallmaltmoltmoot gustgistgiltwiltwill gavegalepalepolepollpool blobblowglowgrowgrew ouchmuchmuckpuckpackpactfact lumpbumpbumsbunsbung famefatefatsfitskitskiss wormwornmornmoanmeandean mildmilepilepalepave tiremiremicenicenickneck clapslapslopslowblow filmfirmformfortfont pangsangsongsonssowssowngown weerweedweldwellwallpallpalm kickpickpeckpeakteaktear kilttilttiletiretoresore smugsmogslogslowslewskew betabetssetsseasspasspar riferilebilebillbullnull mitemiletiletaletalk jailsailsoilsoulsourspur bindbendbentbestjest risewisewispwaspwarp lestbestbeatbeamseamslam shopslopslapslabscab foalfoolfoodfondfindkindkink cooltooltolltillmillmilk sunksunspunsputsoutsoptsopus fazefacelacelacklocklook knowsnowslowslopslipclip deardealdialdilltilltiletire gearsearseamslamslag warmwardwandwindwink warmwartmartmastmustdust talltillmillmilkminkkink bareborebornboongoon fareparepartpertpeltbelt listliltgiltgilldilldial dripgripgritgaitbaitbailbawl lacylacklocklooktooktoot foolfootfortportpart poempoetpostmostmossboss nicksicksocksoaksoapswapsway snagstagstarsearseerveer chumchugthugthusthisthintwin mallballbaldbandbond skinspinspansparsoarboar drawdrewbrewblewflewfled roseroderidetidetidy areaaresarmsaimsrimsridsride spotsootsortportporepopepipe amidaridgridgringainlainlawn shinshipshopshotsootfoot pinkwinkwindwandwardcardcurd pulppumplumplimplisp nooklooklootlostmost mailmallmalemaneminedine wooltooltoottoutgoutglut clayslayslagslogsmog zetabetabetsbitsfitsfinsfine plodplowflowflawflak woolcoolcoilcoinchinshin pullpallpalspansbansbang defydenydentrentrantrank fishwishwashwaspwarpwarnyarn fearbearbeatboatgoatgnatgnaw boutboatboasbossmossmiss beamseamseassetssitskitskiss rinkrindrendreadrearsearscar tiretorecorecorkcookcoopcoup whirwhipchipchopcoopcool datadatematemalemilemilksilk growcrowcropcoopcookcorkfork traptraybraybrasboasbowsbowl deerdoerdoesdotsdotevote bowlboilbailhailhairheir whatchatcoatcoalfoalfoul cokeconegonegonggang whomwhimwhipshipsnipsnap weerbeerbeetbeltbellbullbulb teakbeakbeadheadheld dunkduckpuckpeckpeek barbbardbaldboldbolt boonloonlootloftliftlife soapsoarsearnearneatnewt slamslapsoapsoaksocklock thawthatteattestpestpasteast showshotsootsortsoreborebone dealsealseamslamslimslid pulppullpolltolltold buckbackbarkdarkdarndawn dropdripgripgringainpain sizesiresorecorecomecombwomb vendmendmindminemimedime flexfledfeedfeelfellfullmull zetabetabetsbatsmatsmatemake drewcrewcrowcropcooplooploon goldgildgiltliltlistlisp lamblamecamecomecone pickpackbackbarkbard forefarebarebarkback hoophookhonkhunkhungdung pawnpawscawscowscooscooktook beakpeakperkporkporemoremove apexapedspedseedseep lutelatehateharehere donedinedirefirefirm comesomesolesolosilo warthartharehavehove gistmistmittmitebite staystarsearsealreal bossboosboorpoorpour truetreefreefleeflueclue fretfeetfeedfendfindwind slogslotsootsortsorecorecoke boilbailballbalkbarkdark shunspunspursparsearhear savesalemalemulemull dukedikelikelimelimplisp withwishwiseriserosenose kiltwiltweltwentwont wisewinewindrindrendreedreef puckpunkpinkpinewine clubcluefluefleeflewblew newtneatheatheadheld smugsmogslogslowslewstew riceraceraveeaveeaseelse cordcornmornmoanmean tasktankrankrantraftdaft thisthinthenwhenwren slapslamseamsealsellfell curdcurtcartcantcenttenttext mashbashbushbusybury longlonelanelandlard gushbushbustbestbeatbeam cantpantpartparepyre seatsentlentlintlinelimelimb liftsiftsoftsootshotshut copecapecasecashdash slimslidsaidsandbandbondbony cartpartpertpeatteat booklooklocklicktick roteroseloselostlootsootshot cladclodclotblotbootboom foreporepolepalepalm curecurdcuedsuedspedspudstud keenkeelreelrealreadroad kitemitematemathmashgash calfhalfhaleharemare yanksanksandsaidslidslitflit swapswaystaystarstir deckducklucklurklurelore wattwantwanevanevinevice primpromprowplowslowslob fallfailsailsoilsoulsourslur swigswimswamseamreamread traybraybratboatcoatcoal bangbankbacktacktaco fromfrogflogslogslugslum trodtrottootlootlostlestjest popeporeforefarefame silosillsellsealreal widewireworecorecorncoinchin worncorncorecomehome townsownsewnseenseedreed tilltiltjiltjoltvolt seepseekpeekpeckpackpace tunatunerunerulemule bawlbowlbowslowslopslope looploonloanleandeandeaf bailballbillwillwily bodebidebilefilefill flagflawflewslewstew pumapumplumplamplambjamb traptripgripgringainlainlawn weptwentwantwanewakebake boonbornborebodebadejade warnwornmornmoanmeandeandeaf dinedirehireherehero goalgoadroadreadrendmend whewchewcrewbrewbrow skimslimslumglumglueglee maltmastmashdashdish saltsiltsilldilldial seamseatslatslotsootsort fuelfullmullmallmaltsalt herehershenspenspunspunk scanscarsoarboarboorbook goadgoldmoldmolemalegalegape easyeasecasecanesanesangsung ragerakefakefamefume quitsuitslitslipshipwhipwhir loveloselostmostmast lovelivelifeliftriftraft lairlaidlandlendlentlinttint corecurecurlcullnull deftdentsentseatsear pillmillmildmindhindhand wispwistwiltsiltsilk finefindbindbendbentbeat farmfarefirewirewiserise sewnsownsoonloonloinlainmain farepareparkperkpeakpearsear fullfillfilmfirmformfork oveneveneveseyesbyesbeesbeen jamblamblamelanewane worncorncorecurecutejute costlostloselonelonglung rankrantrenttenttextnext grimgritgaitbaitbailballbalk vestlestlessmessmoss lurklucklocklooklootsootshot bunkbankbarkbarecare sendsandsaidlaidlair weepweedfeedfledflewflow thugthusthisthinshinspinspun fluxflexfledfeedfeelheel clipclapclamcramgramgray porkporeposeroseruse fluxflexfledfeedfendfindbind reekreedreadroadgoadgoatgnat clayslayslapslipskipskis ponypunypuntpantwantwaitgait coinchinshinshunstunstud yanksanksinksilksillpill shamseamseassetsbetsbatsbass waspwarpwardhardherdherozero poseporecorecorncoinchinchic blotboottoottooltoiltailjail lessletssetssitssitesize deedweedweeswedswadswadebade bankbalkballmallmaul foldfondfindwindwingsing zoomboomboosbossbassbaseease hazyhazeharebarebard slagslatseatteatteak cragbragbratbeatbeltweltweld wagewagstagstanstensteastear moldmolemileminenine patepareporepokepoky germtermteamseamslamslat fluxflexfledfeedreedreef divediremiremoremornmoongoon chowchopcoopcoupsoup palepallwallwelljell fumefusemusemuskduskduck duskduckdeckpeckperkjerk buoyburyburpbumplumplimp goalgoadgoldboldbaldbandbani horncorncordcoldtold vastmastmostmoottoottrot bullpullpollpoolfool gowndowndawndarndartdaftraft camecanecantcentsentseatseam jailfailfoilfoulfour yuckpuckpeckpeekmeek thusthisthinthenteenteemseem peckpeekpeerpiertier slitslidsledbledblewbrewdrew reekreedteedtoedtold palebaleballbellbeltbeet hazehaletaletalktasktusk wrenwhenthenthintwin dinesinesanesakerake tilldilldulldulyduty whimwhipchipchopcoopcoupsoup polemolemoltmootsootshotshoe truetreefreefleeflewflow tolltoolcoolcoalcoatchat calfcalkcaskcastlastlest headheatmeatmeltmalt trektreetheethenthinchinchic camecanesanesanksinksick hangpangpanspatspath campcamedamedomedosenose forefordfoldgoldgolfgulf coincorncorecarerarerace notedotedovehovehive ravecavecovecokejoke snobsnotsoothoothosthosehope sillmillmilemitesite knotsnotslotslogclog larkparkpareporepopehope deskdiskdishdashsash pokyposypostcostcastcask junksunksunssuesseesseep lureloresoresoledole scanscarsearhearheadheldhelm awayswayswamseamseemstemitem hashcashcasecanesane likelineloneconecode mythmathmatepatepalepallpull spinspansparsearfear dualduelfuelfeelfeedfledflea oathmathmatemademode rollroleruleruneruntrant lamblamedamedomedoze hushrushruseriserice hunkhonkhoneholerole dicedimedamedamplamp awryawayswayslayslagslug singsinspinspiesviesview kiteriterileroledole plusplugslugslagflagflat bailballbilltilltilt heirhairhailhallhullbullbulk portpertpeatteattear mussmossmoosmoottoottrottrod peerpeekperkporkforkfort slatslotsootsortsoreworewoke liltlintpintpuntrunt branbeanbeamseamswamswan fraybraybranbeanleanleap onlyoilylilyliltlistlastcast staystarsoarsourpourpoutpoet tuneruneruntrentrestzest leafleadlendlentrentrant bidebodeboreforefork poolpollpallpalepaverave logologslagsbagsbansbangrang linklintlentbentbeatboat rollroleroserisewisewishfish lyrepyreparepartharthalt rindfindfinsfansfadsdadsdais growcrowcropcooplooploom somesamesanesandsaidskidskim slurslugslogslowslewblew shipshopshotsootsoftsofa fortfootbootblotblogflog sashlashlastlistlintlink hunghunkhonkhooklookloonloan cakebakebaleballbailnail racemacematemathmashmesh dourdoerdoesdotsdotedozedaze dripdropcropcooplooploonlion soulsourdourdoerdeerdeedreed gongtongtingtinttiltgilt anewknewknowsnowsnotsootfoot whipchipchincoincornhorn amidaridgridgringainrainrein denydenspenspunspuny lawnlawsladslademademode pavepanewanewantwent gramprampromfromfrog veerpeerpeekperkparkparecare tinttenttendfendfeedfled crewcrowcropcooplooploot mustmostmootsootslotslop tongtonetoteroteraterave spudspursourpourpoutportpork balmbaldbandhandhind fivefinesinesanesandsaidmaid carpcampdampdumpdumbnumb anewknewknowsnowslowslogslag citebitebitsbetsbeta prowpropplopslopslapsoap wanepanepanspawspawnfawn aridgridgringainmainmaid bushbustbestbeatbratbraypray hazeharepareparkperkpeekpeep beadbendtendtenttinttinytidy helpheldheadleadload rarecarecasecastcost blowblotbootboltboldbaldbalk neatpeatpeakpeckpuckmuck rashbashbaskbackjack rushruseruderidehidehike gentgenegonedonedove fallfailwailwaitwritgrit boonbootblotplotployplay coaxcoalcoolcooknooknoonneon reefreedfeedfeesfoesfogsfogy popeposepostpastfastfact bushbashbasebadebidetide warpharphareherehero rendtendtentteatthatthan parepartportpoutpourdourdoer ariaaridgridgringainpainpair damecamecasecastcostcoat writwaitwailpailpallpull slugslagstagstarstir tourtoutboutboltjoltjilt grewcrewcrowcropcoop weltwentwantrantrapt linklintliftriftriot clodclotslotsootsortsoresire laneloneloreforeform rendrentsentseatslatslotclot bashbassbansbunssunssung plusplumslumslimslit missmosslosslopslope meatmoatboatboutrout mailmalltalltaletiletide harmhardhandbandbondbony dotedoseroseriserisk corecornmornmoonnoonnoun oozedozedotedatedata polopoleporelorelurelurk willwiltliltlistlestless nosenodecodecorecurecurl armyarmsaimsdimsdimedicelice thawthatchatcoatcostmost babybabebaseeaseeast spitspotsootsortsoresole wailhailhairheirhear capecopecorelorelord singsangsandsaidsailsoil lunghunghanghandhardharm joinloinloonsoonsootsnotsnob yawndawndowngowngoongoof loselostlistlinthint fumefamefarecarecardcord loanleanbeanbeatbelt lanepanepareparkperkjerk hoaxcoaxcoalcoiltoil callcellfellfeltfeatflatflag sagasagssacssacktack stepseeppeeppeekperkparkpare tasktanksanksandsendmendmenu shopchopcoopcoosconsconegone pactpastmastmostmoatgoatgnat visevinesinesanesafe boilbailhailhairheir tubetubstugstagssagssage hunglunglongloneloseloss poetportporkperkpeekseek wraptraptraybraybrasboasboss curlcurecorecovedovedive freefretfeetfeatpeatpeak galagalemalemaltmastmustjust tangpangpantpastposthost harphareparepanesane hintlintlinelivewive mopemoremornmoonloon musefusefumefamename stirstarsoarboarboatbolt wornworeporeparepatepath spansparsearsealselltelltoll haltharthurthunthungbung corncordcoldholdholy hintpintpantwantwatt fleaflewflowflopslop tosstowslowslawslawnfawn doomdoordoerdeerdeedheed quizquitsuitslitslatslagstag goonmoonmootmostmastfast gushbushbustbestbeetbeer firefinesinesingsang rungruneruserosehosehost rulemulemulldullduel bodybodeboresoresortsoftsift perkporkportpoutgoutglut swatseatsentrentruntaunt brimgrimgridaridariaarea poreparepatedatedata loafleafleakpeakpearpeer wontfontfootsootslotslowstow ticklicklocklookloonsoon fleafledfeedfeelfellfullhull vestlestlostlootloongoongown thinshinspinspunspudsped irisirksarksarmsaimsdimsdime tillsillsilksinkkink skisskidsaidsandwandwantcant somedomedimedicenice vineviletiletaletalltail dripgripgringainpainpailnail holyholdheldheadhearnear polopoleposepostpestvest giltgildgoldboldbondbony lumplimplimemimemilemole latelanesanesangsong fogyfogslogslossmoss talltolltoldtoadroadroar foolfoodmoodmoldmolemule voltboltboatboarsoar germtermteemdeemdeed cragbragbratbeatbentwentwont yardcardcarecagesage givehivehirehereherdheadhear coilcoalcoatcostmostmust peonneonnoonnookhookhonk wivefivefirefarefarm plotslotslatseatpeatpear bothbathbashcashcast lutemutemitemiletiletill slamslimslidsledsuedcuedcurd comacometometimetile dinedinsbinsbitsbetsbeta mittmitemutemulerule talemalemaltmeltfelt riskrinkrindrendreadbead spayspasseassealsellsillhill darnwarnwaryvaryveryverb fangrangrantrenttent fillpillpollpoolwool busyburyfuryfurlfullfill ravepavepareporeportsort savepavepalepolepolo gearpearpeakpeckpucktuck mitemilemolemoltmoottoottook yourpourpoutpostpastpantpunt kingkindwindwandwardwarp hirehareharpwarpwasp chincoincoilfoilfoul dumbdumpdampdamedaredire boresoresortsootslotslogslug mootmostmistlistlisplimp flatfeatpeatpeakpeckpickwick fairhairheirhearsearseerseek toutboutboltbeltweltweld routtouttauttartwartwarm clanclayslayslabstabstub dungdunedonedoteroterate partparepatedatedata tooltoottouttoursour themteemteedseedspedapedapex gistwistwisewirehirehare fundfendsendsandsaidsailnail geldgoldholdholehalehave maulmallmaltmastpast hilltilltolltoilcoilcoinloin grayprayplayslayspayspanspun carpcartcastcostcoatchatchap twintwigswigswimslimslumplum soursoulsoilsailpailpain joincoincorncorecarecarpcamp peckpicklicklicelimetime goshgashcashcasecavesave centcantpantpaneparepyre manymansmapsmopsmoosmootroot roderoseruserushrashrasp hemphelpheldholdgoldgolf sourslurslugslogclog slimslidsaidsandwandwantpant lordloresoresortsootsnotsnow girlgillgildgoldtoldtoad curtcultcullcellsell evenevesewesawesaresarmsarmy cladgladgoadgoldgeldweld halthalehazehazylazy doomboomboonbornburnturn loamfoamformfarmfarerarerage veryverbherbheremeremoremode twinthinshinshipsnipsnap numbdumbdumpdampdamedazedoze oozedozedoledolldull linklintlentwentwelt clamslamseamsearwear rankrinklinklintlistgist latelutemutemusemusktusk foldmoldmoleroleroterate gridgritwritwaitwaftraft ladyladelateluteluresuresurf suitslitslidsaidmaidmail germtermteamteakleak centcantcartdartdarndawn cagecarecardbardbaldbold bitebitsbiasboasboarsoarstar loomlootfootfoodfoldfolk heelfeelfeetfeatflatflak soresortsoottoottool veerpeerpeekperkparklarklurk lazyhazyhazehareparepyre nearneatmeatmeetmeek warnwarsmarsmatsmathmoth hoophookhonkhunkhuskhush pleafleafledfeedteedteem polepalepatematemath waifwailwallwillwildmild paidpairhairheirheardeardeer tauttartmartmaltmeltmeetmeek hisshipshopshowshowlfowlfoal meekseekseenteenthenthinthis licelicklocklookrookroofgoof whimwhipshipshopshowsnowknow hushhuskhunkhunthinthind reekseekseesseasseat thudthusthisthinshinspinspit barebarnbornboonnoonnook tidytidetimetometomb feudfeedheedherdhardhark movedovedonedonsdoesdoer kilnkilttilttiletiretoretorn dupedudedudsbudsbedsbeesbeen swapswatseatmeatmeet gawkhawkharkbarkbalk vicenicenicksicksocksoaksoar mostmootsootslotslitslipblip burpburrpurrpurelure totetoreporeportpoetpoem lossloseloreforeformnorm wentwontfontfoothoothoof gulpgullcullcurlcurecube pickpeckpeekseekseer toadtoldholdholehalehazehazy suresiresinesinksilksulk corncorecarecasecashrash clubcluefluefleefledbled hopeholehaleharehard healheatbeatbratbraygray dolltolltoldfoldfondfend spudspedseedseerpeer seerseedspedapedapex tinytinstansmansmass rindwindwandwardwarpwasp talktackpackpeckpeekpeepkeep whenwhetwhatchatcoatcostpost treetheethenthinshinskinakin crabcragbragbratbeatneatnext bikelikelicelickkick yardbardbaldbalmcalm faterateriteriserisk gringainpainpawnpawspatspath talegalegavegivegibe spewspedseedsendmend jutecuteciteriteridetide loanloonlootbootblotblog cultcoltmoltmootmoorpoor neatbeatbratbragdrag lawnlawsladsladylacyracy findfinefilebilebale whetwhatchatcoatboatboasboss gripgritgaitwaitwartdartdirt fakefarecarecurecurb knotsnotslotslatslamclamclan grampramprayplayploy lobeloselostlestbestbeetbeen ruinrainrailbailballbalebade cozycopycopshopshipshiss sicksinksinesiresuresurf poolpollpolepalepane halthalepalepacepackpuck trektreefreefleefledsledslid tolltellbellbeltbestjest weepweedheedhoedhold romprampramsratsbatsbetsbeta gaspwaspwarpwarnworncorn rubyrubsrunspunspunyponypoky mopemolemoltmootbootblotblow rideruderunedunedunkjunk forkfordfondfendtend keptweptwestpestpast mashmastmostmootlootloom missmussmustrustrunt walkbalkbaldboldgoldgoad rifelifelimelamegame shodshedseedheedherdherbverb pierpiespinspinkminkmilk fairfailmailmallmaltmastmust lamblamelacelicemice lakelanelonegonegene fallpallpalepatelate towntowstonstensteastearwear numbdumbdumpdampdamedome weanmeanmoanmornmoremiremike bassbansbangsangsingking lumplamplamelacelacksacksock hailfailfoilfoolfoodfold fareforeloreloserose fallballbalebakerake fromfrogflogslogslugsnugsnub keelreelrealreamroamroomroot slopslotsootfootfoolfoil messmewsmowsbowsbowl roseriseriskdiskdisc comacomecoperoperiperice stirstarsearseatteattestjest onusopusoptsoutsbutsbitsbite bulkbunkbunsbutsoutsoptsopus wivewavecavecasecask gladgoadgoldgildwildwindwing logologslotspotspitspitycity oozedozedolerolerileriferift millgillgiltgiftrift canecasecashmashmushmuchouch tauttartcartcurtcurecube eavesavesanesandsendseedsled snubstubstabstarsearpear panewanewinewiserise tingtinstensteastearyear dutydulydullfullfellfeelpeel teambeambeadbendband ricelicelacelaneland capecopecoderoderude gnawgnatgoatmoatmostlostlist barebarkbanksanksink quitsuitslitslatseatfeat pushmushmusemulemilebile heedhoedhoodhootroot dentbentbeetbeenkeen fistfastcastcartcurtcurb dolepolepollpoolpoor foalfoolfoodhoodhold goshgushrushruserune discdiskriskrinkring hushmushmussmisskiss lushlashbashbaskbalkbalm foilfailtailtalltalk yawnpawnpawspalspalepile lovelivefivefilefillsill hikehireharehardcard visaviseriseruserushlush wisewivegivegavegaze blurslurslugslagflag burrburnbarnbarbgarb praypramprompropcropcoopcoup jutecutecurecorecord czarcharchapchopcoopcookcork wirewisevisevaseeaseelse spinspitspotsootbootboomzoom pactpartpertpeatfeatflatflaw rungruntrentrendreadrear jackhackhockhookhoop pumphumphempheaphealvealveil flapflatfeatmeatmeanmoanmorn tubatubssubssuesseesfeesfeel curdcordfordfortsortsoot rosyroseriseridebide flopflapflatfeatfeetfeelfuel calmcallpallpollpoolpoorpour jibegibegivegavegame codecoreforefirefirm golfgoofgoonmoonmoan yelpyellwellweltwestvestvast matemalemallmailmaingain muchmushmusemulemiletile stepstopshopshotsootsoftsofa pipepopeporeportpoetpoem towntowscowscooscoopchopchap rentwentwantwaitgait bratbeatbeadheadherdhere weandeandealdualdullgull punypuntpantpartparehare pooltooltolltalltalktack restbestbeltbellballbalm lacylackluckduckduskdust grimgringainlainlaidlaud wanewandlandlendleadleandean bikebilebillballhallhaul aridgridgringainpainpawn pangpantwantwaitwaif moldmoodmooszooszoom"
-- Every word that may be a step, in alphabetical order
local WORDS = "abasabbaabedabetableablyabriabutacedacesacheachyacidacmeacneacreactsacyladdsaditadzeaeonaeroaeryafaragaragedageeagesaghaagioagmaagogagonagueahemahoyaideaidsailsaimsairsairtairyajarakeeakinalaealaralasalbaalbsaleealesalgaalkyallyalmsaloealowalpsalsoaltoalumamahamboamenamidamieammoamokampsamylanalanasanewanilanisankhannaanoaanonantaanteantiantsanusapedapesapexappsapseaquaarakarbsarcharcsareaaresariaaridarilarksarmsarmyarseartsartyarumarvoarylasciashyasksaspsatomatopauksauntauraautoaveravidavosavowawayawedawesawlsawnsawryaxedaxesaxilaxisaxleaxonayahayesayinazanbaasbabababebabybachbackbadebaelbagsbahtbailbaitbakebaldbalebalkballbalmbancbandbanebangbanibankbansbantbapsbarbbardbarebarfbarkbarmbarnbarsbasebashbaskbassbastbatebathbatsbattbaudbawdbawlbaysbeadbeakbeambeanbearbeatbeaubeckbedsbeefbeenbeepbeerbeesbeetbegsbellbelsbeltbemabendbensbentbergberkbermbestbetabethbetsbevybeysbiasbibbbibsbicebidebidsbierbiffbikebilebilkbillbindbinebinsbiosbirdbirlbirrbisebiskbitebitsbittbizeblabblagblahblatblebbledblewblipblobblocblogblotblowblueblurboarboasboatbobsbockbodebodsbodybogsboilbolaboldbolebollboloboltbombbondbonebongbonkbonyboobbookboomboonboorboosbootbopsboraboreborgbornbortboshboskbossbothbotsbottbourboutbowlbowsboxyboysbozobradbraebragbranbrasbratbrawbraybredbreebreibrewbriebrigbrimbriobrisbritbrowbrutbubobubsbuckbudsbuffbugsbuhlbuhrbulbbulkbullbumfbumpbumsbundbungbunkbunsbuntbuoyburgburlburnburpburrbursburybushbuskbussbustbusybutsbuttbuysbuzzbyesbyrebytecabscadecadicadscaffcagecaincakecakycalfcalkcallcalmcalxcamecampcamscanecanscantcapecapocapscardcarecarkcarlcarpcarscartcasacasecashcaskcastcatecatscaulcavecavycawscayscecacedecediceilcellceltcentcerecerocesschadchamchapcharchatchawchefchewchezchicchinchipchischitchocchonchopchouchowchubchugchumciaocinecioncistcitecitycladclamclanclapclawclayclefclemclewclipclitclodclogclopclosclotcloyclubcluecoalcoatcoaxcobscocacockcococodacodecodscoedcoffcogscohocoifcoilcoincoircokecolacoldcolecolicolscoltcolycomacombcomeconeconkconnconsconycookcoolcoomcoopcooscootcopecopscopycordcorecorfcorkcormcorncoshcosscostcosycotecothcotscoupcovecowlcowscoxacozecozycrabcragcramcrapcrawcredcreecrewcribcropcrowcrudcruscruxcschcubecubscudscuedcuescuffcukecullculmcultcumscupscurbcurdcurecurlcurscurtcuskcuspcusscutecutscwmscyancymacymecystczardabsdacedadadadodadsdaffdaftdagsdahldahsdaisdaksdaledamedamndampdamsdangdankdaredargdarkdarndartdashdatadatedatodaubdawndawsdaysdazedeaddeafdealdeandeardebsdebtdeckdecodeeddeemdeepdeerdeftdefydeildeledelidelldemedemodemydenedensdentdenydervdeskdevadewsdewydhowdialdibsdicedickdidodieddiesdietdigsdikedilldimedimsdinedingdinkdinsdintdipsdiredirkdirtdiscdishdiskditsditzdivadivedobsdockdocsdododoerdoesdoffdogedogsdoitdoledolldolsdoltdomedonadonedongdonsdoomdoordopadopedoradorkdormdorpdorydosedoshdossdostdotedothdotsdourdovedowndoxydozedozydrabdragdramdratdrawdraydreedregdrewdripdropdrubdrugdrumdrysduaddualdubsduceduckductdudedudsduelduesduetduffdukedulldulydumadumbdumpdunedungdunkdunsduntduosdupeduroduskdustdutydyaddyeddyerdyesdyneeachearlearnearseaseeasteasyeatseaveebbsebonechoechtecruecuseddoeddyedgeedgyediteelseffseftsegadeggsegoseideekedekeselksellselmselseemfsemiremitemosemusendsenolenowenvyeonsepiceposerasergoergserneerrsersherstespyesseetasetchetnaeuroeveneverevesevilewerewesexamexecexesexitexonexpoeyaseyedeyereyeseyoteyraeyrefacefactfadefadofadsfafffailfainfairfakefallfamefanefangfansfardfarefarlfarmfarofartfashfastfatefatsfaunfauxfavefawnfaysfazefealfearfeatfeckfedsfeedfeelfeerfeesfeetfellfeltfemefendfensferefernfessfestfetafeudfiatfibsficofieffifefigsfilafilefillfilmfilofilsfindfinefinkfinofinsfirefirmfirnfirsfiscfishfistfitsfivefizzflabflagflakflamflanflapflatflawflaxflayfleafledfleeflewflexfleyflipflitflocfloeflogflopflowflubfluefluxfoalfoamfobsfoesfogsfogyfoilfoinfoldfolkfondfontfoodfoolfootfopsforbfordforeforkformfortfoulfourfowlfoxyfraefragfrapfratfrayfreefretfrigfritfroefrogfromfrowfrugfuelfugsfullfumefumyfundfunkfurlfursfuryfusefussfutzfuzzfykefyrdgabsgabygadsgaffgagagagsgaingaitgalagalegallgalsgambgamegampgamyganggapegapsgarbgarsgashgaspgategatsgaudgaurgavegawdgawkgawpgaysgazegeangeargeedgeekgeesgeldgelsgemsgenegensgentgenugermgestgetsgeumghatgheegibegiftgigsgildgillgiltgimpginkginsgirdgirlgirogirtgistgitegitsgivegladglamgleeglengleygliaglibglimglobglomglopglowglueglumglutgnatgnawgnusgoadgoalgoatgobogobsgobygodsgoergoesgoeygoldgolfgonegonggoodgoofgoongoopgoregorpgorygoshgothgoutgowkgowngoysgrabgradgramgrangraygreegrewgreygridgriggrimgringripgritgroggrotgrowgrubgrumguanguckguffguibgulagulfgullgulpgumsgunkgunsgurugushgustgutsguvsguysgybegymsgypsgyregyrogyvehaafhaarhackhadehaemhafthagshaikhailhairhajjhakehakuhalehalfhallhalmhalohalthamehamshandhanghankhardhareharkharlharmharpharthashhasphasthatehathhatshaulhavehawkhawshayshazehazyheadhealheaphearheatheckheedheelheftheirheldhellhelmhelphemehemphemshenshentherbherdhereherlhermhernherohershesthethhewshickhidehiedhieshighhikehilahillhilthimshindhinshinthipshirehisshitshivehiyahoarhoaxhobohobshockhodshoedhoerhoeshogshokeholdholeholmholpholsholtholyhomehonehonghonkhonshoodhoofhookhoophoothopehopshorahornhosehosthotshourhovehowlhowshoyshubshuedhueshuffhugehugshulahulkhullhumphumshunghunkhunthurlhurthushhuskhutshwanhylahymnhypehypoiambibexibisicedicesickyiconideaidemidesidleidlyidoliffyileailexiliailksillsimamimpiimpsinchinfoinksinkyinlyinnsintiintoionsiotairisirksironisleismsitchitemiwisixiajabsjackjadejagsjailjambjamsjanejapejarljarsjatojavajawsjaysjazzjeanjeepjeerjeezjefejehujelljerkjessjestjetsjibejibsjiffjigsjilljiltjinkjinnjinxjivajivejivyjobsjockjoeyjogsjohnjoinjokejoltjookjoshjossjotajotsjowljoysjubajubejudojugsjujujukejumpjunkjurajuryjustjutejutskadikaedkagukaifkailkainkakakakikalekalikamekamikanakaonkaphkartkavakayokcalkeaskeckkeefkeekkeelkeenkeepkegskelpkeltkenokenskentkepikeptkerbkerfkernkeroketokeyskhankhatkibekickkidskiefkierkillkilnkilokiltkinakindkinekingkinkkinokipskishkisskistkitekithkitskivakiwiknapknarkneeknewknitknobknopknotknowknurkoankobokobskoelkohlkolakolokookkophkorskotokriskudokudukunakyatkylelabslacelacklacyladeladsladylagslaiclaidlainlairlakelakhlakylamalamblamelamplamslandlanelanklapslardlarilarklaselashlasslastlatelathlatilatslaudlavalavelavslawnlawslayslazelazyleadleafleaklealleanleapleaslechleekleerleesleetleftlegslehrleislekslendlenolenslentlesslestletslevalevylewdleysliarlicelicklidolidsliedlieflienlieslieulifeliftlikeliloliltlilylimblimelimnlimolimplimylinelinklinnlinolintlinylionlipsliralirelisplistliteliveloadloafloamloanlobelobolobslocilocklocolodeloftlogelogologslogyloinlolllonelonglookloomloonlooplooslootlopelopslordlorelornloryloselosslostlotalotilotsloudlouplourloutlovelowsluaulubeluceluckludolueslufflugelugslulllululumplunelunglunklurelurklushlustluteluxelweilynxlyrelysemacemacsmademadsmagemagimagsmaidmailmaimmainmakemakomalemallmalmmaltmamamamsmanamanemansmanymapsmaramarcmaremarkmarlmarsmartmashmaskmassmastmatemathmatsmattmaulmaunmawsmaximayamayomazemazymeadmealmeanmeatmeedmeekmeetmegamegsmeldmeltmemememomemsmendmenemenumeowmeremesameshmessmetemethmewlmewsmhosmicamicemickmicsmidimienmiffmikemildmilemilfmilkmillmilomilsmiltmimemindmineminiminkmintminxmiremirkmirymisemisomissmistmitemittmizemkaymoanmoasmoatmobsmockmodemodsmoilmojomokemolamoldmolemollmolsmoltmolymomsmongmonkmonomoodmoonmoormoosmootmopemopsmoramoremornmortmoshmossmostmotemothmotsmouemovemowsmoxamuchmuckmuffmugsmulemullmumpmumsmuonmuremurkmusemushmuskmussmustmutemutsmuttmuzzmynamythnaannabsnaffnagsnaifnailnamenaosnapenapsnarcnardnarknarynavenavynaysneapnearneatnebsneckneedneonnerdnessnestnetsnevinewsnewtnextnibsnicenicknideniffnighninenipanipsnisinitsnobsnocknodenodinodsnoelnoesnogsnoilnolonomanonenooknoonnopenormnosenoshnosynotenounnousnovanowtnubsnudenukenullnumbnunsnutsoafsoaksoarsoastoathoatsobeyobisobitoboeoddsodeaodesodorodylofayoffsogeeogleogreohmsoiksoilsoilyoinkokasokayokraoleoolesolidolioollaomenomeromitonceonesonlyontoonusonyxoohsoopsoozeoozyopahopalopedopenopesoptsopusoralorbsorcaorcsordooresorgyorleortsoryxorzoosesoticottoouchoursoustoutsouzoovalovenoverovumowedowesowlsownsoxenoyeroyezpacepackpactpacypadspagepaidpailpainpairpalepallpalmpalppalspalypanepangpanspantpapapapspardpareparkparrparspartpasepashpasspastpatepathpatspavepawlpawnpawspayspeagpeakpealpeanpearpeaspeatpebapeckpecspeedpeekpeelpeenpeeppeerpeespegspekepelfpeltpengpenspentpeonpepsperiperkpermpertpervpesopestpetspewsphatphewphisphizpicapicepickpicspiedpierpiespietpigspikapikepilepilipillpilypimppinepingpinkpinspintpionpipepipspirnpishpisopisspitapithpitspityplanplaypleaplebplodplopplotplowployplugplumpluspockpocopodspoempoetpogopogypokepokypolepollpolopolspolypomepomppomspondponepongponsponypoodpoofpoohpoolpoonpooppoorpoospopepopsporeporkpornportposeposhpostposypotspoufpourpoutprampratpraupraypreppreyprigprimproaprodprofprompropprosprowpsiapsidpsispsstpubspucapucepuckpudspuffpugspukepulapulepulipullpulppulspumapumppungpunkpunspuntpunypupapupspurepurlpurrpushpussputsputtputzpwnspyaspyreqadiqophquadquagquaiquayquidquinquipquitquizquodracerackracyradsraffraftragarageragiragsraidrailrainrakerakiralerampramsrandrangrankrantraperapsraptrarerashrasprataraterathratsraveraysrazerazzreadrealreamreaprearreckreddrederedoredsreedreefreekreelrefsreftreinrelyremsrendrentrepprepsreshrestreteretsrevsrhearhosrialribsricerichrickrideridsrielriferiffriftrigsrilerillrimerimsrimyrindringrinkriotriperipsriseriskriteriveroadroamroanroarroberobsrockrocsroderodsroesroilrolerollromproodroofrookroomrootroperopyroserosyrotaroterotlrotsrouproutrouxroverowsruberubsrubyruckruddruderuedruesruffrugsruinrulerumprumsrunerungrunsruntruserushruskrustruthrutsryassacksacssafesagasagesagosagssaidsailsainsakesakisalesaltsamesandsanesangsanksanssapssardsarisashsasssatesatisavesawssaysscabscadscamscanscarscatscopscowscudscumscupscutsealseamsearseasseatsechsecssectseedseekseelseemseenseepseerseesselfsellsemisendsenesenssentseptsereserfsetasetssettsewnsewssextsexyshadshagshahshamshawshayshedshershesshewshimshinshipshivshmoshodshoeshooshopshotshowshulshunshutsibssicksicssidesiftsighsignsikasikesildsilksillsilosiltsimasimpsimssinesingsinhsinksinssipssiresirssitesitssitusizeskatskegskepskewskidskimskinskipskisskitskolskuaslabslagslamslapslatslawslaysledslewslidslimslipslitslobsloeslogslopslotslowslubslueslugslumslurslutsmewsmogsmugsmutsnagsnapsnipsnitsnobsnogsnotsnowsnubsnugsoaksoapsoarsobasobssocksodasodssofasoftsoilsokesolasoldsolesolosolssomasomesonesongsonssoonsootsopssorasorbsoresorisornsortsotssouksoulsoupsoursoussownsowsspaespamspansparspasspatspayspecspedspewspinspitspivspotspryspudspuespunspurstabstagstarstaystemstepstetstewstirstoastobstopstorstowstubstudstunsubssuchsucksuddsudssuedsuersuessuetsuitsulksumosumpsumssungsunksunnsunssupssurasurdsuresurfsussswabswagswamswanswapswatswayswigswimswizswotswumsycesyncsynetabstacetachtacktacotacttadstaeltagstahrtailtaintakataketalatalctaletalitalktalltametamptamstanatangtanhtanktanstapetapstaretarntarotarptarstarttasktasstatstaustauttawstaxataxiteaktealteamtearteasteattedsteedteemteenteestelltelstemptendtenstentterftermterntesttethtextthantharthatthawtheethemthenthewtheythinthisthouthruthudthugthustickticstidetidytiedtiertiestifftikitiletilltilttimetinetingtinstinttinytipstiretitititstizztoadtodytoeatoedtoestofftofttofutogatogstoiltoketolatoldtoletolltolutombtometomstonetongtonstonytooktooltoottopetopitopstoretoritorntorrtorstorttoshtosstotetotstourtouttowntowstoystradtramtraptraytreetreftrektrettreytrigtrimtriotriptrodtrottrowtroytruetrugtsartubatubetubstucktufatufftufttugstumstunatunetunsturdturfturntushtusktutstututwastweetwigtwintwittwostyketypetypotyretyrouglyulnaumpsundounisunituntoupasupdouponureaurgeuricurnsurususeduserusesuveavacsvagivailvainvairvalevampvanevangvansvapevaravarsvaryvasavasevastvatsvatuvealveepveerveilveinvelaveldvenavendventverbveryvestvetovetsvialvibevicevideviedvierviesviewvilevinavinevinoviolvirevisavisevitavivavivevoesvoidvolevoltvotevowswackwadewadiwadswaftwagewagswaifwailwainwaitwakewalewalkwallwamewandwanewantwardwarewarmwarnwarpwarswartwarywashwaspwastwattwavewavywawswaxywaysweakwealweanwearwebswedsweedweekweenweepweerweesweftweirwekaweldwellweltwendwenswentweptwerewertwestwetswhamwhapwhatwheewhenwhetwhewwheywhimwhinwhipwhirwhitwhizwhoawhomwhopwhupwhyswickwidewifewigswikiwildwilewillwiltwilywimpwindwinewingwinkwinowinswinywipewirewirywisewishwispwistwitewithwitswivewoadwoeswogswokewokswoldwolfwombwonkwontwoodwoofwoolwooswordworeworkwormwornwortwovewowswrapwrenwritwusswyndyaksyamsyangyankyapsyardyareyarnyawlyawnyawpyawsyeahyeanyearyeasyeggyeldyellyelpyensyepsyestyetiyewsyidsyipeyipsylemyobsyogayoghyogiyokeyolkyoniyoreyorkyouryousyowlyuanyuckyuksyuleyupsyurtywiszanyzapszarfzealzebuzedszeeszerozestzetazigszinczinezingzipszitizitszonezonkzoomzoonzoos"

local LENGTH = 4
local day
local solution = {} -- the day's shortest ladder, both ends included
local steps = {} -- the player's words, the first one included
local selected -- the place of the letter to change
local state -- "play", "won" or "lost"
local message
local calendar = false

local function is_word(word)
  local low, high = 0, #WORDS // LENGTH - 1
  while low <= high do
    local middle = (low + high) // 2
    local found = WORDS:sub(middle * LENGTH + 1, middle * LENGTH + LENGTH)
    if found == word then return true end
    if found < word then low = middle + 1 else high = middle - 1 end
  end
  return false
end

local function split(text)
  local words = {}
  for i = 1, #text - LENGTH + 1, LENGTH do words[#words + 1] = text:sub(i, i + LENGTH - 1) end
  return words
end

local ladder_count = 0
for _ in LADDERS:gmatch("%l+") do ladder_count = ladder_count + 1 end

local function solution_of(d)
  local wanted, n = (d - 1) % ladder_count + 1, 0
  for ladder in LADDERS:gmatch("%l+") do
    n = n + 1
    if n == wanted then return split(ladder) end
  end
end

local function open_day(d)
  day, selected, message, calendar = d, nil, nil, false
  solution = solution_of(d)
  local mark, text = daily.get(d)
  steps = split(text or "")
  if steps[1] ~= solution[1] then steps = { solution[1] } end
  state = mark == "w" and "won" or mark == "l" and "lost" or "play"
  lobly.redraw(true)
end

local function keep()
  daily.set(day, state == "won" and "w" or state == "lost" and "l" or "p", table.concat(steps))
end

local function press(letter)
  if state ~= "play" then return end
  if not selected then
    message = "First tap the letter to change"
    lobly.redraw()
    return
  end
  local current = steps[#steps]
  local word = current:sub(1, selected - 1) .. letter .. current:sub(selected + 1)
  if word == current then
    message = "Choose another letter"
  elseif not is_word(word) then
    message = word:upper() .. " is not in the word list"
  else
    steps[#steps + 1] = word
    selected, message = nil, nil
    if word == solution[#solution] then
      state = "won"
      lobly.beep(2000, 100)
      lobly.beep(2600, 180)
    end
    keep()
  end
  lobly.redraw(state ~= "play")
end

local function undo()
  if state ~= "play" or #steps < 2 then return end
  steps[#steps] = nil
  selected, message = nil, nil
  keep()
  lobly.redraw()
end

local function give_up()
  state, selected, message = "lost", nil, nil
  keep()
  lobly.redraw(true)
end

local function show_calendar()
  calendar = true
  daily.open_calendar(day)
  lobly.redraw(true)
end

-- `style` is "solid", "plain" or "edit"
local function draw_word(word, y, size, style)
  local w = lobly.size()
  local gap = 6
  local left = (w - LENGTH * (size + gap) + gap) // 2
  local scale = size >= 56 and 2 or 1
  local _, text_h = lobly.text_size("A", scale)
  for i = 1, LENGTH do
    local x = left + (i - 1) * (size + gap)
    local filled = style == "solid" or style == "edit" and i == selected
    if filled then lobly.rect(x, y, size, size, "black", 8) else lobly.frame(x, y, size, size, style == "edit" and 3 or 1, 8) end
    lobly.big(word:sub(i, i):upper(), x + size // 2, y + (size - text_h) // 2, scale, "center", filled and "white" or "black")
    if style == "edit" then
      daily.area(x - gap // 2, y, size + gap, size, function()
        selected, message = i, nil
        lobly.redraw()
      end)
    end
  end
end

local app = {}

function app.start()
  daily.load()
  open_day(daily.today())
end

local function draw_finished(top)
  local w, h = lobly.size()
  local shortest = #solution - 1
  local won = state == "won"
  local shown = won and steps or solution
  lobly.text(won and string.format("Done in %d steps", #steps - 1) or "The shortest way", w // 2, top + 66, "large", "center")
  if won then
    lobly.text(#steps == #solution and "That is the shortest way" or string.format("The shortest way has %d", shortest),
      w // 2, top + 98, "medium", "center")
  end
  -- As many as fit: the first ones, then the last word
  local y, size = top + 134, 42
  local room = (h - 110 - y) // (size + 6)
  local skipped = #shown > room
  for i = 1, math.min(#shown, room) do
    local last = i == room or i == #shown
    if skipped and i == room - 1 then
      lobly.text(string.format("%d more", #shown - room + 1), w // 2, y + 10, "medium", "center")
    else
      draw_word(last and shown[#shown] or shown[i], y, size, (i == 1 or last) and "solid" or "plain")
    end
    y = y + size + 6
  end
  daily.button("Play another day", 24, h - 88, w - 48, 64, show_calendar, true, "large")
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header("Word Ladder")
  daily.clear()
  if calendar then
    daily.draw_calendar(top + 16, day, open_day)
    return
  end

  lobly.text(daily.label(day), 24, top + 20, "large")
  daily.button("Calendar", w - 154, top + 8, 130, 44, show_calendar)
  if state ~= "play" then
    draw_finished(top)
    return
  end

  -- The first word, the last few steps, the word to change, and the goal
  local y = top + 62
  local size, row = 40, 46
  if #steps > 1 then
    draw_word(steps[1], y, size, "solid")
    y = y + row
    local from = math.max(2, #steps - 3)
    if from > 2 then from = from + 1 end
    if from > 3 or from == 3 and #steps > 5 then
      lobly.text(string.format("%d more", from - 2), w // 2, y + 8, "medium", "center")
      y = y + row
    end
    for i = from, #steps - 1 do
      draw_word(steps[i], y, size, "plain")
      y = y + row
    end
  end
  draw_word(steps[#steps], y + 4, 60, "edit")

  local goal_y = h - 198 - 84
  lobly.text("Goal", 24, goal_y + 8, "medium")
  draw_word(solution[#solution], goal_y, size, "solid")
  daily.button("Give up", w - 124, goal_y, 100, 40, give_up, false, "small")
  lobly.text(message or string.format("Steps: %d   Shortest way: %d", #steps - 1, #solution - 1), w // 2, goal_y + 50,
    message and "medium" or "small", "center")
  daily.keyboard(h - 198, press, nil, nil, { "Undo", undo })
end

function app.tap(x, y) daily.tap(x, y) end

return app
