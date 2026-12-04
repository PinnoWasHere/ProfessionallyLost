-- The step card's "materials for N" never passes the crafts the step still needs.
-- Owner's Leatherworking 209: Nightscape Headband x4 left, 74 Thick Leather at 5 a craft makes 14,
-- Silken Thread is a vendor good left out of the count.

local CP = ProfLost
local GT = CP.GuideTab
local THICK, SILKEN = 4304, 4291

local guide = { items = { [SILKEN] = { nil, true } } }

local function reagents(thick)
    return {
        { itemID = THICK, need = 5, have = thick, held = thick },
        { itemID = SILKEN, need = 2, have = 0, held = 0 },
    }
end

T.test("held materials for more crafts than the step needs read the step's crafts", function()
    T.eq(GT.HeldCrafts(guide, reagents(74)), 14, "uncapped count is still 14 without a limit")
    T.eq(GT.HeldCrafts(guide, reagents(74), nil, 4), 4, "capped at the step's crafts")
    T.eq(GT.MaterialsText(guide, { crafts = 4, craftable = 0 }, reagents(74)), "materials for 4")
end)

T.test("fewer held materials than the step needs keep their own count", function()
    T.eq(GT.MaterialsText(guide, { crafts = 4, craftable = 0 }, reagents(12)), "materials for 2")
    T.eq(GT.MaterialsText(guide, { crafts = 4, craftable = 0 }, reagents(0)), "materials for 0")
end)

T.test("a recipe of vendor goods alone is capped too", function()
    local only = { { itemID = SILKEN, need = 2, have = 0, held = 0 } }
    T.eq(GT.MaterialsText(guide, { crafts = 4, craftable = 9 }, only), "materials for 4")
end)
