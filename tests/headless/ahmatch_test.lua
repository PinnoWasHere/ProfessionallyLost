-- Every ProfLost auction price from Daylight UI's Auction House is the number its tooltip's
-- "Auction" line shows, in its style (owner, 2026-11-29). The owner's Green Whelp Scale: Daylight
-- UI's tooltip read "Auction 15s · Seen 22 h ago", the cheapest unit at the last sighting, while
-- AuctionPrices.Item gave its usual price, 8s 50c, for a sighting over 12 hours old; Farm showed 8s.
-- The cut is left out of the price shown, from every source, and kept in what a sale leaves,
-- which weighs it against the vendor's and orders Farm's rows. Other price addons keep their
-- sources and get no age words.

local CP = ProfLost
local G, GL, Farm, RM, Pricing, IT, WT = CP.Gather, CP.GatherList, CP.Farm, CP.RouteMap, CP.Pricing,
    CP.ItemTooltip, CP.WorldTips
local SCALE, MEDIUM, PEACEBLOOM = 7392, 2319, 2447
local SKIN, COOK, LW, FA = 393, 185, 165, 129
local STORMWIND, DUSKWOOD, SWAMP, ALTERAC = 1453, 1431, 1435, 1416
local NOW = 1800000000
local AGO = 22 * 3600
local USUAL, MIN = 850, 1500

-- The game's item data: `sell` copper for one; other items as the harness has them.
local function items(sell)
    local orig = C_Item.GetItemInfo
    World.set(C_Item, "GetItemInfo", function(id)
        local s = sell[id]
        if s == nil then return orig(id) end
        return "Item " .. id, "item:" .. id, 1, 35, 0, "Trade Goods", "Leather", 20, "", 1, s
    end)
    World.patch("GetServerTime", function() return NOW end)
end

-- Daylight UI's Auction House: AuctionPrices.Item gives `usual`, the module's own Store holds the
-- last sighting `min` at `seen` (its tooltip's number), and Daylight UI's coins are "<coins N>".
-- `store = false` leaves the module's internals out; `tooltipOff` switches its tooltip option off and
-- `mogul` makes DaylightMogul own the Auction House (neither shows its tooltip line).
local function daylight(o)
    local usual, min, seen = {}, {}, {}
    for id, p in pairs(o.prices) do
        usual[id] = { p.usual, p.seen }
        min[tostring(id)], seen[tostring(id)] = p.min, p.seen
    end
    DUIAHWorld.begin({ prices = usual, scannedAt = NOW - AGO })
    local dui = DUIAHWorld.state.dui
    local ns = {
        mogul = o.mogul,
        Setting = function(key) if key == "tooltip" and o.tooltipOff then return false end return true end,
        Ruleset = { Key = function() return "US-PvE" end },
        Items = { Key = function(id) return tostring(id) end },
        Store = {
            Min = function(rkey, key) return rkey == "US-PvE" and min[key] or nil end,
            SeenAt = function(rkey, key) return rkey == "US-PvE" and seen[key] or nil end,
        },
    }
    local fake = setmetatable({
        Widgets = { Money = function(c) return "<coins " .. c .. ">" end },
        GetModule = o.store ~= false and function(_, name)
            if name == "AuctionHouse" then return { enabled = true, ns = ns } end
        end or nil,
    }, { __index = dui })
    World.set(_G, "DaylightUI", fake)
end

local function scale()
    items({ [SCALE] = 200 })
    daylight({ prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } } })
end

-- 1. The number ------------------------------------------------------------------------------

T.test("a Daylight UI price is its tooltip's number with no cut; the cut stays in what a sale leaves", function()
    scale()
    T.eq({ Pricing.SaleValue(SCALE) }, { 200, MIN, math.floor(MIN * 0.95), "daylight", AGO },
        "vendor, shown, after the cut, source, age")
    T.eq({ Pricing.AuctionShown(SCALE) }, { MIN, "daylight", AGO })
    T.eq({ GL.SalePrice(SCALE) }, { MIN, GL.TAG_AH, false, AGO, math.floor(MIN * 0.95), "daylight" })
    T.eq(GL.PriceForms(MIN, GL.TAG_AH)[1], "15s ea (AH)", "the Farm row's price")
end)

T.test("buying costs keep AuctionPrices.Item's price", function()
    scale()
    T.eq(Pricing.Auction(SCALE), USUAL, "Pricing.Auction")
    T.eq({ Pricing.Get(SCALE, { 200, false }) }, { USUAL, "auction" }, "Pricing.Get")
end)

