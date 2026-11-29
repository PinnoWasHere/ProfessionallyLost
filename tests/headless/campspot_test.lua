-- Work spots (owner, 2026-11-29). A recipe made at a camp work spot (Forever's Iron Oven, Loom,
-- Tanning Rack: spell foci 2230 and up) is never planned, in either mode, and a material only such a
-- recipe makes counts as not made. Every other work spot ships as the recipe's `focus`, with its name
-- in the guide's `foci`, and the step card names it on a "Requires:" line under the recipe's name.

local CP = ProfLost
local BS, COOKING, LW, TAILOR = 164, 185, 165, 197
local CAMP_FROM = 2230

local POACHED_SALMON, NIGHTFIN_SOUP = 18244, 18243
local ROBE_ARCHMAGE = 18457
local CURED_RUGGED_HIDE, CURED_RUGGED, RUGGED_KIT, SCORPID_HELM = 19047, 15407, 19058, 19088
local COPPER_CHAIN_BELT, HAMMER = 2661, 5956
local COOKING_FIRE, ANVIL = 4, 1

-- The live plan from `skill` in Buy-and-power-level or Level-as-you-go, `learned` as known.
local function plan(guide, skill, collect, learned)
    local saved = CP.db.collect
    CP.db.collect = collect
    local key = "campspot" .. guide.name .. skill .. tostring(collect)
    local steps = CP.Plan.Offline(guide, key, skill, 300, learned or {}).plan
    CP.charDB.lastPlan[key] = nil
    if CP.charDB.committed then CP.charDB.committed[key] = nil end
    CP.db.collect = saved
    return steps
end

local function stepAt(steps, s)
    for _, st in ipairs(steps) do
        if st.spell and st.from <= s and s < st.to then return st end
    end
end

local function uses(steps, spell)
    for _, st in ipairs(steps) do
        if st.spell == spell then return true end
    end
    return false
end

