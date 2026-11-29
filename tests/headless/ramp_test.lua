-- Have / need counts shade from Style.color.bad (nothing) through warn (half) to good (done),
-- blended with no jumps. One helper, Style.Ramp, feeds a guide material row, a Gathering count
-- and an item tooltip.

local CP = ProfLost
local S, G, GL, GT = CP.Style, CP.Gather, CP.GatherList, CP.GuideTab

local function same(c, want)
    return math.abs(c[1] - want[1]) < 1e-6 and math.abs(c[2] - want[2]) < 1e-6 and math.abs(c[3] - want[3]) < 1e-6
end

local function mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

local function show(c) return ("%.3f,%.3f,%.3f"):format(c[1], c[2], c[3]) end

T.test("Style.Ramp: bad at 0, warn at half, good when done, blended between", function()
    local c = S.color
    T.ok(same(S.Ramp(0, 10), c.bad), "0 is bad")
    T.ok(same(S.Ramp(5, 10), c.warn), "half is warn")
    T.ok(same(S.Ramp(10, 10), c.good), "done is good")
    T.ok(same(S.Ramp(25, 10), c.good), "over the need is good")
    T.ok(same(S.Ramp(0, 0), c.good), "a need of 0 is done")
    T.ok(same(S.Ramp(-3, 10), c.bad), "negative holds clamps to bad")
    T.ok(same(S.Ramp(25, 100), mix(c.bad, c.warn, 0.5)), "a quarter is half way bad to warn")
    T.ok(same(S.Ramp(75, 100), mix(c.warn, c.good, 0.5)), "three quarters is half way warn to good")
    local prev
    for have = 0, 100 do
        local r = S.Ramp(have, 100)
        if prev then
            for i = 1, 3 do T.ok(math.abs(r[i] - prev[i]) < 0.02, ("no jump at %d"):format(have)) end
        end
        prev = r
    end
    print(("RAMP|0=%s|half=%s|done=%s"):format(show(S.Ramp(0, 10)), show(S.Ramp(5, 10)), show(S.Ramp(10, 10))))
end)

T.test("a guide material row's count takes the ramp", function()
    Visual.begin()
    DaylightWorld.begin({ plugin = true })
    Visual.Skin()
    MapWorld.begin({ zone = 1411, level = 30, side = "Horde" })
    CraftWorld.begin({ professions = { [165] = { rank = 143, max = 225 } }, bags = { [4234] = 58 } })
    World.set(CP.db, "collect", true)
    World.set(CP.charDB, "committed", nil)
    World.set(CP.charDB, "lastPlan", nil)
    CraftWorld.Open(165)
    T.advance(1)
    CP.Panel:Refresh()
    local cur
    for _, row in ipairs(GT.ui.rows) do
        if row.spell and not row.side and not (row.rank or row.train) then cur = row break end
    end
    T.ok(cur ~= nil, "a current step")
    if not cur then return end
    GT.Pick(cur)
    T.advance(0.3)
    local seen
    for _, l in ipairs(GT.ui.details.rows) do
        if l:IsShown() and l.itemID == 4234 then seen = l end
    end
    T.ok(seen ~= nil, "the Heavy Leather line")
    if not seen then return end
    local have, need = seen.count:GetText():match("(%d+) / (%d+)")
    have, need = tonumber(have), tonumber(need)
    T.ok(have < need and have > need / 2, "between half and done: " .. seen.count:GetText())
    local want = S.Ramp(have, need)
    local got = { seen.count:GetTextColor() }
    T.ok(same(got, want), ("blended %s, got %s"):format(show(want), show(got)))
    T.ok(not same(got, S.color.warn) and not same(got, S.color.good), "not one of the three stops")
end)

local FISH, COOK = 356, 185
local ALTERAC, SAGEFISH = 1416, 21153

T.test("a Gathering count takes the ramp", function()
    Visual.begin()
    DaylightWorld.begin({ plugin = true })
    Visual.Skin()
    MapWorld.begin({ zone = ALTERAC, x = 0.5, y = 0.5, level = 20, side = "Horde" })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "fishCook", false)
    World.set(CP.db, "routeSkip", nil)
    World.set(CP.db, "routeMode", nil)
    World.set(CP.charDB, "gatherNeeds", { [COOK] = { [SAGEFISH] = 68 } })
    World.set(CP.charDB, "gatherSoon", { [COOK] = { [SAGEFISH] = 68 } })
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        return id == FISH and { skillID = id, rank = 150, modifier = 0, maxRank = 300 } or nil
    end)
    World.patch("C_Item.GetItemCount", function() return 17 end)
    World.set(CP, "ItemName", function(id) return id == SAGEFISH and "Raw Greater Sagefish" or ("item " .. id) end)
    World.set(G, "UpdateAllNeeds", function() end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
    GL.Refresh()
    T.advance(0.1)
    local lines, rows, offset = GL.Drawn()
    local row
    for i, r in ipairs(rows) do
        local l = r:IsShown() and lines[offset + i]
        if l and l.kind == "item" and l.row.itemID == SAGEFISH then row = r end
    end
    T.ok(row ~= nil, "the Raw Greater Sagefish row is drawn")
    if not row then return end
    T.eq(row.info:GetText(), "17 / 68")
    local got = { row.info:GetTextColor() }
    T.ok(same(got, mix(S.color.bad, S.color.warn, 0.5)), "a quarter is half way bad to warn, got " .. show(got))
end)

T.test("an item tooltip's have / need count takes the ramp", function()
    World.set(CP.ItemTooltip, "Needs", function() return { { name = "Cooking", need = 100 } } end)
    World.set(CP.Purchases, "Have", function() return 25 end)
    World.set(CP.Supplements, "Uses", function() return {} end)
    World.set(CP.Farm, "Find", function() return nil, true end)
    local lines = CP.ItemTooltip.Lines(2447)
    local line
    for _, l in ipairs(lines) do
        if l[1] == "Cooking" and l[2] == "25 / 100" then line = l end
    end
    T.ok(line ~= nil, "a Cooking  25 / 100 line")
    if line then T.ok(same(line[4], mix(S.color.bad, S.color.warn, 0.5)), "a quarter shows " .. show(line[4])) end
end)