T.test("the cut is Daylight UI's AuctionPrices.CUT while it is loaded", function()
    scale()
    T.eq(Pricing.Cut(), 0.05)
    World.set(DUIAHWorld.state.table, "CUT", 0.1)
    T.eq(Pricing.Cut(), 0.1)
    T.eq(select(3, Pricing.SaleValue(SCALE)), 1350, "after a 10% cut")
    World.set(DUIAHWorld.state.table, "CUT", nil)
    T.eq(Pricing.Cut(), Pricing.config.cut, "config.cut without it")
end)

T.test("without the module's internals the price is AuctionPrices.Item's, with no cut", function()
    items({ [SCALE] = 200 })
    daylight({ store = false, prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } } })
    T.eq({ Pricing.SaleValue(SCALE) }, { 200, USUAL, math.floor(USUAL * 0.95), "daylight", AGO })
end)

T.test("a vendor price above what the auction sale leaves wins and says Vendor", function()
    items({ [SCALE] = 1450 })
    daylight({ prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } } })
    T.eq({ GL.SalePrice(SCALE) }, { 1450, GL.TAG_VENDOR, false, nil, 1450 }, "1450 beats 1425 after the cut")
end)

-- 2. The words -------------------------------------------------------------------------------

T.test("Daylight UI's age words: its AuctionPrices.Ago while loaded, else ours", function()
    scale()
    T.eq(Pricing.Seen("daylight", AGO), "Seen 22 h ago")
    T.eq(Pricing.Seen("auctionator", AGO), nil, "only Daylight UI's prices")
    T.eq(Pricing.Seen("daylight", nil), nil, "no age, no words")
    World.set(DUIAHWorld.state.table, "Ago", function(at) return at == NOW - 30 * 3600 and "1 day" or "?" end)
    T.eq(Pricing.Seen("daylight", 30 * 3600), "Seen 1 day ago")
end)

-- The item tooltip's Lines with one guide need, so an Auction line is the only thing that varies.
local function itemLines()
    World.set(CP.db, "itemTooltip", true)
    World.set(IT, "Needs", function() return { { name = "Leatherworking", need = 30 } } end)
    World.set(IT, "StepNeeds", function() return {} end)
    World.set(CP.Purchases, "Have", function() return 30 end)
    return IT.Lines(SCALE)
end

local function auctionRow(lines)
    for _, l in ipairs(lines) do if l[1] == "Auction" then return l end end
end

T.test("Daylight UI's own tooltip line shows the price, so ours is left out", function()
    scale()
    T.eq(Pricing.DaylightLineShown(SCALE), true)
    T.eq(auctionRow(itemLines()), nil, "no ProfLost Auction line")
end)

T.test("the item tooltip keeps its Auction line when Daylight UI's tooltip line is off", function()
    items({ [SCALE] = 200 })
    daylight({ prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } }, tooltipOff = true })
    T.eq(Pricing.DaylightLineShown(SCALE), false, "its tooltip option is off")
    local row = auctionRow(itemLines())
    T.eq(row and { row[1], row[2] }, { "Auction", "<coins 1500> each · Seen 22 h ago" })
    daylight({ prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } }, mogul = true })
    T.eq(Pricing.DaylightLineShown(SCALE), false, "DaylightMogul owns the Auction House")
    T.ok(auctionRow(itemLines()) ~= nil, "line kept under DaylightMogul")
end)

T.test("the item tooltip keeps its Auction line with no Daylight sighting or module", function()
    items({ [SCALE] = 200 })
    daylight({ prices = { [SCALE] = { usual = USUAL, seen = NOW - AGO } } })
    T.eq(Pricing.DaylightLineShown(SCALE), false, "never seen at the Auction House")
    T.ok(auctionRow(itemLines()) ~= nil, "AuctionPrices.Item's price still shows")
    daylight({ prices = { [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO } }, store = false })
    T.eq(Pricing.DaylightLineShown(SCALE), false, "module internals missing")
end)

-- API 1.18: AuctionPrices.Shown(id) gives the tooltip's number, when it was seen and whether the
-- price lines are on. The module's internals are left out, so a read of them would find nothing.
local function shownApi(on, min, seen)
    items({ [SCALE] = 200 })
    daylight({ store = false, prices = { [SCALE] = { usual = USUAL, seen = NOW - AGO } } })
    local calls = 0
    World.set(DUIAHWorld.state.table, "Shown", function(id)
        calls = calls + 1
        if id ~= SCALE then return nil, nil, on end
        return min, seen, on
    end)
    return function() return calls end
