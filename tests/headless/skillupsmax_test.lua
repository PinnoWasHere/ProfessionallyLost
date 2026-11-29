-- A gathering profession at the top rank (300) has no Skill-ups section; below it, including a
-- rank cap waiting for training (150/150), the section stays. Scene: Stonetalon, Skinning.

local CP = ProfLost
local G, GL, RM = CP.Gather, CP.GatherList, CP.RouteMap
local SKIN, STONETALON = 393, 1442

local function scene(rank, maxRank, farming)
    MapWorld.begin({ zone = STONETALON, x = 0.33, y = 0.68, level = 40, side = "Horde", shareSolves = true })
    for _, key in ipairs({ "routeSkip", "skinSkip", "gatherClosed", "farmClosed" }) do World.set(CP.db, key, nil) end
    World.set(CP.db, "route", true)
    World.set(CP.db, "otherZones", true)
    World.set(CP.db, "routeMode", farming and "farm" or nil)
    World.set(CP.db, "collect", true)
    World.set(CP.charDB, "panelProf", nil)
    World.set(CP.charDB, "gatherNeeds", {})
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        if id == SKIN then return { skillID = id, rank = rank, maxRank = maxRank, modifier = 0 } end
        return nil
    end)
    World.patch("C_Item.GetItemCount", function() return 3 end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
    World.set(CP.Waypoint, "MapPosZone", function(z) return z end)
    World.set(G, "UpdateAllNeeds", function() end)
    G.ResetClusters()
    World.onEnd(function()
        G.ResetClusters()
        RM.Update(false, {})
    end)
end

local function lines()
    GL.Refresh()
    for _ = 1, 60 do
        T.advance(1)
        if not RM.ZonesReport()[1]:find("running", 1, true) then break end
    end
    T.advance(1)
    return GL.Drawn()
end

local function hasSkillUps(list)
    for _, l in ipairs(list) do
        if l.subhead and l.text == GL.SKILLUPS_HEAD then return true end
    end
    return false
end

-- True when the list holds a "no skill-ups here" line for Skinning.
local function hasWhy(list)
    for _, l in ipairs(list) do
        if l.why == G.SKINNING then return true end
    end
    return false
end

T.test("Skinning 300 shows no Skill-ups section or rows", function()
    scene(300, 300)
    local list = lines()
    T.eq(hasSkillUps(list), false, "no Skill-ups heading at 300")
    T.eq(hasWhy(list), false, "no why line at 300")
    T.eq(#GL.SkillUpLines(STONETALON, G.SKINNING, 300), 0, "no Skill-ups lines at 300")
    T.eq(GL.WhyLines(STONETALON, G.SKINNING, 300), nil, "no why lines at 300")
end)

T.test("Skinning 300 in Farm shows no Skill-ups section", function()
    scene(300, 300, true)
    T.eq(hasSkillUps(lines()), false, "no Skill-ups heading in Farm at 300")
end)

T.test("Skinning 299 still shows Skill-ups", function()
    scene(299, 300)
    local list = lines()
    T.ok(hasSkillUps(list) or hasWhy(list), "Skill-ups heading or its why line at 299")
    T.ok(GL.WhyLines(STONETALON, G.SKINNING, 299), "299 keeps its why line here")
end)

T.test("Skinning 150/150 still shows Skill-ups", function()
    scene(150, 150)
    T.eq(hasSkillUps(lines()), true, "Skill-ups heading at 150/150")
end)

T.test("Herbalism and Mining routes read no skill-up node at 300", function()
    local skills = { [G.HERBALISM] = 300, [G.MINING] = 300 }
    scene(300, 300)
    T.eq(#G.SkillRows(STONETALON, skills, true), 0, "wide route rows at 300")
    T.eq(#G.SkillRows(STONETALON, skills, false), 0, "route rows at 300")
end)
