-- Farm's price for one item: the higher of its auction price after the cut and its vendor sell
-- price, both for one item. The owner's Green Whelp Scale (2026-11-29): Daylight UI's Auction House
-- gave its usual price, 850c, for a sighting 22 hours old; the game sells one for 200c (its tooltip's
-- 12s is the bag's stack of 6). Farm showed 8s (AH), which is right.

local CP = ProfLost
local GL, Pricing = CP.GatherList, CP.Pricing
local SCALE = 7392
local NOW = 1800000000
local AGO = 22 * 3600

-- The game's item data: `sell` copper for one, or nil while the item is not loaded.
local function items(sell)
    World.patch("C_Item.GetItemInfo", function(id)
        local s = sell[id]
        if s == nil then return nil end
        return "Item " .. id, "item:" .. id, 1, 35, 0, "Trade Goods", "Leather", 20, "", 1, s
    end)
    World.patch("GetServerTime", function() return NOW end)
end

T.test("Farm prices one Green Whelp Scale at Daylight UI's price after the cut, over its 2s vendor price", function()
    items({ [SCALE] = 200 })
    DUIAHWorld.begin({ prices = { [SCALE] = { 850, NOW - AGO } }, scannedAt = NOW - AGO })
    T.eq({ Pricing.SaleValue(SCALE) }, { 200, math.floor(850 * 0.95) }, "vendor for one, auction after the cut")
    local value, tag, stale, age = GL.SalePrice(SCALE)
    T.eq({ value, tag, stale, age }, { 807, GL.TAG_AH, false, AGO }, "the auction price wins and says AH")
    T.eq(GL.PriceForms(value, tag)[1], "8s ea (AH)", "the hover's words")
end)

T.test("a vendor price above the auction price after the cut wins and says Vendor", function()
    items({ [SCALE] = 900 })
    DUIAHWorld.begin({ prices = { [SCALE] = { 850, NOW - AGO } }, scannedAt = NOW - AGO })
    local value, tag, stale = GL.SalePrice(SCALE)
    T.eq({ value, tag, stale }, { 900, GL.TAG_VENDOR, false })
end)

T.test("an item not loaded yet is asked for, so its vendor price can still beat the auction's", function()
    local sell, asked = {}, {}
    items(sell)
    World.set(CP, "RequestItem", function(id) asked[id] = true end)
    DUIAHWorld.begin({ prices = { [SCALE] = { 850, NOW - AGO } }, scannedAt = NOW - AGO })
    T.eq({ GL.SalePrice(SCALE) }, { 807, GL.TAG_AH, false, AGO }, "only the auction price is known")
    T.ok(asked[SCALE], "the item's data is requested")
    sell[SCALE] = 900
    T.eq({ GL.SalePrice(SCALE) }, { 900, GL.TAG_VENDOR, false }, "once loaded, the vendor price wins")
end)
