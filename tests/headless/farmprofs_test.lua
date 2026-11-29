-- Farm lists only what Mining, Herbalism, Fishing and Skinning gather, plus Cooking's meat and cloth
-- (owner, 2026-11-28: "I just don't want Kul'tiran in Durotar to be on the list to farm up
-- Peacebloom"). A herb, ore or fish a creature happens to drop is never a farm source; the
-- creature goods only a recipe uses (meat, eggs, cloth) stay. Real generated data: Swiftthistle
-- drops from Forsaken Herbalists and 40 other creatures, and Herbalism gathers it from nodes.

local CP = ProfLost
local G, GL, Farm = CP.Gather, CP.GatherList, CP.Farm
local COOK, HERB = 185, 182
local DUROTAR, TIRISFAL = 1411, 1420
local SWIFTTHISTLE, BOAR_RIBS, LINEN = 2452, 769, 2589

local function mobSources(item)
    local out = {}
    for _, s in ipairs(Farm.Sources(item)) do
        if s.kind == "mobs" then out[#out + 1] = s end
    end
    return out
end

-- The ids of the items a node or water gives.
local function gathered()
    local D, out = CP.GatherData, {}
    for _, n in pairs(D.nodes) do
        for _, l in ipairs(D.loot[n[3]] or {}) do out[l[1]] = true end
    end
    return out
end

T.test("no creature is a farm source of an item a node or water gives", function()
    MapWorld.begin({ zone = TIRISFAL, level = 30, side = "Alliance" })
    Farm.Reset()
    local node, bad = gathered(), {}
    local farm = CP.GatherData.Index("farm")
    for i = 1, #farm, 5 do
        local item, prof = farm[i], farm[i + 2]
        if prof == COOK and node[item] then
            for _, s in ipairs(mobSources(item)) do
                if s.entry == farm[i + 1] then bad[item] = true end
            end
        end
    end
    local list = {}
    for item in pairs(bad) do list[#list + 1] = item end
    table.sort(list)
    T.eq(table.concat(list, ","), "", "items a creature farms though a node gives them")
end)

T.test("Swiftthistle has no creature spot in Farm, and Herbalism's nodes still count", function()
    MapWorld.begin({ zone = TIRISFAL, level = 30, side = "Alliance" })
    Farm.Reset()
    T.eq(#mobSources(SWIFTTHISTLE), 0, "creatures drop Swiftthistle, so none is a Farm source")
    T.eq(Farm.Gatherable(SWIFTTHISTLE, { [COOK] = 225 }), false, "a cook alone can't farm it")
    T.eq(Farm.Gatherable(SWIFTTHISTLE, { [HERB] = 300 }), true, "an herbalist can")
end)

T.test("a Cooking skill lists no herb a creature drops in the zone's Cooking rows", function()
    MapWorld.begin({ zone = TIRISFAL, level = 30, side = "Alliance" })
    Farm.Reset()
    for _, r in ipairs(G.CookRows(TIRISFAL, { [COOK] = 225 }, GL.ZONE_OPTS)) do
        T.ok(r.itemID ~= SWIFTTHISTLE, "Cooking row for " .. r.itemID)
    end
end)

T.test("boar meat stays a Farm source for a cook", function()
    MapWorld.begin({ zone = DUROTAR, level = 12, side = "Horde" })
    Farm.Reset()
    T.ok(#mobSources(BOAR_RIBS) > 0, "boars drop it")
    T.eq(Farm.Gatherable(BOAR_RIBS, { [COOK] = 225 }), true)
    local found
    for _, r in ipairs(G.CookRows(DUROTAR, { [COOK] = 225 }, GL.ZONE_OPTS)) do
        if r.itemID == BOAR_RIBS then found = true end
    end
    T.ok(found, "Durotar's Cooking rows hold boar meat")
end)

T.test("cloth stays a Farm good (owner, 2026-11-28: it is required for Tailoring)", function()
    MapWorld.begin({ zone = DUROTAR, level = 12, side = "Horde" })
    Farm.Reset()
    T.eq(Farm.Gatherable(LINEN, {}), true, "linen needs no gathering skill")
    T.ok(#G.ClothRows(DUROTAR, nil, 12, "Horde") > 0, "Durotar's humanoids drop cloth")
end)
