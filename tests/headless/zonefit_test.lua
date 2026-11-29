-- Zone fit: a picked zone lists no creature or pool that obviously belongs next door. Tirisfal
-- Glades' data holds Western Plaguelands' Diseased Black Bears and Wolves (level 51-54) at its
-- east edge and Lordamere Lake's Greater Sagefish School, and the game's map lookup keeps
-- them (stubbed here as the game answers: every Tirisfal point is Tirisfal). Scene: a Horde
-- character, level 60, in Stranglethorn Vale with Tirisfal picked, Skinning 300, Fishing 5,
-- Cooking 1, the guides short of 68 Raw Greater Sagefish and 40 each of Thick and Rugged Leather.
-- Real generated data.

local CP = ProfLost
local G, GL, RM = CP.Gather, CP.GatherList, CP.RouteMap
local SKIN, COOK, FISH = 393, 185, 356
local STV, TIRISFAL, WPL, WETLANDS, ALTERAC = 1434, 1420, 1422, 1437, 1416
local DISEASED_BEAR, DISEASED_WOLF = 1815, 1817
local GREATER_DUSKBAT, VAMPIRIC_DUSKBAT = 1553, 1554
local ELDER_RAZORMAW, RED_SCALEBANE, STRASHAZ_HYDRA = 1019, 1047, 4374
local DUSTWALLOW, BARRENS = 1445, 1413
local SAGEFISH_POOL, GREATER_SAGEFISH_POOL, BLACKMOUTH_POOL = 180656, 180684, 180582
local GREATER_SAGEFISH, THICK_LEATHER, RUGGED_LEATHER = 21153, 4304, 8170

-- Every item the bear and the wolf skin into (Rugged and Thick Leather, Warbear Leather, hides).
local function neighbourSkins()
    local D, out = CP.GatherData, {}
    for _, entry in ipairs({ DISEASED_BEAR, DISEASED_WOLF }) do
        for _, l in ipairs(D.loot[D.mobs[entry][4][SKIN]]) do out[l[1]] = true end
    end
    return out
end

local function scene(mode)
    MapWorld.begin({ zone = STV, x = 0.5, y = 0.5, level = 60, side = "Horde", shareSolves = true })
    World.set(CP.db, "route", true)
    World.set(CP.db, "otherZones", false)
    World.set(CP.db, "routeMode", mode)
    World.set(CP.db, "collect", true)
    World.set(CP.db, "fishCook", false)
    World.set(CP.db, "skinSkip", nil)
    World.set(CP.db, "routeSkip", nil)
    World.set(CP.db, "gatherClosed", nil)
    World.set(CP.db, "farmClosed", nil)
    World.set(CP.charDB, "gatherZone", nil)
    World.set(CP.charDB, "vendorWatch", nil)
    local needs = { [COOK] = { [GREATER_SAGEFISH] = 68 }, [SKIN] = { [THICK_LEATHER] = 40, [RUGGED_LEATHER] = 40 } }
    World.set(CP.charDB, "gatherNeeds", needs)
    World.set(CP.charDB, "gatherSoon", needs)
    local ranks = { [SKIN] = 300, [FISH] = 5, [COOK] = 1 }
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        local rank = ranks[id]
        return rank and { skillID = id, rank = rank, modifier = 0, maxRank = 300 } or nil
    end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
    World.set(G, "UpdateAllNeeds", function() end)
    World.set(CP.Pricing, "SaleValue", function(item) return item % 50 + 1, nil end)
    World.set(CP.Pricing, "AuctionAge", function() return 3600 end)
    World.set(CP.Waypoint, "MapPosZone", function(z) return z end)
    GL.SetPanelProf(nil)
    G.ResetClusters()
    RM.Forget()
    World.onEnd(function()
        RM.Update(false, {})
        T.advance(1)
        G.ResetClusters()
    end)
end

-- The picked zone's drawn lines once its guides and routes settle.
local function picked(zone)
    GL.SetZone(zone)
    local frames = 0
    repeat
        T.advance(0.05, 0.05)
        frames = frames + 1
    until not (CP.GatherGuide.Warming() or RM.Solving() or RM.Passing()) or frames > 8000
    GL.Refresh()
    T.eq(GL.zone, zone, "the panel lists the picked zone")
    return (GL.Drawn())
end