end

T.test("API 1.18: the tooltip's number and its line come from AuctionPrices.Shown", function()
    local calls = shownApi(true, MIN, NOW - AGO)
    T.eq({ Pricing.AuctionShown(SCALE) }, { MIN, "daylight", AGO }, "the number, source, age")
    T.eq(Pricing.DaylightLineShown(SCALE), true, "line on")
    T.ok(calls() > 0, "Shown was called")
end)

T.test("API 1.18: Shown's switch off, or no price seen, leaves the line to ProfLost", function()
    shownApi(false, MIN, NOW - AGO)
    T.eq(Pricing.DaylightLineShown(SCALE), false, "price lines switched off")
    shownApi(true, nil, nil)
    T.eq(Pricing.DaylightLineShown(SCALE), false, "never seen")
    T.eq(Pricing.AuctionShown(SCALE), USUAL, "AuctionPrices.Item's price still shows")
end)

-- World node tooltips for a herbalist in Alterac with no guide need.
local function herbs()
    World.set(G, "Skills", function() return { [G.HERBALISM] = 150 } end)
    World.set(G, "MaxRank", function() return 300 end)
    World.set(G, "PlayerZone", function() return ALTERAC end)
    World.set(CP.db, "routeMode", nil)
    World.set(CP.db, "itemTooltip", true)
    World.set(IT, "Needs", function() return {} end)
    World.set(CP.Purchases, "Have", function() return 0 end)
    World.patch("C_Item.GetItemNameByID", function(id) return id == PEACEBLOOM and "Peacebloom" or nil end)
end

