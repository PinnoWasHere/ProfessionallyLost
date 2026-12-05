local _, CP = ...
if CP.stopped then return end

-- Material prices in copper. Order: a vendor that always stocks the item, then the
-- auction price, then the item's vendor list price as a rough estimate.
--
-- The game lets one addon scan the auction house at a time, so the player picks one price
-- addon (config.choices, saved per account in CP.db.priceSource), or Automatic. A pick's
-- sources are read first and the rest fill gaps in `config.order`: DaylightMogul, Daylight
-- UI's Auction House (DaylightUI.AuctionPrices), Auctionator (its public v1 API), TSM
-- (TSM_API), Auctioneer (AucAdvanced.API), ProfLost's own scan (Scan.lua), then Glowey's
-- Recipes (its public DaylightRecipes.API). With Automatic, no pick saved, or a pick whose
-- addon isn't loaded, the order alone decides. Each addon is looked up at call time, so one
-- that publishes late or switches off is followed.

local Pricing = {}
CP.Pricing = Pricing

Pricing.config = {
    order = { "mogul", "daylight", "auctionator", "tsm", "auctioneer", "scan", "glowey" },
    names = {
        mogul = "DaylightMogul",
        daylight = "Daylight UI's Auction House",
        auctionator = "Auctionator",
        tsm = "TSM",
        auctioneer = "Auctioneer",
        scan = "ProfLost's scan",
        glowey = "Glowey's Recipes",
    },
    mogulSource = "market",
    caller = "ProfessionallyLost",   -- Auctionator's callerID
    day = 86400,                     -- Auctionator ages its prices in whole days

    -- TSM_API price strings, tried in turn: its market value, then its lowest buyout.
    tsmSources = { "DBMarket", "DBMinBuyout" },
    tsmItem = "i:%d",                -- TSM's item string for a plain item
    auctioneerItem = "item:%d",      -- Auctioneer reads a link; a bare id needs the item cached

    -- Saved for Automatic: the order alone decides.
    automatic = "automatic",
    automaticLabel = "Automatic",
    notInstalled = "%s (not installed)",   -- a saved pick whose addon is gone

    -- What the player picks from. The options list Automatic, ProfLost's scan, then the rest in
    -- this order. `reads`: the sources read first. `folders`: the addon folders that count it
    -- as installed.
    choices = {
        { key = "tsm", label = "TSM", name = "TSM", reads = { "tsm" }, folders = { "TradeSkillMaster" } },
        { key = "auctioneer", label = "Auctioneer", name = "Auctioneer", reads = { "auctioneer" },
          folders = { "Auc-Advanced" } },
        { key = "auctionator", label = "Auctionator", name = "Auctionator", reads = { "auctionator" },
          folders = { "Auctionator" } },
        { key = "daylight", label = "Daylight UI", name = "Daylight UI", reads = { "mogul", "daylight" },
          folders = { "DaylightMogul", "DaylightUI_AuctionHouse" } },
        { key = "glowey", label = "Glowey's Recipes", name = "Glowey's Recipes", reads = { "glowey" },
          folders = { "DaylightRecipes" } },
        { key = "scan", label = "Professionally Lost's Own", name = "ProfLost", reads = { "scan" } },
    },

    -- The auction house's share of a sale while Daylight UI's AuctionPrices.CUT is absent.
    cut = 0.05,

    -- Daylight UI's Auction House module (DaylightUI:GetModule) and its tooltip's age words.
    daylightModule = "AuctionHouse",
    seen = "Seen %s ago",

    -- Staple materials: any one priced means a source with no count of its own has data.
    staples = { 2589, 2592, 4306, 2770, 2771, 2318, 2319, 2447, 765, 2835 },
}
local config = Pricing.config

local choiceBy = {}
for _, c in ipairs(config.choices) do choiceBy[c.key] = c end

local function now() return GetServerTime and GetServerTime() or time() end

-- A pcall's answer as a price: a positive number and what came after it, else nil.
local function positive(ok, price, ...)
    if ok and type(price) == "number" and price > 0 then return price, ... end
    return nil
end

