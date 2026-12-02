-- The Buy for guide button on vendor windows: it sits inside the game's merchant frame, clear of
-- the Merchant and Buyback tabs, and the "Buy for guide button" setting turns it off on both windows.

local CP = ProfLost
local W, B, GT = CP.Window, CP.Buying, CP.GuideTab
local LW = 165
local THREAD = 2321

local function shut()
    MapWorld.begin({ zone = 1411, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = 100 } })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.db, "windowClosed", nil)
    World.onEnd(function()
        W.CancelPick()
        W.opened = false
        W.Update()
        GT.Forget()
    end)
    CraftWorld.Open(LW)
    CraftWorld.Close()
    World.set(CP.charDB, "guideMode", "one")
    W.Pick(LW)
    GT.Forget()
end

-- The game's merchant frame with its tabs hanging from the bottom edge and the purse in the bottom strip.
local function gameFrame()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(338, 424)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
    local tab1 = CreateFrame("Button", nil, f)
    tab1:SetSize(80, 32)
    tab1:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 11, 8)
    local tab2 = CreateFrame("Button", nil, f)
    tab2:SetSize(80, 32)
    tab2:SetPoint("LEFT", tab1, "RIGHT", -15, 0)
    local purse = CreateFrame("Frame", nil, f)
    purse:SetSize(160, 17)
    purse:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    World.set(_G, "MerchantFrame", f)
    World.set(_G, "MerchantFrameTab1", tab1)
    World.set(_G, "MerchantFrameTab2", tab2)
    World.set(_G, "MerchantMoneyFrame", purse)
    return f, tab1, tab2, purse
end

local function merchant()
    World.patch("GetMerchantNumItems", function() return 1 end)
    World.patch("GetMerchantItemID", function(i) return i == 1 and THREAD or nil end)
    World.patch("C_MerchantFrame.GetItemInfo", function(i)
        return i == 1 and { price = 100, stackCount = 1, numAvailable = -1, isPurchasable = true } or nil
    end)
    World.patch("GetMerchantItemMaxStack", function() return 20 end)
    World.patch("GetMoney", function() return 100000000 end)
    World.set(B, "open", true)
    World.onEnd(function()
        if B.open then T.fire("MERCHANT_CLOSED") end
    end)
    T.fire("MERCHANT_SHOW")
    T.advance(B.CHECK_EVERY * 2)
end

local function pickThread()
    for _, row in ipairs(GT.RowsOf(W.LiveFor(LW))) do
        if not row.side and row.recipe and row.spell then
            for _, r in ipairs(row.recipe.reagents or {}) do
                if r[1] == THREAD then return GT.Pick(row) end
            end
        end
    end
end

-- The harness lays nothing out, so a frame's rect is worked out from its one anchor, its size and its
-- parent's rect. UIParent is the origin. Rects are { left, bottom, right, top }.
local X = { LEFT = 0, CENTER = 0.5, RIGHT = 1, TOPLEFT = 0, BOTTOMLEFT = 0, TOPRIGHT = 1, BOTTOMRIGHT = 1, TOP = 0.5, BOTTOM = 0.5 }
local Y = { BOTTOM = 0, CENTER = 0.5, TOP = 1, BOTTOMLEFT = 0, BOTTOMRIGHT = 0, TOPLEFT = 1, TOPRIGHT = 1, LEFT = 0.5, RIGHT = 0.5 }

local function rect(f)
    if f == UIParent then return { 0, 0, 1920, 1080 } end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    local r = rect(rel)
    local w, h = f:GetWidth(), f:GetHeight()
    local ax = r[1] + (r[3] - r[1]) * X[relPoint] + x
    local ay = r[2] + (r[4] - r[2]) * Y[relPoint] + y
    local left, bottom = ax - w * X[point], ay - h * Y[point]
    return { left, bottom, left + w, bottom + h }
end

local function inside(i, o)
    return i[1] >= o[1] and i[3] <= o[3] and i[2] >= o[2] and i[4] <= o[4]
end

local function overlaps(a, b)
    return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
end

-- A Daylight UI vendor window as Buying.Host reads it: a frame, its shop page and the page's footer.
local function daylightWindow()
    local npc = CreateFrame("Frame", nil, UIParent)
    npc:SetSize(400, 300)
    npc:SetPoint("CENTER")
    local page = CreateFrame("Frame", nil, npc)
    page:SetAllPoints(npc)
    local foot = CreateFrame("Frame", nil, page)
    foot:SetSize(300, 28)
    foot:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 10)
    npc.pages = { shop = page }
    page.foot = { frame = foot }
    World.set(_G, "DaylightUINpc", npc)
    return npc
end

T.test("the game's merchant frame: the button sits inside it, clear of the Merchant and Buyback tabs", function()
    shut()
    local f, tab1, tab2, purse = gameFrame()
    pickThread()
    merchant()
    local b = B.vendor.button
    T.ok(b and b:IsShown(), "the button shows")
    local r = rect(b)
    T.ok(rect(tab1)[4] > rect(f)[2], "the stand-in tabs do reach into the frame's bottom edge")
    T.ok(inside(r, rect(f)), "inside the frame")
    T.ok(not overlaps(r, rect(tab1)), "clear of the Merchant tab")
    T.ok(not overlaps(r, rect(tab2)), "clear of the Buyback tab")
    T.ok(not overlaps(r, rect(purse)), "clear of the purse")
    T.ok(r[2] >= rect(purse)[2] - 4 and r[4] <= rect(purse)[4] + 4, "on the purse's row")
end)

T.test("the setting off hides the button on the game window and on Daylight UI's, and on shows it again", function()
    shut()
    gameFrame()
    pickThread()
    merchant()
    local b = B.vendor.button
    T.ok(b:IsShown(), "on: shown")
    World.set(CP.db, "vendorButton", false)
    CP.Settings.Find("vendorButton").apply()
    T.ok(not b:IsShown(), "off: hidden on the game window, at once")
    World.set(CP.db, "vendorButton", true)
    CP.Settings.Find("vendorButton").apply()
    T.ok(b:IsShown(), "on again: shown at once")

    local npc = daylightWindow()
    World.set(_G, "MerchantFrame", nil)
    B.Changed()
    T.eq(B.Host().kind, "Daylight footer", "Daylight UI's window is the host")
    T.ok(B.vendor.button:IsShown(), "on: shown on Daylight UI's window")
    World.set(CP.db, "vendorButton", false)
    CP.Settings.Find("vendorButton").apply()
    T.ok(not B.vendor.button:IsShown(), "off: hidden on Daylight UI's window")
    T.eq(B.Host(), nil)
    T.ok(npc:IsShown(), "the window itself stays")
end)

T.test("the setting is on by default, for a fresh install and for a saved file without the key", function()
    T.eq(CP.DEFAULTS.vendorButton, true, "the default table")
    T.eq(CP.Plugin.Defaults().vendorButton, true, "the default Daylight UI gets")
    local row = CP.Settings.Find("vendorButton")
    T.eq(row.label, "Buy for guide button")
    T.eq(row.group, "Vendors")
    World.set(CP.db, "vendorButton", nil)
    T.ok(CP.Settings.Current("vendorButton") ~= false, "a key missing reads as not off")
    shut()
    gameFrame()
    pickThread()
    merchant()
    T.ok(B.vendor.button:IsShown(), "so the button shows")
end)
