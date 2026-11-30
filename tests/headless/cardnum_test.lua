-- Review items 27 and 28: the step card's sale line counts
-- the items a step makes (crafts times yield), and the profession dropdown shows the rank the
-- launcher and the guide use, with the modifier apart.

local CP = ProfLost
local W = CP.Window
local LW, TAILOR = 165, 197
local DUROTAR = 1411
local GOOD = "|cff8cd98c"

local function scene(tailorRank)
    MapWorld.begin({ zone = DUROTAR, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = 100, [TAILOR] = { rank = tailorRank or 60, max = 150 } } })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.db, "windowLocked", nil)
    World.set(CP.db, "windowPoint", CP.db.windowPoint)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        if W.MenuOpen() then W.CloseMenu() end
        W.CancelPick()
        W.opened = false
        W.Update()
    end)
    W.Update()
    T.advance(0.1)
end

-- Sale line -------------------------------------------------------------------------------

T.test("the sale line counts the items a step makes: crafts times the recipe's yield", function()
    scene()
    CraftWorld.Open(TAILOR)
    CraftWorld.Close()
    W.Pick(TAILOR)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    local ui = CP.GuideTab.ui
    local row
    for _, r in ipairs(ui.rows) do
        if r.spell and r.learned and r.recipe and not (r.rank or r.train or r.side or r.keep or r.forEnchanting) then row = r break end
    end
    T.ok(row ~= nil, "a learned step")
    World.set(CP.Professions, "Output", function() return 2589 end)
    World.set(CP.Pricing, "SaleValue", function() return 100, nil end)
    World.set(row.recipe, "yield", 1)
    CP.GuideTab.Pick(row)
    local text = ui.details.sale:GetText() or ""
    local crafts = tonumber(text:match("x(%d+) ~ "))
    T.ok(crafts and crafts > 1, "several crafts: " .. text)
    T.ok(text:find("x" .. crafts .. " ~ " .. CP.Pricing.FormatColored(100 * crafts), 1, true) ~= nil, text)

    World.set(row.recipe, "yield", 4)
    CP.GuideTab.Pick(row)
    text = ui.details.sale:GetText() or ""
    T.ok(text:find("x" .. (crafts * 4) .. " ~ " .. CP.Pricing.FormatColored(100 * crafts * 4), 1, true) ~= nil, text)
end)

T.test("the sale line weighs the auction price after the cut against the vendor's", function()
    scene()
    CraftWorld.Open(TAILOR)
    CraftWorld.Close()
    W.Pick(TAILOR)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    local ui = CP.GuideTab.ui
    local row
    for _, r in ipairs(ui.rows) do
        if r.spell and r.learned and r.recipe and not (r.rank or r.train or r.side or r.keep or r.forEnchanting) then row = r break end
    end
    T.ok(row ~= nil, "a learned step")
    World.set(CP.Professions, "Output", function() return 2589 end)
    World.set(row.recipe, "yield", 1)

    -- Shown 1000, 950 after the cut, vendor 960: the vendor wins and the total uses it.
    World.set(CP.Pricing, "SaleValue", function() return 960, 1000, 950, "auctionator", nil end)
    CP.GuideTab.Pick(row)
    local text = ui.details.sale:GetText() or ""
    local crafts = tonumber(text:match("x(%d+) ~ "))
    T.ok(crafts and crafts > 1, "several crafts: " .. text)
    T.ok(text:find(CP.Pricing.FormatColored(1000) .. " AH", 1, true) ~= nil, "auction shown before the cut: " .. text)
    T.ok(text:find(CP.Pricing.FormatColored(960) .. " " .. GOOD .. "vendor|r", 1, true) ~= nil, "vendor is the green one: " .. text)
    T.ok(text:find("x" .. crafts .. " ~ " .. CP.Pricing.FormatColored(960 * crafts), 1, true) ~= nil, "total uses the vendor: " .. text)

    -- Net 1100 beats the vendor: the total uses the net, not the shown price.
    World.set(CP.Pricing, "SaleValue", function() return 960, 1200, 1100, "auctionator", nil end)
    CP.GuideTab.Pick(row)
    text = ui.details.sale:GetText() or ""
    T.ok(text:find(CP.Pricing.FormatColored(1200) .. " " .. GOOD .. "AH|r", 1, true) ~= nil, "auction is the green one: " .. text)
    T.ok(text:find("x" .. crafts .. " ~ " .. CP.Pricing.FormatColored(1100 * crafts), 1, true) ~= nil, "total uses the net: " .. text)
end)

