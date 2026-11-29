-- Supplements (owner, 2026-11-28): under the current step, other
-- recipes that held stock beyond every plan's needs makes now, at least Plan.BETTER_BY cheaper a point,
-- while the step's hardest material is hard to gather. The step never changes. Crafting a supplement
-- counts the step's crafts left again from the skill; no later step moves.
-- Owner, 2026-11-29: a supplement may also use what the step's crafts it replaces would have used
-- directly, at every craft count, so it can replace the step.
-- Leatherworking 160, buy mode: Green Leather Bracers 160-165 needs Cured Heavy Hide (Heavy Hide, 33.3
-- skins a hide) and 6 Heavy Leather. Spare Heavy Leather makes Dusky Bracers, orange at 160.

local CP = ProfLost
local LW = 165
local SKILL = 160
local GREEN_BRACERS, DUSKY = 3776, 9201
local HEAVY, BLACK_DYE, RUNE_THREAD = 4234, 2325, 4291
local PER_DUSKY = 16
local GREEN_WHELP, WHELP_SCALE = 9202, 7392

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

-- The Dusky Bracers count the rule allows at `skill` on step `cur` (one point a craft, orange): the
-- largest count whose every shorter count fits in the spare Heavy Leather plus what the step's removed
-- crafts would have used, capped at the needs. `keep` is the crafts later steps keep.
local function allowed(live, cur, held, needs, keep)
    local main = live.guide.recipes[cur.spell]
    local use = 0
    for _, pair in ipairs(main.reagents) do
        if pair[1] == HEAVY then use = pair[2] end
    end
    local skill = live.prof.skill
    local counted = CP.Guide.Crafts(main, skill, cur.to)
    local n = 0
    for k = 1, cur.to - skill do
        local left = skill + k >= cur.to and 0 or CP.Guide.Crafts(main, skill + k, cur.to)
        local freed = math.max(0, counted - math.max(left, keep or 0))
        if k * PER_DUSKY > math.max(0, held - needs) + math.min(needs, freed * use) then break end
        n = k
    end
    return n
end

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

T.test("48 spare Heavy Leather gives an x4 Dusky Bracers supplement; the plan holds", function()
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
    -- 48 spare, and each Dusky point removes a Bracers craft's 6 Heavy Leather: 4 fit (64 of 48 + 24),
    -- a fifth would reach the step's end but needs 80 of 48 + 30.
    T.eq(dusky.crafts, 4, "x4: the spare stock and the 4 Bracers crafts it replaces")
    T.eq(dusky.spell, DUSKY, "the player's own spell")
    T.eq(dusky.uses, { { itemID = HEAVY, count = 4 * PER_DUSKY } }, "it uses 64 Heavy Leather")
    T.eq(CP.Plan.SupplementUses(list)[HEAVY], 4 * PER_DUSKY, "Guide Required reads the 64")
    T.ok(math.abs(dusky.points - 4) < 1e-9, "four orange crafts give four points")
    T.ok(not dusky.covers, "four points don't reach the step's end")
    T.ok(dusky.perPoint <= dusky.stepPerPoint * (1 - CP.Plan.BETTER_BY), "at least BETTER_BY cheaper a point")
    T.eq(dusky.buy, { { itemID = BLACK_DYE, count = 4 }, { itemID = RUNE_THREAD, count = 8 } },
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
    -- The spare stock and what the step's removed crafts would use, at every count.
    local left = find(CP.Plan.Supplement(live), DUSKY)
    T.eq(left and left.crafts or 0, allowed(live, now, CraftWorld.Bag(HEAVY), need(HEAVY)),
        "only the spare stock and what the replaced crafts use is offered")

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
    T.eq(dusky and dusky.crafts, allowed(live, current(live), CraftWorld.Bag(HEAVY) + 2 * PER_DUSKY, need(HEAVY)),
        "bags and bank count alike")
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

-- The owner's Leatherworking, Level-as-you-go (2026-11-29): Green Whelp Bracers 165-176 (6 Green Whelp
-- Scale, 8 Heavy Leather), scales for one craft. Dusky Bracers (16 Heavy Leather) is orange to 180.
-- The tooltip lines of Green Whelp Scale that ask for it: "Guide Required" or "<guide> needs".
local function scaleNeeds()
    local out = {}
    for _, l in ipairs(CP.ItemTooltip.Lines(WHELP_SCALE)) do
        if l[1] == CP.Supplements.REQUIRED or l[1]:find(" needs x", 1, true) then out[#out + 1] = l[1] end
    end
    return table.concat(out, "; ")
end

local function owner(skill, heavy)
    local list = known(skill)
    list[#list + 1] = GREEN_WHELP
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = skill, max = 225, known = list } },
                       bags = { [HEAVY] = heavy, [WHELP_SCALE] = 6 } })
    World.set(CP.db, "collect", true)
    CraftWorld.Open(LW)
    T.advance(1)
    local live = CP.Plan.Current()
    local cur = current(live)
    T.eq(cur and ("%d %d-%d"):format(cur.spell, cur.from, cur.to), ("%d %d-176"):format(GREEN_WHELP, skill),
        "the current step is Green Whelp Bracers to 176")
    return live, cur
