-- Gather.Yielded counts a fishing pool's loot only at Pricing.IsFish's thresholds, so a rare pool
-- find (Elemental Water from the Patch of Elemental Water) keeps the creatures that drop it.

local CP = ProfLost
local G = CP.Gather
local ELEMENTAL_WATER, STONESCALE_EEL, STRANGLEKELP = 7070, 13422, 3820

local ZONE, MOB = 1411, 999001

-- Durotar gains a creature that drops `item` (cooking-skill loot, as the data's creature drops are).
local function dropper(item)
    local D = CP.GatherData
    World.set(D.zones[ZONE].mobs, MOB, true)
    World.set(D.mobs, MOB, { "Test Elemental", 40, 42, { [185] = "ctest" } })
    World.set(D.loot, "ctest", { { item, 50, 1 } })
end

T.test("a rare pool find is not yielded, a pool fish and Stranglekelp are", function()
    T.ok(not G.Yielded(ELEMENTAL_WATER), "Elemental Water is a rare find")
    T.ok(G.Yielded(STONESCALE_EEL), "Stonescale Eel is a catch")
    T.ok(G.Yielded(STRANGLEKELP), "Stranglekelp is picked and fished")
end)

T.test("Yielded agrees with IsFish for every item a fishing pool gives", function()
    local D = CP.GatherData
    for _, n in pairs(D.nodes) do
        if n[4] == G.FISHING then
            for _, l in ipairs(D.loot[n[3]] or {}) do
                if CP.Pricing.IsFish(l[1]) then T.ok(G.Yielded(l[1]), l[1] .. " is a catch") end
            end
        end
    end
end)

T.test("Elemental Water lists the creatures that drop it, a catch does not", function()
    dropper(ELEMENTAL_WATER)
    local list = G.BuildZone(ZONE, { [185] = 300, [G.FISHING] = 300 }, {})
    local mob = false
    for _, row in ipairs(list) do
        if row.itemID == ELEMENTAL_WATER then
            for _, src in ipairs(row.sources) do mob = mob or src.kind == "mob" end
        end
    end
    T.ok(mob, "a creature source for Elemental Water")
end)

T.test("a creature that drops a pool fish is no source", function()
    dropper(STONESCALE_EEL)
    local list = G.BuildZone(ZONE, { [185] = 300, [G.FISHING] = 300 }, {})
    for _, row in ipairs(list) do
        if row.itemID == STONESCALE_EEL then
            for _, src in ipairs(row.sources) do T.ok(src.kind ~= "mob", "no creature source for the eel") end
        end
    end
end)
