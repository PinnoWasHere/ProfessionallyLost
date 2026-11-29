-- A count of crafts reads "1 craft" or "3 crafts", with or without its "~", in the step
-- list, an extra's row and the step card.

local CP = ProfLost
local GT = CP.GuideTab

local function row(spec)
    local r = { from = 100, to = 101, spell = 1, recipe = { name = "Test Recipe" }, learned = true }
    for k, v in pairs(spec) do r[k] = v end
    return r
end

T.test("the count's own words", function()
    T.eq(GT.CraftsText(1), "1 craft")
    T.eq(GT.CraftsText(3), "3 crafts")
    T.eq(GT.CraftsText(1, true), "~1 craft")
    T.eq(GT.CraftsText(3, true), "~3 crafts")
    T.eq(GT.CraftsText(0, true), "~0 crafts")
end)

T.test("a step row of one craft reads ~1 craft", function()
    T.eq(select(3, GT.RowTexts(row({ crafts = 1 }))), "~1 craft")
    T.eq(select(3, GT.RowTexts(row({ crafts = 4 }))), "~4 crafts")
end)

T.test("an or row of one craft reads 1 craft", function()
    T.eq(select(3, GT.RowTexts(row({ crafts = 1, side = true }))), "1 craft")
    T.eq(select(3, GT.RowTexts(row({ crafts = 2, side = true }))), "2 crafts")
end)

T.test("an extra of one craft reads ~1 craft", function()
    T.eq(GT.ExtraInfo({ crafts = 1 }), "~1 craft")
    T.eq(GT.ExtraInfo({ crafts = 3 }), "~3 crafts")
end)