local function nodeTip()
    local tip = { added = {} }
    function tip:AddLine(l) self.added[#self.added + 1] = l end
    function tip:AddDoubleLine(l, r) self.added[#self.added + 1] = l .. "|" .. r end
    function tip:Show() end
    World.set(_G, "GameTooltip", tip)
    WT.OnObject(tip, { type = 4, lines = { { leftText = "Peacebloom" }, { leftText = "Herbalism" } } })
    local out = {}
    for i = 3, #tip.added do out[#out + 1] = tip.added[i] end
    return out
end

T.test("a world node's Auction line is Daylight UI's number, coins and age", function()
    herbs()
    items({ [PEACEBLOOM] = 10 })
    daylight({ prices = { [PEACEBLOOM] = { usual = 30, min = 95, seen = NOW - AGO } } })
    T.eq(nodeTip(), { "Auction|<coins 95> each · Seen 22 h ago" })
end)

T.test("another price addon's price is shown before the cut too, with no age words", function()
    herbs()
    items({ [SCALE] = 200, [PEACEBLOOM] = 10 })
    AuctionatorWorld.begin({ prices = { [SCALE] = 1000, [PEACEBLOOM] = 100 }, ages = { [SCALE] = 1 } })
    T.eq({ Pricing.SaleValue(SCALE) }, { 200, 1000, 950, "auctionator", 86400 }, "shown, then after the cut")
    T.eq({ GL.SalePrice(SCALE) }, { 1000, GL.TAG_AH, false, 86400, 950, "auctionator" })
    T.eq(nodeTip(), { "Auction|1s each" }, "no age words")
    World.set(IT, "Needs", function() return { { name = "Leatherworking", need = 30 } } end)
    World.set(IT, "StepNeeds", function() return {} end)
    World.set(CP.Purchases, "Have", function() return 30 end)
    T.eq(auctionRow(itemLines())[2], "10s each", "the item tooltip")
end)

T.test("a vendor price beats another addon's auction price only after the cut", function()
    items({ [SCALE] = 960 })
    AuctionatorWorld.begin({ prices = { [SCALE] = 1000 } })
    T.eq({ GL.SalePrice(SCALE) }, { 960, GL.TAG_VENDOR, false, nil, 960 }, "960 beats 950 after the cut")
end)

-- 3. Farm's rows and their hovers ---------------------------------------------------------------

-- The owner's skinner (Alliance, level 46, Skinning 289) in Farm mode, as farmnav_test's scene.
local function scene()
    MapWorld.begin({ zone = STORMWIND, x = 0.5, y = 0.5, level = 46, side = "Alliance", shareSolves = true })
    World.set(CP.Waypoint, "MapPosZone", function(z) return z end)
    World.set(CP.db, "route", true)
    World.set(CP.db, "otherZones", false)
    World.set(CP.db, "routeMode", "farm")
    World.set(CP.db, "skinSkip", nil)
    World.set(CP.db, "gatherClosed", nil)
    World.set(CP.db, "farmClosed", nil)
    World.set(CP.charDB, "gatherNeeds", nil)
    World.set(CP.charDB, "gatherSoon", nil)
    World.set(CP.charDB, "gatherZone", nil)
    World.set(CP.charDB, "vendorWatch", nil)
    local ranks = { [SKIN] = 289, [COOK] = 5, [LW] = 165, [FA] = 225 }
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        local rank = ranks[id]
        return rank and { skillID = id, rank = rank, modifier = 0, maxRank = 300 } or nil
    end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(CP.GatherPanel, "Showing", function() return true end)
    World.set(G, "UpdateAllNeeds", function() end)
    GL.SetPanelProf(nil)
    G.ResetClusters()
    Farm.Reset()
    RM.Forget()
    World.onEnd(function()
        RM.Update(false, {})
        T.advance(1)
        G.ResetClusters()
        Farm.Reset()
    end)
    -- Daylight UI prices the scale and Medium Leather; everything else sells to a vendor.
    items({ [SCALE] = 200, [MEDIUM] = 50 })
    daylight({ prices = {
        [SCALE] = { usual = USUAL, min = MIN, seen = NOW - AGO },
        [MEDIUM] = { usual = 1000, min = 4400, seen = NOW - AGO },
    } })
    local sale = Pricing.SaleValue
    World.set(Pricing, "SaleValue", function(item)
        if item == SCALE or item == MEDIUM then return sale(item) end
        return item % 40 + 1
    end)
    World.set(Farm, "Items", function() return { SCALE } end)
    World.set(Farm, "Find", function() return { zone = SWAMP, score = 1 }, true end)
end

-- The drawn Profit section of `zone`.
local function profit(zone)
    GL.SetZone(zone)
    for _ = 1, 40 do T.advance(0.05, 0.05) end
    GL.Refresh()
    local out, inside = {}, false
    for _, l in ipairs((GL.Drawn())) do
        if l.kind == "section" then
            if inside then break end
            inside = l.key == GL.PROFIT_KEY
        end
        if inside then out[#out + 1] = l end
    end
    return out
end

-- What hovering `line`'s drawn row says, "left|right" for a two-column line.
local function hover(line)
    local said = {}
    World.set(GameTooltip, "SetText", function(_, text) said[#said + 1] = text end)
    World.set(GameTooltip, "AddLine", function(_, text) said[#said + 1] = text end)
    World.set(GameTooltip, "AddDoubleLine", function(_, l, r) said[#said + 1] = l .. "|" .. r end)
    local _, rows = GL.Drawn()
    for _, r in ipairs(rows) do
        if r:IsShown() and r.line == line then r:GetScript("OnEnter")(r) end
    end
    return said
end

local function has(list, want)
    for _, s in ipairs(list) do if s == want then return true end end
    return false
end

T.test("Farm's Profit row shows Daylight UI's number and its hover the tooltip's style", function()
    scene()
    local row, seen = nil, {}
    for _, l in ipairs(profit(DUSKWOOD)) do
        if l.kind == "plan" and l.nav and l.nav.zone == DUSKWOOD then
            seen[#seen + 1] = ("%s=%s"):format(tostring(l.nav.item), tostring(l.info))
            if l.nav.item == MEDIUM then row = l end
        end
    end
    T.ok(row ~= nil, "Medium Leather has a Profit row: " .. table.concat(seen, ", "))
    if not row then return end
    T.eq(row.info, "44s ea (AH)", "the row's price")
    local said = hover(row)
    T.ok(has(said, "Auction|<coins 4400> each · Seen 22 h ago"), "the hover's price: " .. table.concat(said, " / "))
end)

T.test("a Best farm row shows Daylight UI's number and its hover the tooltip's style", function()
    scene()
    local row
    for _, l in ipairs(profit(DUSKWOOD)) do
        if l.kind == "plan" and l.fit then row = row or l end
    end
    T.ok(row ~= nil, "a Best farm row")
    if not row then return end
    T.eq(row.info, "15s ea (AH)", "the row's price")
    local said = hover(row)
    T.ok(has(said, "Auction|<coins 1500> each · Seen 22 h ago"), "the hover's price: " .. table.concat(said, " / "))
end)
