-- A level-up can move a shut guide's plan, since the gathering reach reads the level
-- (Plan.ReachKey). Its saved needs, which the other guide's tags and the gathering list read,
-- follow the plan the level-up leaves. From the simulator's
-- cooking-horde-collect-new-withfishing-s1: Cooking 51 and Fishing 50 in Mulgore at level 5,
-- with Fishing's window open, levelling to 10.

local CP = ProfLost
local COOK, FISH = 185, 356
local MULGORE = 1412
local SMALLFISH = 7751   -- Brilliant Smallfish

-- Cooking's needs to 300 from a plan solved now.
local function fresh()
    local live = CP.Plan.Shut(COOK)
    return live and live.plan and CP.Gather.NeedsTo(live, CP.Queue.End(live.guide)) or {}
end

local function differ(a, b)
    for item, n in pairs(a) do
        if (b[item] or 0) ~= n then return item end
    end
    for item, n in pairs(b) do
        if (a[item] or 0) ~= n then return item end
    end
end

T.test("a level-up saves a shut guide's needs from the plan it leaves", function()
    MapWorld.begin({ zone = MULGORE, x = 0.5, y = 0.5, level = 5, side = "Horde" })
    CraftWorld.begin({ professions = { [COOK] = { rank = 51, max = 75, known = { SMALLFISH } },
                                       [FISH] = { rank = 50, max = 150 } } })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "fishCook", true)
    for _, k in ipairs({ "lastPlan", "committed", "gatherNeeds", "gatherSoon", "nextStep" }) do
        World.set(CP.charDB, k, nil)
    end
    CP.Plan.Invalidate()
    T.fire("PLAYER_ENTERING_WORLD", false, false)
    T.advance(2)
    local before = CP.charDB.gatherNeeds and CP.charDB.gatherNeeds[COOK]
    T.ok(before ~= nil and CP.charDB.nextStep and CP.charDB.nextStep[COOK], "Cooking's needs and step are saved")
    T.eq(differ(before or {}, fresh()), nil, "at level 5 the saved needs are the plan's")

    -- Fishing's window stays open through the level-up, so the replan solves only the guides whose
    -- reach moved since their needs were saved.
    CraftWorld.Open(FISH)
    World.onEnd(CraftWorld.Close)
    T.advance(0.5)
    MapWorld.SetLevel(10)
    T.advance(3)
    local now = fresh()
    T.ok(differ(before or {}, now) ~= nil, "level 10 moves Cooking's plan")
    local after = CP.charDB.gatherNeeds and CP.charDB.gatherNeeds[COOK] or {}
    local item = differ(after, now)
    T.eq(item, nil, item and ("saved need of item %d is %d, the plan needs %d"):format(
        item, after[item] or 0, now[item] or 0) or "the saved needs are the plan's")
end)
