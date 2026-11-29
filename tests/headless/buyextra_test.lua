-- Buy for guide buys for the row selected in the guide, an extra too (owner, 2026-11-29): with
-- Dusky Bracers picked under the step, it offered the step's Silken Thread. The tooltip and the
-- confirmation name the row.
-- Leatherworking 160: Green Leather Bracers is the current step; 48 spare Heavy Leather make 3
-- Dusky Bracers, an extra that needs Black Dye and Silken Thread from a vendor.

local CP = ProfLost
local GT, W, B = CP.GuideTab, CP.Window, CP.Buying
local LW, SKILL = 165, 160
local GREEN_BRACERS, DUSKY = 3776, 9201
local HEAVY, BLACK_DYE, SILKEN, FINE, GREEN_DYE = 4234, 2325, 4291, 2321, 2605
local PER_DUSKY = 16

local function known(skill)
    local out = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= skill then out[#out + 1] = id end
    end
    return out
end

-- The guide on Leatherworking at SKILL, its window open, Heavy Leather for 3 Dusky Bracers spare.
local function scene()
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = SKILL, max = 225, known = known(SKILL) } }, bags = {} })
    World.set(CP.db, "collect", false)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        W.CancelPick()
        CP.Crafting.Stop()
        GT.Forget()
    end)
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    CraftWorld.SetBag(HEAVY, (CP.Impromptu.Needs()[HEAVY] or 0) + 3 * PER_DUSKY)
    T.advance(1)
    CP.Panel:Refresh()
end

local function row(test)
    for _, r in ipairs(GT.ui.drawn or {}) do
        if test(r) then return r end
    end
end

local function extra() return row(function(r) return r.supplement ~= nil end) end
local function step() return row(function(r) return r.current and not r.side and not r.supplement end) end