end

for _, case in ipairs({ { skill = 165, heavy = 194, crafts = 11 }, { skill = 171, heavy = 98, crafts = 5 } }) do
    T.test(("at %d with %d Heavy Leather, Dusky Bracers x%d covers the rest of the step"):format(
        case.skill, case.heavy, case.crafts), function()
        local live, cur = owner(case.skill, case.heavy)
        if not cur then return CraftWorld.Close() end
        local dusky = find(CP.Plan.Supplement(live), DUSKY)
        T.eq(dusky and dusky.crafts, case.crafts, "Dusky Bracers replaces every Green Whelp craft")
        T.ok(dusky and dusky.covers, "it covers the rest of the step")
        T.ok(dusky and CP.GuideTab.ExtraStatus(dusky):find(CP.GuideTab.EXTRA_REST, 1, true) ~= nil,
            "the card says it covers the rest of this step")
        T.eq(dusky and dusky.uses, { { itemID = HEAVY, count = case.crafts * PER_DUSKY } }, "its Heavy Leather")
        T.eq(cur.to, 176, "the step's end holds")
        T.eq(CP.Plan.StepCrafts(cur), case.crafts, "the step reads its own crafts left, as without the extra")
        T.eq(cur.left, 0, "the needs count none of the step's crafts")
        T.eq(need(WHELP_SCALE), 0, "the step's Green Whelp Scales are no longer needed")
        T.eq((CP.charDB.gatherNeeds[LW] or {})[WHELP_SCALE], nil, "Gathering's saved needs hold no scales")
        local entries = CP.Queue.Build(live.guide, live.prof.skill, live.prof.max, CP.Queue.End(live.guide),
            live.plan, live.learned)
        local shop
        for _, m in ipairs(CP.Queue.Materials(entries)) do
            if m.itemID == WHELP_SCALE then shop = m.need end
        end
        T.eq(shop, nil, "the Shop lists no scales")
        -- With nothing picked the selection is the step; Buy for guide splits it (Buying.Split).
        local sel = CP.GuideTab.Selected(live, false)
        T.eq(sel and sel.supplement, nil, "the selection is the step, not the extra")
        T.eq(sel and sel.spell, GREEN_WHELP, "the current step")

        -- The 6 scales held stay stock for the step, so they read Guide Required and keep their mark.
        T.eq(scaleNeeds(), CP.Supplements.REQUIRED, "the held scales read Guide Required, no guide need")
        local right
        for _, l in ipairs(CP.ItemTooltip.Lines(WHELP_SCALE)) do
            if l[1] == CP.Supplements.REQUIRED then right = l[2] end
        end
        T.eq(right, CP.Supplements.REQUIRED_FOR:format(6, "Green Whelp Bracers"), "x6 for the step")
        T.ok(CP.NeededMarks.Needed(WHELP_SCALE) ~= nil, "the scales keep their bag mark")

        local saved = CP.charDB.nextStep and CP.charDB.nextStep[LW]
        T.eq(saved and saved.crafts, case.crafts, "Next up's saved step reads the step's crafts")
        -- No scales to gather; the step's Rune Thread is still to buy, as its card says.
        local want = ("%s %d"):format(RUNE_THREAD, 2 * case.crafts)
        T.eq(saved and ("%s %d"):format(saved.item, saved.short), want, "Next up asks for Rune Thread, never scales")
        T.ok(saved and saved.buy ~= nil, "to buy at a vendor")
        local again = saved and CP.Gather.LiveStep(LW, saved)
        T.eq(again and again.crafts, case.crafts, "and so does Next up read again from the bags")
        T.eq(again and ("%s %d"):format(again.item, again.short), want, "the same read again")
        CraftWorld.Close()
    end)
end

T.test("stock for part of the step leaves the step enough Heavy Leather at every count", function()
    local live, cur = owner(165, 0)
    if not cur then return CraftWorld.Close() end
    local needs = need(HEAVY)
    local main = live.guide.recipes[GREEN_WHELP]
    CraftWorld.SetBag(HEAVY, needs + 40)
    T.advance(1)
    live = CP.Plan.Current()
    cur = current(live)
    local dusky = find(CP.Plan.Supplement(live), DUSKY)
    T.eq(dusky and dusky.crafts, allowed(live, cur, needs + 40, needs), "the count the rule allows")
    T.ok(dusky and not dusky.covers, "it covers part of the step")
    local others = needs - CP.Guide.Crafts(main, 165, 176) * 8
    for k = 1, dusky and dusky.crafts or 0 do
        local held = needs + 40 - k * PER_DUSKY
        local still = CP.Guide.Crafts(main, 165 + k, 176) * 8 + others
        T.ok(held >= still, ("after %d Dusky Bracers %d Heavy Leather held covers the %d still needed"):format(k, held, still))
    end
    CraftWorld.Close()
end)

