-- A fishing pool is a source only in water where bites land: at Fishing 5, Greater Sagefish
-- School shows in Tirisfal Glades (lands 80%) and not in Alterac Mountains (lands 0%).

local CP = ProfLost
local G = CP.Gather
local TIRISFAL, ALTERAC, SAGEFISH_POOL = 1420, 1416, 180684

local function poolSources(zone, fishing)
    local out = {}
    for _, r in ipairs(G.ForZone(zone, { [G.FISHING] = fishing, [G.COOKING] = 1 })) do
        for _, s in ipairs(r.sources) do
            if s.entry == SAGEFISH_POOL then out[#out + 1] = s end
        end
    end
    return out
end

T.test("Tirisfal Glades lists the Greater Sagefish pool at Fishing 5 with its land chance", function()
    local found = poolSources(TIRISFAL, 5)
    T.ok(#found > 0, "the pool is a source")
    for _, s in ipairs(found) do T.eq(s.land, 80, "base -70 at skill 5") end
end)

T.test("Alterac Mountains lists no pool its bites never land in", function()
    T.eq(#poolSources(ALTERAC, 5), 0, "base 130 lands 0% at skill 5")
    T.ok(#poolSources(ALTERAC, 130) > 0, "listed once some bites land")
end)

T.test("no pool source anywhere carries a 0% land chance", function()
    for zone in pairs(CP.GatherData.zones) do
        for _, r in ipairs(G.ForZone(zone, { [G.FISHING] = 5 })) do
            for _, s in ipairs(r.sources) do
                if s.kind == "pool" then T.ok((s.land or 100) > 0, zone .. " pool " .. tostring(s.name)) end
            end
        end
    end
end)
