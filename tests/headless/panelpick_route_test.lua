-- The map follows the Gathering panel's Show pick: one profession picked, the route and grind
-- spots hold only what that profession lists, as the panel does. A crafting pick keeps what its
-- guide needs; All keeps everything.

local CP = ProfLost
local G, GL, RM = CP.Gather, CP.GatherList, CP.RouteMap
local HBD = LibStub("HereBeDragons-2.0")
local SKIN, HERB, MINE, COOK = 393, 182, 186, 185
local ALCHEMY = 171
local DUROTAR = 1411
local MEAT, PEACEBLOOM = 769, 2447

local NEEDS = { [COOK] = { [MEAT] = 40 }, [ALCHEMY] = { [PEACEBLOOM] = 30 } }

-- The player in Durotar at level 12 with Skinning, Herbalism, Mining, Cooking and Alchemy, the
-- guides needing meat and Peacebloom, Follow the guide, the panel showing `pick` (nil for All).
local function scene(pick)
    MapWorld.begin({ zone = DUROTAR, x = 0.5, y = 0.5, level = 12, side = "Horde" })
    World.set(HBD, "GetWorldCoordinatesFromZone", function(_, x, y, z) return x * 1000 + z, y * 1000, 1 end)
    for _, key in ipairs({ "routeMode", "routeSkip", "skinSkip", "gatherClosed", "farmClosed" }) do
        World.set(CP.db, key, nil)
    end
    World.set(CP.db, "route", true)
    World.set(CP.db, "otherZones", false)
    World.set(CP.db, "collect", true)
    World.set(CP.charDB, "gatherNeeds", NEEDS)
    World.set(CP.charDB, "gatherSoon", NEEDS)
    World.set(CP.charDB, "panelProf", pick)
    local ranks = { [SKIN] = 60, [HERB] = 60, [MINE] = 60, [COOK] = 60, [ALCHEMY] = 60 }
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        local rank = ranks[id]
        return rank and { skillID = id, rank = rank, modifier = 0, maxRank = 150 } or nil
    end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(G, "UpdateAllNeeds", function() end)
    World.set(CP.Waypoint, "MapPosZone", function(z) return z end)
    G.ResetClusters()
    RM.Forget()
    World.onEnd(function()
        RM.Update(false, {})
        T.advance(1)
        G.ResetClusters()
    end)
end

-- The route rows' items and the grind spots' professions, after every solve ends.
local function view()
    GL.Refresh()
    local frames = 0
    repeat
        T.advance(0.05, 0.05)
        frames = frames + 1
    until not (CP.GatherGuide.Warming() or RM.Solving() or RM.Passing()) or frames > 8000
    GL.Refresh()
    local v = { items = {}, spots = {} }
    for _, r in ipairs(GL.RouteRows(DUROTAR, nil, true)) do v.items[r.itemID] = true end
    for _, s in ipairs((RM.Spots())) do v.spots[s.prof or G.SKINNING] = true end
    return v
end

T.test("with All the map routes the meat and the herbs", function()
    scene(nil)
    local v = view()
    T.ok(v.items[MEAT], "the meat need is routed")
    T.ok(v.spots[COOK], "the meat has grind spots")
    T.ok(v.items[PEACEBLOOM], "the herb need is routed")
end)

T.test("a crafting pick routes only what its guide needs", function()
    scene(ALCHEMY)
    T.eq(GL.PanelProf(), ALCHEMY, "the panel shows Alchemy")
    local v = view()
    T.ok(v.items[PEACEBLOOM], "Alchemy's Peacebloom is routed")
    T.ok(not v.items[MEAT], "Cooking's meat is not routed")
    T.ok(not v.spots[COOK], "and has no grind spots")
end)

T.test("a gathering pick routes only its own sources", function()
    scene(HERB)
    local v = view()
    T.ok(v.items[PEACEBLOOM], "Peacebloom is routed under Herbalism")
    T.ok(not v.items[MEAT], "Cooking's meat is not routed")
    T.ok(not v.spots[COOK], "and has no grind spots")
    for _, r in ipairs(GL.RouteRows(DUROTAR, nil, true)) do
        for _, src in ipairs(r.sources) do
            T.eq(src.prof, HERB, "every source is Herbalism's: " .. tostring(src.name))
        end
    end
end)

T.test("a Cooking pick keeps the meat", function()
    scene(COOK)
    local v = view()
    T.ok(v.items[MEAT], "the meat need is routed")
    T.ok(v.spots[COOK], "with its grind spots")
    T.ok(not v.items[PEACEBLOOM], "the herb need is not")
end)
