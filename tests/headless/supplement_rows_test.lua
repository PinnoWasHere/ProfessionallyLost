-- Extras under the current step in the guide window (owner, 2026-11-28; docs/specs/supplement-rows.md,
-- board Guide18): a row right under the step for each extra Plan.Supplement offers, a click that shows
-- its card and changes nothing, Open until the window has its recipe selected and Craft after, a
-- 10 s circle when it appears that a /reload does not replay, and "Guide Required" on the stock it
-- uses. Available Skill Ups is gone.
-- Leatherworking 160: Green Leather Bracers is the current step; 48 spare Heavy Leather make 3 Dusky
-- Bracers, which also need Black Dye and Rune Thread from a vendor.

local CP = ProfLost
local GT = CP.GuideTab
local W = CP.Window
local LW = 165
local SKILL = 160
local GREEN_BRACERS, DUSKY = 3776, 9201
local HEAVY, BLACK_DYE, RUNE_THREAD = 4234, 2325, 4291
local PER_DUSKY = 16

local function known(skill)
    local out = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= skill then out[#out + 1] = id end
    end
    return out
end

local function need(item) return CP.Impromptu.Needs()[item] or 0 end

-- The guide window on Leatherworking at SKILL, its profession window open. `daylight` starts
-- Daylight UI at API 1.9 with a GlowAround that records into the list it answers.
local function scene(daylight)
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    local calls = {}
    if daylight then
        DaylightWorld.begin({ minor = 9 })
        World.set(DaylightWorld.state.addon.API, "GlowAround", function(frame, on, opts)
            calls[#calls + 1] = { frame = frame, on = on, style = opts and opts.style }
            return true
        end)
    end
    CraftWorld.begin({ professions = { [LW] = { rank = SKILL, max = 225, known = known(SKILL) } }, bags = {} })
    World.set(CP.db, "collect", false)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        W.CancelPick()
        CP.Crafting.Stop()
    end)
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    return calls
end

-- `spare` crafts of Heavy Leather beyond what the plans need, and a redraw.
local function spare(crafts)
    CraftWorld.SetBag(HEAVY, need(HEAVY) + crafts * PER_DUSKY)
    T.advance(1)
    CP.Panel:Refresh()
end

local function extras()
    local out = {}
    for _, row in ipairs(GT.ui.drawn or {}) do
        if row.supplement then out[#out + 1] = row end
    end
    return out
end

local function indexOf(key)
    for i, row in ipairs(GT.ui.drawn or {}) do
        if row.key == key then return i end
    end
end

local function currentIndex()
    for i, row in ipairs(GT.ui.drawn or {}) do
        if row.current and not row.side and not row.supplement then return i end
    end
end

-- Every row but the extras, as text, to show nothing else moved.
local function plain()
    local out = {}
    for _, row in ipairs(GT.ui.drawn or {}) do
        if not row.supplement then out[#out + 1] = ("%s %s-%s x%s"):format(tostring(row.spell), tostring(row.from), tostring(row.to), tostring(row.crafts)) end
    end
    return table.concat(out, "; ")
end

-- A step row button as the list paints it.
local function painted(row)
    local b = CreateFrame("Button", nil, GT.ui.scroll)
    b:SetSize(300, GT.RowHeight())
    GT.PaintRow(b, row)
    return b
end

local function click(b) b:GetScript("OnClick")(b) end

local function stepRow()
    return GT.ui.drawn[currentIndex()]
end

T.test("spare stock puts an extra right under the current step; none without it; nothing else moves", function()
    scene()
    T.eq(#extras(), 0, "no spare stock: no extra rows")
    local before = plain()
    spare(3)
    local list = extras()
    T.eq(#list, 1, "one extra")
    local x = list[1]
    if not x then return end
    T.eq(x.supplement.guideID, DUSKY, "Dusky Bracers")
    T.eq(indexOf(x.key), currentIndex() + 1, "right under the current step")
    T.eq(GT.ui.drawn[currentIndex()].spell, GREEN_BRACERS, "the step is still Green Leather Bracers")
    T.eq(CP.GuideTab.ExtraInfo(x.supplement), "x3 · your 48 Heavy Leather", "the grey info")
    local b = painted(x)
    T.eq(b.name:GetText(), "Dusky Bracers", "the recipe name")
    T.eq(b.extraInfo:GetText(), "x3 · your 48 Heavy Leather")
    T.ok(b.extraInfo:IsShown() and b.extraIcon:IsShown() and b.arrow:IsShown(), "arrow, item icon and info show")
    T.ok(not b.orText:IsShown(), "no \"or\"")
    T.eq(b.info:GetText(), "", "nothing in the info column")
    T.eq(plain(), before, "every other row is as it was")

    -- The same button drawn for a plain step loses the extra's parts.
    GT.PaintRow(b, stepRow())
    T.ok(not b.extraInfo:IsShown() and not b.extraIcon:IsShown() and not b.arrow:IsShown(), "a plain step shows none of them")
    T.eq(b.name:GetText(), "Green Leather Bracers")

    -- Steps shown counts the extra with its step.
    local h = 0
    for i = 1, currentIndex() + 1 do h = h + GT.RowHeight(GT.ui.drawn[i]) end
    World.set(CP.db, "guideSteps", currentIndex())
    T.ok(GT.ListHeight() >= h, "the list holds the extra with its step")
end)

T.test("a click on an extra shows its card and changes nothing", function()
    scene()
    spare(3)
    local x = extras()[1]
    if not x then return T.ok(false, "an extra") end
    local plan, picked = plain(), W.Selected(LW)
    click(painted(x))
    T.advance(1)
    local d = GT.ui.details
    T.ok(d:IsShown(), "the card shows")
    T.eq(d.title:GetText(), "Dusky Bracers")
    T.eq(d.status:GetText(), "Extra for this step  ·  x3  ·  ~3 points  ·  buy 3 Black Dye, 6 Silken Thread",
        "what it is, what it gives and what it costs")
    T.eq(d.sale:GetText(), "Each craft takes a Green Leather Bracers off this step. The step's end and every later step stay as they are.")
    local counts = {}
    for _, line in ipairs(d.rows) do
        if line:IsShown() then counts[line.itemID] = { line.count:GetText(), line.tag:GetText(), line.done:IsShown() } end
    end
    T.eq(counts[HEAVY] and counts[HEAVY][3], true, "the stock is held: ticked")
    T.eq(counts[BLACK_DYE] and counts[BLACK_DYE][2], "buy 3", "the vendor goods to buy")
    T.eq(plain(), plan, "the plan holds")
    T.eq(W.Selected(LW), picked, "the profession window's selection holds")
    CP.GuideTab.FillExtra(x)
    T.eq(d.title:GetText(), "Dusky Bracers", "FillExtra draws the same card")
    T.ok(not GT.Follow(DUSKY), "the window landing on its recipe keeps the extra picked")
    T.eq(CP.charDB.guidePicks[LW], x.key)
    T.eq(d.craftAll.label:GetText(), "Open", "its recipe is not selected: Open")
    T.ok(not d.craftOne:IsShown() and not d.craftAvail:IsShown(), "one button")

    -- No stock left, no extra: the pick goes back to the step.
    CraftWorld.SetBag(HEAVY, need(HEAVY))
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(#extras(), 0, "the stock sold, the row goes")
    T.eq(d.title:GetText(), "Green Leather Bracers", "the card shows the step")
    T.eq(plain(), plan, "and the plan holds")
end)

T.test("Open selects the extra's recipe; Craft only once it is selected and the bags make it", function()
    scene()
    spare(3)
    local x = extras()[1]
    if not x then return T.ok(false, "an extra") end
    click(painted(x))
    T.advance(1)
    local b = GT.ui.details.craftAll
    T.eq(b.label:GetText(), "Open")
    T.ok(b.cpOn == true, "Open is on")
    click(b)
    T.advance(1)
    T.ok(W.IsSelected(LW, DUSKY, DUSKY), "Open selected Dusky Bracers in the profession window")
    T.eq(b.label:GetText(), "Craft", "selected: Craft")
    T.ok(b.cpOn == false, "the bags lack the vendor goods: greyed")
    T.ok((b.tip or ""):find("Black Dye", 1, true) ~= nil, "and it says what is missing: " .. tostring(b.tip))

    CraftWorld.SetBag(BLACK_DYE, 3)
    CraftWorld.SetBag(RUNE_THREAD, 6)
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(b.label:GetText(), "Craft")
    T.ok(b.cpOn == true, "the bags make all 3: Craft is on")
    T.eq(b.count, 3, "it crafts the 3")
    click(b)
    T.ok(CP.Crafting.Busy(), "a batch started")
    CP.Crafting.Stop()
    CraftWorld.Cast(false)
    T.advance(1)

    -- The step's row selects its own recipe; the extra's card reads Open again, never a greyed Craft.
    click(painted(stepRow()))
    T.advance(1)
    T.ok(W.IsSelected(LW, GREEN_BRACERS, GREEN_BRACERS), "the step's recipe is selected")
    click(painted(extras()[1]))
    T.advance(1)
    T.eq(b.label:GetText(), "Open", "another recipe selected: the extra offers Open")
    T.ok(b.cpOn == true, "and Open is on")

    -- The window shut: Open opens it on the extra's recipe.
    CraftWorld.Close()
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(b.label:GetText(), "Open")
    T.eq(b.openTo, LW, "it opens Leatherworking")
    T.eq(b.recipeID, DUSKY, "on Dusky Bracers")
end)

T.test("a new extra circles for 10 s once; after a /reload the same extra does not circle", function()
    local calls = scene(true)
    spare(3)
    local x = extras()[1]
    if not x then return T.ok(false, "an extra") end
    local b = painted(x)
    T.ok(CP.Supplements.Circling(b.spawn), "the new row circles")
    local on = calls[#calls]
    T.eq(on and on.style, "circle", "Daylight UI's circle")
    T.eq(on and on.frame, b.spawn)
    T.eq(on and on.on, true)
    T.advance(9)
    GT.PaintRow(b, x)
    T.ok(CP.Supplements.Circling(b.spawn), "still circling at 9 s")
    T.advance(1.5)
    T.ok(not CP.Supplements.Circling(b.spawn), "off after 10 s")
    T.eq(calls[#calls].on, false, "the circle stopped")
    GT.PaintRow(b, x)
    T.ok(not CP.Supplements.Circling(b.spawn), "drawn again, it does not circle again")

    -- A /reload: memory goes, the saved extras stay.
    GT.Forget()
    CP.Panel:Refresh()
    local again = painted(extras()[1])
    T.ok(not CP.Supplements.Circling(again.spawn), "after a /reload the same extra does not circle")
    T.ok(CP.charDB.supplements[LW].keys[x.key], "the extra showing now is saved for the character")
end)

T.test("an extra that goes and comes back circles again", function()
    scene()
    spare(3)
    local x = extras()[1]
    if not x then return T.ok(false, "an extra") end
    local b = painted(x)
    T.ok(CP.Supplements.Circling(b.spawn), "new: circles")
    T.ok(b.profLostPulse ~= nil, "without Daylight UI's glow the row pulses")
    T.advance(11)
    T.ok(not CP.Supplements.Circling(b.spawn) and b.profLostPulse == nil, "the pulse stops after 10 s")

    CraftWorld.SetBag(HEAVY, need(HEAVY))
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(#extras(), 0, "the stock gone, the extra goes")
    T.eq(CP.charDB.supplements[LW], nil, "and leaves the saved list")

    spare(3)
    local back = extras()[1]
    T.eq(back and back.key, x.key, "it comes back")
    GT.PaintRow(b, back)
    T.ok(CP.Supplements.Circling(b.spawn), "and circles again")
    T.advance(11)
end)

T.test("a stock gone while the guide is hidden leaves the saved list too", function()
    scene()
    spare(3)
    T.eq(#extras(), 1, "an extra")
    CP.Panel.frame:Hide()
    CraftWorld.SetBag(HEAVY, need(HEAVY))
    T.advance(1)
    T.eq(CP.charDB.supplements[LW], nil, "the bag change recounts the saved extras")
    spare(3)
    CP.Panel.frame:Show()
    CP.Panel:Refresh()
    local b = painted(extras()[1])
    T.ok(CP.Supplements.Circling(b.spawn), "back again, it circles")
    T.advance(11)
end)

T.test("a pooled row drawn for a plain step drops the circle", function()
    scene()
    spare(3)
    local b = painted(extras()[1])
    T.ok(CP.Supplements.Circling(b.spawn), "circling")
    GT.PaintRow(b, stepRow())
    T.ok(not CP.Supplements.Circling(b.spawn), "a step row never keeps it")
    T.ok(b.profLostPulse == nil, "nor the pulse")
end)

T.test("the stock a shown extra uses reads Guide Required in its tooltip and bag mark", function()
    scene()
    local function required(item)
        for _, l in ipairs(CP.ItemTooltip.Lines(item)) do
            if l[1] == CP.Supplements.REQUIRED then return l[2] end
        end
    end
    T.eq(required(HEAVY), nil, "no extra: no Guide Required")
    spare(3)
    T.eq(required(HEAVY), "x48 for Dusky Bracers", "the stock it uses")
    T.eq(required(BLACK_DYE), nil, "vendor goods are not held stock")
    World.set(CP.charDB, "gatherNeeds", {})
    T.eq(CP.NeededMarks.Needed(HEAVY), LW, "the bag mark names Leatherworking with no other need")
    CraftWorld.SetBag(HEAVY, need(HEAVY))
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(required(HEAVY), nil, "the extra gone: Guide Required goes")
end)

T.test("the All view lists the extras under the card's step", function()
    scene()
    spare(3)
    local live = CP.Plan.Current()
    local card = GT.Card(live)
    T.eq(#(card.extras or {}), 1, "one extra line")
    T.eq(card.extras[1].info, "x3 · your 48 Heavy Leather")
    local plainCard = GT.Card(live)
    plainCard.extras = nil
    T.eq(GT.CardHeight(card) - GT.CardHeight(plainCard), GT.ExtraHeight(), "the line adds its height")
    local b = CreateFrame("Button", nil, UIParent)
    b:SetSize(300, GT.CardHeight(card))
    GT.InitCard(b, card)
    T.ok(b.extras[1] and b.extras[1]:IsShown(), "the line shows")
    T.eq(b.extras[1].name:GetText(), "Dusky Bracers")
    T.eq(b.extras[1].info:GetText(), "x3 · your 48 Heavy Leather")
    GT.InitCard(b, plainCard)
    T.ok(not b.extras[1]:IsShown(), "a card without extras hides it")
    T.ok(not CP.Supplements.Circling(b.extras[1]), "and its circle")
end)

T.test("Available Skill Ups is gone", function()
    scene()
    spare(3)
    T.eq(GT.ui.impromptu, nil, "no area")
    T.eq(GT.IMPROMPTU_TITLE, nil, "no heading")
    T.eq(GT.FillImpromptu, nil, "no fill")
    T.eq(CP.Impromptu.List, nil, "no list")
    T.eq(CP.Impromptu.Info, nil, "no info line")
    for _, step in ipairs(CP.Tour.STEPS) do T.ok(step.id ~= "skillups", "no tour card for it") end
    local found = {}
    local function walk(f)
        for _, r in ipairs({ f:GetRegions() }) do
            local text = r.GetText and r:GetText()
            if type(text) == "string" and text:find("Skill Ups", 1, true) then found[#found + 1] = text end
        end
        for _, c in ipairs({ f:GetChildren() }) do walk(c) end
    end
    walk(CP.Panel.frame)
    T.eq(found, {}, "no text in the window names it")
end)
