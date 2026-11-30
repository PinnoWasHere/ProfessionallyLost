-- The "No More Trainer Recipes" marker (owner, 2026-11-29): a line in the Single view's step list
-- before the first step after which no step, "or" row or extra needs a trainer. It is never a
-- step: no pick, no pin, and the rows Next up, Buy for guide and the counts read leave it out.
-- The owner's Leatherworking: Wicked Leather Gauntlets 235-263 with the trainer recipes Nightscape
-- Boots and Rugged Armor Kit as "or" rows, then Chimeric Gloves, Runic Leather Headband and Storm
-- Gauntlets, all vendor patterns. The marker stands just above 263-270.

local CP = ProfLost
local GT = CP.GuideTab
local LW, ALCHEMY = 165, 171
local WICKED, CHIMERIC, RUNIC, STORM = 19049, 19053, 19082, 16661
local NIGHTSCAPE, RUGGED_KIT = 10558, 19058
local STONESCALE, DETECT_DEMON = 17551, 11478

local function step(spell, from, to)
    return { spell = spell, from = from, to = to, crafts = to - from, cost = 0 }
end

local function live(prof, plan, learned, skill, sides)
    local recipes = {}
    for id in pairs(learned) do recipes[#recipes + 1] = { id = id, learned = true, craftable = 0 } end
    return { guide = CP.Guides[prof], learned = learned, recipes = recipes, plan = plan, sides = sides or {},
             alias = {}, dead = {}, prof = { id = prof, skill = skill, max = 300 } }
end

local function side(spell, learned, more)
    return { spell = spell, recipe = CP.Guides[LW].recipes[spell], learned = learned, crafts = 10, more = more }
end

-- The owner's plan at 235, both trainer recipes known.
local function ownerLive()
    local learned = { [NIGHTSCAPE] = true, [RUGGED_KIT] = true }
    local plan = { step(WICKED, 235, 263), step(CHIMERIC, 263, 270), step(RUNIC, 270, 295), step(STORM, 295, 300) }
    return live(LW, plan, learned, 235, { [1] = side(NIGHTSCAPE, true, { side(RUGGED_KIT, true) }) })
end

local function texts(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.marker then
            out[#out + 1] = (select(2, GT.RowTexts(row)))
        elseif row.supplement then
            out[#out + 1] = "extra " .. row.supplement.name
        else
            local range, name = GT.RowTexts(row)
            out[#out + 1] = (row.side and "or" or range) .. " " .. name
        end
    end
    return table.concat(out, " / ")
end

local function markerIn(rows)
    for i, row in ipairs(rows) do
        if row.marker then return i end
    end
end

T.test("the owner's Leatherworking plan puts the marker above 263-270", function()
    local rows = GT.RowsOf(ownerLive())
    local shown, before = GT.WithMarker(rows)
    local s = texts(shown)
    T.ok(s:find("or Rugged Armor Kit / " .. GT.NO_TRAINER.text .. " / 263-270 Chimeric Gloves", 1, true), s)
    T.eq(before and before.spell, CHIMERIC, "the marker stands before Chimeric Gloves")
    T.eq(#shown, #rows + 1, "one marker")
    T.ok(markerIn(rows) == nil, "the step rows carry no marker")
end)

T.test("a trainer recipe to the end: no marker", function()
    local plan = { step(STONESCALE, 250, 255), step(DETECT_DEMON, 255, 300) }
    local rows = GT.RowsOf(live(ALCHEMY, plan, { [STONESCALE] = true, [DETECT_DEMON] = true }, 250))
    local shown, before = GT.WithMarker(rows)
    T.eq(#shown, #rows, texts(shown))
    T.ok(before == nil and markerIn(shown) == nil, texts(shown))
end)

T.test("a trainer \"or\" row or extra under the last step keeps the marker away", function()
    local learned = { [NIGHTSCAPE] = true }
    local plan = { step(WICKED, 235, 263), step(STORM, 263, 300) }
    local rows = GT.RowsOf(live(LW, plan, learned, 235, { [2] = side(NIGHTSCAPE, true) }))
    T.ok(markerIn((GT.WithMarker(rows))) == nil, texts(rows))

    -- An extra on a trainer recipe under the current step: the marker stands after it.
    rows = GT.RowsOf(live(LW, plan, {}, 235))
    table.insert(rows, 2, { supplement = { name = "Nightscape Boots" }, key = "x", recipe = CP.Guides[LW].recipes[NIGHTSCAPE] })
    local shown = GT.WithMarker(rows)
    T.eq(markerIn(shown), 3, texts(shown))
end)

T.test("a train visit counts as a trainer; a pattern stop does not", function()
    T.eq(GT.UsesTrainer({ train = { pattern = false, recipes = {} } }), true)
    T.eq(GT.UsesTrainer({ train = { pattern = true, recipes = {} } }), false)
    T.eq(GT.UsesTrainer({ rank = { kind = "trainer" } }), true)
    T.eq(GT.UsesTrainer({ rank = { kind = "book" } }), false)
    T.eq(GT.UsesTrainer({ recipe = CP.Guides[LW].recipes[RUGGED_KIT] }), true)
    T.eq(GT.UsesTrainer({ recipe = CP.Guides[LW].recipes[WICKED] }), false)
end)

-- Scenes ----------------------------------------------------------------------------------------

local function known(prof, rank)
    local out = {}
    for id, r in pairs(CP.Guides[prof].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= rank then out[#out + 1] = id end
    end
    return out
end

-- `prof` at `rank`, Gather it yourself as `collect`, the guide window open on the Single view.
local function scene(prof, rank, collect)
    MapWorld.begin({ zone = 1417, level = 60, side = "Horde" })
    CraftWorld.begin({ professions = { [prof] = { rank = rank, max = 300, known = known(prof, rank) } } })
    World.set(CP.db, "collect", collect)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.set(CP.charDB, "lastPlan", nil)
    World.set(CP.charDB, "committed", nil)
    CP.Plan.Invalidate()
    CraftWorld.Open(prof)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
end

local function close()
    CP.Panel.frame:Hide()
    CraftWorld.Close()
end

-- The marker stands where the rule puts it: every row after it needs no trainer, and the row
-- before it does (or it heads the list).
local function placed(shown)
    local at = markerIn(shown)
    if not at then return nil end
    for i = at + 1, #shown do
        T.ok(not GT.UsesTrainer(shown[i]), "after the marker: " .. texts({ shown[i] }))
    end
    if at > 1 then
        local trainer = false
        for i = 1, at - 1 do trainer = trainer or GT.UsesTrainer(shown[i]) end
        T.ok(trainer, "a trainer row stands above the marker")
    end
    return at
end

for _, collect in ipairs({ true, false }) do
    local mode = collect and "Level-as-you-go" or "Buy"
    -- Alchemy's Level-as-you-go route trains to the end; its Buy route ends on Greater Dreamless
    -- Sleep Potion, a vendor recipe, so the marker stands before that step.
    T.test(mode .. ": Leatherworking and Alchemy from 1 draw the marker where the rule puts it", function()
        scene(LW, 1, collect)
        local shown = GT.ui.shown or {}
        local at = placed(shown)
        T.ok(at ~= nil, "a marker: " .. texts(shown))
        T.eq(#shown, #GT.ui.drawn + (at and 1 or 0), "the marker is the only row the list adds")
        T.ok(markerIn(GT.ui.rows) == nil and markerIn(GT.ui.drawn) == nil, "the rows read elsewhere carry none")
        close()

        scene(ALCHEMY, 1, collect)
        shown = GT.ui.shown or {}
        if collect then T.ok(markerIn(shown) == nil, "Alchemy: " .. texts(shown)) end
        placed(shown)
        close()
    end)
end

T.test("the marker takes no pick: clicking it does nothing, the selection and Buy's row hold", function()
    scene(LW, 1, true)
    local shown = GT.ui.shown or {}
    local at = markerIn(shown)
    T.ok(at ~= nil, texts(shown))
    if not at then return close() end
    local key = GT.PickKey()
    local selected = GT.Selected(GT.ui.live, true)
    local b = CreateFrame("Button", nil, GT.ui.scroll)
    b:SetSize(300, GT.RowHeight())
    GT.PaintRow(b, shown[at])
    T.eq(b.name:GetText(), CP.Gradient(GT.NO_TRAINER.text), "the text in ProfLost's gradient")
    T.ok(not b.pin:IsShown(), "no pin")
    T.ok(b.markerGlow == true, "it shines")
    b:GetScript("OnClick")(b)
    T.advance(1)
    T.eq(GT.PickKey(), key, "the pick holds")
    T.eq(GT.Selected(GT.ui.live, true), selected, "Buy for guide's row holds")
    T.ok(GT.Selected(GT.ui.live, true) and not GT.Selected(GT.ui.live, true).marker, "never the marker")

    -- The pooled button drawn for a step again drops the shine and lays out as a step.
    local row = GT.ui.drawn[1]
    GT.PaintRow(b, row)
    T.ok(b.markerGlow == nil, "the shine stops")
    T.eq(b.name:GetText(), select(2, GT.RowTexts(row)), "a step row again")
    close()
end)

T.test("Steps shown counts steps: the marker adds its row only when it stands among them", function()
    scene(LW, 240, true)
    local rows, before = GT.ui.rows, GT.ui.markerRow
    T.ok(before ~= nil, texts(GT.ui.shown or {}))
    if not before then return close() end
    -- The step the marker stands before, counted as Steps shown counts.
    local n = 0
    for _, row in ipairs(rows) do
        if not row.side then n = n + 1 end
        if row == before then break end
    end
    World.set(CP.db, "guideSteps", n - 1)
    local short = GT.ListHeight()
    World.set(CP.db, "guideSteps", n)
    local long = GT.ListHeight()
    local sides = 0
    for i, row in ipairs(rows) do
        if row == before then
            local j = i + 1
            while rows[j] and rows[j].side do sides, j = sides + 1, j + 1 end
        end
    end
    T.eq(long - short, (2 + sides) * GT.RowHeight(), "the step, its \"or\" rows and the marker")
    close()
end)

T.test("the marker's text fits one row at the window's width", function()
    scene(LW, 1, true)
    local C, P = GT.COLUMNS, CP.Panel
    local room = P.WIDTH - 2 * P.BODY_PAD - C.list - C.left - C.edge
    T.ok(CP.Style.Measure(GT.NO_TRAINER.text, "body") <= room,
        ("%d px of text in %d px"):format(CP.Style.Measure(GT.NO_TRAINER.text, "body"), room))
    close()
end)
