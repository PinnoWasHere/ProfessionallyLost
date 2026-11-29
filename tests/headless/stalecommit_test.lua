-- A saved plan holds its steps (decision 0007), but only while each can still be done under the
-- current data and settings. Owner, 2026-11-29: Leatherworking 176 under Gather it yourself still showed
-- Heavy Scorpid Helm 295-300 from a plan saved before Cured Rugged Hide became stock only. Level-as-you-go
-- never plans a main step on a stock-only material (Solver.Plan's `rareFromStock`), so a saved step that
-- needs one is not doable and the fresh route replaces it.

local CP = ProfLost
local GT = CP.GuideTab
local LW, SKINNING = 165, 393
local THICK_KIT, HEADBAND, PANTS, RUGGED_KIT = 10487, 10507, 10548, 19058
local WICKED, CHIMERIC, RUNIC, SCORPID_HELM = 19049, 19053, 19082, 19088
local CURED_RUGGED = 15407

-- Every trainer recipe up to `rank`.
local function known(rank)
    local out = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= rank then out[#out + 1] = id end
    end
    return out
end

-- Leatherworking 176/225 with Skinning, level 45, Gather it yourself as `collect`.
local function character(collect, bags)
    MapWorld.begin({ zone = 1417, level = 45, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = 176, max = 225, known = known(176) },
                                       [SKINNING] = { rank = 180, max = 300 } }, bags = bags })
    World.set(CP.db, "collect", collect)
    World.set(CP.charDB, "lastPlan", nil)
    World.set(CP.charDB, "committed", nil)
    CP.Plan.Invalidate()
end

-- The owner's plan as saved before the data change: shown, current step 176-196.
local function saved()
    local ctx = CP.Plan.Context(LW)
    local steps = {
        { 176, 196, THICK_KIT, nil, 20, nil, nil, nil, 20 },
        { 196, 210, HEADBAND, nil, 14, nil, nil, nil, 14 },
        { 210, 225, PANTS, nil, 15, nil, nil, nil, 15 },
        { 225, 235, RUGGED_KIT, nil, 10, nil, nil, nil, 10 },
        { 235, 263, WICKED, nil, 30, nil, nil, nil, 30 },
        { 263, 270, CHIMERIC, nil, 8, nil, nil, nil, 8 },
        { 270, 295, RUNIC, nil, 26, nil, nil, nil, 26 },
        { 295, 300, SCORPID_HELM, nil, 8, nil, nil, nil, 8 },
    }
    local c = { version = CP.Plan.COMMIT_VERSION, ctx = ctx, reach = true, costfix = true, shown = true,
                skill = 176, made = 0, curKey = THICK_KIT .. ":176:196", current = 1, steps = steps }
    World.set(CP.charDB, "committed", { [LW] = { [ctx] = c } })
    CP.Plan.Invalidate()
end

local function shownSteps()
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel:Refresh()
    local out = {}
    for _, row in ipairs(GT.ui.rows) do
        if row.spell and not row.side and not (row.rank or row.train) then out[#out + 1] = row end
    end
    CraftWorld.Close()
    return out
end

local function uses(rows, spell)
    for _, row in ipairs(rows) do
        if row.spell == spell then return true end
    end
    return false
end

local function text(rows)
    local s = {}
    for _, row in ipairs(rows) do s[#s + 1] = ("%d-%d %s"):format(row.from, row.to, row.recipe and row.recipe.name or row.spell) end
    return table.concat(s, ", ")
end

T.test("Level-as-you-go: a saved step on a stock-only material gives way to the fresh route", function()
    character(true)
    saved()
    local rows = shownSteps()
    T.ok(not uses(rows, SCORPID_HELM), "no Heavy Scorpid Helm: " .. text(rows))
    T.eq(rows[#rows] and rows[#rows].to, 300, "reaches 300: " .. text(rows))
    T.eq(rows[1] and rows[1].spell, THICK_KIT, "the current step holds")
end)

T.test("Level-as-you-go: no saved step on a stock-only material is doable or locked", function()
    character(true, { [CURED_RUGGED] = 0 })
    local guide = CP.Guides[LW]
    local f = { 295, 300, SCORPID_HELM, nil, 8, nil, nil, nil, 8 }
    T.ok(not CP.Plan.Doable(guide, f, 176, { [SCORPID_HELM] = true }), "Heavy Scorpid Helm")
    T.ok(CP.Plan.Doable(guide, { 270, 295, RUNIC, nil, 26 }, 176, { [RUNIC] = true }), "Runic Leather Headband")
end)

T.test("Buy-and-power-level: the same saved plan keeps the helm, its hide bought", function()
    character(false)
    local guide = CP.Guides[LW]
    local f = { 295, 300, SCORPID_HELM, nil, 8, nil, nil, nil, 8 }
    T.ok(CP.Plan.Doable(guide, f, 176, { [SCORPID_HELM] = true }), "doable when bought")
end)
