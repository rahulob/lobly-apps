-- Word Ladder: get from one word to another by changing a letter at a time.
-- Lewis Carroll thought of the puzzle in 1877. tools/make_words.py writes the
-- lists, and tools/make_catalog.py copies in shared/words.lua.

--[[ shared/words.lua ]]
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
--[[ end ]]

-- The shortest way of each puzzle, as words joined together
local LADDERS = "maskmarkmartdartdaftdeftdefy rentrantpantpaneparepure boottoottooltoiltailhail fogyfogsbogsboasboarsoarspar wordwardwarsbarsbass buryburnbarnbarkbackjack doledoseloselostlestnest racerackrockrooklookloop textteatpeatpeakpeckdeck bratboatbootbookhookhock fadefaredaredarnearn textteatteakpeakpeckpick teakteatfeatflatflaw wakewokeworesoresortsootspot furlfullfillwillwild diredimedimshimshiss cladgladgoadgoldgeldheldherd rumprampcampcamecasevase zonebonebondbandbald robelobelorelordloadroad tinttiltsiltsaltsale westpestpastpactpackpuck onusonesowesawesawedacedacid sanksandsendrendreadreap pyreporeporkcorkcook cavecovecorecornmornmoongoon awryawayswayslayslabslobsnob teenteestoestossmossmussmuse liftlifelinelanelandsand harmhardherdheedreedreef glumslumslursourdourdoor heatbeatbentbendbond lullbullballbalebabe maimmainlainloinloanleanleap copecoresoresortsootsnot lopehopeholehalehazehazy covecoreporeporkperkpeakleak skitslitslotsootrootrook borebaredaredamedamp dampcampcarpcartcurthurt furlfullbullbulkbuckyuck pinkpinepilebilebalebalm spanspatspotsoottoottook mildmilevilevisevase reambeambeatboatboot anewknewknowsnowslowslewblew riperipsribsrubsruby yardcardcarpcamprampromp goofgoodgoadloadleadleakweak skipskidsaidsandsanepane suchmuchmushmustmuttputt sailsaidsandsanesine hootlootloonloinlainrain flipslipslidsaidsandhand flogslogslopslipslidsaidraid waitwartmartmaltmolt rainraidlaidlandlanelinelife kinklinklinelonelopehope suchmuchmushmashdashdish weptwentbentbeetbeerjeer tometimelimelicelicksick socksacktacktacttart facefactfastcastcostcoatcoal stopslopslapslatseatteattest gapegalepalepacepack damesamesanesangrang gazemazemaremoremornmoon lacemacemalemoleholeholy soaksocksicksinksine loafleafdeafdealdialdillbill snotsoottoottooltolltallgall massmaskmuskduskdunkdung cramgramgrimgringainrainrail deemdeerdoerdoursour jeerseersearseatsect fistwistwiltwillbill clotslotslitslidsaidlaidlard maremartpartpertpeat thatteatpeatpestpastpass honkhookhoodmoodmoon yuckpuckpeckpeakleak huntpuntpintpinepikebike yawnlawnlawsladsladelace messlesslestlistliltlily ladyladelametametime nicedicediredirtdarttart knitknotsnotsootlootlost dietdieddeedfeedfledflex lainlawnlawslasslastlist weremeremoremolehole bearbeatbestbustrustruserise foolfoodfordforefarecare boldsoldsolesomesame baitbailballbullbulb themthenteenseensewn sandsaidpaidpairhair wailtailtalltaletametome crowchowshowshotshut laidsaidslidslitslotslog roteraterarebarebarn loselostlestbestbeatbear quipquitsuitslitslotplotploy evereveseyesayesaresareaaria thusthisthinchincoincoilcool writwaitwantwanewinedinedune widewademademaremart lovecovecomecombtomb boottoottooltoiltailpail robelobeloreworewordward filmfirmformfoamroamroarboar gallgulldullduelduet campcamefamefarefire pinthinthilthalthalf beakbeatboatboottoottoolwool savesaletaletalltellyellyelp toadtoedteedseedspedspud darnbarnbornboonbootblot ruleruserustbustbestbeatbeak sellsillmillmileminemanemany sledslidsaidsailwail soupsoapslapslopslow cluefluefleeflewslewskew dozedonedonsdoestoesteesteem citemitemilemillmallmailsail headheedhoedhoodhook pareporecorecorkcookbook smogslogslugslumslimswim deckduckbuckbulkbull goalgoatgouttouttoottrot boilbowlbowslowslawsladslady tometorecorecurecurb swanswatseatsentsendfendfond mallwallwillwilyoily spewspedseedheedheadleadlean giltgildmildmindbind vainlainloinloonlootrootrout sparspursourpourpoutpoetpoem hurtcurtcurecoreporepope dourpourpoutportpartwart gawkhawkhackhockhookhood minemiresiresuresurfturf reaprearsearseerjeer rantraftriftgiftgiltgill teamteemteedseedsped loneloreporeporkperk hungsungsangsandsaidskidskin snubsnobsnotsootlootlostlast slayslatseatsentsendfendfind merehereherdheedfeedfled junkpunkpuckpeckpeakpeal saidslidslitslotblot rainrailtailtalltillgillgild archarcsarmsaimsrimsramsramp fastpastpartparklark awryairywirywilywiltwist spatseatsentsendsand grabgrayprayplayclay thisthinthenteenbeenbean howlfowlfoolfootsootshotshod fordforeporepolepale warywardhardherdhero bassbossboasboarsoarsoapslap typetapecapecanesanesandsaid rockrookrootroutgout crowcrewchewwhewwhet rustdustduetdietdiedviedview scanscarsearsealsellsillpill lilthilthalthartwartward baudbandsandsaidskidskit fadefaredaredartdirtdiet meetmeltmaltmalemaze lobeloselostlistlisp hurlhullmullmillmilemine glumslumslimswimswig lieulieslipslapsgapsgapegate torntoretonetongtanghang rantrentrendreadrealdealdial mendfendfondfordformnorm beerbeetbentdentdeftdefy hookhonkhunkdunkdunedude raterareharehereherdheed lasspasspalspallfallfail deskduskdustmustmist licklacklacepacepage smugslugslagslatseatsentwent hurlhullhillwillwiltwist dealhealheaphemphumplumplamp wearnearneatnestlestlost stemstepstopshopshipwhipwhiz swigtwigtwinthinthenwhenwren dulydulldualdealdeanleanloan honehonkhookbookboor charchatcoatcoalfoalfoulfour zonedonedoledolldullduly stopstepseepseekpeekpeckneck gangsangsanesakecake jeerweerweedweldwild huskmuskmustmostcostcoatcoax shamseamseatmeatmoat holyholehalehallgall factfacefarecarecurecube tripgripgritgaitwaitwartmart firmfarmfarerareracerack combcomecoreforeformfoam whenthenthinthisthusthud clefchefchewchowchopcoopcook warywartdartdaftdeft combcomehomeholehale earnbarnbarkbanksank boomboosbogsfogsfogy gapegalehalehalthilt giftriftraftrantranktank jadebadebareboretore cramclamslamslimslitsuitquit amenomenovenoverever mathlathlashlastlestleft messmossmoosmoorpoor cystcostmostmootmood bytebitebitsbetsbeesseesseek lorecorecurecurthurthunt beanleanloanloinlainvain willbillbilebidebodebody stunspunspanspatseatteattext minemindbindbandbaud herdhardhandhangrangring parkpartwartwarywiry zanymanymanemalesale testlestlistlisplimplimb wavywarywartwantwentbent ragesagesanesandsendseedsped hurthuntruntrentrendread lasspasspalspallpillbill bustbestbeltbellbill pumphumphumshimsaimsairsairy rompramplamplameladejade testtenttinttingsingsung sagepagepanepantpuntputt wokewokswooswoolfoolfowl prowbrowblowblotboot akinskinskidsaidsand wagewagsbagsbegsbeesseesseen boutboatmoatmeatmeal tamecamecasecashdashdishdisc dozedoledolldillwillwilt hazehalebalebalkbulkbuck necknicksicksilksiltgilt baldboldboltjoltjiltlilt pureporeportpoutpourfour lainlawnlawsladslidsbidsbide gapegalemalemolemoltmoat goodgoadroadroarsoarsoak leerweerweeswoesnoesnodsnode sortportpostpestrest talctalltailtoilfoilfowl mikeminelinelanelandlaidlain lionloonmoonmoodmoldbold acidacedapedspedseedweedweld featmeatmoatmoltmolehole spayspasseaspeaspetsputsputt dualdullfullfillfilm freefretfeetfeatfearhearheir skipskidsaidsandsanesaletale widewisewistwestwept gnatgoatmoatmeatneatnext roperolerolltolltellcell wereherehareharkhacklack lakelikelineminemind lacemacemalemaltmoltmoat rulemulemalemadefade bellballmallmailmaid slayslatseatheatheadherd solosilosiltliltlift yellbellbeltbestbustrustrush whewchewcrewbrewbred cystcostcoltcoldsold hourpourpoutpostpasteasteasy beetbeltbellballbailmailmain beatbestbustbushgushgosh tootlootlostlastlashbash hoaxcoaxcoatcoltcultcurthurt muchmushrushruserude mailmaidsaidsandsendsentsect hilthinthunthunkbunk thudthusthisthinshinskinskid earnbarnbarkbackbuckmuck palepallballbellbeltbeetbeef clubclueglueglutgoutbout jadefadefareforesoresortsoft maskmastmostmootbootbout lathlashmashmushmuss awryawayswayswatseatheathear rakesakesanesanksunk dearsearseatslatslit roleruleruneruntrentgent burnbarnbarefarefaze charchapclapslapsnap ruderoderodsrowsbowsbowlyowl homeholeholdhoodwood wakecakecarecuresure lionloonloincoincoiltoil fastmastmustmuskhusk zanymanymanemadefade gaterateroterolerollloll quizquitsuitslitslotslopplop waxywavywavepavepacepack downdawndarndaredategate clamslamslatslotsootrootriot hoofhootbootboatbeatbeak raptrapscapscopscopycozy roomrootriotriftriferile cropcoopcooklooklocklicktick slumslimslidsaidsailpailpall weekweedweldwellwill airywirywilywillgill tidetiletalegalegaze kilttilttiletideside jerkperkparkparemaremiremile loneloreforeformfoam vendlendlensletsvetsveto moltmootmoordoordoerdeer jellfellfeelkeelkeen shutshotsootsoonnoon danksanksandsaidskidskipsnip goutpoutportpartwartwaft markmarttarttauttouttourdour linelonelorecorecorn vialdialdilltilltilttintlint walkbalkbaldboldfoldford sakesanesandsaidslidslit warmwartwaitwailsail chewchowchopcoopcooknooknoon wildwindwinklinklicklack swayswapsoapsoaksocksack bombtombtometotenote leapheapheatfeatfelt laudlaidlainrainruin riperipsrimsaimsarmsaresarea gladgoadgoatmoatmostmistmitt sanecaneconeconscooscoopchop fairfailsailsaidsandsangsong blipslipslopslotsoothoothost veryvarywarywardwandband baudbandsandsendseedseem cystcastcantcentlentlendlead gleeglueglutgoutpoutportpert dotedotsdoesdoerdourpour flawflewfledfeeddeeddieddiet waftwaitwailfailfoilfowlhowl ductduetduesruesrumsrump pollpolepokepikedike easyeastmastmaltsalt scanscarsearsealsellbell fishwishwisewinefine vanepanepantpartpert flogflagflatfeatbeatbear baitbailsailsaidskidskit silosillsellsealsearbear amenomenovenevenever citesitesitssetsseassearfear roserolerolltolltelljell drewbrewblewslewstewstemitem leadheadheatpeatpestpostposy woveworewornbornbarn bredbledsledseedseensewnsown roamroomrootriotriftriferite moatmoltmolerolerileripe ruinrainlainloinloanlean dilldolldoledonetone kneeknewknowknotsnotsootloot fussmussmosstosstonstong singsinesiresoresortfort gustbustbestbeatseatswatswab worelorelordlardlaid pompromprampramsrapsraptraft burrpurrpurelurelute shutshotshodshedseedneed ponypunypunkpuckmuck lieulieslipslapslasslastcast curlcurdcuedruedreedreek limblimelivelovecove seenbeenbeetbestvestvast chugthugthusthisthinthen fontwontwentlentleft ouchmuchmushmustrustrestpest woodmoodmootmostmist flipflapflawflewslew leerdeerdoerdoorboorbookhook ropemopemopsmoosmootsootsnot wolfwoofwoosboosboasbrasbran oathmathmatemitesitesize brimgrimgramcramclamclaw clawclamslamseamream lakecakecokecomecomb rackrocksocksoaksoarstarstag sunksunssonstonstowstown doerdoordoomroomrootriot chewchowchopcoophoophookhock wispwistwestpestpeatpealveal slumslamseamreamreadrendvend fordcordcurdcurlcullnull zanymanymanemalesalesolesold ramplamplimplimelive hunthunkhonkhookhoopcoopcrop telltolltooltootrootroof soaksockrockrackracerare livefivefilefillfellyellyelp ropehopeholehalehallhaul paidsaidslidslitslotsnotsnow pastpantpintmintmindkind moreporeportpoutgout spurspudspedapedaxedaxesaxis mikemitebitebitsbetsbeesbeef palmpallpollpoolcoolcoop sinefinefilefillfellfelt triotripgripgringainrainraid parkparepatepathmathmyth loinlainlawndawndarndart flitflatfeatfeetfeel hardbardbarnbornboonboom stewstemseemseamseatsentvent gibegivegavepaveparepark peeppeekperkparkparerare lintlinelonelosepose packpeckpeakpealrealread chicchincoinloinloanload haulhallwallwellweltwentlent slipslidsledseedseemdeem homedomedamedaredart winksinksankbankbark golfgoldboldbaldbalkbask wartwardwordfordfond grubgrabgraybraybrat looplooklocklickwick vainlainlaidlandlendfendfeud glutgouttouttauttacttack richricedicedinedonetone bendsendseedspedspewskew plumslumslimslidsaidpaidpail theythenthinshinshunstunstud pertportpoutpourtour mastcastcasecanecone sectseatbeatboatbouttout clayclamslamslumplum taketametometombbomb airywirywirewinewanecane vialdialdillmillmilemitemete seeppeeppeekpeckpackback cashcasecanemaneminemind gonebonebondbendrendreadreap staystarseartearteamteem toresoresortsootslotslatslab eveneveseyesdyesdoesdonsdone riperideruderunetunetuna damegamegalegallgillgild searseatspatspotsootsoft primpromprowcrowchow mostmootsootslotslatslay yanktanktaskmaskmusk looklocklackpackpacepate dropcropchopshopshow poutportporetoretometime wearpearpeatpertportfortfont gillgiltgistgustgushgash lilywilywirywiremiremare filmfilerilerulerusefuse chicchincoincoilfoilfowl tangtingtinstieslieslieu kilnkiltliltliftleft suitslitslatseatsealsellbell hatefatefareforefortfoot yoursoursoarroarroam bytebitemitemutemusemusk knitknotsnotslotslog sinksinedinedonedote saidsandsanesamesomehome tunatunetonetometame sentlentlestlastlashdash soiltoiltolldolldoledonedune meanmeatmeltweltwiltwily wildweldweedteedteemteam comeconeconsionsinnsinksinky bangbandbendbeadreadream themteemteedtoedtoldtollpoll maredaredartdaftdeftdefy haveeaveeaseeastfast cartpartpertperkpeakteak bragbratboatboltvolt realreamseamslamslap luckbuckbunkbunsbumsbump samesanesandsaidraidrainruin bailballbaldboldgold lamplametametaletalltail hindhinthunthurtcurt beerbeesbegsbogslogslogo menumendsendsentseatswatswam lasspasspalspallwall slowslopslipslidsaidsandsang bushmushmussmossmoosmoor raidrailwailwallwillwily moodmoonloonloinlainpain lintlinelivehivehave tongtingwingwinewise molemalemallmailmaidraid mindminemanematemath millmilemiresireside micemitebitebitsbetsbeesbeef lakebakebareborebornboon readrendfendfindfine hoseholepolepollpall loneloreporeparepart bawlbowlbowsboosboonnoon hateharehardherdheedseedseen vetovetspetspatsparsparklark dueldullfullfallfailfair tornbornbarnbarebabe fluxflexfledfeedfeel pactpacepalebalebaldbold sectsentcentcantcanecake fakefareparepartpertpest lastmastmaltsaltsale pitypitspotsrotsroterobe herdherewerewirewisewishdish clogclodcladgladgoadloadloaf soilcoilcoincorncorecarecase cutecutscatscanstanstang kisskidslidsladsladelace mendlendleadloadgoadglad areaaresayesdyesduesdueldual gushgustgistwistwisp goshgushhushhuskhunkjunk lullmullmallmaltmartwartwant sanksandsaidsailtail sacktacktalktalehalehalf mopemolemoltmeltmeat barnbardbandbanghang anewknewknowsnowsnotsootfoot cagecapecapscupscuesduesduel pramgramgrimgringainlainlaid bluefluefleeflewslewskew laidlardlarkparkperk heatseatslatslamslumglum snipsnapswapswabstabstub matemaremereherehero sealmealmeanmoanmornmoremope barkparkperkpeekseekseen pickpacktacktalktalc fistgistgustbustbusyburyburn deerdeedfeedfledbledbredbrew dutydulydullhullhallhale socksackpackpactpastlast calmbalmbaldboldbond wardwarswagshagshugshuge dartwartwarmwormnorm ridesidesiresurecurecurl firediredikedukedude knotsnotsootmootmoodwood fordfondfendfeedseedseemstem snagslagslamclamcramcrabcrib cakebakebareborebornboonnoon rumplumplimplimelinevine snotsootsortportpartdartdark swapswatseatsentrentrantrapt studspudspedsuedcuedcurdcord lushhushhuskhunkhonkhock termteemteestoesnoesnodsnode gildgiltgistlistlest fretfeetfeesfedsfadsladslade pompromprampramsratsrate tunetonehonehonkhookhood evereveseyesdyesduesdueldull spatspitsuitquitquip gaitwaitwantwentlent lordlardcardcarpcampdampdump vetovetsjetsjutsjutecute bunkbunsbutsbetsbetazeta yardbardbarsbassmassmoss malemolemoltcoltcoatchatchap movemolemulemusemushmuch lesslestlostloottoottrottrod gangtangtanktaskmask milemilldilldulldual harkharpcarpcampramp gnatgoatmoatmootsootspot maimmailwailwaitwantpantpunt pairhairheirhearsearstarstag patepacepackhackhawk slurslumslimslidsledbled wispwistwestbestbeet parkperkpeakleaklean crabcramclamslamslum skisskidsaidsandwandwind polepalepacepackrack swimswamseambeambeatbeltwelt mullmulemalematemathlath nooklooklootsootspotspatspay dunedineminemanematemath loselorecorecorncoinchin fuseruserisevisevice sagasagesamedamedampdumpdumb gentbentbendbandbard yellfellfeelfeedfendfund stepseepseedsendtend spryspaysparsoarsoursoup casecastcosthosthoot lanelandlendleadleakweak shinshipslipslopplopprop tacktalktalltellyellyelpkelp coatmoatmoanloanloinlain posypostpestpeatseatswatswab coreconecanelaneland pilepinewinewindwand weakteakteatthatchatchapchop ropepopeposepostpestpelt goatboatbootblotblowplow bredbrewbrowblowbloc spitspatseatsentsendbendbind tootlootloonloinlainpainpawn weerweedheedherdherozero spursparsearbearbeadbendbond duderuderuserustrestnestnewt kilosilosolosoleholehove darkdanksanksandsend cullcultcoltboltboatbrat blipflipflitflatfeat muttmustmostmoatgoatgnatgnaw peelpealrealreamroamroom baudbandbendbentsentseatswat yowlfowlfoolfoodfondfendsend fretfeetmeetmeltmoltmolemule salesolesoldholdhood talctalltellwellweldweeddeed costlostlootlooklocklack swayslayplayployplodprod clotslotslatseatheat withwitswetsweesweekpeek conecorecaredaredarndawn hilthinthindrindrendreed buoybusybustbestbentvent peatbeatbratbragcrag gazerazeracerackrockrooknook rookrockrackraceratehate chowshowshodshedseedteedtend patepanelanelandlendvend mallmaltmoltmoothoot teattestlestlostloselobe nextnestpestpastpact wipewisewistmistmostmoatgoat busybustbestbeatbeanmean rendlendlensletsvetsveto opusoptsoutscutscotscopscope grubgrabgraybraybratbeatbest blueblurslurspursparsear hawkharkharehatefate hosehovewovewavewavywaryvary dartpartportpoutgoutglutglue vainpainpawnpawspatspath oilywilywilldilldialvial bredbledsledslidslipship beenbeetbeltbellbull spanspatseatbeatbean leftliftlilttilttilldill dovewovewivewinewindhind slatseatmeatmeetmeekleek capegapegalepalepalm hallhalemalemanemanyzany ticknicknicevicevisevisa peelpeekpeckpuckmuckmuch whatthatteattenttintmintmink coilcoincorncoresoresire laudbaudbaldballhall huntruntrentrendreedneed joinloinloanmoanmean feudfendfindfinefivegive cultcurtcartcarecaketake weakpeakpeckpackpaceface flakflawflewfledfeedneed yarnwarnwartwantrantrunt pacepackpeckpeakpearfear whizwhipshipslipslapslabblab drawdrewcrewchewwhewwhet castcostmostmootmoonnoonnoun failpailpallpalepace wavywavewanewinewinkmink fussfuseruserisevisevile seamseassetssitssitesiredire dikebikebakebasebashdash hazemazemalemaltmeltmeat onusopusoptsoutshutshugshuge neonnoonmoonmornmoremaremark deanmeanmoanmornmoreporepure riferiftriotrootbootboordoor bodybonybondbindmind harkharehavegavegive soapsnapsnipshipshinthinthen snobsnotsootlootlostpost dankrankrantrenttentteat bustbestbeetbeenkeen cutecurecorecorncoin burpburnbarnyarnyawn poresoresiresiterite polepolltolltalltail rageraterotetotetone plodclodclogslogslugplugplus haleholehosehostcost rustruntrantwantwaitwail slimslipslopshopshoo gildgillgallpallpailpaid bumphumphempheapreap goadgoatboatbeatseat pallpollpolepokeyoke tongtangtanstarswarswary runerulemulemullhull citypitypitspiesdiesduesduet rushbushbustbestbeetbeef beerbeetbeltbelltell earnearsmarsmassmastmist roarboarboasbiasbitswitswith beetbeesbetsbatsbarsearsearl donehonehonkhookrookroof soonsootbootboatbeatbent divewivewisewistfist beanbeenseenseepstepstop linelintlistlostlootsootshot skidsaidsandbandbankbask rifewifewivewavewavywaxy takefakefareforefordfood pealsealsellbellbull plodplotblotbootbouttout looplootsootspotspatspaystay tilttinttentsentseat scabscarsoarsoaksocksackpack carpcarecorecoderode mitesitesitssetsseesteesteen bumpbumsbutsbitsbiterite tombtomehomehovehive razeravewavewavywaxy hallhaleholehopecopecopy docklocklookloongoongown maimmaidsaidsandsankyank locklacklarklardwardwary hatehareharmwarmworm mockmonkminkminthint feetfeedseedshedshodshowchow joltjilttilttinttingtangrang passbassbossbowsbowlboil softsiftsiltsilksickkick telltilltiletirehire dimedimsdiesdieddeeddeepweep slotslopstopstepseepdeep lolltolltalltalktank hoothookhonkhunkhusk roofrookrockdockduckdusk slamslatslotsoothoothoofwoof veilvealdealdearyear sagesaletaletalltoll blurslurslumslamslapclap trektreetheethenthinshin zealmealmeanmoanmornmoremode workporkperkpeakpearsearstar noderoderolepolepoll lairlaidlardlordloremore rileroleholeholdhoodhook acidacedapedspedseedseerveer baldboldboltboatbratbragcrag helmhelphemphumpdumpdumb roarboarboasbossbassbashsash pumprumprumsrunsrungringking movemolemulemullcull clueglueglutgoutgoatcoat plugslugslogslotsootmootmolt linewinewanewantwart deftdaftdartdarkbarkback lumppumppulppullpallpailsail spinspitspotsoottoottrot dealdualduelduetdiet wirewinelinelintlent mushmustmostmoatboatbratbrag termteamseamswamswimskimskis treefreefleeflewflowslow jerkperkporkporepopepipewipe hallpallpollpoolpoordoor macemalemulemulldull pertportsortsootslotclotclog cagecarecorecorncoin coolcoopchopchipshipskip miteminedinedunedunk tarttacttackticknicknice sashmashmassmossmoosmoor shooshotsootsoftsiftsiltsill headleadlendlandwand slagslogslotsoottoottouttaut testpestpostpoutpoursoursoul gridgritgaitwaitwaftdaftdeft plowflowflawflatfeatpeatpest duskdustbustbestbeetbeenteen neonnoonnookrookrock oathmathmatemalemilevile turfturntorntoremore safesanesinelinelife mashmushmuchmuckmocksock hockhookhootmootmoatmoan quitsuitslitslipclipclap skimskidsaidlaidlardlord truetreefreefleefleaplea micemirediredaredarndawn tinttentteatfeatfeetfretfree plodplotslotshotshutshunstun spryspayspasseassealsellyell knobsnobslobblobblowblewbrew bakebareborelorelordloadroad gringainlainloinloonloomboom loftlostloselovecove bustbestbeatseatswat loselonelinelinkmink blowblotbootlootlost boltboatbeatheatheal suitslitslotblotbootboor traptraybraybratboatboltvolt neonnoonloonloopcoopcrop pleafleafledfeedfendfondfold soapsoarsearhearheaphemp pangsangsandsaidsailsoilfoil suchmuchmushmustjust mythmathmatsmassmiss buoybusybustbestwestwist duskmuskmussmossmoosmood tangtanksanksinksilkmilk hidewidewisewishwashmash hivedivedinedunedungbung toreporeparepatepathlath wirywarywartwantpant rainlainloinloonloot pondbondbendbeadbearyear coaxcoalcoolwoolwood pealpeaspenspinspineline heatseatseassewssowssown duetdueldulldolltolltoil camecaveraveracerack raptrantrentrendreedreekweek pomppumppulppullhullhurl copehopeholehalehalf fourfoulfoilfailfallfullcull deepweepweeswoeswokswokewove sownsowssawspawspatspategate yearbearbeatbestbustbusy burrburnbornborebonedone tasktuskhuskhulkhullhurl cystcostpostposepoke prowplowslowslobslabstab hilthaltharthardcard darefareforefortfoothoothoof sentsendseedshedshod wilywillwallwailmailmain wattwantwanelanelame tacotacksacksocksoak baitbailballbullhullhulk slursoursoarsearsealdeal pulppullpalltalltalktank swamswatseatbeatbeltboltjolt justjesttestteatthat sanksanecanecarecurecurt foodwoodwordworewere burrburnbornborecorecove drewbrewblewflewflow weptwestlestlistlisplimplamp huskhunkhonkhonebone dirtdiretiretidetidy lairlainloinloonloot newtneatteatteamteemthem deepdeedfeedfledflee buoyburyburpbumphumphemphelp peekpeckpuckbuckbulk vealpealpeatpestlestlist surfsurelurelurklucklack rampramsrapsraptrantrentsent vasevanevinedinedike buryburnbornboonbootblotblog primprompropcropchopshopshoo oustmustmosthosthosehove barnborncorncorkcook fondfendsendsentseatswatsway mushmussmugshugshuge bytebitebitspitspetspeaspear bangsangsandsaidslidslipclip timetirefireforeformnorm smugslugslogslotsootmootmood slimslitslotsootsoonmoon pairpaidsaidslidslimswimswam mazemalepalepolepope galagallgullfullfurlfury workworncorncoincoilsoil pantpastpostpoutgoutglut meatmoatmostmossmisshiss fullbullballbalebabe skinskidsaidsandsanemanemaze napegapegatematemutemutt darnbarnbornboongoongoof daredarkdankdunkpunk markharkharehalehalo tacttackpackpeckpeakleaklean boltboldgoldgoadgladclad coltmoltmolemalemane slabslobsnobknobknowknewknee fundfondfoldholdhole routboutboltboldbondbindbird loreborebarebalehale gonelonelorelordloadroad divehivehavehalehallcall roleruleruneruntrentvent peekperkporkcorkcorecone featfeetfeelfuelfurlfury halohalehavehivelive hosehosthootsootslotslatslay livelinelanecanecant cagepagepalepallballbawl feelfeetfeatteatthatchat hillhallhalehatelate rearpearpeatpertportpoet kilosilosilksicksockrock navywavywavewivewisewishdish clefchefchewchowshowshoo dashbashbaskbalkbulkbulb winklinklintliftsift peerpearpeatseatspatspot coilfoilfoolfoodgood swigswimswumslumslursouryour fondfontfootsootsnotknot sizesirewirewirywilyoilyonly reelfeelfellfallballbalebabe sealseamslamclamclaw yowlhowlhowshewssewsseesseer tucktuskhuskhushhashwash roteroserisewisewistwest slowslotsootlootlostlosslass sentsendseedspedspew sicksocksoaksoarscarscab lucklicklinklintlent darkdaredazedozedosenose rilepilepinepinkpunkhunk mulemilevilevisevisa bashbasebalehaleholehold hirewirewisewishwashlash torecorecorkcookcoopcropdrop lilthilthalthartwartward swamswanspanspunshun booktooktooltolltallhallhaul honehonkhockmockmuck fawndawndarndarkdankdunkdune barbbarsbatsbathboth wipewiresiresuresurfturf blotbootmootmostmasteast driptriptraptraypray waftwantwentbentbeatbeam wraptraptriptrimgrim heelheedhoedhoodmoodmoon molemoltmootmoonloon lollpollpolepalepace stubstabslabslatseatpeat cramclamslamseamseassewssewn lamblampcampcarpwarp lashcashcaskcalkcallcell buckbulksulksilksiltsalt softsortsoretoretome gridgritwritwaitwantwentvent yowlhowlhowshopshopehovewove furlfuelfeelfeedfeud docksocksoaksoapslapclapclaw bragbrasbiasbinssinssinkmink pareporepolepolltolltool tactpactpastpestpeatpealmeal dockduckductduetduelfuelfurl tunetonehoneholehalehallhail martwartwantwentgent daftdartdaredamefamefumefuse luckbuckbulkbullfull licelimelimplumprumpromp shotshopstopstepstem braybratboatboutpout lostloselovelivegive slabslamseamsealsellsillpill daredarkdanksanksink posypostpestpeatpealveal backtacktacttauttouttour visevilepilepillpollpoolpoor toadloadlordlardyardyarn pintpinksinksilksilosolo leadlendfendfindfinefive blewbledfledfeedfeelfuel sorelorelurelurkluck wagewanelanelandlendlead lollrollrolerilerifelife dikedukedunedunkbunk fuelfullfillwillwiltwistwish skitskidsaidsandsankrank lamefamefareforefordfood varywarywirywirewineninenone helmheldweldwildwiltwistwish joltjiltgiltgillgull oathmathmashcashcase itemstemstepstopslopslipblip whatchatchapchopcoopcoup fumefamesamesanesandsend cellbellballbaldbard farmformfoamroamroomroof mazemaremoreforeforkfolk toiltollpollpullpulppumpdump foalfoamformfordlordlard licelinelintlentwent easeeastpastpostpouttouttour plotblotbootboutpout bungsungsunssuesshesshedshod theethemteemteamreamroam reamreadrendrentruntpuntputt armyarmsaimsrimsrumsrump whomwhimwhipchipclip hardlardlordloadgoad thisthinthenteenteemdeem skidsaidlaidlandlanelamelime thatteattestwestwistwisewive dragbragbrasboasbowssowssown keptweptwentwantwand ringsingsangsandsaid baredaredamedampdump nonelonelorelordloadroadroar kilosilosilksickticktucktusk moremiremilemillgillgirl fleafledfeedfeetfelt musemustmostmootsootslotslog wanewantwenttentteatthatthan dumphumphempheapheatseatspat hemphelpheldheeddeeddeem spunspanspatseatteattent boarboasbossbasspass matemathmashmushpush meshmushmusemulemale meltbeltbestbustoust firefilefillfellcell massmastpastpestrest spursourfourfoulfowlbowl shipchipchapchatcoatboat grabgrayprayplayployplot foodfondpondponyposyrosy poutpourfourfoulfoilfail doerdoesdonsdenslenslend lurklureloretoretone mittmintmindbindband rashrushrustdustduet wistmistmostmoothoothood deckdocklocklookloom tosslossloselovewove taskmaskmashwashwishwith mothmathmatsmadsdadsdais teattentrentrendrind peonneonnoonnookrook beatbeakpeakpeckpuck flexflewflowblowblotbootmoot heldherdhardharkmark oveneveneveseyesdyesduesduel maimmaingaingringrimgramcram maidlaidlaudloudloadgoadgoat fangsangsanksacksockmock citycitemitemilevile lieuliestiestinstinttilt dotedovewovewivewipe walkcalkcallcullcult halohallwallwellweldweedweek stemseemseamswamswayaway gashbashbasebalegale humppumppulppullpollpolo sanelaneloneloseloss mikemirefirefirmformfoam blobblotbootboltjoltjilttilt aridgridgrimprimpromprowplow licklocklookloonloinlainmain heldheadhealvealveilveinrein bragbratboatboarsoar boorbootsootshotshopship chopcoopcooscodsnodsnode stewslewsledslidsaidsailnail fakefazedazedozeooze vialdialdilldollpoll foamformfarmwarmwarpwaspwash ponypunypunkpuckyuck bikebilebalehalehalf bestlestlistlisplimplimb bodebadebaleballwall dirtdiremiremilemill archarcsarksirksiris cashmashmushmusefuse combcomecamegamegave acidacedapedspedseeddeed foulfoilfailfallfullnull pilerileriseruserust thudthusthisthinthanthaw cashcastcartdartdaft veryvarywarywarpwaspgasp notenoseloselostlootlook cullcallhallhalehazehazylazy vasevastvestbestbeetbeerseer termteamteatmeatmoatmolt mirediredinedunedunk winklinklicklocklookloomloam quizquitsuitslitslatslabscab hailsailsaidslidslimslumslug mallballbalkbacklacklock truetreefreefleeflueclue loneloselostlestzest frogflogslogslagslab baitgaitgritgridarid posyposeporeworewere citeriterileroleroll hosthootbootboorboar pastpestpeatseatswatswab weltwilttilttiletaletapetype somesoresortsoottoot roberoseruserushbush hoofhoothosthosehovehive rustdustduskdunkdank teemdeemdeerdoerdoormoor nestneatseatspatspanspun shoeshotspotspitsuitquitquiz yarnyardwardwandwindfind mealsealseamslamclam cutecitemitemilemild dockdeckpeckpeakpeatteatthat cozycopycopecapecase dunkhunkhonkhookhoottoottrot fundfindfinewinewideaide hemphelpkelpkeeppeep swumswimskimskitsuitquitquip flitslitslotsootsortsorecore talltalktackticknick coupcoopcoolpoolpollpullmull gnusonusonesowesowlsoilsoily hardhandhindrindrinkrisk wiltwistwestjestjust rushrustrestwestweltwelltell vestpestpostpoutgout rollrolemolemulemusemusk pagepacepackpeckpeekpeep yokepokepolepollpoolfoolfoul lamegamegalegallgulllull tombtometimemimemitemitt hugehugsrugsrigsridsride charchatcoatcostmostmustoust suchmuchmushmustmutt swanswamseamreamroam deskdiskdishdashlashlath sinesanesaletaletape burnbarndarndaredire prowprompramcramclam dourpourpoorpoolpollpullgull silksillsellsealseambeam whipshipslipslapslabblab dupeduneruneruserushmush factfacemacemalemallmill clapcladgladgoadgoldgildgill horncorncordcoldtold tartmartmastmustmushmuchouch slidsaidsandsanecane doomroomroamreamseamswamswum dosedomedametametake porkportpertpestbestbust peelpeerdeerdoerdoordoom pantwantwaitgaitgrit hillwillwilywiryairy larklardwardwarywavy sackpackparkparedare honkhookhoopcoopcropcrowcrew milemalemallmailhailhair verbherbherdheadhearsearspar seamslamslagslugsnug flagflatfeatfeltfellfilldill snipshipshopchopchowcrowcrew eastpastpostportpore archarcsarmsaimsairsfirsfirm tucktuskmuskmustgust landlardlordwordwoodwooltool spitspotsootmootmoltmolemile gustmustmastmarttarttaut minemilemillfillfellyell painpawnpawspewspeaspeat rarebarebalebalkbulksulk spudspedsuedsuessunssunkpunk dumbdumpdampdamedazehazehazy glumglutgoutpoutportpart lionloonmoonmoanmeanmeal baldballbullpullpulp camedamedomedoledolldilldial barbbarkbackbuckduckduct itemstemstewslewflew honeholeholdhoodgood sangsonglonglonelobe wallballbalebasebash limplimelinelanelandlard nearneatnestvestvast mushmustmastcastcant deepseepseessewssowssodssoda wadewanewantwaftdaft easyeastvastvestventdentdeny bulbbulkbunkbankbangsang lesslassbassbasebale holdgoldgildgillgirl hulkhunkhonkhonehopelope pallpillmillmildmindfind lastlistlintlinksink gongtongtonstensteesteen wagerageraterotenote triotripdripdropcropcoopcook garbbarbbardbandbendtend richriceriterotetote martmaremakesakesame waftwartcartcarecamecomecoma bellfellfeelreelreed browcrowcropchopchipwhipwhir elseeasecasecamedamedime treefreefleeflewflowplow campcamesamesalesaltsiltsilk spatspotsootsoftsiftlift muttmittmitebitebyte fillgillgiltgiftriftriot mustmistmintminenine wadeladelacelacyracy coldsoldsolesalesame walkwallpallpollpoolpoormoor caskmaskmassmossmooswooswoof quipquitsuitslitslatslabswab rilerisewisewishwashgash richriceriteratematemathmyth waxywarywardwordwoodgood gaspgashcashcastcostcoatcoal realpealpeatpestpastcastcash loadloamloomlooklock tunatuneruneruserushlush wandwanepanepacerace skipslipslopslowsnowknow handhindmindmildmilk gainlainloinloonloomdoomdoor carecurecurdcuedsuedspedspew dilldolldolepoleporepork drabcrabcramclamslamslimskim dutydulydullpullpallpalspass blurslurslumslimslipsnip domedamelamelambjamb failfoilfoolfoodfoldfolkyolk flexfledfeedheedherdherozero blobblotbootboatcoat dullbullballbaldbandhand slopslapslatseatheatheapleap fivefilefillfallcallcalk limelivelovelosehose blocblotboothoothosthosehove racyracklacklocklook trodtrottoottooltolltalltalc perkparkdarkdarnwarn vicericeriseruserushgush fretfeetfeedfendfondfont jailmailmallmaltmoltmoot gustgistgiltwiltwill gavegalepalepolepollpool blobblowglowgrowgrew ouchmuchmuckpuckpackpactfact lumpbumpbumsbunsbung famefatefatsfitskitskiss wormwornmornmoanmeandean mildmilepilepalepave tiremiremicenicenickneck clapslapslopslowblow filmfirmformfortfont pangsangsongsonssowssowngown weerweedweldwellwallpallpalm kickpickpeckpeakteaktear kilttilttiletiretoresore smugsmogslogslowslewskew betabetssetsseasspasspar riferilebilebillbullnull mitemiletiletaletalk jailsailsoilsoulsourspur bindbendbentbestjest risewisewispwaspwarp lestbestbeatbeamseamslam shopslopslapslabscab foalfoolfoodfondfindkindkink cooltooltolltillmillmilk sunksunspunsputsoutsoptsopus fazefacelacelacklocklook knowsnowslowslopslipclip deardealdialdilltilltiletire gearsearseamslamslag warmwardwandwindwink warmwartmartmastmustdust talltillmillmilkminkkink bareborebornboongoon fareparepartpertpeltbelt listliltgiltgilldilldial dripgripgritgaitbaitbailbawl lacylacklocklooktooktoot foolfootfortportpart poempoetpostmostmossboss nicksicksocksoaksoapswapsway snagstagstarsearseerveer chumchugthugthusthisthintwin mallballbaldbandbond skinspinspansparsoarboar drawdrewbrewblewflewfled roseroderidetidetidy areaaresarmsaimsrimsridsride spotsootsortportporepopepipe amidaridgridgringainlainlawn shinshipshopshotsootfoot pinkwinkwindwandwardcardcurd pulppumplumplimplisp nooklooklootlostmost mailmallmalemaneminedine wooltooltoottoutgoutglut clayslayslagslogsmog zetabetabetsbitsfitsfinsfine plodplowflowflawflak woolcoolcoilcoinchinshin pullpallpalspansbansbang defydenydentrentrantrank fishwishwashwaspwarpwarnyarn fearbearbeatboatgoatgnatgnaw boutboatboasbossmossmiss beamseamseassetssitskitskiss rinkrindrendreadrearsearscar tiretorecorecorkcookcoopcoup whirwhipchipchopcoopcool datadatematemalemilemilksilk growcrowcropcoopcookcorkfork traptraybraybrasboasbowsbowl deerdoerdoesdotsdotevote bowlboilbailhailhairheir whatchatcoatcoalfoalfoul cokeconegonegonggang whomwhimwhipshipsnipsnap weerbeerbeetbeltbellbullbulb teakbeakbeadheadheld dunkduckpuckpeckpeek barbbardbaldboldbolt boonloonlootloftliftlife soapsoarsearnearneatnewt slamslapsoapsoaksocklock thawthatteattestpestpasteast showshotsootsortsoreborebone dealsealseamslamslimslid pulppullpolltolltold buckbackbarkdarkdarndawn dropdripgripgringainpain sizesiresorecorecomecombwomb vendmendmindminemimedime flexfledfeedfeelfellfullmull zetabetabetsbatsmatsmatemake drewcrewcrowcropcooplooploon goldgildgiltliltlistlisp lamblamecamecomecone pickpackbackbarkbard forefarebarebarkback hoophookhonkhunkhungdung pawnpawscawscowscooscooktook beakpeakperkporkporemoremove apexapedspedseedseep lutelatehateharehere donedinedirefirefirm comesomesolesolosilo warthartharehavehove gistmistmittmitebite staystarsearsealreal bossboosboorpoorpour truetreefreefleeflueclue fretfeetfeedfendfindwind slogslotsootsortsorecorecoke boilbailballbalkbarkdark shunspunspursparsearhear savesalemalemulemull dukedikelikelimelimplisp withwishwiseriserosenose kiltwiltweltwentwont wisewinewindrindrendreedreef puckpunkpinkpinewine clubcluefluefleeflewblew newtneatheatheadheld smugsmogslogslowslewstew riceraceraveeaveeaseelse cordcornmornmoanmean tasktankrankrantraftdaft thisthinthenwhenwren slapslamseamsealsellfell curdcurtcartcantcenttenttext mashbashbushbusybury longlonelanelandlard gushbushbustbestbeatbeam cantpantpartparepyre seatsentlentlintlinelimelimb liftsiftsoftsootshotshut copecapecasecashdash slimslidsaidsandbandbondbony cartpartpertpeatteat booklooklocklicktick roteroseloselostlootsootshot cladclodclotblotbootboom foreporepolepalepalm curecurdcuedsuedspedspudstud keenkeelreelrealreadroad kitemitematemathmashgash calfhalfhaleharemare yanksanksandsaidslidslitflit swapswaystaystarstir deckducklucklurklurelore wattwantwanevanevinevice primpromprowplowslowslob fallfailsailsoilsoulsourslur swigswimswamseamreamread traybraybratboatcoatcoal bangbankbacktacktaco fromfrogflogslogslugslum trodtrottootlootlostlestjest popeporeforefarefame silosillsellsealreal widewireworecorecorncoinchin worncorncorecomehome townsownsewnseenseedreed tilltiltjiltjoltvolt seepseekpeekpeckpackpace tunatunerunerulemule bawlbowlbowslowslopslope looploonloanleandeandeaf bailballbillwillwily bodebidebilefilefill flagflawflewslewstew pumapumplumplamplambjamb traptripgripgringainlainlawn weptwentwantwanewakebake boonbornborebodebadejade warnwornmornmoanmeandeandeaf dinedirehireherehero goalgoadroadreadrendmend whewchewcrewbrewbrow skimslimslumglumglueglee maltmastmashdashdish saltsiltsilldilldial seamseatslatslotsootsort fuelfullmullmallmaltsalt herehershenspenspunspunk scanscarsoarboarboorbook goadgoldmoldmolemalegalegape easyeasecasecanesanesangsung ragerakefakefamefume quitsuitslitslipshipwhipwhir loveloselostmostmast lovelivelifeliftriftraft lairlaidlandlendlentlinttint corecurecurlcullnull deftdentsentseatsear pillmillmildmindhindhand wispwistwiltsiltsilk finefindbindbendbentbeat farmfarefirewirewiserise sewnsownsoonloonloinlainmain farepareparkperkpeakpearsear fullfillfilmfirmformfork oveneveneveseyesbyesbeesbeen jamblamblamelanewane worncorncorecurecutejute costlostloselonelonglung rankrantrenttenttextnext grimgritgaitbaitbailballbalk vestlestlessmessmoss lurklucklocklooklootsootshot bunkbankbarkbarecare sendsandsaidlaidlair weepweedfeedfledflewflow thugthusthisthinshinspinspun fluxflexfledfeedfeelheel clipclapclamcramgramgray porkporeposeroseruse fluxflexfledfeedfendfindbind reekreedreadroadgoadgoatgnat clayslayslapslipskipskis ponypunypuntpantwantwaitgait coinchinshinshunstunstud yanksanksinksilksillpill shamseamseassetsbetsbatsbass waspwarpwardhardherdherozero poseporecorecorncoinchinchic blotboottoottooltoiltailjail lessletssetssitssitesize deedweedweeswedswadswadebade bankbalkballmallmaul foldfondfindwindwingsing zoomboomboosbossbassbaseease hazyhazeharebarebard slagslatseatteatteak cragbragbratbeatbeltweltweld wagewagstagstanstensteastear moldmolemileminenine patepareporepokepoky germtermteamseamslamslat fluxflexfledfeedreedreef divediremiremoremornmoongoon chowchopcoopcoupsoup palepallwallwelljell fumefusemusemuskduskduck duskduckdeckpeckperkjerk buoyburyburpbumplumplimp goalgoadgoldboldbaldbandbani horncorncordcoldtold vastmastmostmoottoottrot bullpullpollpoolfool gowndowndawndarndartdaftraft camecanecantcentsentseatseam jailfailfoilfoulfour yuckpuckpeckpeekmeek thusthisthinthenteenteemseem peckpeekpeerpiertier slitslidsledbledblewbrewdrew reekreedteedtoedtold palebaleballbellbeltbeet hazehaletaletalktasktusk wrenwhenthenthintwin dinesinesanesakerake tilldilldulldulyduty whimwhipchipchopcoopcoupsoup polemolemoltmootsootshotshoe truetreefreefleeflewflow tolltoolcoolcoalcoatchat calfcalkcaskcastlastlest headheatmeatmeltmalt trektreetheethenthinchinchic camecanesanesanksinksick hangpangpanspatspath campcamedamedomedosenose forefordfoldgoldgolfgulf coincorncorecarerarerace notedotedovehovehive ravecavecovecokejoke snobsnotsoothoothosthosehope sillmillmilemitesite knotsnotslotslogclog larkparkpareporepopehope deskdiskdishdashsash pokyposypostcostcastcask junksunksunssuesseesseep lureloresoresoledole scanscarsearhearheadheldhelm awayswayswamseamseemstemitem hashcashcasecanesane likelineloneconecode mythmathmatepatepalepallpull spinspansparsearfear dualduelfuelfeelfeedfledflea oathmathmatemademode rollroleruleruneruntrant lamblamedamedomedoze hushrushruseriserice hunkhonkhoneholerole dicedimedamedamplamp awryawayswayslayslagslug singsinspinspiesviesview kiteriterileroledole plusplugslugslagflagflat bailballbilltilltilt heirhairhailhallhullbullbulk portpertpeatteattear mussmossmoosmoottoottrottrod peerpeekperkporkforkfort slatslotsootsortsoreworewoke liltlintpintpuntrunt branbeanbeamseamswamswan fraybraybranbeanleanleap onlyoilylilyliltlistlastcast staystarsoarsourpourpoutpoet tuneruneruntrentrestzest leafleadlendlentrentrant bidebodeboreforefork poolpollpallpalepaverave logologslagsbagsbansbangrang linklintlentbentbeatboat rollroleroserisewisewishfish lyrepyreparepartharthalt rindfindfinsfansfadsdadsdais growcrowcropcooplooploom somesamesanesandsaidskidskim slurslugslogslowslewblew shipshopshotsootsoftsofa fortfootbootblotblogflog sashlashlastlistlintlink hunghunkhonkhooklookloonloan cakebakebaleballbailnail racemacematemathmashmesh dourdoerdoesdotsdotedozedaze dripdropcropcooplooploonlion soulsourdourdoerdeerdeedreed gongtongtingtinttiltgilt anewknewknowsnowsnotsootfoot whipchipchincoincornhorn amidaridgridgringainrainrein denydenspenspunspuny lawnlawsladslademademode pavepanewanewantwent gramprampromfromfrog veerpeerpeekperkparkparecare tinttenttendfendfeedfled crewcrowcropcooplooploot mustmostmootsootslotslop tongtonetoteroteraterave spudspursourpourpoutportpork balmbaldbandhandhind fivefinesinesanesandsaidmaid carpcampdampdumpdumbnumb anewknewknowsnowslowslogslag citebitebitsbetsbeta prowpropplopslopslapsoap wanepanepanspawspawnfawn aridgridgringainmainmaid bushbustbestbeatbratbraypray hazeharepareparkperkpeekpeep beadbendtendtenttinttinytidy helpheldheadleadload rarecarecasecastcost blowblotbootboltboldbaldbalk neatpeatpeakpeckpuckmuck rashbashbaskbackjack rushruseruderidehidehike gentgenegonedonedove fallfailwailwaitwritgrit boonbootblotplotployplay coaxcoalcoolcooknooknoonneon reefreedfeedfeesfoesfogsfogy popeposepostpastfastfact bushbashbasebadebidetide warpharphareherehero rendtendtentteatthatthan parepartportpoutpourdourdoer ariaaridgridgringainpainpair damecamecasecastcostcoat writwaitwailpailpallpull slugslagstagstarstir tourtoutboutboltjoltjilt grewcrewcrowcropcoop weltwentwantrantrapt linklintliftriftriot clodclotslotsootsortsoresire laneloneloreforeform rendrentsentseatslatslotclot bashbassbansbunssunssung plusplumslumslimslit missmosslosslopslope meatmoatboatboutrout mailmalltalltaletiletide harmhardhandbandbondbony dotedoseroseriserisk corecornmornmoonnoonnoun oozedozedotedatedata polopoleporelorelurelurk willwiltliltlistlestless nosenodecodecorecurecurl armyarmsaimsdimsdimedicelice thawthatchatcoatcostmost babybabebaseeaseeast spitspotsootsortsoresole wailhailhairheirhear capecopecorelorelord singsangsandsaidsailsoil lunghunghanghandhardharm joinloinloonsoonsootsnotsnob yawndawndowngowngoongoof loselostlistlinthint fumefamefarecarecardcord loanleanbeanbeatbelt lanepanepareparkperkjerk hoaxcoaxcoalcoiltoil callcellfellfeltfeatflatflag sagasagssacssacktack stepseeppeeppeekperkparkpare tasktanksanksandsendmendmenu shopchopcoopcoosconsconegone pactpastmastmostmoatgoatgnat visevinesinesanesafe boilbailhailhairheir tubetubstugstagssagssage hunglunglongloneloseloss poetportporkperkpeekseek wraptraptraybraybrasboasboss curlcurecorecovedovedive freefretfeetfeatpeatpeak galagalemalemaltmastmustjust tangpangpantpastposthost harphareparepanesane hintlintlinelivewive mopemoremornmoonloon musefusefumefamename stirstarsoarboarboatbolt wornworeporeparepatepath spansparsearsealselltelltoll haltharthurthunthungbung corncordcoldholdholy hintpintpantwantwatt fleaflewflowflopslop tosstowslowslawslawnfawn doomdoordoerdeerdeedheed quizquitsuitslitslatslagstag goonmoonmootmostmastfast gushbushbustbestbeetbeer firefinesinesingsang rungruneruserosehosehost rulemulemulldullduel bodybodeboresoresortsoftsift perkporkportpoutgoutglut swatseatsentrentruntaunt brimgrimgridaridariaarea poreparepatedatedata loafleafleakpeakpearpeer wontfontfootsootslotslowstow ticklicklocklookloonsoon fleafledfeedfeelfellfullhull vestlestlostlootloongoongown thinshinspinspunspudsped irisirksarksarmsaimsdimsdime tillsillsilksinkkink skisskidsaidsandwandwantcant somedomedimedicenice vineviletiletaletalltail dripgripgringainpainpailnail holyholdheldheadhearnear polopoleposepostpestvest giltgildgoldboldbondbony lumplimplimemimemilemole latelanesanesangsong fogyfogslogslossmoss talltolltoldtoadroadroar foolfoodmoodmoldmolemule voltboltboatboarsoar germtermteemdeemdeed cragbragbratbeatbentwentwont yardcardcarecagesage givehivehirehereherdheadhear coilcoalcoatcostmostmust peonneonnoonnookhookhonk wivefivefirefarefarm plotslotslatseatpeatpear bothbathbashcashcast lutemutemitemiletiletill slamslimslidsledsuedcuedcurd comacometometimetile dinedinsbinsbitsbetsbeta mittmitemutemulerule talemalemaltmeltfelt riskrinkrindrendreadbead spayspasseassealsellsillhill darnwarnwaryvaryveryverb fangrangrantrenttent fillpillpollpoolwool busyburyfuryfurlfullfill ravepavepareporeportsort savepavepalepolepolo gearpearpeakpeckpucktuck mitemilemolemoltmoottoottook yourpourpoutpostpastpantpunt kingkindwindwandwardwarp hirehareharpwarpwasp chincoincoilfoilfoul dumbdumpdampdamedaredire boresoresortsootslotslogslug mootmostmistlistlisplimp flatfeatpeatpeakpeckpickwick fairhairheirhearsearseerseek toutboutboltbeltweltweld routtouttauttartwartwarm clanclayslayslabstabstub dungdunedonedoteroterate partparepatedatedata tooltoottouttoursour themteemteedseedspedapedapex gistwistwisewirehirehare fundfendsendsandsaidsailnail geldgoldholdholehalehave maulmallmaltmastpast hilltilltolltoilcoilcoinloin grayprayplayslayspayspanspun carpcartcastcostcoatchatchap twintwigswigswimslimslumplum soursoulsoilsailpailpain joincoincorncorecarecarpcamp peckpicklicklicelimetime goshgashcashcasecavesave centcantpantpaneparepyre manymansmapsmopsmoosmootroot roderoseruserushrashrasp hemphelpheldholdgoldgolf sourslurslugslogclog slimslidsaidsandwandwantpant lordloresoresortsootsnotsnow girlgillgildgoldtoldtoad curtcultcullcellsell evenevesewesawesaresarmsarmy cladgladgoadgoldgeldweld halthalehazehazylazy doomboomboonbornburnturn loamfoamformfarmfarerarerage veryverbherbheremeremoremode twinthinshinshipsnipsnap numbdumbdumpdampdamedazedoze oozedozedoledolldull linklintlentwentwelt clamslamseamsearwear rankrinklinklintlistgist latelutemutemusemusktusk foldmoldmoleroleroterate gridgritwritwaitwaftraft ladyladelateluteluresuresurf suitslitslidsaidmaidmail germtermteamteakleak centcantcartdartdarndawn cagecarecardbardbaldbold bitebitsbiasboasboarsoarstar loomlootfootfoodfoldfolk heelfeelfeetfeatflatflak soresortsoottoottool veerpeerpeekperkparklarklurk lazyhazyhazehareparepyre nearneatmeatmeetmeek warnwarsmarsmatsmathmoth hoophookhonkhunkhuskhush pleafleafledfeedteedteem polepalepatematemath waifwailwallwillwildmild paidpairhairheirheardeardeer tauttartmartmaltmeltmeetmeek hisshipshopshowshowlfowlfoal meekseekseenteenthenthinthis licelicklocklookrookroofgoof whimwhipshipshopshowsnowknow hushhuskhunkhunthinthind reekseekseesseasseat thudthusthisthinshinspinspit barebarnbornboonnoonnook tidytidetimetometomb feudfeedheedherdhardhark movedovedonedonsdoesdoer kilnkilttilttiletiretoretorn dupedudedudsbudsbedsbeesbeen swapswatseatmeatmeet gawkhawkharkbarkbalk vicenicenicksicksocksoaksoar mostmootsootslotslitslipblip burpburrpurrpurelure totetoreporeportpoetpoem lossloseloreforeformnorm wentwontfontfoothoothoof gulpgullcullcurlcurecube pickpeckpeekseekseer toadtoldholdholehalehazehazy suresiresinesinksilksulk corncorecarecasecashrash clubcluefluefleefledbled hopeholehaleharehard healheatbeatbratbraygray dolltolltoldfoldfondfend spudspedseedseerpeer seerseedspedapedapex tinytinstansmansmass rindwindwandwardwarpwasp talktackpackpeckpeekpeepkeep whenwhetwhatchatcoatcostpost treetheethenthinshinskinakin crabcragbragbratbeatneatnext bikelikelicelickkick yardbardbaldbalmcalm faterateriteriserisk gringainpainpawnpawspatspath talegalegavegivegibe spewspedseedsendmend jutecuteciteriteridetide loanloonlootbootblotblog cultcoltmoltmootmoorpoor neatbeatbratbragdrag lawnlawsladsladylacyracy findfinefilebilebale whetwhatchatcoatboatboasboss gripgritgaitwaitwartdartdirt fakefarecarecurecurb knotsnotslotslatslamclamclan grampramprayplayploy lobeloselostlestbestbeetbeen ruinrainrailbailballbalebade cozycopycopshopshipshiss sicksinksinesiresuresurf poolpollpolepalepane halthalepalepacepackpuck trektreefreefleefledsledslid tolltellbellbeltbestjest weepweedheedhoedhold romprampramsratsbatsbetsbeta gaspwaspwarpwarnworncorn rubyrubsrunspunspunyponypoky mopemolemoltmootbootblotblow rideruderunedunedunkjunk forkfordfondfendtend keptweptwestpestpast mashmastmostmootlootloom missmussmustrustrunt walkbalkbaldboldgoldgoad rifelifelimelamegame shodshedseedheedherdherbverb pierpiespinspinkminkmilk fairfailmailmallmaltmastmust lamblamelacelicemice lakelanelonegonegene fallpallpalepatelate towntowstonstensteastearwear numbdumbdumpdampdamedome weanmeanmoanmornmoremiremike bassbansbangsangsingking lumplamplamelacelacksacksock hailfailfoilfoolfoodfold fareforeloreloserose fallballbalebakerake fromfrogflogslogslugsnugsnub keelreelrealreamroamroomroot slopslotsootfootfoolfoil messmewsmowsbowsbowl roseriseriskdiskdisc comacomecoperoperiperice stirstarsearseatteattestjest onusopusoptsoutsbutsbitsbite bulkbunkbunsbutsoutsoptsopus wivewavecavecasecask gladgoadgoldgildwildwindwing logologslotspotspitspitycity oozedozedolerolerileriferift millgillgiltgiftrift canecasecashmashmushmuchouch tauttartcartcurtcurecube eavesavesanesandsendseedsled snubstubstabstarsearpear panewanewinewiserise tingtinstensteastearyear dutydulydullfullfellfeelpeel teambeambeadbendband ricelicelacelaneland capecopecoderoderude gnawgnatgoatmoatmostlostlist barebarkbanksanksink quitsuitslitslatseatfeat pushmushmusemulemilebile heedhoedhoodhootroot dentbentbeetbeenkeen fistfastcastcartcurtcurb dolepolepollpoolpoor foalfoolfoodhoodhold goshgushrushruserune discdiskriskrinkring hushmushmussmisskiss lushlashbashbaskbalkbalm foilfailtailtalltalk yawnpawnpawspalspalepile lovelivefivefilefillsill hikehireharehardcard visaviseriseruserushlush wisewivegivegavegaze blurslurslugslagflag burrburnbarnbarbgarb praypramprompropcropcoopcoup jutecutecurecorecord czarcharchapchopcoopcookcork wirewisevisevaseeaseelse spinspitspotsootbootboomzoom pactpartpertpeatfeatflatflaw rungruntrentrendreadrear jackhackhockhookhoop pumphumphempheaphealvealveil flapflatfeatmeatmeanmoanmorn tubatubssubssuesseesfeesfeel curdcordfordfortsortsoot rosyroseriseridebide flopflapflatfeatfeetfeelfuel calmcallpallpollpoolpoorpour jibegibegivegavegame codecoreforefirefirm golfgoofgoonmoonmoan yelpyellwellweltwestvestvast matemalemallmailmaingain muchmushmusemulemiletile stepstopshopshotsootsoftsofa pipepopeporeportpoetpoem towntowscowscooscoopchopchap rentwentwantwaitgait bratbeatbeadheadherdhere weandeandealdualdullgull punypuntpantpartparehare pooltooltolltalltalktack restbestbeltbellballbalm lacylackluckduckduskdust grimgringainlainlaidlaud wanewandlandlendleadleandean bikebilebillballhallhaul aridgridgringainpainpawn pangpantwantwaitwaif moldmoodmooszooszoom"
-- Every word that may be a step, in alphabetical order
local WORDS = "abasabbaabedabetableablyabriabutacedacesacheachyacidacmeacneacreactsacyladdsaditadzeaeonaeroaeryafaragaragedageeagesaghaagioagmaagogagonagueahemahoyaideaidsailsaimsairsairtairyajarakeeakinalaealaralasalbaalbsaleealesalgaalkyallyalmsaloealowalpsalsoaltoalumamahamboamenamidamieammoamokampsamylanalanasanewanilanisankhannaanoaanonantaanteantiantsanusapedapesapexappsapseaquaarakarbsarcharcsareaaresariaaridarilarksarmsarmyarseartsartyarumarvoarylasciashyasksaspsatomatopauksauntauraautoaveravidavosavowawayawedawesawlsawnsawryaxedaxesaxilaxisaxleaxonayahayesayinazanbaasbabababebabybachbackbadebaelbagsbahtbailbaitbakebaldbalebalkballbalmbancbandbanebangbanibankbansbantbapsbarbbardbarebarfbarkbarmbarnbarsbasebashbaskbassbastbatebathbatsbattbaudbawdbawlbaysbeadbeakbeambeanbearbeatbeaubeckbedsbeefbeenbeepbeerbeesbeetbegsbellbelsbeltbemabendbensbentbergberkbermbestbetabethbetsbevybeysbiasbibbbibsbicebidebidsbierbiffbikebilebilkbillbindbinebinsbiosbirdbirlbirrbisebiskbitebitsbittbizeblabblagblahblatblebbledblewblipblobblocblogblotblowblueblurboarboasboatbobsbockbodebodsbodybogsboilbolaboldbolebollboloboltbombbondbonebongbonkbonyboobbookboomboonboorboosbootbopsboraboreborgbornbortboshboskbossbothbotsbottbourboutbowlbowsboxyboysbozobradbraebragbranbrasbratbrawbraybredbreebreibrewbriebrigbrimbriobrisbritbrowbrutbubobubsbuckbudsbuffbugsbuhlbuhrbulbbulkbullbumfbumpbumsbundbungbunkbunsbuntbuoyburgburlburnburpburrbursburybushbuskbussbustbusybutsbuttbuysbuzzbyesbyrebytecabscadecadicadscaffcagecaincakecakycalfcalkcallcalmcalxcamecampcamscanecanscantcapecapocapscardcarecarkcarlcarpcarscartcasacasecashcaskcastcatecatscaulcavecavycawscayscecacedecediceilcellceltcentcerecerocesschadchamchapcharchatchawchefchewchezchicchinchipchischitchocchonchopchouchowchubchugchumciaocinecioncistcitecitycladclamclanclapclawclayclefclemclewclipclitclodclogclopclosclotcloyclubcluecoalcoatcoaxcobscocacockcococodacodecodscoedcoffcogscohocoifcoilcoincoircokecolacoldcolecolicolscoltcolycomacombcomeconeconkconnconsconycookcoolcoomcoopcooscootcopecopscopycordcorecorfcorkcormcorncoshcosscostcosycotecothcotscoupcovecowlcowscoxacozecozycrabcragcramcrapcrawcredcreecrewcribcropcrowcrudcruscruxcschcubecubscudscuedcuescuffcukecullculmcultcumscupscurbcurdcurecurlcurscurtcuskcuspcusscutecutscwmscyancymacymecystczardabsdacedadadadodadsdaffdaftdagsdahldahsdaisdaksdaledamedamndampdamsdangdankdaredargdarkdarndartdashdatadatedatodaubdawndawsdaysdazedeaddeafdealdeandeardebsdebtdeckdecodeeddeemdeepdeerdeftdefydeildeledelidelldemedemodemydenedensdentdenydervdeskdevadewsdewydhowdialdibsdicedickdidodieddiesdietdigsdikedilldimedimsdinedingdinkdinsdintdipsdiredirkdirtdiscdishdiskditsditzdivadivedobsdockdocsdododoerdoesdoffdogedogsdoitdoledolldolsdoltdomedonadonedongdonsdoomdoordopadopedoradorkdormdorpdorydosedoshdossdostdotedothdotsdourdovedowndoxydozedozydrabdragdramdratdrawdraydreedregdrewdripdropdrubdrugdrumdrysduaddualdubsduceduckductdudedudsduelduesduetduffdukedulldulydumadumbdumpdunedungdunkdunsduntduosdupeduroduskdustdutydyaddyeddyerdyesdyneeachearlearnearseaseeasteasyeatseaveebbsebonechoechtecruecuseddoeddyedgeedgyediteelseffseftsegadeggsegoseideekedekeselksellselmselseemfsemiremitemosemusendsenolenowenvyeonsepiceposerasergoergserneerrsersherstespyesseetasetchetnaeuroeveneverevesevilewerewesexamexecexesexitexonexpoeyaseyedeyereyeseyoteyraeyrefacefactfadefadofadsfafffailfainfairfakefallfamefanefangfansfardfarefarlfarmfarofartfashfastfatefatsfaunfauxfavefawnfaysfazefealfearfeatfeckfedsfeedfeelfeerfeesfeetfellfeltfemefendfensferefernfessfestfetafeudfiatfibsficofieffifefigsfilafilefillfilmfilofilsfindfinefinkfinofinsfirefirmfirnfirsfiscfishfistfitsfivefizzflabflagflakflamflanflapflatflawflaxflayfleafledfleeflewflexfleyflipflitflocfloeflogflopflowflubfluefluxfoalfoamfobsfoesfogsfogyfoilfoinfoldfolkfondfontfoodfoolfootfopsforbfordforeforkformfortfoulfourfowlfoxyfraefragfrapfratfrayfreefretfrigfritfroefrogfromfrowfrugfuelfugsfullfumefumyfundfunkfurlfursfuryfusefussfutzfuzzfykefyrdgabsgabygadsgaffgagagagsgaingaitgalagalegallgalsgambgamegampgamyganggapegapsgarbgarsgashgaspgategatsgaudgaurgavegawdgawkgawpgaysgazegeangeargeedgeekgeesgeldgelsgemsgenegensgentgenugermgestgetsgeumghatgheegibegiftgigsgildgillgiltgimpginkginsgirdgirlgirogirtgistgitegitsgivegladglamgleeglengleygliaglibglimglobglomglopglowglueglumglutgnatgnawgnusgoadgoalgoatgobogobsgobygodsgoergoesgoeygoldgolfgonegonggoodgoofgoongoopgoregorpgorygoshgothgoutgowkgowngoysgrabgradgramgrangraygreegrewgreygridgriggrimgringripgritgroggrotgrowgrubgrumguanguckguffguibgulagulfgullgulpgumsgunkgunsgurugushgustgutsguvsguysgybegymsgypsgyregyrogyvehaafhaarhackhadehaemhafthagshaikhailhairhajjhakehakuhalehalfhallhalmhalohalthamehamshandhanghankhardhareharkharlharmharpharthashhasphasthatehathhatshaulhavehawkhawshayshazehazyheadhealheaphearheatheckheedheelheftheirheldhellhelmhelphemehemphemshenshentherbherdhereherlhermhernherohershesthethhewshickhidehiedhieshighhikehilahillhilthimshindhinshinthipshirehisshitshivehiyahoarhoaxhobohobshockhodshoedhoerhoeshogshokeholdholeholmholpholsholtholyhomehonehonghonkhonshoodhoofhookhoophoothopehopshorahornhosehosthotshourhovehowlhowshoyshubshuedhueshuffhugehugshulahulkhullhumphumshunghunkhunthurlhurthushhuskhutshwanhylahymnhypehypoiambibexibisicedicesickyiconideaidemidesidleidlyidoliffyileailexiliailksillsimamimpiimpsinchinfoinksinkyinlyinnsintiintoionsiotairisirksironisleismsitchitemiwisixiajabsjackjadejagsjailjambjamsjanejapejarljarsjatojavajawsjaysjazzjeanjeepjeerjeezjefejehujelljerkjessjestjetsjibejibsjiffjigsjilljiltjinkjinnjinxjivajivejivyjobsjockjoeyjogsjohnjoinjokejoltjookjoshjossjotajotsjowljoysjubajubejudojugsjujujukejumpjunkjurajuryjustjutejutskadikaedkagukaifkailkainkakakakikalekalikamekamikanakaonkaphkartkavakayokcalkeaskeckkeefkeekkeelkeenkeepkegskelpkeltkenokenskentkepikeptkerbkerfkernkeroketokeyskhankhatkibekickkidskiefkierkillkilnkilokiltkinakindkinekingkinkkinokipskishkisskistkitekithkitskivakiwiknapknarkneeknewknitknobknopknotknowknurkoankobokobskoelkohlkolakolokookkophkorskotokriskudokudukunakyatkylelabslacelacklacyladeladsladylagslaiclaidlainlairlakelakhlakylamalamblamelamplamslandlanelanklapslardlarilarklaselashlasslastlatelathlatilatslaudlavalavelavslawnlawslayslazelazyleadleafleaklealleanleapleaslechleekleerleesleetleftlegslehrleislekslendlenolenslentlesslestletslevalevylewdleysliarlicelicklidolidsliedlieflienlieslieulifeliftlikeliloliltlilylimblimelimnlimolimplimylinelinklinnlinolintlinylionlipsliralirelisplistliteliveloadloafloamloanlobelobolobslocilocklocolodeloftlogelogologslogyloinlolllonelonglookloomloonlooplooslootlopelopslordlorelornloryloselosslostlotalotilotsloudlouplourloutlovelowsluaulubeluceluckludolueslufflugelugslulllululumplunelunglunklurelurklushlustluteluxelweilynxlyrelysemacemacsmademadsmagemagimagsmaidmailmaimmainmakemakomalemallmalmmaltmamamamsmanamanemansmanymapsmaramarcmaremarkmarlmarsmartmashmaskmassmastmatemathmatsmattmaulmaunmawsmaximayamayomazemazymeadmealmeanmeatmeedmeekmeetmegamegsmeldmeltmemememomemsmendmenemenumeowmeremesameshmessmetemethmewlmewsmhosmicamicemickmicsmidimienmiffmikemildmilemilfmilkmillmilomilsmiltmimemindmineminiminkmintminxmiremirkmirymisemisomissmistmitemittmizemkaymoanmoasmoatmobsmockmodemodsmoilmojomokemolamoldmolemollmolsmoltmolymomsmongmonkmonomoodmoonmoormoosmootmopemopsmoramoremornmortmoshmossmostmotemothmotsmouemovemowsmoxamuchmuckmuffmugsmulemullmumpmumsmuonmuremurkmusemushmuskmussmustmutemutsmuttmuzzmynamythnaannabsnaffnagsnaifnailnamenaosnapenapsnarcnardnarknarynavenavynaysneapnearneatnebsneckneedneonnerdnessnestnetsnevinewsnewtnextnibsnicenicknideniffnighninenipanipsnisinitsnobsnocknodenodinodsnoelnoesnogsnoilnolonomanonenooknoonnopenormnosenoshnosynotenounnousnovanowtnubsnudenukenullnumbnunsnutsoafsoaksoarsoastoathoatsobeyobisobitoboeoddsodeaodesodorodylofayoffsogeeogleogreohmsoiksoilsoilyoinkokasokayokraoleoolesolidolioollaomenomeromitonceonesonlyontoonusonyxoohsoopsoozeoozyopahopalopedopenopesoptsopusoralorbsorcaorcsordooresorgyorleortsoryxorzoosesoticottoouchoursoustoutsouzoovalovenoverovumowedowesowlsownsoxenoyeroyezpacepackpactpacypadspagepaidpailpainpairpalepallpalmpalppalspalypanepangpanspantpapapapspardpareparkparrparspartpasepashpasspastpatepathpatspavepawlpawnpawspayspeagpeakpealpeanpearpeaspeatpebapeckpecspeedpeekpeelpeenpeeppeerpeespegspekepelfpeltpengpenspentpeonpepsperiperkpermpertpervpesopestpetspewsphatphewphisphizpicapicepickpicspiedpierpiespietpigspikapikepilepilipillpilypimppinepingpinkpinspintpionpipepipspirnpishpisopisspitapithpitspityplanplaypleaplebplodplopplotplowployplugplumpluspockpocopodspoempoetpogopogypokepokypolepollpolopolspolypomepomppomspondponepongponsponypoodpoofpoohpoolpoonpooppoorpoospopepopsporeporkpornportposeposhpostposypotspoufpourpoutprampratpraupraypreppreyprigprimproaprodprofprompropprosprowpsiapsidpsispsstpubspucapucepuckpudspuffpugspukepulapulepulipullpulppulspumapumppungpunkpunspuntpunypupapupspurepurlpurrpushpussputsputtputzpwnspyaspyreqadiqophquadquagquaiquayquidquinquipquitquizquodracerackracyradsraffraftragarageragiragsraidrailrainrakerakiralerampramsrandrangrankrantraperapsraptrarerashrasprataraterathratsraveraysrazerazzreadrealreamreaprearreckreddrederedoredsreedreefreekreelrefsreftreinrelyremsrendrentrepprepsreshrestreteretsrevsrhearhosrialribsricerichrickrideridsrielriferiffriftrigsrilerillrimerimsrimyrindringrinkriotriperipsriseriskriteriveroadroamroanroarroberobsrockrocsroderodsroesroilrolerollromproodroofrookroomrootroperopyroserosyrotaroterotlrotsrouproutrouxroverowsruberubsrubyruckruddruderuedruesruffrugsruinrulerumprumsrunerungrunsruntruserushruskrustruthrutsryassacksacssafesagasagesagosagssaidsailsainsakesakisalesaltsamesandsanesangsanksanssapssardsarisashsasssatesatisavesawssaysscabscadscamscanscarscatscopscowscudscumscupscutsealseamsearseasseatsechsecssectseedseekseelseemseenseepseerseesselfsellsemisendsenesenssentseptsereserfsetasetssettsewnsewssextsexyshadshagshahshamshawshayshedshershesshewshimshinshipshivshmoshodshoeshooshopshotshowshulshunshutsibssicksicssidesiftsighsignsikasikesildsilksillsilosiltsimasimpsimssinesingsinhsinksinssipssiresirssitesitssitusizeskatskegskepskewskidskimskinskipskisskitskolskuaslabslagslamslapslatslawslaysledslewslidslimslipslitslobsloeslogslopslotslowslubslueslugslumslurslutsmewsmogsmugsmutsnagsnapsnipsnitsnobsnogsnotsnowsnubsnugsoaksoapsoarsobasobssocksodasodssofasoftsoilsokesolasoldsolesolosolssomasomesonesongsonssoonsootsopssorasorbsoresorisornsortsotssouksoulsoupsoursoussownsowsspaespamspansparspasspatspayspecspedspewspinspitspivspotspryspudspuespunspurstabstagstarstaystemstepstetstewstirstoastobstopstorstowstubstudstunsubssuchsucksuddsudssuedsuersuessuetsuitsulksumosumpsumssungsunksunnsunssupssurasurdsuresurfsussswabswagswamswanswapswatswayswigswimswizswotswumsycesyncsynetabstacetachtacktacotacttadstaeltagstahrtailtaintakataketalatalctaletalitalktalltametamptamstanatangtanhtanktanstapetapstaretarntarotarptarstarttasktasstatstaustauttawstaxataxiteaktealteamtearteasteattedsteedteemteenteestelltelstemptendtenstentterftermterntesttethtextthantharthatthawtheethemthenthewtheythinthisthouthruthudthugthustickticstidetidytiedtiertiestifftikitiletilltilttimetinetingtinstinttinytipstiretitititstizztoadtodytoeatoedtoestofftofttofutogatogstoiltoketolatoldtoletolltolutombtometomstonetongtonstonytooktooltoottopetopitopstoretoritorntorrtorstorttoshtosstotetotstourtouttowntowstoystradtramtraptraytreetreftrektrettreytrigtrimtriotriptrodtrottrowtroytruetrugtsartubatubetubstucktufatufftufttugstumstunatunetunsturdturfturntushtusktutstututwastweetwigtwintwittwostyketypetypotyretyrouglyulnaumpsundounisunituntoupasupdouponureaurgeuricurnsurususeduserusesuveavacsvagivailvainvairvalevampvanevangvansvapevaravarsvaryvasavasevastvatsvatuvealveepveerveilveinvelaveldvenavendventverbveryvestvetovetsvialvibevicevideviedvierviesviewvilevinavinevinoviolvirevisavisevitavivavivevoesvoidvolevoltvotevowswackwadewadiwadswaftwagewagswaifwailwainwaitwakewalewalkwallwamewandwanewantwardwarewarmwarnwarpwarswartwarywashwaspwastwattwavewavywawswaxywaysweakwealweanwearwebswedsweedweekweenweepweerweesweftweirwekaweldwellweltwendwenswentweptwerewertwestwetswhamwhapwhatwheewhenwhetwhewwheywhimwhinwhipwhirwhitwhizwhoawhomwhopwhupwhyswickwidewifewigswikiwildwilewillwiltwilywimpwindwinewingwinkwinowinswinywipewirewirywisewishwispwistwitewithwitswivewoadwoeswogswokewokswoldwolfwombwonkwontwoodwoofwoolwooswordworeworkwormwornwortwovewowswrapwrenwritwusswyndyaksyamsyangyankyapsyardyareyarnyawlyawnyawpyawsyeahyeanyearyeasyeggyeldyellyelpyensyepsyestyetiyewsyidsyipeyipsylemyobsyogayoghyogiyokeyolkyoniyoreyorkyouryousyowlyuanyuckyuksyuleyupsyurtywiszanyzapszarfzealzebuzedszeeszerozestzetazigszinczinezingzipszitizitszonezonkzoomzoonzoos"

