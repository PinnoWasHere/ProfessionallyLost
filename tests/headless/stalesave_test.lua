-- A plan saved by an older release can name a recipe the guide no longer ships (1.9.0 dropped the
-- camp work spot recipes). The next solve leans on that plan and must not break on the missing recipe.

local CP = ProfLost
local COOKING, LW, ENCHANTING = 185, 165, 333
local POACHED_SALMON, MIGHTFISH, CURED_RUGGED_HIDE = 18244, 18247, 19047

local function solveOver(guide, key, skill, saved)
    CP.charDB.lastPlan = CP.charDB.lastPlan or {}
    CP.charDB.lastPlan[key] = saved
    local ok, out = pcall(CP.Plan.Offline, guide, key, skill, 300, {})
    CP.charDB.lastPlan[key] = nil
    if CP.charDB.committed then CP.charDB.committed[key] = nil end
    return ok, out
end

T.test("a saved plan naming a recipe the guide dropped still solves, with Enchanting's credit", function()
    T.eq(CP.Guides[COOKING].recipes[POACHED_SALMON], nil, "the guide has no Poached Sunscale Salmon")
    T.eq(CP.Guides[LW].recipes[CURED_RUGGED_HIDE], nil, "the guide has no Cured Rugged Hide")
    local cases = {
        { COOKING, 271, { { 271, 297, POACHED_SALMON }, { 297, 300, MIGHTFISH } } },
        { LW, 225, { { 225, 231, CURED_RUGGED_HIDE } } },
    }
    for _, c in ipairs(cases) do
        local guide = CP.Guides[c[1]]
        CraftWorld.begin({ professions = { [ENCHANTING] = { rank = 1, max = 300 }, [c[1]] = { rank = c[2], max = 300 } } })
        for _, collect in ipairs({ false, true }) do
            World.set(CP.db, "collect", collect)
            local ok, out = solveOver(guide, "stalesave" .. c[1], c[2], c[3])
            T.ok(ok, ("%s from %d, collect %s: %s"):format(guide.name, c[2], tostring(collect), tostring(out)))
            if ok then T.ok(out.plan and #out.plan > 0, guide.name .. " has a plan") end
        end
    end
end)