-- A merchant selling Silken Thread, Black Dye, Fine Thread and Green Dye behind MerchantFrame.
local function merchant()
    local slots = { { SILKEN, 300 }, { BLACK_DYE, 250 }, { FINE, 100 }, { GREEN_DYE, 100 } }
    World.patch("GetMerchantNumItems", function() return #slots end)
    World.patch("GetMerchantItemID", function(i) return slots[i] and slots[i][1] end)
    World.patch("C_MerchantFrame.GetItemInfo", function(i)
        local s = slots[i]
        return s and { price = s[2], stackCount = 1, numAvailable = -1, isPurchasable = true }
    end)
    World.patch("GetMerchantItemMaxStack", function() return 20 end)
    World.patch("GetMoney", function() return 100000000 end)
    World.patch("BuyMerchantItem", function() end)
    World.set(B, "open", true)
    World.set(_G, "MerchantFrame", CreateFrame("Frame", nil, UIParent))
    World.onEnd(function()
        if B.open then T.fire("MERCHANT_CLOSED") end
        if B.popup then B.popup:Hide() end
    end)
    T.fire("MERCHANT_SHOW")
    T.advance(B.CHECK_EVERY * 2)
end

local function counts()
    local out = {}
    for _, l in ipairs(B.vendor.lines) do out[l.itemID] = l.count end
    return out
end

local function per(r, item)
    for _, pair in ipairs(r.recipe.reagents) do
        if pair[1] == item then return pair[2] end
    end
    return 0
end

local function tip()
    local out = {}
    World.patch("GameTooltip.SetText", function(_, text) out[#out + 1] = text end)
    World.patch("GameTooltip.AddLine", function(_, text) out[#out + 1] = text end)
    local b = B.Button()
    b:GetScript("OnEnter")(b)
    return out
end

T.test("the owner's case: Dusky Bracers picked under the step buys Dusky Bracers' thread and dye only", function()
    scene()
    local x = extra()
    T.ok(x ~= nil and x.supplement.guideID == DUSKY, "Dusky Bracers shows as an extra")
    if not x then return end
    T.eq(step().spell, GREEN_BRACERS, "under Green Leather Bracers")
    GT.Pick(x)
    merchant()
    local c, n = counts(), x.supplement.crafts
    T.eq(c[SILKEN], per(x, SILKEN) * n, "Silken Thread for the extra's crafts")
    T.eq(c[BLACK_DYE], per(x, BLACK_DYE) * n, "Black Dye for the extra's crafts")
    T.eq(c[FINE], nil, "no Fine Thread: the step's, not the extra's")
    T.eq(c[GREEN_DYE], nil, "no Green Dye: the step's, not the extra's")
end)

T.test("the picked step buys the step's own materials", function()
    scene()
    local s = step()
    GT.Pick(s)
    merchant()
    local c = counts()
    T.eq(c[FINE], per(s, FINE) * s.crafts, "Fine Thread for the step's crafts")
    T.eq(c[GREEN_DYE], per(s, GREEN_DYE) * s.crafts, "Green Dye for the step's crafts")
    T.eq(c[SILKEN], nil, "no Silken Thread")
    T.eq(c[BLACK_DYE], nil, "no Black Dye")
end)

T.test("nothing picked, no Cured Heavy Hide held: every point goes to the extra", function()
    scene()
    GT.Forget()
    merchant()
    local x, c = extra(), counts()
    T.eq(c[SILKEN], per(x, SILKEN) * x.supplement.crafts, "Silken Thread for the extra's crafts")
    T.eq(c[FINE], nil, "no Fine Thread: the step makes no craft")
    T.eq(B.ForText(), ("Dusky Bracers %d"):format(x.supplement.crafts))
end)

T.test("picking the extra while the merchant is open moves the offer to it, and back", function()
    scene()
    GT.Pick(step())
    merchant()
    T.ok(counts()[FINE] ~= nil and counts()[SILKEN] == nil, "the step's first")
    GT.Pick(extra())
    T.advance(B.CHECK_EVERY * 2)
    T.ok(counts()[SILKEN] ~= nil and counts()[FINE] == nil, "the extra's once it is picked")
    GT.Pick(step())
    T.advance(B.CHECK_EVERY * 2)
    T.ok(counts()[FINE] ~= nil and counts()[SILKEN] == nil, "and back")
end)

T.test("the tooltip and the confirmation name the row they buy for", function()
    scene()
    local x = extra()
    GT.Pick(x)
    merchant()
    local n = x.supplement.crafts
    local lines = tip()
    T.eq(lines[1], "Buy for guide", "the title is the button's")
    T.eq(lines[2], ("For Dusky Bracers (%d crafts)"):format(n), table.concat(lines, " | "))
    local b = B.Button()
    b:GetScript("OnClick")(b)
    T.ok(B.popup:IsShown() and B.popup.kind == "materials", "the materials confirmation")
    local body = B.popup.lines[1]:GetText()
    T.ok(body:find("For Dusky Bracers: ", 1, true) == 1, body)
    T.ok(body:find(("%d "):format(per(x, SILKEN) * n), 1, true) ~= nil, body)
    T.ok(B.popup.title:GetText():find("Buy for guide", 1, true) == 1, B.popup.title:GetText())
    B.popup:Hide()
    GT.Pick(step())
    T.advance(B.CHECK_EVERY * 2)
    T.eq(tip()[2], ("For Green Leather Bracers (%d crafts)"):format(step().crafts), "the step by name")
end)

-- Owner, 2026-11-29: with nothing picked, Buy for guide buys for what held stock makes. The step
-- takes the crafts its gathered materials cover, then its extra the points left.
-- Leatherworking 171: Green Whelp Bracers 171-176 (6 Green Whelp Scale, 8 Heavy Leather, 2 Silken
-- Thread a craft) with 6 scales held; 98 Heavy Leather make Dusky Bracers (16 Heavy Leather, 1 Black
-- Dye, 2 Silken Thread), which covers the rest of the step.
local GREEN_WHELP, WHELP_SCALE = 9202, 7392

local function owner(scales, skill)
    local list = known(171)
    list[#list + 1] = GREEN_WHELP
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = 171, max = 225, known = list } },
                       bags = { [HEAVY] = 98, [WHELP_SCALE] = scales } })
    World.set(CP.db, "collect", true)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        W.CancelPick()
        CP.Crafting.Stop()
        GT.Forget()
    end)
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    if skill then
        CraftWorld.SetSkill(LW, skill)
        T.advance(1)
    end
    CP.Panel:Refresh()
    T.eq(step() and step().spell, GREEN_WHELP, "the current step is Green Whelp Bracers")
    T.eq(extra() and extra().supplement.guideID, DUSKY, "Dusky Bracers shows as its extra")
end

-- A merchant selling Black Dye (10s) and Silken Thread (4s 50c) behind MerchantFrame.
local function dyeMerchant()
    local slots = { { BLACK_DYE, 1000 }, { SILKEN, 450 } }
    World.patch("GetMerchantNumItems", function() return #slots end)
    World.patch("GetMerchantItemID", function(i) return slots[i] and slots[i][1] end)
    World.patch("C_MerchantFrame.GetItemInfo", function(i)
        local s = slots[i]
        return s and { price = s[2], stackCount = 1, numAvailable = -1, isPurchasable = true }
    end)
    World.patch("GetMerchantItemMaxStack", function() return 20 end)
    World.patch("GetMoney", function() return 100000000 end)
    World.patch("BuyMerchantItem", function() end)
    World.set(B, "open", true)
    World.set(_G, "MerchantFrame", CreateFrame("Frame", nil, UIParent))
    World.onEnd(function()
        if B.open then T.fire("MERCHANT_CLOSED") end
        if B.popup then B.popup:Hide() end
    end)
    T.fire("MERCHANT_SHOW")
    T.advance(B.CHECK_EVERY * 2)
end

-- The tooltip's lines, a double line as "left | right".
local function fullTip()
    local out = {}
    World.patch("GameTooltip.SetText", function(_, text) out[#out + 1] = text end)
    World.patch("GameTooltip.AddLine", function(_, text) out[#out + 1] = text end)
    World.patch("GameTooltip.AddDoubleLine", function(_, l, r) out[#out + 1] = l .. " | " .. r end)
    local b = B.Button()
    b:GetScript("OnEnter")(b)
    return table.concat(out, " / ")
end

T.test("the owner's case: nothing picked buys for Green Whelp Bracers 1 and Dusky Bracers 4", function()
    owner(6)
    dyeMerchant()
    local c = counts()
    T.eq(c[BLACK_DYE], 4, "Black Dye for 4 Dusky Bracers")
    T.eq(c[SILKEN], 10, "Silken Thread: 2 for the Green Whelp craft, 8 for 4 Dusky")
    T.eq(fullTip(), "Buy for guide / Green Whelp Bracers 1 · Dusky Bracers 4 / 10 Silken Thread | "
        .. CP.Pricing.Format(4500) .. " / 4 Black Dye | " .. CP.Pricing.Format(4000) .. " / Total | "
        .. CP.Pricing.Format(8500) .. " / Asks first.")
    local b = B.Button()
    b:GetScript("OnClick")(b)
    local body = B.popup.lines[1]:GetText()
    T.eq(body, "For Green Whelp Bracers 1, Dusky Bracers 4: 10 Silken Thread, 4 Black Dye")
end)

T.test("the owner's case with the step picked buys the step's crafts alone", function()
    owner(6)
    local s = step()
    GT.Pick(s)
    dyeMerchant()
    local c = counts()
    T.eq(c[SILKEN], per(s, SILKEN) * s.crafts, "Silken Thread for every Green Whelp craft")
    T.eq(c[BLACK_DYE], nil, "no Black Dye")
    T.eq(B.ForText(), ("For Green Whelp Bracers (%d crafts)"):format(s.crafts))
end)

T.test("no scales held: every point goes to the extra", function()
    owner(0)
    dyeMerchant()
    local n = extra().supplement.crafts
    local c = counts()
    T.eq(c[BLACK_DYE], n, "Black Dye for the extra's crafts")
    T.eq(c[SILKEN], 2 * n, "Silken Thread for the extra's crafts only")
    T.eq(B.ForText(), ("Dusky Bracers %d"):format(n))
end)

T.test("the split follows a craft of the step", function()
    owner(6)
    dyeMerchant()
    T.eq(B.ForText(), "Green Whelp Bracers 1 · Dusky Bracers 4", "before")
    CraftWorld.SetBag(WHELP_SCALE, 0)
    CraftWorld.SetSkill(LW, 172)
    T.advance(1)
    CP.Panel:Refresh()
    T.advance(B.CHECK_EVERY * 3)
    local n = extra() and extra().supplement.crafts
    T.eq(n, 4, "Dusky Bracers covers 172 to 176")
    T.eq(B.ForText(), ("Dusky Bracers %s"):format(tostring(n)), "after: the extra's crafts from 172")
    T.eq(counts()[BLACK_DYE], n)
end)

T.test("no extra: nothing picked buys the step's every craft", function()
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = SKILL, max = 225, known = known(SKILL) } }, bags = {} })
    World.set(CP.db, "collect", false)
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        W.CancelPick()
        CP.Crafting.Stop()
        GT.Forget()
    end)
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    CP.Panel:Refresh()
    T.eq(extra(), nil, "no extra")
    merchant()
    local s, c = step(), counts()
    T.eq(c[FINE], per(s, FINE) * s.crafts, "Fine Thread for every craft")
    T.eq(B.ForText(), ("For Green Leather Bracers (%d crafts)"):format(s.crafts))
end)
