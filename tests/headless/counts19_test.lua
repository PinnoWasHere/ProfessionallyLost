-- Board Counts19 (owner, 2026-11-29), rows 1-3.
-- 1. Each material on a step card reads "held / need" and, in brackets, what one craft takes:
--    "(held for one craft / needed per craft)", good when one craft is held. "materials for N" counts
--    the crafts the held materials allow, vendor goods left out.
-- 2. An extra's card reads like a step card: "<range> · ~N crafts · materials for N".
-- 3. Item tooltips: "<Guide>  held / need", "Farm for profit  <zone>", "Auction  <price> each", and
--    "Current step  held / need" for a material of the current step; no "Guide Required".
-- The owner's Leatherworking at 171: Green Whelp Bracers 171-176 x5 (6 Green Whelp Scale, 8 Heavy
-- Leather, 2 Silken Thread a craft), 6 scales and 98 Heavy Leather held. Dusky Bracers (16 Heavy
-- Leather, 1 Black Dye, 2 Silken Thread) covers the rest of the step.

local CP = ProfLost
local GT = CP.GuideTab
local S = CP.Style
local LW = 165
local GREEN_WHELP, DUSKY = 9202, 9201
local HEAVY, BLACK_DYE, SILKEN, WHELP_SCALE, THICK = 4234, 2325, 4291, 7392, 4304

