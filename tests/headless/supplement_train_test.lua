-- Extras a trainer teaches (owner, 2026-11-28): an extra may be a recipe the player can learn now
-- from a trainer of their side. Its fee counts in the cost test. Until learned, its row reads
-- "train <fee>" with a waypoint pin to the nearest trainer and its card says where to learn it; once
-- learned it reads "~N crafts" and does not circle again. Vendor and dropped patterns, and recipes
-- above the skill, are never offered unlearned.
-- Leatherworking 160, Horde: Green Leather Bracers is the current step. Dusky Bracers (trainer, skill
-- 160, 18s) is not learned; spare Heavy Leather makes it.

local CP = ProfLost
local GT = CP.GuideTab
local W = CP.Window
local LW = 165
local SKILL = 160
local GREEN_BRACERS, DUSKY = 3776, 9201
local HEAVY = 4234
local PER_DUSKY = 16
local FEE = 1800
local CRAFTS = 6

-- Every trainer recipe up to `skill` but those in `skip`.
local function known(skill, skip)
    local out = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= skill and not skip[id] then out[#out + 1] = id end
    end
    return out
end

local function need(item) return CP.Impromptu.Needs()[item] or 0 end

local function find(list, id)
    for _, s in ipairs(list) do
        if s.guideID == id then return s end
    end
end

-- The guide window on Leatherworking at SKILL with `spare` crafts of Heavy Leather beyond the plans'
-- needs. `skip` holds the recipes the character has not learned; `collect` plays Level-as-you-go.
local function scene(skip, spare, collect)
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = SKILL, max = 225, known = known(SKILL, skip) } }, bags = {} })
    World.set(CP.db, "collect", collect == true)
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
    CraftWorld.SetBag(HEAVY, need(HEAVY) + spare * PER_DUSKY)
    T.advance(1)
    CP.Panel:Refresh()
    return CP.Plan.Current()
end

local function extras()
    local out = {}
    for _, row in ipairs(GT.ui.drawn or {}) do
        if row.supplement then out[#out + 1] = row end
    end
    return out
end

local function painted(row)
    local b = CreateFrame("Button", nil, GT.ui.scroll)
    b:SetSize(300, GT.RowHeight())
    GT.PaintRow(b, row)
    return b
end

local function click(b) b:GetScript("OnClick")(b) end

local function current(live)
    for _, st in ipairs(live.plan) do
        if st.spell and st.to > live.prof.skill then return st end
    end
end

T.test("an unlearned trainer recipe becomes an extra, its fee in the cost", function()
    local live = scene({}, CRAFTS)
    local taught = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(taught ~= nil, "learned, Dusky Bracers is an extra")
    if not taught then return end
    T.eq(taught.train, nil, "a learned extra has no fee")
    CraftWorld.Close()

    live = scene({ [DUSKY] = true }, CRAFTS)
    T.eq(current(live).spell, GREEN_BRACERS, "the step is Green Leather Bracers")
    T.ok(not live.learned[DUSKY], "Dusky Bracers is not learned")
    local s = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(s ~= nil, "unlearned, a trainer still teaches it: an extra")
    if not s then return end
    T.eq(s.train, { fee = FEE }, "its fee is the trainer's 18s")
    T.eq(s.crafts, taught.crafts, "the same crafts")
    T.ok(math.abs(s.perPoint - taught.perPoint - FEE / s.points) < 1e-6,
        ("the fee spread over its points: %.2f vs %.2f + %d / %.2f"):format(s.perPoint, taught.perPoint, FEE, s.points))
    T.ok(s.perPoint <= s.stepPerPoint * (1 - CP.Plan.BETTER_BY), "and it still beats the step by BETTER_BY")
    T.eq(s.key, taught.key, "the key is the same as the learned extra's")
    CraftWorld.Close()
end)

T.test("Level-as-you-go weighs loots, not gold: the fee leaves its cost as it leaves the solve's", function()
    -- Any spare-stock recipe qualifies here, so only the cost per point is compared.
    local live = scene({ [DUSKY] = true }, CRAFTS, true)
    World.set(CP.Plan, "SUPPLEMENT_HARD", 0)
    World.set(CP.Plan, "BETTER_BY", -1e9)
    World.set(CP.Plan, "SUPPLEMENT_MAX", 50)
    local s = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(s ~= nil, "offered unlearned")
    if not s then return end
    T.eq(s.train, { fee = FEE }, "the row still reads the fee")
    World.set(live.guide.recipes[DUSKY], "fee", 0)
    local free = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(math.abs(s.perPoint - free.perPoint) < 1e-9,
        ("the cost per point is the loots' alone: %s with the fee, %s without"):format(s.perPoint, free.perPoint))
    World.set(CP.db, "collect", false)
    local goldFree = find(CP.Plan.Supplement(live), DUSKY)
    World.set(live.guide.recipes[DUSKY], "fee", FEE)
    local gold = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(math.abs(gold.perPoint - goldFree.perPoint - FEE / gold.points) < 1e-6, "where costs are gold the fee counts")
    CraftWorld.Close()
end)

T.test("a fee too big for the points it buys keeps the recipe out", function()
    local live = scene({ [DUSKY] = true }, CRAFTS)
    T.ok(find(CP.Plan.Supplement(live), DUSKY) ~= nil, "offered at 18s")
    World.set(live.guide.recipes[DUSKY], "fee", 10000000)
    T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, "a 1000g fee: not offered")
    CraftWorld.Close()
end)

