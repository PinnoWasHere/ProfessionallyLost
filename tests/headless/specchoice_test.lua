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

-- A Horde Leatherworker at `rank` holding `spells`, the guide window showing its One view.
local function scene(rank, spells)
    held = {}
    for _, s in ipairs(spells or {}) do held[s] = true end
    asked = {}
    MapWorld.begin({ zone = DUROTAR, level = 60, side = "Horde" })
    DaylightWorld.begin({ plugin = true })
    World.set(DaylightUI.Widgets, "Ask", function(spec) asked[#asked + 1] = spec end)
    CraftWorld.begin({ professions = { [LW] = { rank = rank, max = 300 } } })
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

T.test("a learned one reads learned and its link names it", function()
    scene(225)
    learn(ELEMENTAL)
    T.eq(lineText(), "Elemental Leatherworking learned")
    T.eq(select(3, GT.RowTexts(specRow())), "", "no quest level once learned")
    GT.Pick(specRow())
    T.eq(shownLink().label:GetText(), "See what Elemental Leatherworking unlocks")
end)

-- Choosing --------------------------------------------------------------------------

T.test("the card's link opens the preview; Choose asks first and Cancel changes nothing", function()
    scene(225)
    local f = openWindow()
    T.eq(f.choose.label:GetText(), "Choose Dragonscale Leatherworking")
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
        if row.turnin or row.specQuest then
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
    T.eq(#rows, 2, "Weaponsmith held: a second row for the schools")
    T.eq({ rows[1].text, rows[1].at }, { "Weaponsmith learned", 200 })
    T.eq({ rows[2].text, rows[2].at }, { "Specialization available", 200 })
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
    T.eq(lineText(), "Elemental Leatherworking learned")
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
    T.eq(lineText(), "Elemental Leatherworking learned")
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