T.test("a step whose product a later step keeps keeps those crafts' Heavy Leather", function()
    local live, cur = owner(165, 194)
    if not cur then return CraftWorld.Close() end
    World.set(cur, "keepCount", 11)
    local dusky = find(CP.Plan.Supplement(live), DUSKY)
    T.eq(dusky and dusky.crafts, 6, "all 11 crafts kept: only the 106 spare Heavy Leather, x6")
    T.ok(dusky and not dusky.covers, "it doesn't cover the step")
    World.set(cur, "keepCount", 4)
    dusky = find(CP.Plan.Supplement(live), DUSKY)
    -- The saved needs leave out the covered step's 88; the rule counts every craft of it.
    local full = need(HEAVY) + CP.Guide.Crafts(live.guide.recipes[GREEN_WHELP], 165, 176) * 8
    T.eq(dusky and dusky.crafts, allowed(live, cur, 194, full, 4), "4 crafts kept: the other 7 free their leather")
    T.eq(dusky and dusky.crafts, 10, "x10")
    CraftWorld.Close()
end)

T.test("selling the leather ends the cover: the step's needs and its scales come back", function()
    local live, cur = owner(165, 194)
    if not cur then return CraftWorld.Close() end
    T.eq(CP.Plan.StepCrafts(cur), 11, "covered: the step reads its 11 crafts")
    T.eq(cur.left, 0, "covered: its needs count none")
    T.eq(need(WHELP_SCALE), 0, "covered: no scales needed")
    CraftWorld.SetBag(HEAVY, 100)
    T.advance(1)
    live = CP.Plan.Current()
    cur = current(live)
    local dusky = find(CP.Plan.Supplement(live), DUSKY)
    T.ok(not (dusky and dusky.covers), "100 Heavy Leather no longer covers the step")
    T.eq(CP.Plan.StepCrafts(cur), 11, "the step's 11 crafts hold")
    T.eq(cur.left, nil, "its needs count every craft again")
    T.eq(need(WHELP_SCALE), 66, "its 66 Green Whelp Scales are needed again")
    T.ok(scaleNeeds() ~= "", "the tooltip asks for the scales again")
    T.eq(scaleNeeds():find(CP.Supplements.REQUIRED, 1, true), nil, "as a guide need, not Guide Required")
    local saved = CP.charDB.nextStep and CP.charDB.nextStep[LW]
    T.eq(saved and saved.item, WHELP_SCALE, "Next up sends the player for scales again")
    T.eq(saved and saved.short, 60, "60 short")
    CraftWorld.SetBag(HEAVY, 194)
    T.advance(1)
    T.eq(current(CP.Plan.Current()).left, 0, "the leather back: covered again")
    T.eq(need(WHELP_SCALE), 0, "and the scales drop again")
    CraftWorld.Close()
end)

-- The guide's info column of the current step row and of the Dusky Bracers extra row.
local function bothRows()
    CP.Panel:Refresh()
    T.advance(1)
    local GT = CP.GuideTab
    local step, extra
    for _, r in ipairs(GT.ui.drawn or {}) do
        if r.current and not r.side and not r.supplement then step = r end
        if r.supplement and r.supplement.guideID == DUSKY then extra = r end
    end
    local a, b
    if step then a = select(3, GT.RowTexts(step)) end
    if extra then b = select(3, GT.RowTexts(extra)) end
    return step, extra, tostring(a), tostring(b)
end

T.test("a covered step's row and its extra's row both read their crafts; each craft recounts both", function()
    local live, cur = owner(171, 98)
    if not cur then return CraftWorld.Close() end
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    local GT = CP.GuideTab
    local step, extra, a, b = bothRows()
    T.eq(step and step.spell, GREEN_WHELP, "the step row stays")
    T.eq(step and GT.RowTexts(step), "171-176", "its range holds")
    T.eq(a .. " | " .. b, "~5 crafts | ~5 crafts", "the step row and the extra row each read ~5 crafts")
    T.ok(extra and extra.supplement.covers, "the extra covers the rest of the step")
    T.ok(extra and GT.ExtraStatus(extra.supplement):find(GT.EXTRA_REST, 1, true) ~= nil,
        "the extra's card says it covers the rest of this step")
    if step then
        local bt = CreateFrame("Button", nil, GT.ui.scroll)
        bt:SetSize(300, GT.RowHeight())
        GT.PaintRow(bt, step)
        T.eq(bt.info:GetText(), "~5 crafts", "the painted info column")
    end

    -- Two Dusky Bracers: 2 points, so 3 of either reach 176.
    CraftWorld.SetBag(BLACK_DYE, 2)
    CraftWorld.SetBag(RUNE_THREAD, 4)
    T.advance(1)
    C_TradeSkillUI.CraftRecipe(DUSKY, 2)
    for _ = 1, 2 do CraftWorld.Cast() end
    T.advance(1)
    T.eq(CP.Plan.Current().prof.skill, 173, "two points")
    step, extra, a, b = bothRows()
    T.eq(a .. " | " .. b, "~3 crafts | ~3 crafts", "after 2 Dusky Bracers both rows read ~3 crafts")
    T.eq(need(WHELP_SCALE), 0, "still covered: no scales needed")
    CP.Panel.frame:Hide()
    CraftWorld.Close()
end)
