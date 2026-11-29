-- The "Professionally Lost" header on ProfLost's tooltip sections wears the wordmark gradient,
-- with Daylight UI's rich tooltip loaded and without it.

local CP = ProfLost
local G = CP.Gather
local MEDIUM_LEATHER, LW = 2319, 165
local SAGEFISH, ALTERAC = 21153, 1416

local function fakeTip()
    local tip = { added = {} }
    function tip:AddLine(l) self.added[#self.added + 1] = l end
    function tip:AddDoubleLine(l) self.added[#self.added + 1] = l end
    function tip:Show() end
    return tip
end

local function dui(on)
    if on then
        World.set(_G, "DaylightUI", { API = { major = 1, minor = 12, TooltipStyle = function() return "rich" end } })
    else
        World.set(_G, "DaylightUI", nil)
    end
end

local function itemTip()
    World.set(CP.charDB, "gatherNeeds", { [LW] = { [MEDIUM_LEATHER] = 10 } })
    World.patch("C_Item.GetItemCount", function() return 20 end)
    World.set(CP.db, "itemTooltip", true)
    local tip = fakeTip()
    local ok, err = pcall(CP.ItemTooltip.Add, tip, MEDIUM_LEATHER)
    T.ok(ok, err)
    return tip
end

local function worldTip()
    World.set(G, "Skills", function() return { [G.FISHING] = 150 } end)
    World.set(G, "MaxRank", function() return 300 end)
    World.set(G, "PlayerZone", function() return ALTERAC end)
    World.set(CP.db, "itemTooltip", true)
    World.set(CP.Pricing, "SaleValue", function() return nil, 110 end)
    World.set(CP.ItemTooltip, "Needs", function() return {} end)
    World.set(CP.Purchases, "Have", function() return 0 end)
    World.patch("C_Item.GetItemNameByID", function(id) return id == SAGEFISH and "Raw Greater Sagefish" or nil end)
    local tip = fakeTip()
    T.ok(CP.WorldTips.Add(tip, "Greater Sagefish School"), "the node's lines were added")
    return tip
end

for _, with in ipairs({ false, true }) do
    local label = with and "with" or "without"

    T.test("item tooltip header is the wordmark gradient, " .. label .. " Daylight UI's rich tooltip", function()
        dui(with)
        local tip = itemTip()
        T.eq(tip.added[1], " ")
        T.ok(tip.added[2] and tip.added[2]:find(CP.Gradient("Professionally Lost"), 1, true),
            "header carries the gradient: " .. tostring(tip.added[2]))
    end)

    T.test("world node tooltip header is the wordmark gradient, " .. label .. " Daylight UI's rich tooltip", function()
        dui(with)
        local tip = worldTip()
        T.eq(tip.added[1], " ")
        T.ok(tip.added[2] and tip.added[2]:find(CP.Gradient("Professionally Lost"), 1, true),
            "header carries the gradient: " .. tostring(tip.added[2]))
    end)
end

T.test("the header keeps its icon first, so Daylight UI's rich card still reads it as a heading", function()
    local tip = fakeTip()
    CP.Style.TipHeader(tip)
    T.ok(tip.added[1]:find("^|T"), tostring(tip.added[1]))
end)