local LENGTH = 4
local puzzle -- the number of the ladder
local solution = {} -- the shortest ladder, both ends included
local steps = {} -- the player's words, the first one included
local selected -- the place of the letter to change
local state -- "play", "won" or "lost"
local message
local view = "home" -- "home" or "game"
local MOST_OVER = 5 -- the last bar of the home page counts this many steps over the shortest, or more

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

local function solution_of(number)
  local n = 0
  for ladder in LADDERS:gmatch("%l+") do
    n = n + 1
    if n == number then return split(ladder) end
  end
end

local function open_puzzle(number, moves)
  puzzle, state, selected, message, view = number, "play", nil, nil, "game"
  solution = solution_of(number)
  steps = split(moves)
  if steps[1] ~= solution[1] then steps = { solution[1] } end
  lobly.redraw(true)
end

local function new_game() open_puzzle(words.pick(ladder_count), "") end

-- A win counts by its steps over the shortest way: 1 is the shortest
local function keep()
  local over = math.min(#steps - #solution, MOST_OVER) + 1
  words.keep(state, table.concat(steps), state == "won" and over or nil)
end

local function show(name)
  return function()
    view, message = name, nil
    lobly.redraw(true)
  end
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

-- `style` is "solid", "plain" or "edit". With `marked`, the letters that are already
-- those of the goal are underlined.
local function draw_word(word, y, size, style, marked)
  local w = lobly.size()
  local gap = 6
  local left = (w - LENGTH * (size + gap) + gap) // 2
  local scale = size >= 56 and 2 or 1
  local _, text_h = lobly.text_size("A", scale)
  for i = 1, LENGTH do
    local x = left + (i - 1) * (size + gap)
    local filled = style == "solid" or style == "edit" and i == selected
    if filled then lobly.rect(x, y, size, size, "black", 8) else lobly.frame(x, y, size, size, style == "edit" and 3 or 1, 8) end
    local color = filled and "white" or "black"
    lobly.big(word:sub(i, i):upper(), x + size // 2, y + (size - text_h) // 2 - (marked and 2 or 0), scale, "center", color)
    if marked and word:sub(i, i) == solution[#solution]:sub(i, i) then
      lobly.rect(x + size // 5, y + size - size // 7 - 2, size - 2 * (size // 5), math.max(3, size // 14), color, 2)
    end
    if style == "edit" then
      words.area(x - gap // 2, y, size + gap, size, function()
        selected, message = i, nil
        lobly.redraw()
      end)
    end
  end
end

local app = {}

function app.start()
  words.load()
  local number, moves = words.unfinished(ladder_count)
  if number then open_puzzle(number, moves) end
  view = "home"
end

local function number_text(n)
  local text = tostring(n)
  while true do
    local changed
    text, changed = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
    if changed == 0 then return text end
  end
end

-- Home: the score, how close to the shortest way the wins were, and the open ladder
local function draw_home(top)
  local w, h = lobly.size()
  -- A short ladder: the first word, a step, the goal
  local demo = { "cold", "cord", "word" }
  local size, gap = 40, 6
  for k, word in ipairs(demo) do
    local x0 = (w - 4 * (size + gap) + gap) // 2
    local y0 = top + 14 + (k - 1) * (size + 6)
    for i = 1, 4 do
      local x = x0 + (i - 1) * (size + gap)
      local solid = k ~= 2
      if solid then lobly.rect(x, y0, size, size, "black", 8) else lobly.frame(x, y0, size, size, 1, 8) end
      local letter = word:sub(i, i)
      local _, text_h = lobly.text_size("A", 1)
      local color = solid and "white" or "black"
      lobly.big(letter:upper(), x + size // 2, y0 + (size - text_h) // 2 - 2, 1, "center", color)
      if k < 3 and letter == demo[3]:sub(i, i) then
        lobly.rect(x + 8, y0 + size - 7, size - 16, 3, color, 2)
      end
    end
  end

  local s = words.stats(ladder_count)
  local y = top + 166
  local boxes = { { number_text(s.won), "Solved" }, { number_text(s.played), "Played" },
    { s.played > 0 and tostring(s.won * 100 // s.played) or "0", "Win %" }, { tostring(s.streak), "In a row" } }
  for k, box in ipairs(boxes) do
    local cx = w * (2 * k - 1) // 8
    lobly.big(box[1], cx, y, #box[1] > 4 and 1 or 2, "center")
    lobly.text(box[2], cx, y + 64, "small", "center")
  end
  y = y + 96
  lobly.text(string.format("Best run %d   ·   %s of %s ladders left", s.best, number_text(s.left),
    number_text(ladder_count)), w // 2, y, "small", "center")
  y = y + 36
  lobly.text("Steps over the shortest way", 24, y, "large")
  y = y + 40
  local most = 1
  for i = 1, MOST_OVER + 1 do most = math.max(most, s.wins_in[i] or 0) end
  local last = state == "won" and math.min(#steps - #solution, MOST_OVER) + 1 or nil
  local room = w - 24 - 64 - 24
  for i = 1, MOST_OVER + 1 do
    local count = s.wins_in[i] or 0
    local label = i == 1 and "None" or i == MOST_OVER + 1 and (i - 1) .. "+" or tostring(i - 1)
    lobly.text(label, 24, y + 3, "small")
    local bar = math.max(36, room * count // most)
    local filled = count > 0
    if filled then lobly.rect(72, y, bar, 26, i == last and "black" or "gray", 6) else lobly.frame(72, y, bar, 26, 1, 6) end
    lobly.text(tostring(count), 72 + bar - 10, y + 2, "small", "right", filled and "white" or "black")
    y = y + 33
  end

  if state == "play" then
    words.button(#steps > 1 and string.format("Resume   ·   %d steps so far", #steps - 1) or "Resume", 24, h - 168,
      w - 48, 64, show("game"), true, "large")
    words.button("New game", 24, h - 88, w - 48, 64, new_game, false, "large")
  else
    words.button("New game", 24, h - 88, w - 48, 64, new_game, true, "large")
  end
end

local function draw_finished(top)
  local w, h = lobly.size()
  local shortest = #solution - 1
  local won = state == "won"
  local shown = won and steps or solution
  lobly.text(won and string.format("Done in %d steps", #steps - 1) or "The shortest way", w // 2, top + 20, "large", "center")
  if won then
    lobly.text(#steps == #solution and "That is the shortest way" or string.format("The shortest way has %d", shortest),
      w // 2, top + 54, "medium", "center")
  end
  -- As many as fit: the first ones, then the last word
  local y, size = top + 92, 42
  local room = (h - 134 - y) // (size + 6)
  local skipped = #shown > room
  for i = 1, math.min(#shown, room) do
    local last = i == room or i == #shown
    if skipped and i == room - 1 then
      lobly.text(string.format("%d more", #shown - room + 1), w // 2, y + 10, "medium", "center")
    else
      draw_word(last and shown[#shown] or shown[i], y, size, (i == 1 or last) and "solid" or "plain", not last)
    end
    y = y + size + 6
  end
  lobly.text(words.score(), w // 2, h - 124, "medium", "center")
  local half = (w - 48 - 12) // 2
  words.button("Stats", 24, h - 88, half, 64, show("home"), false, "large")
  words.button("New game", 24 + half + 12, h - 88, half, 64, new_game, true, "large")
end

function app.draw()
  local w, h = lobly.size()
  local top = lobly.header("Word Ladder")
  words.clear()
  if view == "home" or not state then
    draw_home(top)
    return
  end
  if state ~= "play" then
    draw_finished(top)
    return
  end

  words.button("Stats", 16, top + 8, 96, 44, show("home"))
  -- The first word, the last few steps, the word to change, and the goal
  local y = top + 64
  local size, row = 40, 46
  if #steps > 1 then
    draw_word(steps[1], y, size, "solid", true)
    y = y + row
    local from = math.max(2, #steps - 3)
    if from > 2 then from = from + 1 end
    if from > 3 or from == 3 and #steps > 5 then
      lobly.text(string.format("%d more", from - 2), w // 2, y + 8, "medium", "center")
      y = y + row
    end
    for i = from, #steps - 1 do
      draw_word(steps[i], y, size, "plain", true)
      y = y + row
    end
  end
  draw_word(steps[#steps], y + 4, 60, "edit", true)

  local goal_y = h - 198 - 84
  lobly.text("Goal", 24, goal_y + 8, "medium")
  draw_word(solution[#solution], goal_y, size, "solid")
  words.button("Give up", w - 124, goal_y, 100, 40, give_up, false, "small")
  lobly.text(message or string.format("Steps: %d   Shortest way: %d", #steps - 1, #solution - 1), w // 2, goal_y + 50,
    message and "medium" or "small", "center")
  words.keyboard(h - 198, press, nil, nil, { "Undo", undo })
end

function app.tap(x, y) words.tap(x, y) end

function app.button(name)
  if name == "confirm" and (view == "home" or state ~= "play") then
    if view == "home" and state == "play" then show("game")() else new_game() end
  end
end

return app
