-- Held materials of a prep item count toward making it (owner, 2026-11-28: "I have 10 Heavy
-- Hide and the guide doesn't take into account that they need turning into Cured Heavy Hide
-- first"). Leatherworking 165, Skinning 290, Level-as-you-go, every recipe orange at 165, in
-- skins per point (Heavy Leather 2, Heavy Hide 33.3 and Green Whelp Scale 5 share one skin kind):
--
--   Green Whelp Bracers   6 scales, 8 leather            30.2
--   Guardian Gloves       4 leather, 1 Cured Heavy Hide  33.7, or 8.4 from a held hide
--   Barbaric Shoulders    8 leather, 1 Cured Heavy Hide  33.8, or 16.5 from a held hide
--
-- So ten held hides make the 165 step Guardian Gloves, and with none it stays Green Whelp Bracers.

local CP = ProfLost
local LW, SKINNING = 165, 393
local HEAVY_HIDE = 4235
local GLOVES, BRACERS = 7156, 9202

-- The fresh solve's step at 165, and the step as text.
local function stepAt165(hides)
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = 165, max = 225 }, [SKINNING] = { rank = 290, max = 300 } },
                       bags = { [HEAVY_HIDE] = hides } })
    World.set(CP.db, "collect", true)
    World.set(CP.charDB, "lastPlan", nil)
    World.set(CP.charDB, "committed", nil)
    CP.Plan.Invalidate()
    CraftWorld.Open(LW)
    T.advance(0.5)
    local found
    for _, st in ipairs(CP.Plan.Current().plan) do
        if st.spell and st.from <= 165 and st.to > 165 then found = st break end
    end
    CraftWorld.Close()
    if not found then return nil, "no step at 165" end
    local r = CP.Guides[LW].recipes[found.spell]
    return found.spell, ("%s %d-%d ~%d"):format(r.name, found.from, found.to, math.ceil(found.crafts))
end

T.test("ten held Heavy Hides make the 165 step Guardian Gloves", function()
    local spell, said = stepAt165(10)
    T.eq(spell, GLOVES, "the 165 step uses Cured Heavy Hide from the held hides: " .. said)
end)

-- 11 gloves: 44 leather (88 skins) and 11 hides (366.3) share one kind, plus 33 Salt and 11
-- Silken Thread at 0.1 each. Ten held hides leave one to skin, so the leather's 88 is the kind's.
T.test("a route's cost spends the held hides inside Cured Heavy Hide", function()
    local guide = CP.Guides[LW]
    local route = { { spell = GLOVES, crafts = 11, paid = true } }
    local none = CP.Solver.RouteTotal(guide, route, CP.Solver.Priced({}, CP.Pricing.GetCollect))
    local ten = CP.Solver.RouteTotal(guide, route, CP.Solver.Priced({}, CP.Pricing.GetCollect, nil, { [HEAVY_HIDE] = 10 }))
    T.ok(math.abs(none - 370.7) < 0.01, "no hides held: " .. none)
    T.ok(math.abs(ten - 92.4) < 0.01, "ten hides held: " .. ten)
end)

T.test("with no hides held the 165 step stays Green Whelp Bracers", function()
    local spell, said = stepAt165(0)
    T.eq(spell, BRACERS, "the 165 step: " .. said)
end)