-- DaylightMogul's API while it is loaded.
local function mogul()
    local m = rawget(_G, "DaylightMogul")
    return type(m) == "table" and type(m.API) == "table" and type(m.API.Price) == "function" and m.API or nil
end

-- DaylightUI.AuctionPrices. Absent while its Auction House module is off or DaylightMogul
-- owns the Auction House.
local function daylight()
    local d = rawget(_G, "DaylightUI")
    local p = type(d) == "table" and d.AuctionPrices
    return type(p) == "table" and type(p.Item) == "function" and p or nil
end

-- The Auction House module's Store, Ruleset and Items while it is on. Internals: AuctionPrices
-- gives the tooltip's number only while its sighting is under 12 hours old.
local function daylightNs()
    local d = rawget(_G, "DaylightUI")
    if type(d) ~= "table" or type(d.GetModule) ~= "function" then return nil end
    local ok, mod = pcall(d.GetModule, d, config.daylightModule)
    local ns = ok and type(mod) == "table" and mod.enabled and mod.ns
    return type(ns) == "table" and ns or nil
end

local function daylightStore()
    local ns = daylightNs()
    if not ns then return nil end
    local S, R, I = ns.Store, ns.Ruleset, ns.Items
    if type(S) == "table" and type(R) == "table" and type(I) == "table" and type(S.Min) == "function"
        and type(S.SeenAt) == "function" and type(R.Key) == "function" and type(I.Key) == "function" then
        return S, R, I
    end
    return nil
end

-- AuctionPrices.Shown while Daylight UI has it (API 1.18): what its tooltip "Auction" line
-- shows, when it was seen, and whether its price lines are on. Nil on an older Daylight UI.
local function daylightShown(id)
    local p = daylight()
    if not (p and type(p.Shown) == "function") then return nil end
    local ok, price, seen, on = pcall(p.Shown, id)
    if not ok then return nil end
    return true, positive(true, price), type(seen) == "number" and seen or nil, on
end

-- What Daylight UI's tooltip "Auction" line shows: the last sighting's lowest unit buyout at any
-- age, then when it was seen. Nil when the item was never seen. Daylight UI 1.18 and later answer
-- through AuctionPrices.Shown. Older ones are read as their Tooltip.Lines reads it, from the
-- module's internals, and give nil when those are missing or the item's suffix is not placed yet.
local function daylightTooltip(id)
    local has, price, seen = daylightShown(id)
    if has then return price, price and seen or nil end
    local S, R, I = daylightStore()
    if not S then return nil end
    local ok, rkey = pcall(R.Key)
    if not (ok and rkey) then return nil end
    local okKey, key, _, unplaced = pcall(I.Key, id)
    if not (okKey and key) or unplaced then return nil end
    local min = positive(pcall(S.Min, rkey, key))
    if not min then return nil end
    local okSeen, seen = pcall(S.SeenAt, rkey, key)
    return min, okSeen and type(seen) == "number" and seen or nil
end

-- True when Daylight UI's own "Auction" line is on this item's tooltip: its price lines switched
-- on and a price seen for the item. AuctionPrices exists only while the module is on and
-- DaylightMogul does not own the Auction House. Older Daylight UI is tested as its Tooltip.lua
-- addLines tests it: the module on, ns.mogul unset, ns.Setting("tooltip") not false.
local function daylightLineShown(id)
    local has, price, _, on = daylightShown(id)
    if has then return on ~= false and price ~= nil end
    local ns = daylightNs()
    if not ns or ns.mogul then return false end
    if type(ns.Setting) == "function" then
        local ok, switch = pcall(ns.Setting, "tooltip")
        if ok and switch == false then return false end
    end
    return daylightTooltip(id) ~= nil
end

-- Auctionator's public v1 API while it is loaded.
local function auctionator()
    local a = rawget(_G, "Auctionator")
    local v1 = type(a) == "table" and type(a.API) == "table" and a.API.v1
    return type(v1) == "table" and type(v1.GetAuctionPriceByItemID) == "function" and v1 or nil
end

-- Glowey's Recipes' public API (DaylightRecipes.API, major 1) while it is loaded.
local function glowey()
    local g = rawget(_G, "DaylightRecipes")
    local api = type(g) == "table" and g.API
    return type(api) == "table" and type(api.Price) == "function" and api or nil