local function known(skill)
    local out = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= skill then out[#out + 1] = id end
    end
    out[#out + 1] = GREEN_WHELP
    return out
end

-- `visual` keeps the text colours the card sets (Visual.begin).
local function owner(visual)
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    if visual then Visual.begin() end
    CraftWorld.begin({ professions = { [LW] = { rank = 171, max = 225, known = known(171) } },
                       bags = { [HEAVY] = 98, [WHELP_SCALE] = 6 } })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function() CP.Crafting.Stop() end)
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
end

local function click(row)
    local b = CreateFrame("Button", nil, GT.ui.scroll)
    b:SetSize(300, GT.RowHeight())
    GT.PaintRow(b, row)
    b:GetScript("OnClick")(b)
    T.advance(1)

    -- An extra's row circles on a 10 s timer; stop it so nothing is left pending.
    if row.supplement then CP.Supplements.Paint(b.spawn or b, b, nil) end
end

local function rowOf(test)
    for _, r in ipairs(GT.ui.drawn or {}) do
        if test(r) then return r end
    end
end

-- The drawn card's material rows: item -> "held / need (one / per)", and the bracket's colour.
local function materials()
    local out, inks = {}, {}
    for _, line in ipairs(GT.ui.details.rows) do
        if line:IsShown() and line.itemID then
            out[line.itemID] = ("%s %s"):format(line.count:GetText() or "", line.per:GetText() or "")
            inks[line.itemID] = { line.per:GetTextColor() }
        end
    end
    return out, inks
end

local function same(a, b)
    return math.abs(a[1] - b[1]) < 1e-6 and math.abs(a[2] - b[2]) < 1e-6 and math.abs(a[3] - b[3]) < 1e-6
end

T.test("the step card shows what one craft takes beside each material; vendor goods leave materials for", function()
    owner(true)
    local step = rowOf(function(r) return r.current and not r.side and not r.supplement end)
    T.eq(step and step.spell, GREEN_WHELP, "the step is Green Whelp Bracers")
    if not step then return CraftWorld.Close() end
    click(step)
    local d = GT.ui.details
    T.eq(d.title:GetText(), "Green Whelp Bracers")
    T.ok((d.status:GetText() or ""):find("171-176  ·  ~5 crafts", 1, true) ~= nil, d.status:GetText())
    T.ok((d.status:GetText() or ""):find("materials for 1$") ~= nil,
        "6 scales and 98 Heavy Leather make one; the Silken Thread to buy leaves it out: " .. tostring(d.status:GetText()))
    local m, inks = materials()
    T.eq(m[WHELP_SCALE], "6 / 30 (6 / 6)", "Green Whelp Scale")
    T.eq(m[HEAVY], "98 / 40 (8 / 8)", "Heavy Leather")
    T.eq(m[SILKEN], "0 / 10 (0 / 2)", "Silken Thread")
    T.ok(inks[HEAVY] and same(inks[HEAVY], S.color.good), "one craft held: the bracket is good: " .. table.concat(inks[HEAVY] or {}, ",") .. " vs " .. table.concat(S.color.good, ","))
    T.ok(inks[SILKEN] and same(inks[SILKEN], S.color.bad), "none held: the bracket is bad")
    CP.Panel.frame:Hide()
    CraftWorld.Close()
end)

T.test("an extra's card reads like a step card", function()
    owner()
    local x = rowOf(function(r) return r.supplement and r.supplement.guideID == DUSKY end)
    T.ok(x ~= nil, "Dusky Bracers shows under the step")
    if not x then return CraftWorld.Close() end
    click(x)
    local d = GT.ui.details
    T.eq(d.title:GetText(), "Dusky Bracers")
    T.eq(d.status:GetText(), "171-176  ·  ~5 crafts  ·  materials for 5", "range, crafts, materials for (6 are held, the step needs 5)")
    local m = materials()
    T.eq(m[HEAVY], "98 / 80 (16 / 16)", "Heavy Leather")
    T.eq(m[BLACK_DYE], "0 / 5 (0 / 1)", "Black Dye")
    T.eq(m[SILKEN], "0 / 10 (0 / 2)", "Silken Thread")
    T.eq(d.craftAll.label:GetText(), "Open", "its button holds")
    CP.Panel.frame:Hide()
    CraftWorld.Close()
end)

local function tipLines(item)
    local out = {}
    for _, l in ipairs(CP.ItemTooltip.Lines(item)) do out[#out + 1] = l[1] .. (l[2] and ("  " .. l[2]) or "") end
    return table.concat(out, " | ")
end

T.test("a held material of the current step reads Current step in its tooltip, never Guide Required", function()
    owner()
    World.set(CP.Pricing, "SaleValue", function(id) if id == WHELP_SCALE then return nil, 120 end end)
    T.eq(tipLines(WHELP_SCALE), "Current step  6 / 30 | Auction  1s 20c each", "Green Whelp Scale")
    local line = CP.ItemTooltip.Lines(WHELP_SCALE)[1]
    T.ok(line and same(line[4], S.Ramp(6, 30)), "the count in the have / need ramp")
    T.ok(CP.NeededMarks.Needed(WHELP_SCALE) ~= nil, "the scales keep their bag mark")
    CP.Panel.frame:Hide()
    CraftWorld.Close()
end)

T.test("an item tooltip reads <guide>  held / need, Farm for profit and the auction price", function()
    local saved = CP.charDB.gatherNeeds
    World.onEnd(function() CP.charDB.gatherNeeds = saved end)
    CP.charDB.gatherNeeds = { [LW] = { [THICK] = 400 } }
    World.set(CP.Purchases, "Have", function(id) return id == THICK and 248 or 0 end)
    World.set(CP.Pricing, "SaleValue", function(id) if id == THICK then return 60, 105 end end)
    World.set(CP.Farm, "Find", function() return { zone = 1435 }, true end)
    World.set(CP.Gather, "PlayerZone", function() return 1411 end)
    local mapInfo = C_Map.GetMapInfo
    World.set(C_Map, "GetMapInfo", function(id) return id == 1435 and { name = "Swamp of Sorrows" } or mapInfo(id) end)
    T.eq(tipLines(THICK), "Leatherworking  248 / 400 | Farm for profit  Swamp of Sorrows | Auction  1s 5c each",
        "Thick Leather")
    local lines = CP.ItemTooltip.Lines(THICK)
    T.ok(same(lines[1][4], S.Ramp(248, 400)), "the count in the have / need ramp")
    T.ok(same(lines[2][4], S.color.label), "the zone in label ink")

    -- Two guides: one line each, each against its own need.
    CP.charDB.gatherNeeds = { [LW] = { [THICK] = 400 }, [164] = { [THICK] = 20 } }
    T.ok(tipLines(THICK):find("^Leatherworking  248 / 400 | Blacksmithing  248 / 20 | ") ~= nil, "one line each, most first: " .. tipLines(THICK))
    World.set(CP.Pricing, "SaleValue", function() return 60, nil end)
    T.ok(not tipLines(THICK):find("Auction", 1, true), "no auction price: no line")
end)