local function lastTo(steps)
    local last = steps[#steps]
    return last and last.to
end

T.test("no guide ships a recipe made at a camp work spot", function()
    for line, g in pairs(CP.Guides) do
        for id, r in pairs(g.recipes) do
            T.ok(not (r.focus and r.focus >= CAMP_FROM), ("%s: %s (%d) is made at focus %s"):format(g.name, r.name, id,
                tostring(r.focus)))
            if r.focus then T.ok(g.foci and g.foci[r.focus], ("%d %s: focus %d has a name"):format(line, r.name, r.focus)) end
        end
    end
    T.eq(CP.Guides[COOKING].recipes[POACHED_SALMON], nil, "Poached Sunscale Salmon (Iron Oven)")
    T.eq(CP.Guides[TAILOR].recipes[ROBE_ARCHMAGE], nil, "Robe of the Archmage (Loom)")
    T.eq(CP.Guides[LW].recipes[CURED_RUGGED_HIDE], nil, "Cured Rugged Hide (Tanning Rack)")
end)

T.test("the client's work spots ship with their names", function()
    T.eq(CP.Guides[COOKING].recipes[NIGHTFIN_SOUP].focus, COOKING_FIRE, "Nightfin Soup")
    T.eq(CP.Guides[COOKING].foci[COOKING_FIRE], "Cooking Fire")
    T.eq(CP.Guides[BS].recipes[COPPER_CHAIN_BELT].focus, ANVIL, "Copper Chain Belt")
    T.eq(CP.Guides[BS].foci[ANVIL], "Anvil")
end)

T.test("a material only a camp recipe makes is planned from stock only", function()
    local g = CP.Guides[LW]
    T.eq(g.prep[CURED_RUGGED], nil, "no prep row makes Cured Rugged Hide")
    local it = g.items[CURED_RUGGED]
    T.ok(it ~= nil, "Heavy Scorpid Helm still lists it")
    T.eq(it and it[3], nil, "no profession makes it")
    T.eq(it and it[5], true, "stock only")
end)

T.test("Cooking 292-300 plans Nightfin Soup, not Poached Sunscale Salmon, even known, in both modes", function()
    local g = CP.Guides[COOKING]
    for _, collect in ipairs({ false, true }) do
        local steps = plan(g, 285, collect, { [POACHED_SALMON] = true })
        T.ok(not uses(steps, POACHED_SALMON), "no Poached Sunscale Salmon step, collect " .. tostring(collect))
        T.eq(lastTo(steps), 300, "reaches 300, collect " .. tostring(collect))
        local st = stepAt(steps, 295)
        T.eq(st and st.spell, NIGHTFIN_SOUP, "at 295, collect " .. tostring(collect))
    end
end)

T.test("Tailoring 295-300 plans no Robe of the Archmage, even known", function()
    for _, collect in ipairs({ false, true }) do
        local steps = plan(CP.Guides[TAILOR], 290, collect, { [ROBE_ARCHMAGE] = true })
        T.ok(not uses(steps, ROBE_ARCHMAGE), "collect " .. tostring(collect))
        T.eq(lastTo(steps), 300, "reaches 300, collect " .. tostring(collect))
    end
end)

T.test("Leatherworking 225 plans Rugged Armor Kit; Level-as-you-go never plans Heavy Scorpid Helm", function()
    local g = CP.Guides[LW]
    for _, collect in ipairs({ false, true }) do
        local steps = plan(g, 225, collect)
        local st = stepAt(steps, 226)
        T.ok(not uses(steps, CURED_RUGGED_HIDE), "no Cured Rugged Hide step, collect " .. tostring(collect))
        T.eq(lastTo(steps), 300, "reaches 300, collect " .. tostring(collect))
        if not collect then T.ok(st ~= nil, "a step at 226") end
        if collect then T.eq(st and st.spell, RUGGED_KIT, "Level-as-you-go at 226") end
    end
    T.ok(not uses(plan(g, 270, true), SCORPID_HELM), "Level-as-you-go from 270")
end)

-- `line` at `rank` with its window open and the Guide tab's first learned step picked, or the first
-- whose recipe passes `want`.
local function open(line, rank, known, bags, want)
    World.set(CP.charDB, "guideMode", "one")
    World.set(CP.db, "collect", false)
    CraftWorld.begin({ professions = { [line] = { rank = rank, max = 300, known = known } }, bags = bags or {} })
    CraftWorld.Open(line)
    T.advance(1)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    local ui = CP.GuideTab.ui
    for _, row in ipairs(ui.rows) do
        if row.spell and row.learned and not (row.rank or row.train or row.side or row.supplement)
            and (not want or want(row.recipe)) then
            CP.GuideTab.Pick(row)
            return ui, row
        end
    end
    return ui, nil
end

local function trainerKnown(line, also)
    local known = { also }
    for id, r in pairs(CP.Guides[line].recipes) do
        if r.src == "trainer" or r.src == "auto" then known[#known + 1] = id end
    end
    return known
end

T.test("the step card names the work spot under the recipe's name", function()
    local ui, row = open(COOKING, 285, trainerKnown(COOKING, NIGHTFIN_SOUP))
    T.ok(row ~= nil, "a learned step")
    if not row then return end
    local d = ui.details
    T.eq(row.recipe.focus and d.requires:GetText(), "Requires: Cooking Fire", row.recipe.name)
    T.ok(d.requires:IsShown(), "shown")
    local _, rel = d.status:GetPoint(1)
    T.eq(rel, d.requires, "the skill line sits under it")
    CraftWorld.Close()
end)

T.test("the Requires line adds the tools the bags hold; a missing one stays on the warning line", function()
    local function anvil(r) return r.focus == ANVIL and r.tools and r.tools[1] == HAMMER end
    local ui, row = open(BS, 85, trainerKnown(BS), { [HAMMER] = 1 }, anvil)
    if not row then return T.ok(false, "a learned anvil step") end
    local r = row.recipe
    T.eq(r.focus, ANVIL, r.name)
    T.ok(r.tools and r.tools[1] == HAMMER, r.name .. " needs the hammer")
    local name = CP.ItemName(HAMMER) or ("item " .. HAMMER)
    T.eq(ui.details.requires:GetText(), "Requires: Anvil, " .. name)
    CraftWorld.Close()
    ui, row = open(BS, 85, trainerKnown(BS), nil, anvil)
    if not row then return T.ok(false, "a learned anvil step") end
    T.eq(ui.details.requires:GetText(), "Requires: Anvil", "the hammer is not in the bags")
    T.ok((ui.details.sale:GetText() or ""):find("^Needs " .. name) ~= nil, "the warning names it")
    CraftWorld.Close()
end)

T.test("a recipe with no work spot and no tool shows no Requires line", function()
    local ui, row = open(LW, 1, trainerKnown(LW))
    if not row then return T.ok(false, "a learned step") end
    T.eq(row.recipe.focus, nil, row.recipe.name)
    T.ok(not ui.details.requires:IsShown(), "hidden")
    local _, rel = ui.details.status:GetPoint(1)
    T.eq(rel, ui.details.title, "the skill line sits under the name")
    CraftWorld.Close()
end)

T.test("without Fishing, Nightfin Soup's card says where the fish comes from; a recipe without it is the or row", function()
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    World.set(CP.charDB, "guideMode", "one")
    World.set(CP.db, "collect", true)
    CP.charDB.committed, CP.charDB.lastPlan = nil, nil
    CraftWorld.begin({ professions = { [COOKING] = { rank = 286, max = 300, known = trainerKnown(COOKING, NIGHTFIN_SOUP) } } })
    CraftWorld.Open(COOKING)
    T.advance(1)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    local main, side
    for _, row in ipairs(CP.GuideTab.ui.rows or {}) do
        if row.spell == NIGHTFIN_SOUP and not row.side then main = row
        elseif main and not side and row.side then side = row end
    end
    T.ok(main ~= nil, "Nightfin Soup leads at 286")
    if not main then return CraftWorld.Close() end
    CP.GuideTab.Pick(main)
    local fish = CP.ItemName(13759) or "item 13759"
    local sale = CP.GuideTab.ui.details.sale:GetText() or ""
    T.ok(sale:find("Buy the " .. fish .. " or fish it yourself", 1, true) ~= nil, "card: " .. sale)
    T.ok(side and side.noFish, "an or row without the fish")
    for _, pair in ipairs(side and side.recipe.reagents or {}) do T.ok(pair[1] ~= 13759, "the or row takes no Nightfin") end
    CraftWorld.Close()
end)