end

-- TSM's public API while it is loaded.
local function tsm()
    local t = rawget(_G, "TSM_API")
    return type(t) == "table" and type(t.GetCustomPriceValue) == "function" and t or nil
end

-- Auctioneer's public API while it is loaded.
local function auctioneer()
    local a = rawget(_G, "AucAdvanced")
    local api = type(a) == "table" and a.API
    return type(api) == "table" and type(api.GetMarketValue) == "function" and api or nil
end

-- Each source has present(), price(id) -> copper and its age in seconds (nil when the
-- source gives none), and optionally data() -> true once it holds any price. A source whose
-- addon's own tooltip shows another number has shown(id), which display reads.
local sources = {}

sources.mogul = {
    present = function() return mogul() ~= nil end,
    price = function(id)
        local api = mogul()
        if not api then return nil end
        return (positive(pcall(api.Price, id, config.mogulSource)))
    end,
}

sources.daylight = {
    present = function() return daylight() ~= nil end,
    price = function(id)
        local p = daylight()
        if not p then return nil end
        local price, seen = positive(pcall(p.Item, id))
        if not price then return nil end
        return price, type(seen) == "number" and math.max(0, now() - seen) or nil
    end,
    shown = function(id)
        local price, seen = daylightTooltip(id)
        if not price then return sources.daylight.price(id) end
        return price, seen and math.max(0, now() - seen) or nil
    end,
    data = function()
        local p = daylight()
        return p ~= nil and type(p.ScannedAt) == "function" and positive(pcall(p.ScannedAt)) ~= nil
    end,
}

sources.auctionator = {
    present = function() return auctionator() ~= nil end,
    price = function(id)
        local v1 = auctionator()
        if not v1 then return nil end
        local price = positive(pcall(v1.GetAuctionPriceByItemID, config.caller, id))
        if not price then return nil end
        local age
        if type(v1.GetAuctionAgeByItemID) == "function" then
            local ok, days = pcall(v1.GetAuctionAgeByItemID, config.caller, id)
            if ok and type(days) == "number" then age = math.max(0, days) * config.day end
        end
        return price, age
    end,
}

-- TSM keeps no age per item.
sources.tsm = {
    present = function() return tsm() ~= nil end,
    price = function(id)
        local api = tsm()
        if not api then return nil end
        local item = config.tsmItem:format(id)
        for _, src in ipairs(config.tsmSources) do
            local price = positive(pcall(api.GetCustomPriceValue, src, item))
            if price then return price end
        end
        return nil
    end,
}

-- Auctioneer's market value. Its second answer counts sightings, not time, so no age.
sources.auctioneer = {
    present = function() return auctioneer() ~= nil end,
    price = function(id)
        local api = auctioneer()
        if not api then return nil end
        return (positive(pcall(api.GetMarketValue, config.auctioneerItem:format(id))))
    end,
}

sources.scan = {
    present = function() return CP.Scan ~= nil end,
    price = function(id)
        local price, seen = CP.Scan.Price(id)
        if not price then return nil end
        return price, seen and math.max(0, now() - seen) or nil
    end,
    data = function() return CP.Scan.HasData() end,
}

sources.glowey = {
    present = function() return glowey() ~= nil end,
    price = function(id)
        local api = glowey()
        if not api then return nil end
        local price = positive(pcall(api.Price, id))
        if not price then return nil end
        local age
        if type(api.PriceAge) == "function" then
            local ok, seconds = pcall(api.PriceAge, id)
            if ok and type(seconds) == "number" then age = math.max(0, seconds) end
        end
        return price, age
    end,
    data = function()
        local api = glowey()
        return api ~= nil and type(api.HasPrices) == "function" and select(2, pcall(api.HasPrices)) == true
    end,
}

local function holdsData(src)
    if not src.present() then return false end
    if src.data then return src.data() == true end
    for _, id in ipairs(config.staples) do
        if src.price(id) then return true end
    end
    return false
end

-- The player's pick ------------------------------------------------------------------

local readsFirst = {}   -- choice key -> { [source key] = true }
for _, c in ipairs(config.choices) do
    readsFirst[c.key] = {}
    for _, key in ipairs(c.reads) do readsFirst[c.key][key] = true end
