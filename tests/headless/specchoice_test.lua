-- The specialization choice in the guide (owner, 2026-12-01 and 2026-12-02). The step list holds a
-- specialization row at the point from any skill; its card opens the preview window, where a pick
-- asks first and adds only the quest steps; learning or unlearning in game says so and replans; the
-- header names a learned specialization, never a pick. The window itself: specpreview_test.lua.

local CP = ProfLost
local LW = 165
local DUROTAR = 1411
local DRAGONSCALE, ELEMENTAL, TRIBAL = 10656, 10658, 10660
local Specs, GT = CP.Specs, CP.GuideTab

-- The spellbook's specializations, which a test changes as the game would.
local held

-- Daylight UI's question boxes asked, in order.
local asked

-- A Horde Leatherworker at `rank` holding `spells` and knowing `known` (recipe ids; else every
-- trainer recipe to `rank`), the guide window showing its One view. Level 60 unless `level`, cap
-- 300 unless `max`.
local function scene(rank, spells, known, level, max)
    held = {}
    for _, s in ipairs(spells or {}) do held[s] = true end
    asked = {}
    MapWorld.begin({ zone = DUROTAR, level = level or 60, side = "Horde" })
    DaylightWorld.begin({ plugin = true })
    World.set(DaylightUI.Widgets, "Ask", function(spec) asked[#asked + 1] = spec end)
    CraftWorld.begin({ professions = { [LW] = { rank = rank, max = max or 300, known = known } } })
    World.set(CP.db, "collect", false)
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.db, "windowCollapsed", nil)
    World.set(CP.charDB, "guideMode", "one")
    World.patch("C_SpellBook.IsSpellKnown", function(id) return held[id] == true end)
    World.patch("IsPlayerSpell", function(id) return held[id] == true end)
    Specs.Forget()
    World.onEnd(function()
        CP.SpecPreview.Close()
        Specs.Forget()
        CraftWorld.Close()
    end)
    -- The session's login: the first scan and the first SPELLS_CHANGED are quiet.
    T.fire("PLAYER_ENTERING_WORLD", false, false)
    T.fire("SPELLS_CHANGED")
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    CP.Window.Update()
    CP.Panel:Refresh()
    T.advance(0.5)
end

-- The step list's specialization row of `group` (main by default), or nil.
local function specRow(group)
    CP.Panel:Refresh()
    for _, row in ipairs(GT.ui.drawn or {}) do
        if row.specRow and row.group == (group or "main") then return row end
    end
end

local function lineText()
    local row = specRow()
    return row and row.text or nil
end

-- The card's shown link, or nil.
local function shownLink()
    for _, b in ipairs(GT.SpecLinks()) do
        if b:IsShown() then return b end
    end
end

-- Picks the specialization row and clicks its card's link: the preview window.
local function openWindow()
    GT.Pick(specRow())
    local link = shownLink()
    link:GetScript("OnClick")(link)
    return CP.SpecPreview.ui.frame
end

local function rowsNow()
    CP.Panel:Refresh()
    return GT.RowsOf(CP.Plan.Current())
end

local function keys(rows)
    local out = {}
    for _, row in ipairs(rows) do out[#out + 1] = tostring(row.key) end
    return out
end

local function learn(spell)
    held[spell] = true
    T.fire("LEARNED_SPELL_IN_SKILL_LINE", spell, 1, false)
    T.fire("SPELLS_CHANGED")
    T.advance(0.5)
end

local function unlearn(spell)
    held[spell] = nil
    T.fire("SPELLS_CHANGED")
    T.advance(0.5)
end

local function texts()
    local out = {}
    for _, spec in ipairs(asked) do out[#out + 1] = spec.text end
    return out
end

-- The row --------------------------------------------------------------------------

T.test("from a low skill the step list shows the row ahead at its skill; the current step stays picked", function()
    scene(176)
    local row = specRow()
    T.ok(row, "a specialization row at 176")
    T.eq(row.text, "Specialization available")
    T.eq({ GT.RowTexts(row) }, { "225", "Specialization available", "level 40" })
    T.ok(GT.ui.details.title:GetText() ~= row.text, "the card shows the current step, not the row")
    -- It stands before the first step at or past 225, after every step before it.
    local seen = false
    for _, r in ipairs(GT.ui.drawn) do
        if r == row then
            seen = true
        else
            local at = Specs.RowAt(r)
            if at then T.ok(seen == (at >= 225), ("a row at %d %s it"):format(at, seen and "after" or "before")) end
        end
    end
    T.eq(shownLink(), nil, "the step card has no specialization line")
end)

T.test("the row's card: where it opens, the quest's level and the link to the preview", function()
    scene(176)
    GT.Pick(specRow())
    local d = GT.ui.details
    T.eq(d.title:GetText(), "Specialization available")
    local status = d.status:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    T.ok(status:find("Opens at skill", 1, true) and status:find("225", 1, true)
        and status:find("quest at level 40", 1, true), status)
    T.eq(d.sale:GetText(), GT.SPEC_EACH)
    T.eq(d.craftAll:IsShown(), false, "nothing to craft")
    local link = shownLink()
    T.eq(link.label:GetText(), "See what each specialization unlocks")
    link:GetScript("OnClick")(link)
    T.eq(CP.SpecPreview.ui.frame:IsShown(), true, "the link opens the preview window")
end)

T.test("a pick reads not learned yet and its card holds the quest, its giver and the turn-ins", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(ELEMENTAL))
    T.eq(lineText(), "Specialization: Elemental Leatherworking · not learned yet")
    GT.Pick(specRow())
    -- The card as the row draws it (GuideTab.FillSpec), the quest counts read below.
    CP.GuideTab.FillSpec(specRow())
    local d = GT.ui.details
    local quest = Specs.Quest(Specs.Info(ELEMENTAL))
    T.ok(quest and quest.name, "the data names the Horde quest")
    T.ok(d.status:GetText():find(quest.name, 1, true), d.status:GetText())
    T.ok(d.status:GetText():find("from ", 1, true), "its giver and where: " .. d.status:GetText())
    local turnins = Specs.TurnIns(Specs.Info(ELEMENTAL))
    T.ok(#turnins > 0)
    T.eq(d.rows[1].itemID, turnins[1][1])
    T.eq(d.rows[1].count:GetText(), ("0 / %d"):format(turnins[1][2]))
    T.eq(shownLink().label:GetText(), "See what each specialization unlocks")
end)

T.test("a learned one has no row; unlearned, the row is back", function()
    scene(225)
    T.ok(specRow(), "a row before learning")
    learn(ELEMENTAL)
    T.eq(specRow(), nil, "no row once learned")
    unlearn(ELEMENTAL)
    T.ok(specRow(), "the row returns when unlearned")
end)

T.test("the card is the route's current step, never a specialization row", function()
    scene(225)
    GT.Pick(specRow())
    learn(ELEMENTAL)
    CP.Panel:Refresh()
    T.eq(specRow(), nil)
    local step
    for _, r in ipairs(GT.ui.drawn) do
        if not (r.specRow or (r.specQuest and not r.current)) then step = r break end
    end
    T.ok(step, "the route has a current step")
    T.ok(GT.ui.details.title:GetText() ~= "Specialization available", "the card is not a spec row")
    T.eq(GT.ui.shown[1].specRow, nil, "no spec row leads")
end)

T.test("the header's learned line opens the preview read only, with a tooltip", function()
    scene(225)
    T.eq(GT.ui.specSwitch:IsShown(), false, "nothing before learning")
    learn(ELEMENTAL)
    CP.Panel:Refresh()
    T.eq(GT.ui.specSwitch:IsShown(), true)
    local tip
    World.set(GameTooltip, "SetOwner", function() end)
    World.set(GameTooltip, "SetText", function(_, text) tip = text end)
    World.set(GameTooltip, "Show", function() end)
    local enter = GT.ui.specSwitch:GetScript("OnEnter")
    T.ok(enter, "a hover tooltip")
    enter(GT.ui.specSwitch)
    T.eq(tip, "See what Elemental Leatherworking unlocks")
    GT.ui.specSwitch:GetScript("OnClick")(GT.ui.specSwitch)
    local f = CP.SpecPreview.ui.frame
    T.eq(f:IsShown(), true, "the preview opened")
    T.eq(CP.SpecPreview.ui.tab, 2, "on the learned one")
    T.eq(f.status:GetText(), "Elemental Leatherworking learned")
end)

-- Choosing --------------------------------------------------------------------------

T.test("the card's link opens the preview; Choose asks first and Cancel changes nothing", function()
    scene(225)
    local f = openWindow()
    T.eq(f.choose.label:GetText(), "Choose Dragonscale")
    f.choose:GetScript("OnClick")(f.choose)
    T.eq(#asked, 1, "a confirmation")
    T.eq(asked[1].title, "Go with Dragonscale Leatherworking?")
    T.eq(asked[1].yes, "Choose Dragonscale Leatherworking")
    T.eq(asked[1].no, "Cancel")
    T.eq(Specs.Picked(LW, "main"), nil, "nothing picked until it is answered")
    asked[1].onYes()
    T.eq(Specs.Picked(LW, "main").spell, DRAGONSCALE, "Choose saves the pick")
    T.eq(CP.charDB.specPicks[LW].main, DRAGONSCALE, "per character, per profession")
    T.eq(lineText(), "Specialization: Dragonscale Leatherworking · not learned yet")
end)

-- Quest steps -------------------------------------------------------------------------

T.test("a pick adds only its quest steps; the route stays the regular one", function()
    scene(225)
    local before = keys(rowsNow())
    Specs.Choose(LW, Specs.Info(DRAGONSCALE))
    local rows = rowsNow()
    -- The quest steps lead (the skill is at the point): the turn-in crafts the data names, then the learn step.
    local quest, rest = 0, {}
    for i, row in ipairs(rows) do
        if row.turnin or row.specQuest or row.questStop then
            T.eq(i, quest + 1, "the quest steps stand together, first")
            quest = i
        else
            rest[#rest + 1] = tostring(row.key)
        end
    end
    local learn = rows[quest]
    T.eq(learn.key, "spec:" .. DRAGONSCALE, "Turn in and learn ends them")
    T.eq(learn.specQuest.spell, DRAGONSCALE)
    for i = 1, quest - 1 do T.eq(rows[i].turnin.spell, DRAGONSCALE, "a turn-in craft") end
    T.eq(rest, before, "every other row as before")
    T.eq(select(2, GT.RowTexts(learn)), "Turn in and learn Dragonscale Leatherworking")
end)

T.test("a pick's turn-ins it can craft come before the learn step, skill-ups counted while not grey", function()
    local guide = CP.Guides[LW]
    -- A recipe still giving points at 225 and one grey there, each making an item.
    local live, grey
    for _, id in ipairs(World.keys(guide.recipes)) do
        local r = guide.recipes[id]
        if r.makes and not live and r.yellow > 230 then live = id end
        if r.makes and not grey and r.grey <= 200 then grey = id end
    end
    T.ok(live and grey, "the guide holds both kinds")
    -- Data/Specializations.lua's shape, its Horde quest asking the two items.
    local items = { { guide.recipes[live].makes, 2 }, { guide.recipes[grey].makes, 1 } }
    World.set(CP, "Specializations", { specs = {
        [ELEMENTAL] = { line = LW, name = "Elemental Leatherworking", group = 5141, skill = 225, level = 40,
            quests = { { side = "A", chain = { { id = 5144, items = { { 7077, 2 } } } } },
                       { side = "H", chain = { { id = 5146, items = items } } } } },
    } })
    scene(225)
    Specs.Choose(LW, Specs.Info(ELEMENTAL))
    local rows = rowsNow()
    T.eq(rows[1].spell, live, "the first turn-in's recipe")
    T.eq(rows[1].crafts, math.ceil(2 / (guide.recipes[live].yield or 1)))
    T.eq(rows[1].from, 225)
    T.ok(rows[1].to > rows[1].from, "an orange turn-in counts its skill-ups")
    T.eq(rows[2].spell, grey)
    T.eq(rows[2].to, rows[2].from, "a grey one gives none")
    T.eq(rows[3].key, "spec:" .. ELEMENTAL, "then Turn in and learn")

    -- Its card: the quest's skill and level, the turn-ins with what the bags hold, nothing to craft.
    CP.GuideTab.FillQuest(rows[3])
    local d = GT.ui.details
    T.eq(d.title:GetText(), "Turn in and learn Elemental Leatherworking")
    T.ok(d.status:GetText():find("Quest · ", 1, true) and d.status:GetText():find("225", 1, true)
        and d.status:GetText():find("level 40", 1, true), d.status:GetText())
    local first = d.rows[1]
    T.eq(first:IsShown(), true)
    T.eq(first.itemID, guide.recipes[live].makes)
    T.eq(first.count:GetText(), "0 / 2")
    T.eq(d.rows[3]:IsShown(), false, "two turn-ins, two lines")
    T.eq(d.sale:GetText(), GT.QUEST_TURNINS)
    T.eq(d.craftAll:IsShown(), false, "nothing to craft on this step")
end)

-- The giver pin on the two cards that name a giver ---------------------------------------

-- Hovers and clicks the card's pin; returns its tooltip lines and the target Waypoint.Place got.
local function pinHover()
    local pin = GT.ui.details.pin
    local lines, placed = {}, nil
    World.set(GameTooltip, "SetText", function(_, text) lines[#lines + 1] = text end)
    World.set(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
    World.set(CP.Waypoint, "Place", function(target) placed = target end)
    pin:GetScript("OnEnter")(pin)
    pin:GetScript("OnClick")(pin)
    return lines, placed
end

T.test("the spec row's card pins the quest giver; the pin tooltip names and a click places it", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(DRAGONSCALE))
    GT.Pick(specRow())
    GT.FillSpec(specRow())
    local d = GT.ui.details
    local want = GT.GiverTarget(Specs.Quest(Specs.Info(DRAGONSCALE)))
    T.ok(want, "the data places a giver")
    T.eq(d.pin:IsShown(), true, "the pin")
    local lines, placed = pinHover()
    T.eq(lines[1], want.name)
    T.eq(lines[2], CP.Waypoint.Describe(want))
    T.eq(lines[3], GT.NAV_CLICK)
    T.eq(placed, want, "the click places the giver")
end)

T.test("the Turn in and learn card pins the quest giver", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(DRAGONSCALE))
    local rows = rowsNow()
    local learn
    for _, row in ipairs(rows) do
        if row.specQuest then learn = row end
    end
    T.ok(learn, "a Turn in and learn row")
    GT.FillQuest(learn)
    T.eq(GT.ui.details.pin:IsShown(), true, "the pin")
    local lines, placed = pinHover()
    T.eq(lines[1], GT.GiverTarget(Specs.Quest(learn.specQuest)).name)
    T.eq(placed, GT.GiverTarget(Specs.Quest(learn.specQuest)))
end)

T.test("no giver placed, no pin; an unpicked row has none either", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(DRAGONSCALE))
    World.set(Specs.Quest(Specs.Info(DRAGONSCALE)), "npcs", nil)
    GT.FillSpec(specRow())
    T.eq(GT.ui.details.pin:IsShown(), false, "the spec card")
    for _, row in ipairs(rowsNow()) do
        if row.specQuest then GT.FillQuest(row) end
    end
    T.eq(GT.ui.details.pin:IsShown(), false, "the quest card")
    Specs.Clear(LW, "main")
    GT.FillSpec(specRow())
    T.eq(GT.ui.details.pin:IsShown(), false, "an available row")
end)

-- The first step of the rows `rows` that crafts, as the simulator and Next up read the current step.
local function firstCraft(rows)
    for _, row in ipairs(rows) do
        if row.spell and row.recipe and not row.side and not (row.rank or row.train) then return row end
    end
end

T.test("after a pick the turn-in craft is the current step, and Next up and the All mode card name it", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    local live = CP.Plan.Current()
    local rows = GT.RowsOf(live)
    local cur = firstCraft(rows)
    T.ok(cur and cur.turnin, "the first craft is a turn-in")
    T.eq(cur.recipe.name, "Wild Leather Vest", "the quest's first turn-in")
    local marked = {}
    for _, row in ipairs(rows) do
        if row.current then marked[#marked + 1] = tostring(row.key) end
    end
    T.eq(marked, { cur.key }, "the turn-in alone carries the current mark")
    local st = CP.charDB.nextStep and CP.charDB.nextStep[LW]
    T.eq(st and st.spell, cur.spell, "Next up's step is the turn-in")
    T.eq(st and st.crafts, cur.crafts)
    local card = GT.Card(live)
    T.eq(card.step, ("%s  %d-%d"):format(cur.recipe.name, cur.from, cur.to), "All mode's card")
    T.eq(card.crafts, cur.crafts)
end)

-- What Next up says for Leatherworking: its line and hover tip.
local function nextUp()
    World.set(CP.GatherList, "nextOpen", true)
    local lines = CP.GatherList.NextLines()
    for i, l in ipairs(lines) do
        if l.text == CP.Guides[LW].name and lines[i + 1] then return lines[i + 1] end
    end
end

-- The launcher tooltip's line for Leatherworking: left and right.
local function launcherLine()
    local out = {}
    local tip = { AddLine = function() end }
    function tip.AddDoubleLine(_, left, right)
        if left:find("^" .. CP.Guides[LW].name) then out = { left, right } end
    end
    CP.Launcher.Steps(tip)
    return out[1], out[2]
end

-- A Tribal pick with both turn-ins (Wild Leather Vest and Helmet) in the bags.
local function tribalHeld(level)
    scene(225, nil, nil, level)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    CP.Plan.Current()
    CraftWorld.SetBag(8211, 1)
    CraftWorld.SetBag(8214, 1)
    T.advance(0.5)
    CP.Panel:Refresh()
    return CP.Plan.Current()
end

T.test("a pick at a skill capped at the point: the rank comes first, then the turn-ins lead", function()
    scene(225, nil, nil, 60, 225)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    local live = CP.Plan.Current()
    local rows = GT.RowsOf(live)
    local rank, craft, marked = nil, nil, {}
    for i, row in ipairs(rows) do
        if row.rank and row.capped and not rank then rank = i end
        if row.turnin and not craft then craft = i end
        if row.turnin and row.current then marked[#marked + 1] = tostring(row.key) end
    end
    T.ok(rank, "the rank that holds the skill at 225")
    T.eq(rows[rank].rank.name, "Artisan Leatherworking")
    T.ok(craft and rank < craft, ("the rank (row %s) before the turn-ins (row %s)"):format(tostring(rank), tostring(craft)))
    for i = 1, rank - 1 do
        T.ok(not (rows[i].train and rows[i].questStop), "no quest stop ahead of the rank: " .. tostring(rows[i].key))
    end
    T.eq(marked, {}, "a capped turn-in is not the current step")
    local st = CP.charDB.nextStep[LW]
    T.eq(st.rank and st.rank.name, "Artisan Leatherworking", "Next up's step is the rank")
    local card = GT.Card(live)
    T.eq(card.step, CP.Guide.StopText({ rank = rows[rank].rank }), "All mode's card names the rank")
    local left = launcherLine()
    T.eq(left, ("%s 225: %s"):format(CP.Guides[LW].name, card.step), "the launcher names it")

    -- Trained: the turn-in leads on every surface.
    CraftWorld.SetSkill(LW, 225, 300)
    T.advance(0.5)
    live = CP.Plan.Current()
    rows = GT.RowsOf(live)
    local cur = firstCraft(rows)
    T.ok(cur and cur.turnin and cur.current, "the turn-in is the current step")
    T.eq(CP.charDB.nextStep[LW].spell, cur.spell, "Next up names it")
end)

T.test("every turn-in held: Turn in and learn is the current step on every surface", function()
    local live = tribalHeld()
    local name = "Turn in and learn Tribal Leatherworking"
    local rows = GT.RowsOf(live)
    local learn, marked = nil, {}
    for _, row in ipairs(rows) do
        T.ok(not row.turnin, "no turn-in craft left: " .. tostring(row.key))
        if row.specQuest then learn = row end
        if row.current then marked[#marked + 1] = tostring(row.key) end
    end
    T.ok(learn, "Turn in and learn stays")
    T.eq(rows[1], learn, "it leads the list")
    T.eq(marked, { learn.key }, "it alone carries the current mark")
    T.eq(GT.ui.details.title:GetText(), name, "the card shows it")

    local st = CP.charDB.nextStep[LW]
    T.eq(st.specQuest, TRIBAL, "the saved step is the quest")
    T.eq(st.spell, nil, "not a craft")
    local line = nextUp()
    T.eq(line and line.text, name, "Next up names it")
    local tip = table.concat(line and line.tip or {}, " / ")
    T.ok(tip:find("from ", 1, true), "and its giver and where: " .. tip)

    local card = GT.Card(live)
    T.eq(card.step, name, "All mode's card names it")
    T.eq(card.goLabel, "Go to quest giver", "and its button goes to the giver")
    T.ok(card.need and card.need:find("from ", 1, true), tostring(card.need))
    T.eq(card.spell, nil, "nothing to craft")

    local left, right = launcherLine()
    T.eq(left, ("%s 225: %s"):format(CP.Guides[LW].name, name), "the launcher names it")
    T.ok(right and right:find("from ", 1, true), tostring(right))
end)

T.test("held turn-ins the level can't hand in yet: the route leads and every surface names its step", function()
    local live = tribalHeld(30)
    local rows = GT.RowsOf(live)
    local cur = firstCraft(rows)
    T.eq(cur.current, true, "the route's step is current")
    for _, row in ipairs(rows) do
        if row.specQuest then T.ok(not row.current, "the learn step waits") end
    end
    T.eq(CP.charDB.nextStep[LW].spell, cur.spell, "Next up names the route's step")
    T.eq(GT.ui.details.title:GetText(), cur.recipe.name, "the card shows the route's step")
    T.eq(GT.Card(live).step, ("%s  %d-%d"):format(cur.recipe.name, cur.from, cur.to), "All mode's card")
end)

T.test("held turn-ins and a level-up to the quest's level: Next up and the launcher name the learn step", function()
    tribalHeld(30)
    MapWorld.SetLevel(60)
    T.advance(0.2)
    local name = "Turn in and learn Tribal Leatherworking"
    T.eq(CP.charDB.nextStep[LW].specQuest, TRIBAL, "the saved step is the quest")
    local line = nextUp()
    T.eq(line and line.text, name, "Next up names it")
    local left = launcherLine()
    T.eq(left, ("%s 225: %s"):format(CP.Guides[LW].name, name), "the launcher names it")
end)

T.test("a turn-in no recipe makes still short: the route leads and the card shows its step", function()
    -- Dragonscale's own turn-ins held; its Worn Dragonscale (a drop) is not.
    scene(225)
    Specs.Choose(LW, Specs.Info(DRAGONSCALE))
    CP.Plan.Current()
    CraftWorld.SetBag(8203, 2)
    CraftWorld.SetBag(8204, 2)
    T.advance(0.5)
    CP.Panel:Refresh()
    local live = CP.Plan.Current()
    local rows = GT.RowsOf(live)
    local cur = firstCraft(rows)
    T.ok(cur and not cur.turnin, "no turn-in craft left")
    T.eq(cur.current, true, "the route's step is current")
    T.eq(CP.charDB.nextStep[LW].spell, cur.spell, "Next up names it")
    T.eq(GT.ui.details.title:GetText(), cur.recipe.name, "the card shows it")
end)

T.test("a turn-in's made material the player can't make yet is trained before the turn-in", function()
    local guide = CP.Guides[LW]
    -- A turn-in made from a made material (guide.prep), the maker left unknown.
    local turnin, maker
    for _, id in ipairs(World.keys(guide.recipes)) do
        local r = guide.recipes[id]
        for _, pair in ipairs(r.makes and r.learn <= 225 and r.reagents or {}) do
            local m = guide.prep[pair[1]]
            if not turnin and m and guide.recipes[m].src == "trainer" then turnin, maker = id, m end
        end
    end
    T.ok(turnin, "the guide holds such a recipe")
    local known = {}
    for _, id in ipairs(World.keys(guide.recipes)) do
        local r = guide.recipes[id]
        if r.src == "trainer" and (r.learn or 1) <= 225 and id ~= maker then known[#known + 1] = id end
    end
    World.set(CP, "Specializations", { specs = {
        [ELEMENTAL] = { line = LW, name = "Elemental Leatherworking", group = 5141, skill = 225, level = 40,
            quests = { { chain = { { id = 5146, items = { { guide.recipes[turnin].makes, 1 } } } } } } },
    } })
    scene(225, nil, known)
    Specs.Choose(LW, Specs.Info(ELEMENTAL))
    local rows = rowsNow()
    local stop, craft
    for i, row in ipairs(rows) do
        for _, id in ipairs(row.train and row.train.spells or {}) do
            if id == maker and not stop then stop = i end
        end
        if row.turnin and not craft then craft = i end
    end
    T.ok(craft, "the turn-in craft")
    T.ok(stop and stop < craft, ("%s is trained first"):format(guide.recipes[maker].name))
    T.eq(rows[stop].questStop.spell, ELEMENTAL, "a quest step")
end)

T.test("a Tribal pick steps through every turn-in, and the guide trains the material they need first", function()
    local guide = CP.Guides[LW]
    local CURED, CURED_HIDE, VEST, HELMET = 10482, 8172, 8211, 8214
    -- Cured Thick Hide gives no points, so only the quest keeps it in the guide.
    T.ok(guide.recipes[CURED], "the guide holds Cured Thick Hide")
    T.eq(guide.prep[CURED_HIDE], CURED, "and makes the hide on demand with it")
    T.eq(guide.recipes[CURED].turnin, true, "marked as kept for the quest")
    T.ok(not guide.recipes[CURED].step, "never a step")
    local known = {}
    for _, id in ipairs(World.keys(guide.recipes)) do
        local r = guide.recipes[id]
        if r.src == "trainer" and (r.learn or 1) <= 225 and id ~= CURED then known[#known + 1] = id end
    end
    scene(225, nil, known)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    local made, stop, craft = {}, nil, nil
    for i, row in ipairs(rowsNow()) do
        if row.turnin then
            made[row.recipe.makes] = true
            craft = craft or i
        end
        for _, id in ipairs(row.train and row.train.spells or {}) do
            if id == CURED and not stop then stop = i end
        end
    end
    T.eq(made[VEST], true, "Wild Leather Vest is a turn-in step")
    T.eq(made[HELMET], true, "Wild Leather Helmet is a turn-in step")
    T.ok(stop and craft and stop < craft, "Cured Thick Hide is trained before the turn-in crafts")
end)

T.test("the Shop list holds a pick's turn-in materials, as the saved needs do", function()
    local WILDVINE = 8153
    local function shopNeed(item)
        for _, m in ipairs((CP.ShopTab.RowsFor(CP.Plan.Current()))) do
            if m.itemID == item then return m.need end
        end
        return 0
    end
    scene(225)
    local before = shopNeed(WILDVINE)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    -- Wild Leather Vest and Wild Leather Helmet take two Wildvine each; the route itself is unchanged.
    T.eq(shopNeed(WILDVINE), before + 4)
    T.eq(CP.charDB.gatherNeeds[LW][WILDVINE], shopNeed(WILDVINE), "the saved needs to 300 agree")
end)

T.test("the data file's specializations read as the guide's: groups, quests per side, a chain's turn-ins", function()
    local BS, ENG, WEAPON, SWORD, GNOMISH, GOBLIN = 164, 202, 9787, 17039, 20219, 20222
    World.set(CP, "Specializations", { specs = {
        [WEAPON] = { line = BS, name = "Weaponsmith", group = 5283, skill = 200, level = 40,
            quests = { { side = "H", chain = { { id = 5302, items = { { 3853, 4 } } } } } } },
        [SWORD] = { line = BS, name = "Master Swordsmith", parent = WEAPON },
        [GNOMISH] = { line = ENG, name = "Gnomish Engineer", group = 3638, skill = 200, level = 30,
            quests = { { side = "H", chain = { { id = 3642, items = { { 11282, 1 } } },
                                               { id = 3643, items = { { 10559, 6 }, { 11282, 1 } } } } } } },
        [GOBLIN] = { line = ENG, name = "Goblin Engineer", group = 3638, skill = 200, level = 30,
            quests = { { chain = { { id = 3639, items = { { 10559, 4 } } } } } } },
    } })
    MapWorld.begin({ zone = DUROTAR, level = 60, side = "Horde" })
    T.eq(#Specs.InGroup(BS, "main"), 1)
    local sword = Specs.InGroup(BS, "master")[1]
    T.eq({ sword.spell, sword.after }, { SWORD, WEAPON }, "a school asks the specialization before it")
    T.eq(Specs.Point(BS, "master"), 200, "at the main group's point")
    T.eq(Specs.Info(GNOMISH).quests.H, 3643, "the chain's last quest")
    T.eq(Specs.TurnIns(Specs.Info(GNOMISH)), { { 11282, 2 }, { 10559, 6 } }, "every quest of the chain, each item once")
    T.eq(Specs.Info(GOBLIN).quests.A, 3639, "a quest with no side serves both")
    T.eq(Specs.Level(ENG, "main"), 30)
    World.patch("C_SpellBook.IsSpellKnown", function(id) return id == WEAPON end)
    World.patch("IsPlayerSpell", function(id) return id == WEAPON end)
    local rows = Specs.Rows(BS, 150)
    T.eq(#rows, 1, "Weaponsmith held: its row is gone, the schools' row stays")
    T.eq({ rows[1].group, rows[1].text, rows[1].at }, { "master", "Specialization available", 200 })
    World.patch("C_SpellBook.IsSpellKnown", function() return false end)
    World.patch("IsPlayerSpell", function() return false end)
    T.eq(#Specs.Rows(BS, 150), 1, "the schools wait for Weaponsmith")
end)

-- Learned and unlearned ---------------------------------------------------------------

T.test("learning says so, replans, and drops the quest step", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(ELEMENTAL))
    local planned = CP.Plan.Current()
    learn(ELEMENTAL)
    T.eq(texts(), { "Elemental Leatherworking learned. The guide now plans with Elemental Leatherworking "
        .. "recipes where they're cheaper." })
    T.eq(asked[1].yes, "OK")
    T.eq(asked[1].no, false, "one button")
    T.ok(CP.Plan.Current() ~= planned, "a new plan")
    T.eq(CP.Professions.SpecKey(CP.Guides[LW]), tostring(ELEMENTAL), "planned with Elemental")
    for _, row in ipairs(rowsNow()) do T.ok(not row.specQuest, "no quest step once learned") end
    T.eq(Specs.Picked(LW, "main"), nil, "the pick has served")
end)

T.test("learning a specialization never picked says so too", function()
    scene(225)
    learn(TRIBAL)
    T.eq(texts(), { "Tribal Leatherworking learned. The guide now plans with Tribal Leatherworking "
        .. "recipes where they're cheaper." })
end)

T.test("learning another than the pick clears the pick and says so", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    learn(ELEMENTAL)
    T.eq(texts(), { "Elemental Leatherworking learned. The guide now plans with Elemental Leatherworking "
        .. "recipes where they're cheaper. Your Tribal Leatherworking pick is cleared." })
    T.eq(Specs.Picked(LW, "main"), nil)
    T.eq(specRow(), nil, "no row once learned")
    T.eq(GT.ui.spec:GetText(), "Elemental Leatherworking")
end)

T.test("unlearning says so and the choice comes back", function()
    scene(225, { ELEMENTAL })
    unlearn(ELEMENTAL)
    T.eq(texts(), { "Elemental Leatherworking unlearned. The guide is back to regular recipes." })
    T.eq(CP.Professions.SpecKey(CP.Guides[LW]), "", "planned without it")
    T.eq(lineText(), "Specialization available")
end)

T.test("a specialization learned before the first load shows no popup", function()
    scene(250, { ELEMENTAL })
    T.eq(#asked, 0, "no popup at login")
    T.eq(specRow(), nil, "no row once learned")
    for _, row in ipairs(rowsNow()) do T.ok(not row.specQuest, "no quest step") end
end)

T.test("a learned specialization wins over a pick left from before", function()
    scene(250)
    CP.charDB.specPicks = { [LW] = { main = TRIBAL } }
    held[ELEMENTAL] = true
    Specs.Forget()
    T.fire("PLAYER_ENTERING_WORLD", false, false)
    T.eq(#asked, 0, "quiet")
    T.eq(Specs.Picked(LW, "main"), nil, "the stale pick goes")
end)

-- The header ------------------------------------------------------------------------

T.test("the header names a learned specialization in the card's secondary ink, never a pick", function()
    scene(225)
    Specs.Choose(LW, Specs.Info(ELEMENTAL))
    T.eq(GT.ui.spec:IsShown(), false, "a pick shows nothing")
    local extra = GT.ui.headerExtra or 0
    local ink
    local paint = GT.ui.spec.SetTextColor
    World.set(GT.ui.spec, "SetTextColor", function(self, r, g, b, ...)
        ink = { r, g, b }
        return paint(self, r, g, b, ...)
    end)
    learn(ELEMENTAL)
    CP.Panel:Refresh()
    T.eq(GT.ui.spec:IsShown(), true)
    T.eq(GT.ui.spec:GetText(), "Elemental Leatherworking")
    local want = CP.Style.color.label
    T.eq(ink, { want[1], want[2], want[3] }, "the label ink, #c2b59e without Daylight UI's colours")
    T.ok(GT.ui.headerExtra > extra, "the skill bar and the list move down a line")
end)
