-- Farm with a crafting profession picked under Show lists Farm's own sections cut to the materials
-- that profession's recipes use (GatherList.CraftUses): Profit, then the gathering skill's grind
-- spots or nodes. No guide need or have / need count. Follow the guide keeps its own section.
-- Scene: Durotar at level 14, Horde.

local CP = ProfLost
local G, GL, RM = CP.Gather, CP.GatherList, CP.RouteMap
local SKIN, HERB, MINE, FISH = 393, 182, 186, 356
local ALCHEMY, LEATHER = 171, 165
local DUROTAR, ORGRIMMAR = 1411, 1454
local PEACEBLOOM, LIGHT_LEATHER, LESSER_MANA = 2447, 2318, 3385

local NAMES = { [ALCHEMY] = "Alchemy", [LEATHER] = "Leatherworking" }

-- Farm (or `mode`) in Durotar (or `zone`) with the gathering ranks in `skills` and crafting
-- profession `pick` picked on the panel.
local function scene(pick, skills, mode, zone)
    MapWorld.begin({ zone = zone or DUROTAR, x = 0.5, y = 0.5, level = 14, side = "Horde", shareSolves = true })
    for _, key in ipairs({ "routeSkip", "skinSkip", "gatherClosed", "farmClosed" }) do
        World.set(CP.db, key, nil)
    end
    World.set(CP.db, "route", true)
    World.set(CP.db, "otherZones", false)
    World.set(CP.db, "collect", true)
    World.set(CP.db, "routeMode", mode or "farm")
    World.set(CP.charDB, "gatherNeeds", { [pick] = { [pick == ALCHEMY and PEACEBLOOM or LIGHT_LEATHER] = 20 } })
    World.set(CP.charDB, "gatherSoon", nil)
    local ranks = { [pick] = 60 }
    for id, rank in pairs(skills) do ranks[id] = rank end
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        local rank = ranks[id]
        return rank and { skillID = id, rank = rank, modifier = 0, maxRank = 150 } or nil
    end)
    World.set(CP.Window, "Professions", function() return { { id = pick, name = NAMES[pick] } } end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
    World.set(G, "UpdateAllNeeds", function() end)
    World.set(CP.Waypoint, "MapPosZone", function(z) return z end)
    World.set(CP.charDB, "panelProf", pick)
    G.ResetClusters()
    RM.Forget()
    World.onEnd(function()
        RM.Update(false, {})
        T.advance(1)
        G.ResetClusters()
    end)
end

-- The drawn lines once every solve has ended.
local function settled()
    GL.Refresh()
    local frames = 0
    repeat
        T.advance(0.05, 0.05)
        frames = frames + 1
    until not (CP.GatherGuide.Warming() or RM.Solving() or RM.Passing()) or frames > 8000
    return GL.Refresh(), (GL.Drawn())
end

-- { [key] = { head, spots, nodes, items, plans } } for the sections drawn.
local function sections(lines)
    local out, cur = {}, nil
    for _, l in ipairs(lines) do
        if l.kind == "section" then
            cur = { head = l, spots = {}, nodes = {}, items = {}, plans = {} }
            out[l.key] = cur
        elseif cur and l.kind == "source" and l.spot then
            cur.spots[#cur.spots + 1] = l
        elseif cur and l.kind == "source" and l.src and l.src.kind == "node" then
            cur.nodes[#cur.nodes + 1] = l
        elseif cur and l.kind == "item" then
            cur.items[#cur.items + 1] = l
        elseif cur and l.kind == "plan" and l.itemID then
            cur.plans[#cur.plans + 1] = l
        end
    end
    return out
end

-- True when grind spot `spot` drops an item in `uses`.
local function spotUses(spot, uses)
    for item in pairs(spot.items or {}) do
        if uses[item] then return true end
    end
    return false
end

-- True when node line `l` gives an item in `uses`.
local function nodeUses(l, uses)
    local n = CP.GatherData.nodes[l.src.entry]
    for _, drop in ipairs(n and CP.GatherData.loot[n[3]] or {}) do
        if uses[drop[1]] then return true end
    end
    return false
end

T.test("uses are the guide's materials and what Mining smelts them from", function()
    local alch = GL.CraftUses(ALCHEMY)
    T.ok(alch[PEACEBLOOM], "Alchemy uses Peacebloom")
    T.ok(not alch[LIGHT_LEATHER], "Alchemy uses no Light Leather")
    local lw = GL.CraftUses(LEATHER)
    T.ok(lw[LIGHT_LEATHER], "Leatherworking uses Light Leather")
    T.ok(not lw[PEACEBLOOM], "Leatherworking uses no Peacebloom")
    for item in pairs(CP.Guides[ALCHEMY].items) do T.ok(alch[item], "every guide material counts: " .. item) end
    local bs = GL.CraftUses(164)
    T.ok(bs[2840], "Blacksmithing uses Copper Bar")
    T.ok(bs[2770], "and so Copper Ore, its smelt's reagent")
    T.eq(GL.CraftUses(SKIN), nil, "a gathering profession has no crafting uses")
end)

T.test("Farm, Leatherworking picked with Skinning: Profit and Skinning spots, all for its leathers", function()
    scene(LEATHER, { [SKIN] = 60, [HERB] = 60, [MINE] = 60 })
    local uses = CP.Guides[LEATHER].items
    local any, lines = settled()
    T.ok(any, "the list has rows")
    local s = sections(lines)
    T.ok(s[GL.PROFIT_KEY], "a Profit section")
    T.ok(s[GL.PROFIT_KEY] and #s[GL.PROFIT_KEY].plans > 0, "Profit lists goods")
    for _, l in ipairs(s[GL.PROFIT_KEY] and s[GL.PROFIT_KEY].plans or {}) do
        if not l.spotOf and not l.fit then
            T.ok(uses[l.itemID], "a Profit good Leatherworking uses: " .. tostring(l.itemID))
        end
    end
    T.ok(s[SKIN], "a Skinning section")
    T.ok(s[SKIN] and #s[SKIN].spots > 0, "Skinning lists grind spots")
    for i, l in ipairs(s[SKIN] and s[SKIN].spots or {}) do
        T.ok(spotUses(l.spot, uses), "a spot dropping a leather it uses: " .. tostring(l.spot.name))
        T.eq(l.rank, ("#%d"):format(i), "spots number from 1")
    end
    T.eq(s[HERB], nil, "no Herbalism section: it uses no herb here")
    T.eq(s[LEATHER], nil, "no guide section in Farm")
    for _, l in ipairs(lines) do
        T.ok(not (l.row and l.row.need), "no guide need on any row")
        T.ok(l.info ~= "have / need", "no have / need column")
    end
end)

T.test("Farm, Alchemy picked with Herbalism: its herbs and their nodes", function()
    scene(ALCHEMY, { [SKIN] = 60, [HERB] = 60 })
    local uses = CP.Guides[ALCHEMY].items
    local any, lines = settled()
    T.ok(any, "the list has rows")
    local s = sections(lines)
    T.ok(s[GL.PROFIT_KEY], "a Profit section")
    local herb = false
    for _, l in ipairs(s[GL.PROFIT_KEY] and s[GL.PROFIT_KEY].plans or {}) do
        if not l.spotOf and not l.fit then
            T.ok(uses[l.itemID], "a Profit good Alchemy uses: " .. tostring(l.itemID))
            herb = herb or l.itemID == PEACEBLOOM
        end
    end
    T.ok(herb, "Peacebloom is on Profit")
    T.ok(s[HERB], "a Herbalism section")
    T.ok(s[HERB] and #s[HERB].nodes > 0, "Herbalism lists nodes")
    for _, l in ipairs(s[HERB] and s[HERB].nodes or {}) do
        T.ok(nodeUses(l, uses), "a node of a herb it uses: " .. tostring(l.text))
    end
    T.eq(s[SKIN], nil, "no Skinning section: Alchemy uses no leather here")
end)

T.test("Farm, Alchemy picked without Herbalism: the empty line", function()
    scene(ALCHEMY, { [SKIN] = 60 })
    local any, lines = settled()
    T.ok(not any, "the list is empty")
    T.eq(#lines, 0, "no lines")
    T.eq(GL.EmptyText(), "Nothing for Alchemy here.")
end)

T.test("Follow the guide, Alchemy picked: its own section with have / need, as before", function()
    scene(ALCHEMY, { [HERB] = 60 }, "guide")
    local _, lines = settled()
    local s = sections(lines)
    T.ok(s[ALCHEMY], "an Alchemy section")
    T.eq(s[ALCHEMY] and s[ALCHEMY].head.info, "have / need")
    T.eq(s[GL.PROFIT_KEY], nil, "no Profit section")
    T.eq(s[HERB], nil, "no Herbalism section")
    local row = s[ALCHEMY] and s[ALCHEMY].items[1]
    T.eq(row and row.row.itemID, PEACEBLOOM, "the Peacebloom need")
    T.eq(row and row.info, "0 / 20")
end)

-- Owner, in game: Orgrimmar's open-water catches hold Lesser Mana Potion at about 1%. Leatherworking
-- uses it (Mystic Heavy Armor Kit), but a rare find is no catch to farm, so Farm lists it nowhere.
T.test("Farm, Leatherworking picked in Orgrimmar: no rare fishing find listed", function()
    T.ok(GL.CraftUses(LEATHER)[LESSER_MANA], "a reagent of a Leatherworking recipe")
    T.ok(not CP.Pricing.IsFish(LESSER_MANA), "not a fish")
    scene(LEATHER, { [SKIN] = 300, [FISH] = 5 }, "farm", ORGRIMMAR)
    local _, lines = settled()
    for _, l in ipairs(lines) do
        T.ok(l.itemID ~= LESSER_MANA and not (l.row and l.row.itemID == LESSER_MANA),
            "Lesser Mana Potion is listed: " .. tostring(l.kind) .. " " .. tostring(l.key))
    end
end)