T.test("the sale line is short: price, AH with a compact age, vendor, total", function()
    scene()
    CraftWorld.Open(TAILOR)
    CraftWorld.Close()
    W.Pick(TAILOR)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    local ui = CP.GuideTab.ui
    local row
    for _, r in ipairs(ui.rows) do
        if r.spell and r.learned and r.recipe and not (r.rank or r.train or r.side or r.keep or r.forEnchanting) then row = r break end
    end
    T.ok(row ~= nil, "a learned step")
    World.set(CP.Professions, "Output", function() return 2589 end)
    World.set(row.recipe, "yield", 1)
    local F = CP.Pricing.Format
    local CF = CP.Pricing.FormatColored
    local function line(vendor, ah, net, source, age)
        World.set(CP.Pricing, "SaleValue", function() return vendor, ah, net, source, age end)
        CP.GuideTab.Pick(row)
        return ui.details.sale:GetText() or ""
    end
    local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    local crafts = tonumber(plain(line(960, 1000, 950, "auctionator", nil)):match("x(%d+) ~ "))
    T.ok(crafts and crafts > 1, "several crafts")

    -- Vendor wins, no age.
    local t = plain(line(960, 1000, 950, "auctionator", nil))
    T.eq(t, ("Sells: %s AH  \194\183  %s vendor  \194\183  x%d ~ %s"):format(F(1000), F(960), crafts, F(960 * crafts)))
    -- Auction wins, a day old.
    t = plain(line(960, 1200, 1100, "daylight", 90000))
    T.eq(t, ("Sells: %s AH (1d)  \194\183  %s vendor  \194\183  x%d ~ %s"):format(F(1200), F(960), crafts, F(1100 * crafts)))
    -- Vendor wins, hours old.
    t = plain(line(960, 1000, 950, "daylight", 5 * 3600 + 59))
    T.ok(t:find(F(1000) .. " AH (5h)", 1, true) ~= nil, t)
    -- Minutes, and under a minute.
    t = plain(line(960, 1000, 950, "daylight", 30 * 60 + 5))
    T.ok(t:find(" AH (30m)", 1, true) ~= nil, t)
    t = plain(line(960, 1000, 950, "daylight", 20))
    T.ok(t:find(" AH (now)", 1, true) ~= nil, t)
    -- Colour: the winner alone is wrapped.
    t = line(960, 1200, 1100, "daylight", 90000)
    T.ok(t:find(CF(1200) .. " " .. GOOD .. "AH|r (1d)", 1, true) ~= nil, "auction label green: " .. t)
    T.ok(t:find(GOOD .. "vendor|r", 1, true) == nil, "vendor label plain: " .. t)
    -- Each denomination has its own colour; the coin amounts keep them under the winner.
    T.eq(CF(64600), "|cffffd1006g|r |cffc7c7cf46s|r")
    T.eq(CF(3400), "|cffc7c7cf34s|r")
    T.eq(CF(15), "|cffeda55f15c|r")
    T.eq(t, "Sells: " .. CF(1200) .. " " .. GOOD .. "AH|r (1d)  \194\183  " .. CF(960) .. " vendor  \194\183  x"
        .. crafts .. " ~ " .. CF(1100 * crafts))
end)

-- Dropdown --------------------------------------------------------------------------------

T.test("the dropdown shows the rank the launcher shows; a modifier stands apart in brackets", function()
    scene(75)
    World.set(CraftWorld, "Modifier", function(line) return line == TAILOR and 10 or 0 end)
    DaylightWorld.begin({ plugin = true })
    local list = W.Professions()
    local e
    for _, p in ipairs(list) do if p.id == TAILOR then e = p end end
    T.ok(e ~= nil, "Tailoring listed")
    T.eq(e.skill, 75, "the rank alone")
    local owner = W.pickButton
    W.Menu(owner)
    local line = DaylightWorld.state.menu.values[TAILOR]
    T.ok(line:find("75 (+10)", 1, true) ~= nil, line)
    T.ok(line:find("85", 1, true) == nil, line)
    T.ok(line:find("^Tailoring") ~= nil, line)
    DaylightWorld.CloseMenu()
end)