end

local function pcallOk(ok, ...) if ok then return ... end end

-- True when the game lists the addon folder as loaded, or present and switched on for this
-- character, so it answers before that addon loads.
local function folderOn(folder)
    local A = rawget(_G, "C_AddOns")
    if type(A) ~= "table" then return false end
    if type(A.IsAddOnLoaded) == "function" and pcallOk(pcall(A.IsAddOnLoaded, folder)) then return true end
    if type(A.DoesAddOnExist) ~= "function" or type(A.GetAddOnEnableState) ~= "function" then return false end
    if not pcallOk(pcall(A.DoesAddOnExist, folder)) then return false end
    local guid = type(UnitGUID) == "function" and pcallOk(pcall(UnitGUID, "player")) or nil
    local state = type(guid) == "string" and pcallOk(pcall(A.GetAddOnEnableState, folder, guid)) or nil
    if type(state) ~= "number" then state = pcallOk(pcall(A.GetAddOnEnableState, folder)) end
    return type(state) == "number" and state > 0
end

function Pricing.Choices() return config.choices end
function Pricing.ChoiceInfo(key) return choiceBy[key] end

-- The saved answer: a choice key, "automatic", or nil while none is saved.
function Pricing.Choice()
    local key = CP.db and CP.db.priceSource
    return (choiceBy[key] or key == config.automatic) and key or nil
end

-- The saved choice key, or nil for Automatic or nothing saved.
local function picked()
    local key = CP.db and CP.db.priceSource
    return choiceBy[key] and key or nil
end

-- True while choice `key`'s addon is loaded and readable now.
function Pricing.Present(key)
    local c = choiceBy[key]
    if not c then return false end
    for _, s in ipairs(c.reads) do
        if sources[s].present() then return true end
    end
    return false
end

-- True when choice `key`'s addon is loaded or the game lists it as switched on.
function Pricing.Installed(key)
    local c = choiceBy[key]
    if not c then return false end
    if Pricing.Present(key) then return true end
    for _, folder in ipairs(c.folders or {}) do
        if folderOn(folder) then return true end
    end
    return false
end

-- The best choice loaded now, by `config.order`. ProfLost's scan stands ahead of every
-- source after it.
function Pricing.Best()
    for _, key in ipairs(config.order) do
        if sources[key].present() then
            for _, c in ipairs(config.choices) do
                if readsFirst[c.key][key] then return c.key end
            end
        end
    end
    return "scan"
end

-- What the dropdown shows: the saved pick, else Automatic.
function Pricing.Selected()
    return Pricing.Choice() or config.automatic
end

-- The pick read first: the saved one while its addon is loaded, else nil (the order alone).
function Pricing.Active()
    local key = picked()
    if key and Pricing.Present(key) then return key end
    return nil
end

-- The saved pick's name while its addon isn't loaded, so prices come from the order alone.
function Pricing.FellBack()
    local key = picked()
    if key and not Pricing.Present(key) then return choiceBy[key].name end
    return nil
end