-- What the lines name: item rows, sources and grind spots' creatures, as text for a failure.
local function named(lines)
    local items, creatures, out = {}, {}, {}
    for _, l in ipairs(lines) do
        if l.kind == "item" and l.row then items[l.row.itemID] = true end
        if l.src and l.src.entry then creatures[l.src.entry] = true end
        if l.spot then
            for name in pairs(l.spot.about or {}) do creatures[name] = true end
        end
        out[#out + 1] = tostring(l.text)
    end
    return items, creatures, table.concat(out, " | ")
end

-- Everything next door the lines show, sorted, so one failure names all of it.
local function neighbours(lines)
    local items, creatures, text = named(lines)
    local found = {}
    for _, who in ipairs({ DISEASED_BEAR, DISEASED_WOLF, GREATER_SAGEFISH_POOL,
                           "Diseased Black Bear", "Diseased Wolf" }) do
        if creatures[who] then found[#found + 1] = "source " .. tostring(who) end
    end
    if items[GREATER_SAGEFISH] then found[#found + 1] = "row Raw Greater Sagefish" end
    for item in pairs(neighbourSkins()) do
        if items[item] then found[#found + 1] = "row " .. item end
    end
    table.sort(found)
    return found, text
end

local function noNeighbours(lines)
    local found, text = neighbours(lines)
    T.eq(table.concat(found, ", "), "", "nothing from next door: " .. text)
end

T.test("Follow the guide: picked Tirisfal lists no Plaguelands beast and no Greater Sagefish", function()
    scene(nil)
    noNeighbours(picked(TIRISFAL))
    for _, row in ipairs(G.ForZone(TIRISFAL, G.Skills(), GL.ZONE_OPTS)) do
        for _, s in ipairs(row.sources) do
            T.ok(s.entry ~= DISEASED_BEAR and s.entry ~= DISEASED_WOLF and s.entry ~= GREATER_SAGEFISH_POOL,
                "Tirisfal source " .. tostring(s.name))
        end
    end
end)

T.test("Farm: picked Tirisfal has no Plaguelands leather in Profit, the menu or the spots", function()
    scene("farm")
    local found, text = neighbours(picked(TIRISFAL))
    local skins = neighbourSkins()
    for _, g in ipairs(GL.FarmGoods(TIRISFAL, {}, G.Skills())) do
        if skins[g.item] then found[#found + 1] = "Profit good " .. g.item end
    end
    for _, m in ipairs(GL.FarmLeathers(TIRISFAL, G.Skills())) do
        if skins[m.item] then found[#found + 1] = "Farm menu leather " .. m.item end
    end
    T.eq(table.concat(found, ", "), "", "nothing from next door: " .. text)
end)

T.test("every zone-kept view agrees: the neighbours have no spawn in Tirisfal", function()
    scene(nil)
    for _, entry in ipairs({ DISEASED_BEAR, DISEASED_WOLF }) do
        T.ok(CP.GatherData.zones[TIRISFAL].mobs[entry] ~= nil, "the data lists " .. entry .. " under Tirisfal")
        T.eq(#G.Clusters(TIRISFAL, "mobs", entry), 0, "no cluster of " .. entry)
        T.ok(not G.Farmable("mobs", entry, TIRISFAL))
        T.ok(G.Farmable("mobs", entry, WPL), entry .. " stays in Western Plaguelands")
    end
    T.eq(#G.Clusters(TIRISFAL, "nodes", GREATER_SAGEFISH_POOL), 0, "no Greater Sagefish School")
    T.ok(G.Farmable("nodes", GREATER_SAGEFISH_POOL, ALTERAC), "Alterac keeps its Greater Sagefish School")
    T.ok(G.PoolWater(GREATER_SAGEFISH_POOL, TIRISFAL) > CP.GatherData.zones[TIRISFAL].fish.base + G.ZONE_FIT_SKILL)
    T.eq(#CP.Fishing.LockedPools(TIRISFAL, 5), 0)
end)

T.test("Tirisfal keeps its own beasts and pools", function()
    scene(nil)
    for _, entry in ipairs({ GREATER_DUSKBAT, VAMPIRIC_DUSKBAT }) do
        T.ok(G.Farmable("mobs", entry, TIRISFAL), "creature " .. entry)
    end
    for _, entry in ipairs({ SAGEFISH_POOL, BLACKMOUTH_POOL }) do
        T.ok(G.Fits("nodes", entry, TIRISFAL), "pool " .. entry .. " fits")
        T.ok(G.Farmable("nodes", entry, TIRISFAL), "pool " .. entry)
    end
    local pools = {}
    for _, row in ipairs(G.ForZone(TIRISFAL, G.Skills(), GL.ZONE_OPTS)) do
        for _, s in ipairs(row.sources) do
            if s.kind == "pool" then pools[s.entry] = true end
        end
    end
    T.ok(pools[SAGEFISH_POOL] and pools[BLACKMOUTH_POOL], "Sagefish and Oily Blackmouth Schools are sources")
end)

T.test("a zone's real high-level beasts stay: a little over its range, and its residents", function()
    scene(nil)
    local top = G.ZoneLevels(WETLANDS)[2]
    T.ok(CP.GatherData.mobs[ELDER_RAZORMAW][2] > top, "Elder Razormaw tops the Wetlands' range")
    T.ok(G.Farmable("mobs", ELDER_RAZORMAW, WETLANDS), "Elder Razormaw stays")
    T.ok(CP.GatherData.mobs[RED_SCALEBANE][2] > top + G.ZONE_FIT_LEVELS, "Grim Batol's dragons are far above it")
    T.ok(G.Farmable("mobs", RED_SCALEBANE, WETLANDS), "Red Scalebane stays in the Wetlands")
    T.ok(G.Fits("mobs", STRASHAZ_HYDRA, DUSTWALLOW), "Alcaz Island's naga stay in Dustwallow")
    T.ok(not G.Fits("mobs", STRASHAZ_HYDRA, BARRENS), "and leave the Barrens, whose rectangle holds them too")
end)
