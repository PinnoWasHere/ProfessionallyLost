-- Follow the guide never offers a creature's drop of an item a gathering profession yields
-- (owner, 2026-11-29: "an herbalist/alchemist isn't going to want to sit there and kill mobs
-- for herbs"). Herbs, ore, fish and leather come from nodes, water and skinning; meat and cloth
-- stay creature goods. Real generated data: Forsaken Herbalists and 40 other creatures drop
-- Swiftthistle in Silverpine, and Herbalism gathers it from nodes there.

local CP = ProfLost
local G, GL = CP.Gather, CP.GatherList
local COOK, HERB = 185, 182
local DUROTAR, SILVERPINE = 1411, 1421
local SWIFTTHISTLE, BOAR_RIBS, LINEN = 2452, 769, 2589

local function none() return 0 end

local function rowFor(rows, item)
    for _, r in ipairs(rows) do
        if r.itemID == item then return r end
    end
end

local function kinds(row)
    local out = {}
    for _, s in ipairs(row and row.sources or {}) do out[s.kind] = (out[s.kind] or 0) + 1 end
    return out
end

T.test("a guide need for Swiftthistle lists its nodes and no creature", function()
    MapWorld.begin({ zone = SILVERPINE, level = 30, side = "Horde" })
    local skills = { [HERB] = 300, [COOK] = 225 }
    local rows = G.Rows(SILVERPINE, skills, { [SWIFTTHISTLE] = 10 }, none, nil, GL.ZONE_OPTS)
    local row = rowFor(rows, SWIFTTHISTLE)
    T.ok(row ~= nil, "Herbalism's nodes still give a Swiftthistle row")
    local k = kinds(row)
    T.eq(k.mob, nil, "no creature source")
    T.ok((k.node or 0) > 0, "a node source")
end)

T.test("no creature pin leads to Swiftthistle", function()
    MapWorld.begin({ zone = SILVERPINE, level = 30, side = "Horde" })
    local skills = { [HERB] = 300, [COOK] = 225 }
    local rows = G.Rows(SILVERPINE, skills, { [SWIFTTHISTLE] = 10 }, none, nil, GL.ZONE_OPTS)
    for _, p in ipairs(CP.Route.Points(SILVERPINE, rows, nil, "mob", 30)) do
        T.eq(p.items[SWIFTTHISTLE], nil, "a creature spot holds Swiftthistle")
    end
end)

T.test("boar meat for a Cooking guide still lists its creatures", function()
    MapWorld.begin({ zone = DUROTAR, level = 12, side = "Horde" })
    local rows = G.Rows(DUROTAR, { [COOK] = 225 }, { [BOAR_RIBS] = 10 }, none, nil, GL.ZONE_OPTS)
    T.ok((kinds(rowFor(rows, BOAR_RIBS)).mob or 0) > 0, "boars drop it")
end)

T.test("no row in a zone lists a creature for an item a profession yields", function()
    for _, zone in ipairs({ SILVERPINE, DUROTAR }) do
        MapWorld.begin({ zone = zone, level = 30, side = "Horde" })
        local skills = { [HERB] = 300, [COOK] = 300 }
        for _, r in ipairs(G.Rows(zone, skills, {}, none, nil, GL.ZONE_OPTS)) do
            for _, s in ipairs(r.sources) do
                if s.kind == "mob" and s.prof ~= G.SKINNING then
                    T.ok(not G.Yielded(r.itemID), "creature source for yielded item " .. r.itemID)
                end
            end
        end
    end
end)

T.test("cloth stays a creature good in the guide", function()
    MapWorld.begin({ zone = DUROTAR, level = 12, side = "Horde" })
    T.ok(not G.Yielded(LINEN), "no profession yields linen")
    T.ok(#G.ClothRows(DUROTAR, nil, 12, "Horde") > 0, "Durotar's humanoids drop cloth")
end)
