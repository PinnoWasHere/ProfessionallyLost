-- Supplements (owner, 2026-11-28; docs/specs/supplement-rows.md): under the current step, other
-- recipes that held stock beyond every plan's needs makes now, at least Plan.BETTER_BY cheaper a point,
-- while the step's hardest material is hard to gather. The step never changes. Crafting a supplement
-- counts the step's crafts left again from the skill; no later step moves.
-- Leatherworking 160, buy mode: Green Leather Bracers 160-165 needs Cured Heavy Hide (Heavy Hide, 33.3
-- skins a hide). Spare Heavy Leather makes Dusky Bracers, orange at 160.

local CP = ProfLost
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

local function scene(skill, bags)
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = skill, max = 225, known = known(skill) } }, bags = bags or {} })
    World.set(CP.db, "collect", false)
    CraftWorld.Open(LW)
    T.advance(1)
    return CP.Plan.Current()
end

local function current(live)
    for _, st in ipairs(live.plan) do
        if st.spell and st.to > live.prof.skill then return st end
    end
end

-- The plan's steps after the current one, as text.
local function later(live)
    local out, seen = {}, false
    for _, st in ipairs(live.plan) do
        if st.spell and st.to > live.prof.skill then
            if seen then out[#out + 1] = ("%d %d-%d x%d"):format(st.spell, st.from, st.to, st.crafts or 0) end
            seen = true
        end
    end
    return table.concat(out, "; ")
end

local function need(item) return CP.Impromptu.Needs()[item] or 0 end

local function find(list, id)
    for _, s in ipairs(list) do
        if s.guideID == id then return s end
    end
end

-- Leatherworking at SKILL with `spare` Heavy Leather beyond what the plans need.
local function withSpare(spare)
    local live = scene(SKILL)
    local cur = current(live)
    T.eq(cur and cur.spell, GREEN_BRACERS, "the current step is Green Leather Bracers")
    local heavy = need(HEAVY)
    CraftWorld.SetBag(HEAVY, heavy + spare)
    T.advance(1)
    return CP.Plan.Current(), heavy
end

T.test("3 crafts of spare Heavy Leather give an x3 Dusky Bracers supplement; the plan holds", function()
    local live = scene(SKILL)
    local cur = current(live)
    T.eq(cur and cur.spell, GREEN_BRACERS, "the current step is Green Leather Bracers")
    if not cur then return end
    T.ok(CP.Plan.Hardest(live.guide, live.guide.recipes[GREEN_BRACERS]) >= CP.Plan.SUPPLEMENT_HARD,
        "the step's hardest material is hard to gather")
    T.eq(#CP.Plan.Supplement(live), 0, "no spare stock, no supplement")
    local steps, crafts, rest = ("%d-%d"):format(cur.from, cur.to), CP.Plan.StepCrafts(cur), later(live)

    -- What the plans need is never offered.
    local heavy = need(HEAVY)
    T.ok(heavy > 0, "the plan needs Heavy Leather")
    CraftWorld.SetBag(HEAVY, heavy)
    T.advance(1)
    live = CP.Plan.Current()
    T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, "Heavy Leather the plan needs makes no supplement")

    CraftWorld.SetBag(HEAVY, heavy + 3 * PER_DUSKY)
    T.advance(1)
    live = CP.Plan.Current()
    local list = CP.Plan.Supplement(live)
    local dusky = find(list, DUSKY)
    T.ok(dusky ~= nil, "spare Heavy Leather offers Dusky Bracers")
    if not dusky then return end
    T.eq(dusky.crafts, 3, "x3: what the spare stock covers")
    T.eq(dusky.spell, DUSKY, "the player's own spell")
    T.eq(dusky.uses, { { itemID = HEAVY, count = 3 * PER_DUSKY } }, "it uses the 48 spare Heavy Leather")
    T.eq(CP.Plan.SupplementUses(list)[HEAVY], 3 * PER_DUSKY, "Guide Required reads the 48")
    T.ok(math.abs(dusky.points - 3) < 1e-9, "three orange crafts give three points")
    T.ok(not dusky.covers, "three points don't reach the step's end")
    T.ok(dusky.perPoint <= dusky.stepPerPoint * (1 - CP.Plan.BETTER_BY), "at least BETTER_BY cheaper a point")
    T.eq(dusky.buy, { { itemID = BLACK_DYE, count = 3 }, { itemID = RUNE_THREAD, count = 6 } },
        "the vendor goods the bags lack are to buy")
    T.eq(dusky.now, 0, "none craftable before buying")
    local now = current(live)
    T.eq(dusky.key, ("%d:%d:%d>%d"):format(GREEN_BRACERS, now.entry[1], now.entry[2], DUSKY),
        "the key is the step's saved key and the recipe")
    T.eq(CP.Plan.SupplementKey(now, DUSKY), dusky.key, "SupplementKey gives the same key")

    -- The stock moved nothing.
    T.eq(("%d-%d"):format(now.from, now.to), steps, "the step's range holds")
    T.eq(CP.Plan.StepCrafts(now), crafts, "the offer alone leaves the crafts left")
    T.eq(later(live), rest, "no later step moves")
    CraftWorld.Close()
end)

T.test("crafting the 3 lowers the step's crafts left by the points gained; later steps hold", function()
    local live = withSpare(3 * PER_DUSKY)
    local cur = current(live)
    if not cur then return end
    local before, to, rest = CP.Plan.StepCrafts(cur), cur.to, later(live)
    T.ok(find(CP.Plan.Supplement(live), DUSKY) ~= nil, "Dusky Bracers is offered")
    CraftWorld.SetBag(BLACK_DYE, CraftWorld.Bag(BLACK_DYE) + 3)
    CraftWorld.SetBag(RUNE_THREAD, CraftWorld.Bag(RUNE_THREAD) + 6)
    T.advance(1)
    live = CP.Plan.Current()
    T.eq(find(CP.Plan.Supplement(live), DUSKY).now, 3, "the bags make all 3 now")
    C_TradeSkillUI.CraftRecipe(DUSKY, 3)
    for _ = 1, 3 do CraftWorld.Cast() end
    T.advance(1)
    live = CP.Plan.Current()
    T.eq(live.prof.skill, SKILL + 3, "three points")
    local now = current(live)
    T.eq(now and now.spell, GREEN_BRACERS, "the step is still Green Leather Bracers")
    T.eq(now and now.to, to, "its end holds")
    T.eq(CP.Plan.StepCrafts(now), before - 3, "its crafts left drop by the 3 points gained")
    T.eq(later(live), rest, "no later step moves")
    -- The step needs fewer crafts' Heavy Leather now, so only that is spare.
    local left = find(CP.Plan.Supplement(live), DUSKY)
    local spare = CraftWorld.Bag(HEAVY) - need(HEAVY)
    T.eq(left and left.crafts or 0, math.max(0, math.floor(spare / PER_DUSKY)), "only what the step no longer needs is offered")

    -- The step's own crafts count down one each, as before.
    for _, pair in ipairs(live.guide.recipes[GREEN_BRACERS].reagents) do
        CraftWorld.SetBag(pair[1], CraftWorld.Bag(pair[1]) + pair[2])
    end
    T.advance(1)
    C_TradeSkillUI.CraftRecipe(GREEN_BRACERS, 1)
    CraftWorld.Miss()
    CraftWorld.Cast()
    T.advance(1)
    live = CP.Plan.Current()
    T.eq(CP.Plan.StepCrafts(current(live)), before - 4, "a craft of the step counts it down by one")
    CraftWorld.Close()
end)

T.test("selling the stock removes the supplement and the step's crafts left stay", function()
    local live, heavy = withSpare(3 * PER_DUSKY)
    local cur = current(live)
    if not cur then return end
    local crafts, rest = CP.Plan.StepCrafts(cur), later(live)
    T.ok(find(CP.Plan.Supplement(live), DUSKY) ~= nil, "Dusky Bracers is offered")
    CraftWorld.SetBag(HEAVY, heavy)
    T.advance(1)
    live = CP.Plan.Current()
    T.eq(find(CP.Plan.Supplement(live), DUSKY), nil, "the stock sold, the supplement goes")
    T.eq(CP.Plan.StepCrafts(current(live)), crafts, "the step's crafts left are as they were")
    T.eq(later(live), rest, "no later step moves")
    CraftWorld.Close()
end)

T.test("the bank counts as held stock; only the bags make crafts now", function()
    local live, heavy = withSpare(0)
    CraftWorld.SetBank(HEAVY, 2 * PER_DUSKY)
    CraftWorld.SetBag(HEAVY, heavy + PER_DUSKY)
    T.advance(1)
    live = CP.Plan.Current()
    local dusky = find(CP.Plan.Supplement(live), DUSKY)
    T.eq(dusky and dusky.crafts, 3, "bags and bank cover 3")
    T.ok(dusky and dusky.now < dusky.crafts, "the bags alone cover fewer now")
    CraftWorld.Close()
end)

T.test("several qualifying supplements show only the SUPPLEMENT_MAX with the most points", function()
    local live = scene(180)
    local guide = live.guide
    local cur = current(live)
    T.ok(cur ~= nil, "a current step at 180")
    if not cur then return end
    local bags = {}
    for id, r in pairs(guide.recipes) do
        if live.learned[id] then
            for _, pair in ipairs(r.reagents or {}) do
                local item = guide.items[pair[1]]
                if CP.Impromptu.IsRaw(guide, pair[1]) and not (item and item[2]) then bags[pair[1]] = 400 end
            end
        end
    end
    local needs = CP.Impromptu.Needs()
    for item, n in pairs(bags) do CraftWorld.SetBag(item, n + (needs[item] or 0)) end
    T.advance(1)
    live = CP.Plan.Current()
    World.set(CP.Plan, "SUPPLEMENT_MAX", 50)
    local all = CP.Plan.Supplement(live)
    World.set(CP.Plan, "SUPPLEMENT_MAX", 2)
    local shown = CP.Plan.Supplement(live)
    T.ok(#all >= 3, ("at least three qualify: %d"):format(#all))
    T.eq(#shown, 2, "only two show")
    for i = 2, #all do T.ok(all[i - 1].points >= all[i].points - 1e-9, "most points first") end
    T.eq({ shown[1].guideID, shown[2].guideID }, { all[1].guideID, all[2].guideID }, "the two with the most points")
    for _, s in ipairs(all) do
        local r = guide.recipes[s.guideID]
        T.ok(live.learned[s.guideID] == true, r.name .. " is known")
        T.ok(s.guideID ~= cur.spell, r.name .. " is not the step's recipe")
        T.ok(not CP.Solver.IsGreen(r, live.prof.skill), r.name .. " is orange or yellow")
    end
    CraftWorld.Close()
end)

T.test("an easy step gets no supplement", function()
    local live = withSpare(3 * PER_DUSKY)
    T.ok(find(CP.Plan.Supplement(live), DUSKY) ~= nil, "Dusky Bracers is offered")
    World.set(CP.Plan, "SUPPLEMENT_HARD", 1000)
    T.eq(#CP.Plan.Supplement(live), 0, "a step whose materials are easy to gather offers none")
    CraftWorld.Close()
end)