T.test("the row reads train 18s with a pin; the card says where; learning turns it to crafts with no new circle", function()
    scene({ [DUSKY] = true }, CRAFTS)
    local x = extras()[1]
    T.eq(x and x.supplement.guideID, DUSKY, "Dusky Bracers is the extra row")
    if not x then return end
    T.eq(GT.ExtraInfo(x.supplement), "train " .. CP.Pricing.Format(FEE), "the info column reads the fee")
    T.eq(CP.Pricing.Format(FEE), "18s")
    local b = painted(x)
    T.eq(b.info:GetText(), "train 18s", "the row's info column")
    T.ok(b.pin:IsShown(), "a waypoint pin")
    T.ok(CP.Guide.WaypointFor(x, CP.Plan.Current().prof) ~= nil, "the pin goes to a trainer")
    T.ok(CP.Supplements.Circling(b.spawn), "the new row circles")
    local card = GT.Card(CP.Plan.Current())
    T.eq(card.extras and card.extras[1].info, "train 18s", "the All view's line reads the fee too")

    -- The card: where to learn it, and the trainer's button in place of Open or Craft.
    click(b)
    T.advance(1)
    local d = GT.ui.details
    T.eq(d.title:GetText(), "Dusky Bracers")
    local status = d.status:GetText() or ""
    local npc = CP.Guide.Nearest(CP.Guides[LW], x.recipe)
    T.ok(npc ~= nil, "a Horde trainer teaches it")
    T.ok(status:find("Train", 1, true) ~= nil and npc and status:find(npc.name, 1, true) ~= nil,
        "the card says where to learn it: " .. status)
    T.ok(d.pin:IsShown() and d.pin.target ~= nil, "the card's pin goes to the trainer")
    T.eq(d.craftAll.label:GetText(), GT.LEARN_LABELS.trainer, "Go to trainer")
    T.ok(d.craftAll.learnTo ~= nil and d.craftAll.cpOn == true, "it sets the waypoint")
    T.ok(not d.craftOne:IsShown() and not d.craftAvail:IsShown(), "no Craft")

    -- Learned: "~N crafts", the same key, no new circle.
    T.advance(11)
    T.ok(not CP.Supplements.Circling(b.spawn), "the circle ended")
    CraftWorld.Learn(LW, DUSKY)
    T.advance(1)
    CP.Panel:Refresh()
    local after = extras()[1]
    T.eq(after and after.key, x.key, "the same extra, the same key")
    if not after then return end
    T.eq(after.supplement.train, nil, "learned: no fee")
    T.eq(GT.ExtraInfo(after.supplement), ("~%d crafts"):format(after.supplement.crafts), "it reads its crafts")
    GT.PaintRow(b, after)
    T.eq(b.info:GetText(), ("~%d crafts"):format(after.supplement.crafts))
    T.ok(not b.pin:IsShown(), "no pin once learned")
    T.ok(not CP.Supplements.Circling(b.spawn), "learning does not circle it again")
    T.eq(d.craftAll.label:GetText(), "Open", "the card offers Open now")
    CraftWorld.Close()
end)

T.test("a trainer recipe above the skill is not offered", function()
    local live = scene({ [DUSKY] = true }, CRAFTS)
    T.ok(find(CP.Plan.Supplement(live), DUSKY) ~= nil, "at its learn skill: offered")
    World.set(live.guide.recipes[DUSKY], "learn", SKILL + 1)
    T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, "learnable one point above the skill: not offered")
    CraftWorld.Close()
end)

T.test("only the player's side's trainers count", function()
    local live = scene({ [DUSKY] = true }, CRAFTS)
    World.set(live.guide.recipes[DUSKY], "npcs", { 4212, 11097 })
    T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, "only Alliance trainers teach it: not offered to the Horde")
    CraftWorld.Close()
end)

T.test("a vendor or dropped pattern is never offered unlearned", function()
    local live = scene({ [DUSKY] = true }, CRAFTS)
    local r = live.guide.recipes[DUSKY]
    for _, src in ipairs({ "vendor", "pattern", "reputation", "quest", "favor", "auto", "specialization" }) do
        World.set(r, "src", src)
        T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, src .. ": not offered unlearned")
    end
    CraftWorld.Close()
end)
