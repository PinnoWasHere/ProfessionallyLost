-- The Fishing plan line and its pool rows say how long a step takes and when a pool opens.
-- The plan line reads "~N catches"; a pool that lands reads "85% · ~N casts"; a pool above the
-- skill is muted and reads "from Fishing N". Tooltips hold two columns: "Catch chance  80% · all
-- at 25", "Casts for 68  ~100", and below the skill "Catch chance  from 126 · 100% at 225" in red.
-- Every number comes from Gather.LandChance. Scenes: Fishing 5 in Tirisfal Glades (water base
-- -70) and in Alterac Mountains (base 130), the Cooking guide short of 68 Raw Sagefish.

local CP = ProfLost
local F, G, GL, S = CP.Fishing, CP.Gather, CP.GatherList, CP.Style
local FISH, COOK = 356, 185
local TIRISFAL, ALTERAC = 1420, 1416
local SAGEFISH_POOL, RAW_SAGEFISH = 180656, 21071
local DOT = " \194\183 "

T.test("the skills where bites start and finish landing come from Gather.LandChance", function()
    T.eq({ F.LandRange(130) }, { 126, 225 }, "Alterac's water")
    T.eq({ F.LandRange(-70) }, { -74, 25 }, "Tirisfal's water")
    T.eq({ F.LandRange(130, 25) }, { 101, 200 }, "a +25 lure brings both down")
    local bad = {}
    for zone, z in pairs(CP.GatherData.zones) do
        local b = z.fish and z.fish.base
        for _, mod in ipairs(b and { 0, 25 } or {}) do
            local from, all = F.LandRange(b, mod)
            local ok = G.LandChance(from - 1 + mod, b) == 0 and G.LandChance(from + mod, b) > 0
                and G.LandChance(all - 1 + mod, b) < 100 and G.LandChance(all + mod, b) == 100
            for rank = from, all - 1 do
                ok = ok and F.AllLandAt(rank, G.LandChance(rank + mod, b)) == all
            end
            if not ok then bad[#bad + 1] = ("%d (base %d, +%d)"):format(zone, b, mod) end
        end
    end
    T.eq(bad, {}, "every water's ends match LandChance")
end)

T.test("casts count the fish that get away", function()
    T.eq(F.CastsFor(68, 85, 80), 100, "68 at 85% of bites, 80% landing")
    T.eq(F.CastsFor(68, 85, 100), 80)
    T.eq(F.CastsFor(10, 5, 100, 2), 100, "two a catch halve the casts")
end)

T.test("a pool's text: casts while it lands, the opening skill while it doesn't", function()
    local row = { itemID = RAW_SAGEFISH, name = "Raw Sagefish", need = 1, have = 0 }
    local reach = { from = 126, all = 225 }
    local info, tip = CP.GatherList.FishText({ kind = "pool", chance = 85, land = 100 }, row, reach)
    T.eq(info, "85%" .. DOT .. "~2 casts")
    T.eq(tip, { { "Raw Sagefish", "85%" }, { "Casts for 1", "~2" } }, "no Catch chance line once all land")
    info = CP.GatherList.FishText({ kind = "pool", chance = 100, land = 100 }, row, reach)
    T.eq(info, "100%" .. DOT .. "~1 cast", "one cast, singular")
    info, tip = CP.GatherList.FishText({ kind = "pool", chance = 85, land = 0, locked = true }, row, reach)
    T.eq(info, "from Fishing 126")
    T.eq(tip, { { "Catch chance", "from 126" .. DOT .. "100% at 225", S.color.bad } }, "in the bad ink")
    info, tip = CP.GatherList.FishText({ kind = "water", chance = 30, land = 80 }, { itemID = 1, name = "x", need = false, have = 0 })
    T.eq(info, "30%", "Farm weighs no need: no casts")
    T.eq(tip, { { "x", "30%" }, { "Catch chance", "80%" } })
end)

-- The player at Fishing `rank` (+`mod`, cap 75) in `zone`, level 20, the Cooking guide short of
-- 68 Raw Sagefish.
local function scene(zone, rank, mod, max)
    Visual.begin()
    MapWorld.begin({ zone = zone, x = 0.5, y = 0.5, level = 20, side = "Horde" })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "fishCook", false)
    World.set(CP.db, "routeSkip", nil)
    World.set(CP.db, "routeMode", nil)
    World.set(CP.charDB, "gatherNeeds", { [COOK] = { [RAW_SAGEFISH] = 68 } })
    World.set(CP.charDB, "gatherSoon", { [COOK] = { [RAW_SAGEFISH] = 68 } })
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        return id == FISH and { skillID = id, rank = rank, modifier = mod or 0, maxRank = max or 75 } or nil
    end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(CP, "ItemName", function(id) return id == RAW_SAGEFISH and "Raw Sagefish" or ("item " .. id) end)
    World.set(G, "UpdateAllNeeds", function() end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
end

-- The drawn row for the first line `pick` accepts, and its line.
local function drawn(pick)
    local lines, rows, offset = GL.Drawn()
    for i, r in ipairs(rows) do
        local l = r:IsShown() and lines[offset + i]
        if l and pick(l) then return r, l end
    end
end

-- The tooltip a row's hover writes, as { left, right, rgb of the right } lines.
local function hover(r)
    local out = {}
    World.set(GameTooltip, "SetOwner", function() end)
    World.set(GameTooltip, "SetText", function(_, t) out[#out + 1] = { t } end)
    World.set(GameTooltip, "AddLine", function(_, t) out[#out + 1] = { t } end)
    World.set(GameTooltip, "AddDoubleLine", function(_, l, rt, _, _, _, r2, g2, b2)
        out[#out + 1] = { l, rt, { r2, g2, b2 } }
    end)
    World.set(GameTooltip, "Show", function() end)
    r:GetScript("OnEnter")(r)
    return out
end

local function rgb(c) return { c[1], c[2], c[3] } end

-- A tooltip as one line of text, numbers to two places, so a failure shows what differs.
local function flat(v)
    if type(v) == "number" then return ("%.2f"):format(v) end
    if type(v) ~= "table" then return tostring(v) end
    local parts = {}
    for _, x in ipairs(v) do parts[#parts + 1] = flat(x) end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function sagefishRow()
    return drawn(function(l) return l.kind == "item" and l.row.itemID == RAW_SAGEFISH end)
end

-- Opens the Raw Sagefish row and returns its drawn pool row and line. The row folds
-- again when the test ends, since the list keeps which rows are open.
local function openPool()
    local item, l = sagefishRow()
    T.ok(item ~= nil, "the Raw Sagefish row is drawn")
    if not item then return end
    T.eq(item.info:GetText(), "0 / 68")
    if not l.open then
        item:GetScript("OnClick")(item)
        World.onEnd(function()
            local again, line = sagefishRow()
            if again and line.open then again:GetScript("OnClick")(again) end
            T.advance(1)
        end)
    end
    T.advance(1)
    return drawn(function(x) return x.kind == "source" and x.src and x.src.entry == SAGEFISH_POOL end)
end

T.test("Tirisfal at Fishing 5: the plan line counts catches and the pool counts casts", function()
    scene(TIRISFAL, 5)
    GL.Refresh()
    T.advance(0.1)
    local plan, pl = drawn(function(l) return l.kind == "plan" and (l.text or ""):find("^Fish") ~= nil end)
    T.ok(plan ~= nil, "the plan line is drawn")
    T.eq(pl.text, "Fish here to 75")
    T.eq(plan.info:GetText(), ("~%d catches"):format(F.CatchesTo(5, 75)), "catches to 75, not the land share")
    local L = rgb(S.color.label)
    T.eq(flat(hover(plan)), flat { { "Fish here to 75" }, { "Catches to 75", "~70", L }, { "Catch chance", "80%" .. DOT .. "100% at 25", L } })

    local pool, line = openPool()
    T.ok(pool ~= nil, "the pool row is drawn")
    if not pool then return end
    T.ok(not line.muted, "a pool that lands is not muted")
    T.eq(pool.info:GetText(), "85%" .. DOT .. "~100 casts", "68 at 85%, 80% landing")
    T.eq(flat(rgb({ pool.name:GetTextColor() })), flat(rgb(S.color.text)))
    T.eq(flat(hover(pool)), flat { { "Sagefish School" }, { "Raw Sagefish", "85%", L },
        { "Catch chance", "80%" .. DOT .. "100% at 25", L }, { "Casts for 68", "~100", L } })
end)

T.test("Alterac at Fishing 5: the pool above the skill is muted and says when it opens", function()
    scene(ALTERAC, 100, 0, 150)
    GL.Refresh()
    T.advance(0.1)
    local pool, line = openPool()
    T.ok(pool ~= nil, "the pool is listed though no bite lands yet")
    if not pool then return end
    T.ok(line.muted, "muted")
    T.eq(pool.info:GetText(), "from Fishing 126", "130 - 5 + 1")
    T.eq(flat(rgb({ pool.name:GetTextColor() })), flat(rgb(S.color.muted)))
    T.ok(line.pin == nil, "no waypoint to water that lands nothing")
    T.eq(flat(hover(pool)), flat { { "Sagefish School" },
        { "Catch chance", "from 126" .. DOT .. "100% at 225", rgb(S.color.bad) } })
end)

T.test("a lure moves the opening down by its bonus", function()
    scene(ALTERAC, 100, 15, 150)
    GL.Refresh()
    T.advance(0.1)
    local pool = openPool()
    T.ok(pool ~= nil, "listed at 100 +15")
    if pool then T.eq(pool.info:GetText(), "from Fishing 111", "126 less the lure's 15") end
end)

T.test("a pool that opens above the rank held stays off the list", function()
    scene(ALTERAC, 5)
    GL.Refresh()
    T.advance(0.1)
    T.ok(sagefishRow() == nil, "Fishing 5, cap 75: no Raw Sagefish row for a pool from 126")
    T.eq(#F.LockedPools(ALTERAC, 5, nil, 75), 0, "none at the cap 75")
    T.ok(#F.LockedPools(ALTERAC, 5, nil, 150) > 0, "listed when the cap reaches it")
    T.ok(#F.LockedPools(ALTERAC, 5) > 0, "no cap given: listed")
end)

T.test("a pool above the skill feeds no route or plan", function()
    scene(ALTERAC, 5)
    GL.Refresh()
    for _, r in ipairs(GL.RouteRows(ALTERAC)) do
        for _, s in ipairs(r.sources or {}) do
            T.ok(s.entry ~= SAGEFISH_POOL, "the route visits no pool that lands nothing")
        end
    end
    local found = false
    for _, r in ipairs(G.ForZone(ALTERAC, { [G.FISHING] = 5, [G.COOKING] = 1 })) do
        for _, s in ipairs(r.sources) do found = found or s.entry == SAGEFISH_POOL end
    end
    T.ok(not found, "Gather.ForZone still holds only pools that land")
end)

T.test("Farm lists no pool above the skill", function()
    scene(ALTERAC, 5)
    World.set(CP.db, "routeMode", "farm")
    GL.Refresh()
    T.advance(0.1)
    T.ok(drawn(function(l) return l.kind == "item" and l.row.itemID == RAW_SAGEFISH end) == nil,
        "no Raw Sagefish row in Farm")
end)

T.test("the Guide tab's Fishing card counts catches; its pin's tooltip holds the land share", function()
    scene(TIRISFAL, 5)
    local row = { fish = { zone = TIRISFAL, land = 80, feeds = {} }, from = 5, to = 75, gathers = 70 }
    T.eq(CP.GuideTab.FishStatus(row), "5-75  \194\183  ~70 catches")
    T.eq(flat(CP.GuideTab.FishTip(row)), flat { "Fish in Tirisfal Glades", { "Catches to 75", "~70" }, { "Catch chance", "80%" .. DOT .. "100% at 25" } })
    local L = rgb(S.color.label)
    T.eq(flat(hover({ gatherRow = row, GetScript = function() return CP.GuideTab.ShowFishTip end })),
        flat { { "Fish in Tirisfal Glades" }, { "Catches to 75", "~70", L }, { "Catch chance", "80%" .. DOT .. "100% at 25", L } },
        "the pin's hover draws them in two columns")
    T.eq(hover({ gatherRow = { gather = {} }, GetScript = function() return CP.GuideTab.ShowFishTip end }), {},
        "no fishing tooltip on another step's pin")
    row.fish.land = 100
    T.eq(flat(CP.GuideTab.FishTip(row)[3]), flat { "Catch chance", "100%" })
end)