-- The options dropdown's words by key, and its keys in order: Automatic, ProfLost's scan, then
-- each installed addon. A saved pick whose addon is gone stays listed and says so.
function Pricing.Listed()
    local values = { [config.automatic] = config.automaticLabel, scan = choiceBy.scan.label }
    local order = { config.automatic, "scan" }
    local saved = picked()
    for _, c in ipairs(config.choices) do
        if c.key ~= "scan" then
            local here = Pricing.Installed(c.key)
            if here or c.key == saved then
                values[c.key] = here and c.label or config.notInstalled:format(c.label)
                order[#order + 1] = c.key
            end
        end
    end
    return values, order
end

-- True while ProfLost's own scan is the one to run: picked, or nothing picked and nothing
-- ahead of it holds prices.
function Pricing.ScanChosen()
    local key = Pricing.Active()
    if key then return key == "scan" end
    return Pricing.AddonSource() == nil
end

-- Saves choice `key` or "automatic". Prices re-rank, and the options page redraws its note.
function Pricing.Choose(key)
    if not ((choiceBy[key] or key == config.automatic) and CP.db) then return false end
    if CP.db.priceSource == key then return true end
    CP.db.priceSource = key
    Pricing.Changed()
    if CP.Plugin and CP.Plugin.RefreshOptions then CP.Plugin.RefreshOptions() end
    return true
end

-- The note under the dropdown.
function Pricing.ChoiceNote()
    local gone = Pricing.FellBack()
    if gone then
        local _, name = Pricing.AddonSource()
        return ("%s isn't loaded, so prices come from %s first."):format(gone, name or config.names.scan)
    end
    if not picked() then
        local _, name = Pricing.AddonSource()
        return ("Automatic: prices come from %s first. Other addons' prices fill gaps."):format(name or config.names.scan)
    end
    local c = choiceBy[picked()]
    if c.key == "scan" then return "ProfLost scans at the auction house. Other addons' prices fill gaps." end
    return ("Prices come from %s first. Other addons' prices fill gaps."):format(c.name)
end

-- Prices ---------------------------------------------------------------------------

-- `shown` reads the number the source's own tooltip shows, where it has one.
local function from(key, itemID, shown)
    local src = sources[key]
    if not src.present() then return nil end
    if shown and src.shown then return src.shown(itemID) end
    return src.price(itemID)
end

-- The auction price, its source key and its age in seconds: the pick's sources first, then
-- the first other source in the order that prices the item.
local function auctionPrice(itemID, shown)
    local active = Pricing.Active()
    local first = active and readsFirst[active]
    if first then
        for _, key in ipairs(choiceBy[active].reads) do
            local price, age = from(key, itemID, shown)
            if price then return price, key, age end
        end
    end
    for _, key in ipairs(config.order) do
        if not (first and first[key]) then
            local price, age = from(key, itemID, shown)
            if price then return price, key, age end
        end
    end
    return nil
end

-- The addon whose prices come first: its source key and name, or nil for ProfLost's scan.
-- With a pick loaded, the pick. Else the first addon ahead of ProfLost's scan in the order
-- that holds prices; addons after the scan only fill what it lacks.
function Pricing.AddonSource()
    local active = Pricing.Active()
    if active == "scan" then return nil end
    if active then
        for _, key in ipairs(choiceBy[active].reads) do
            if sources[key].present() then return key, config.names[key] end
        end
    end
    for _, key in ipairs(config.order) do
        if key == "scan" then return nil end
        if holdsData(sources[key]) then return key, config.names[key] end
    end
    return nil
end

-- True when source `key` holds any price now.
function Pricing.HoldsData(key)
    return sources[key] ~= nil and holdsData(sources[key])
end

-- True once any source holds a price for this realm and faction.
function Pricing.HasAuctionData()
    for _, key in ipairs(config.order) do
        if holdsData(sources[key]) then return true end
    end
    return false
end

-- The auction price for an item, or nil.
function Pricing.Auction(itemID)
    return (auctionPrice(itemID))
end

-- The auction price, the key of its source and its age in seconds, or nil.
function Pricing.AuctionFrom(itemID)
    return auctionPrice(itemID)
end

-- The auction price a player sees, its source key and its age in seconds. From Daylight UI's
-- Auction House it is the number on Daylight UI's tooltip "Auction" line; every other source
-- gives what Auction gives.
function Pricing.AuctionShown(itemID)
    return auctionPrice(itemID, true)
end

-- Seconds since the winning source saw the item's price. Nil when that source gives no
-- age (DaylightMogul, TSM, Auctioneer) or there is no price.
function Pricing.AuctionAge(itemID)
    return (select(3, auctionPrice(itemID)))
end

-- When Daylight UI's Auction House last saw anything, or nil.
function Pricing.DaylightScannedAt()
    local p = daylight()
    if not (p and type(p.ScannedAt) == "function") then return nil end
    return (positive(pcall(p.ScannedAt)))
end

-- "5 min", "3 h", "2 d".
function Pricing.FormatAge(seconds)
    if seconds < 3600 then return ("%d min"):format(math.max(1, math.floor(seconds / 60))) end
    if seconds < 86400 then return ("%d h"):format(math.floor(seconds / 3600)) end
    return ("%d d"):format(math.floor(seconds / 86400))
end

local listeners = {}

-- `fn()` runs whenever another addon's prices move.
function Pricing.OnChange(fn) listeners[#listeners + 1] = fn end

-- New market data: plans re-rank on the next refresh.
function Pricing.Changed()
    if CP.Plan and CP.Plan.Invalidate then CP.Plan.Invalidate() end
    if CP.Panel and CP.Panel.frame and CP.Panel.frame:IsShown() then CP.Panel:Refresh() end
    for _, fn in ipairs(listeners) do fn() end
end

local auctionatorHeard = false   -- Auctionator calls back when its prices move
local auctioneerHooked = setmetatable({}, { __mode = "k" })   -- AucAdvanced tables heard

-- Auctioneer's messages to its modules that mean its prices moved: it turned active (its server
-- key is set), or a scan's prices are stored, which can come after the auction house closed.
Pricing.AUCTIONEER_NEW = { gameactive = true, scanstats = true }

-- Hooks Auctioneer's SendProcessorMessage once, after the call, so its own modules hear it first.
local function hearAuctioneer()
    local auc = rawget(_G, "AucAdvanced")
    if not (auctioneer() and type(auc.SendProcessorMessage) == "function") or auctioneerHooked[auc] then return end
    auctioneerHooked[auc] = true
    hooksecurefunc(auc, "SendProcessorMessage", function(msg)
        if Pricing.AUCTIONEER_NEW[msg] then Pricing.Changed() end
    end)
end

-- Listens to every price source that says when its prices move. Runs at login.
function Pricing.Listen()
    local api = mogul()
    if api and type(api.On) == "function" then
        pcall(api.On, "PricesChanged", Pricing.Changed)
    end
    local dui = rawget(_G, "DaylightUI")
    if type(dui) == "table" and type(dui.On) == "function" then
        pcall(dui.On, "AuctionPricesChanged", Pricing.Changed)
    end
    local g = glowey()
    local gOn = g and rawget(_G, "DaylightRecipes").API.OnPrices
    if type(gOn) == "function" then pcall(gOn, Pricing.Changed) end
    local v1 = auctionator()
    auctionatorHeard = false
    if v1 and type(v1.RegisterForDBUpdate) == "function" then
        auctionatorHeard = pcall(v1.RegisterForDBUpdate, config.caller, Pricing.Changed)
    end
    hearAuctioneer()

    -- TSM loads its prices in its own login handler and says nothing, so they count as new once
    -- every login handler has run.
    if tsm() then C_Timer.After(0, Pricing.Changed) end
end

CP:On("PLAYER_LOGIN", function() Pricing.Listen() end)

-- An Auctionator without its update callback, and an Auctioneer not heard through its messages,
-- say nothing when their prices move. Their prices count as new once the auction house closes.
CP:On("AUCTION_HOUSE_CLOSED", function()
    local auc = rawget(_G, "AucAdvanced")
    local aucQuiet = auctioneer() ~= nil and not auctioneerHooked[auc]
    if (not auctionatorHeard and auctionator()) or aucQuiet then Pricing.Changed() end
end)

-- `guideItem` is the guide's { vendorPrice, soldByVendor } entry for the item.
-- Returns price, source ("vendor", "auction" or "estimate"), or nil. A material made
-- only on a cooldown (guideItem.cooldown: Mooncloth) gets no estimate: its list price is
-- far below what it costs, so without an auction price it has none.
function Pricing.Get(itemID, guideItem)
    local listPrice = guideItem and guideItem[1] or 0
    local vendor = guideItem and guideItem[2] and listPrice > 0 and listPrice or nil

    -- A vendor good is always bought from the vendor, whatever the auction house lists.
    if vendor then return vendor, "vendor" end
    local ah = auctionPrice(itemID)
    if ah then return ah, "auction" end
    if listPrice > 0 and not (guideItem and guideItem.cooldown) then return listPrice, "estimate" end
    return nil
end

-- Level-as-you-go weighs materials by the work of collecting them, not by gold: a
-- farmed material costs the kills, skins or nodes one unit typically takes (guide
-- item field 4: ~1.6 for Light Leather, ~22 for Medium Hide); vendor stock costs
-- VENDOR_EFFORT, a short trip; anything else counts 1. Materials of one skin or node
-- kind (guide item `src`) share its loots: Solver.CraftCost counts the kind once.
local VENDOR_EFFORT = 0.1

-- Loots per unit of a guide item farmed from the world: field 4, else 1.
function Pricing.Effort(guideItem)
    return guideItem and guideItem[4] or 1
end

-- A fish is almost free while the player is levelling Fishing anyway: each cast that
-- gives a skill-up also lands one. With Fishing and Cooking paired, Cooking counts it
-- at FISH_EFFORT, so fish recipes win where they give points more cheaply.
local FISH_EFFORT = 0.5      -- cheaper than meat, not free: Cooking shouldn't outrun Fishing
local FISHING = 356
local fishSet

-- A pool's loot counts as a reliable catch only for the pool's own fish (a school gives its
-- fish 85% of the time), or a material that nodes give as well and the pool gives at
-- ALSO_FROM_NODES percent (Stranglekelp). Crates, wreckage and elemental patches give
-- their items too rarely to plan on. The guide data prices pool loot by the same two numbers.
local POOL_CATCH = 80
local ALSO_FROM_NODES = 20

-- Open water's loot is every item players fished up there. An item counts as a catch in a zone
-- where it is at least this percent of what is fished up. The rare finds sit at 3% or under (a
-- potion, Message in a Bottle, Battered Chest) and Gaffer Jack at 6%; the least common catch is
-- Big-mouth Clam at 8%.
Pricing.OPEN_WATER_CATCH = 7

-- True for an item the player can fish up reliably: a fish, or Stranglekelp. Rare finds
-- (crates, wreckage, a patch of Elemental Water, a potion in open water) are not.
function Pricing.IsFish(itemID)
    if not fishSet then
        fishSet = {}
        local D = CP.GatherData
        for _, z in pairs(D and D.zones or {}) do
            for _, l in ipairs(z.fish and D.loot[z.fish.loot] or {}) do
                if l[2] >= Pricing.OPEN_WATER_CATCH then fishSet[l[1]] = true end
            end
        end
        for _, n in pairs(D and D.nodes or {}) do
            if n[4] == FISHING then
                for _, l in ipairs(D.loot[n[3]] or {}) do
                    if l[2] >= POOL_CATCH or l[2] >= ALSO_FROM_NODES and CP.Sourcing.FromNodes(l[1]) then
                        fishSet[l[1]] = true
                    end
                end
            end
        end
    end
    return fishSet[itemID] == true
end

-- True while the player has Fishing below 300 and the pairing setting is on.
function Pricing.FishingFree()
    if not CP.Settings.FishCook() then return false end
    local info = CP.Professions.SkillLine(FISHING)
    local rank = info and info.rank or 0
    return rank > 0 and rank < 300
end

-- True when `guideItem` is Cooking's guide entry for `itemID`. "Fish for Cooking" pairs Fishing
-- with Cooking only, so other guides cost a fish its casts: for them fishing is a detour.
local COOKING = 185
local function forCooking(itemID, guideItem)
    local cooking = CP.Guides and CP.Guides[COOKING]
    return guideItem ~= nil and cooking ~= nil and cooking.items ~= nil and cooking.items[itemID] == guideItem
end

-- `skills` (optional) is Sourcing.PlayerSkills()'s answer when the caller has it.
function Pricing.GetCollect(itemID, guideItem, skills)
    if guideItem and guideItem[2] then return VENDOR_EFFORT, "vendor" end
    local effort = Pricing.Effort(guideItem)
    if effort > FISH_EFFORT and forCooking(itemID, guideItem) and Pricing.IsFish(itemID) and Pricing.FishingFree() then
        return FISH_EFFORT, "fishing"
    end
    -- Enchanting materials: disenchanting greens the player crafts can beat world drops.
    if guideItem and guideItem[6] then
        skills = skills or CP.Sourcing.PlayerSkills()
        for line, e in pairs(guideItem[6]) do
            if skills[line] and e < effort then effort = e end
        end
    end
    return effort, "collect"
end

-- GetCollect for one solve: it reads the player's skills at most once.
function Pricing.CollectFn()
    local skills
    return function(itemID, guideItem)
        if not skills and guideItem and guideItem[6] then skills = CP.Sourcing.PlayerSkills() end
        return Pricing.GetCollect(itemID, guideItem, skills)
    end
end

-- The auction house's share of a sale: Daylight UI's AuctionPrices.CUT while it is loaded,
-- else config.cut.
function Pricing.Cut()
    local p = daylight()
    local cut = p and p.CUT
    if type(cut) == "number" and cut >= 0 and cut < 1 then return cut end
    return config.cut
end

-- What a sale for `copper` leaves after the cut.
function Pricing.AfterCut(copper)
    return math.floor(copper * (1 - Pricing.Cut()))
end

-- True while Daylight UI's Auction House adds its own price line to this item's tooltip.
function Pricing.DaylightLineShown(itemID)
    return daylightLineShown(itemID)
end

-- "Seen 22 h ago" in Daylight UI's words, for an auction price from its Auction House with an
-- age; nil for any other. Its AuctionPrices.Ago gives the age words while it is loaded.
function Pricing.Seen(source, age)
    if source ~= "daylight" or type(age) ~= "number" then return nil end
    local p = daylight()
    if p and type(p.Ago) == "function" then
        local ok, words = pcall(p.Ago, now() - age)
        if ok and type(words) == "string" and words ~= "" then return config.seen:format(words) end
    end
    return config.seen:format(Pricing.FormatAge(age))
end

-- The age of a Daylight UI auction price in short form: "1d", "5h", "30m", or "now" under a
-- minute (rounded down). Nil for any other source or without an age.
function Pricing.SeenShort(source, age)
    if source ~= "daylight" or type(age) ~= "number" then return nil end
    if age >= 86400 then return ("%dd"):format(math.floor(age / 86400)) end
    if age >= 3600 then return ("%dh"):format(math.floor(age / 3600)) end
    if age >= 60 then return ("%dm"):format(math.floor(age / 60)) end
    return "now"
end

-- What one of `itemID` sells for, for display; never ranks recipes. Returns the vendor price,
-- the auction price shown, the auction price after the cut, the auction source's key and the
-- auction price's age in seconds. The shown price never has the cut taken off, whatever the
-- source; from Daylight UI's Auction House it is its tooltip's number. The price after the cut
-- is for weighing a sale against the vendor's. An item not loaded yet has no vendor price, so
-- it is asked for and its arrival redraws.
function Pricing.SaleValue(itemID)
    local name, _, _, _, _, _, _, _, _, _, vendor = C_Item.GetItemInfo(itemID)
    if not name then CP.RequestItem(itemID) end
    vendor = vendor and vendor > 0 and vendor or nil
    local ah, key, age = auctionPrice(itemID, true)
    if not ah then return vendor end
    return vendor, ah, Pricing.AfterCut(ah), key, age
end

-- "1g 20s", "45s", "8c".
function Pricing.Format(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return s > 0 and ("%dg %ds"):format(g, s) or ("%dg"):format(g) end
    if s > 0 then return ("%ds"):format(s) end
    return ("%dc"):format(c)
end

-- Pricing.Format with each denomination in its own colour, as inline colour codes. Gold takes
-- Daylight UI's money colour while it is loaded; silver and copper take the game's coin colours.
Pricing.COIN_HEX = { gold = "ffd100", silver = "c7c7cf", copper = "eda55f" }
local function coinHex(kind)
    if kind == "gold" then
        local API = CP.Style and CP.Style.Daylight and CP.Style.Daylight()
        local ok, C = pcall(function() return API and API.Colors and API.Colors() end)
        local m = ok and C and C.MONEY
        if m then return ("%02x%02x%02x"):format(m[1] * 255 + 0.5, m[2] * 255 + 0.5, m[3] * 255 + 0.5) end
    end
    return Pricing.COIN_HEX[kind]
end

function Pricing.FormatColored(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    local function add(n, unit, kind) parts[#parts + 1] = ("|cff%s%d%s|r"):format(coinHex(kind), n, unit) end
    if g > 0 then add(g, "g", "gold") end
    if s > 0 then add(s, "s", "silver") end
    if copper == 0 or (c > 0 and g == 0 and s == 0) then add(c, "c", "copper") end
    return table.concat(parts, " ")
end
