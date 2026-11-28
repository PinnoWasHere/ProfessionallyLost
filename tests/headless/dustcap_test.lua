-- Enchanting's disenchant credit stops once the dust is covered. Tailoring planned with Enchanting
-- from 1 made 145.5 of item 11083 against a need of 63, because every craft was credited in full while
-- the need was above 0. A craft now earns credit only for the dust still needed after the crafts before
-- it in the plan. A run can still pass the need where it wins at full cost (a run held by the solver's
-- stickiness), so the check allows two crafts' yield or a quarter of the need.

local CP = ProfLost
local TAILOR, ENCHANTING = 197, 333
local DUROTAR = 1411

local function solve()
    MapWorld.begin({ zone = DUROTAR, level = 30, side = "Horde" })
    CraftWorld.begin({ professions = { [TAILOR] = { rank = 1, max = 300 }, [ENCHANTING] = { rank = 1, max = 300 } },
                       bags = {} })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "committed", nil)
    World.set(CP.charDB, "lastPlan", nil)
    CP.Plan.Invalidate()
    CraftWorld.Open(ENCHANTING)
    T.advance(1)
    CP.Plan.Current()
    CraftWorld.Close()
    T.advance(1)
    local needs = CP.Shared.EnchantingNeeds()
    CraftWorld.Open(TAILOR)
    T.advance(1)
    local live = CP.Plan.Current()
    CraftWorld.Close()
    return live, needs
end

T.test("Tailoring with Enchanting plans no more dust than Enchanting needs, give or take a run", function()
    local live, needs = solve()
    T.ok(live and live.plan and needs, "both plans exist")
    if not (live and live.plan and needs) then return end
    local made, yield, steps = {}, {}, {}
    for _, st in ipairs(live.plan) do
        local r = st.spell and live.guide.recipes[st.spell]
        if r then
            for _, y in ipairs(CP.Shared.DEYield(r)) do
                if needs[y.item] then
                    made[y.item] = (made[y.item] or 0) + y.count * st.crafts
                    yield[y.item] = math.max(yield[y.item] or 0, y.count)
                    steps[#steps + 1] = ("%d %s %d-%d x%d"):format(y.item, r.name, st.from, st.to, st.crafts)
                end
            end
        end
    end
    local items = {}
    for item in pairs(needs) do items[#items + 1] = item end
    table.sort(items)
    local sums = {}
    for _, item in ipairs(items) do
        sums[#sums + 1] = ("%d need %.1f made %.1f"):format(item, needs[item], made[item] or 0)
    end
    local detail = table.concat(sums, "; ") .. " | " .. table.concat(steps, "; ")
    for _, item in ipairs(items) do
        local slack = math.max(2 * (yield[item] or 0), 0.25 * needs[item])
        T.ok((made[item] or 0) <= needs[item] + slack,
            ("item %d planned %.1f against a need of %.1f: %s"):format(item, made[item] or 0, needs[item], detail))
    end
end)

T.test("a credit reads the dust earlier crafts made", function()
    local recipe
    for _, r in pairs(CP.Guides[TAILOR].recipes) do
        if #CP.Shared.DEYield(r) > 0 and (not recipe or r.name < recipe.name) then recipe = r end
    end
    local y = CP.Shared.DEYield(recipe)[1]
    local value = function() return 10 end
    local needs = { [y.item] = 10 }
    T.ok(CP.Shared.DECredit(recipe, value, needs) > 0, "credited while the need is open")
    T.eq(CP.Shared.DECredit(recipe, value, needs, nil, { [y.item] = 10 }), 0, "nothing once earlier crafts cover it")
    local spent = {}
    CP.Shared.CreditTake(spent, recipe, 2)
    T.ok(math.abs(spent[y.item] - y.count * 2) < 1e-9, "the tally adds a craft's yield per craft")
end)
