-- A window opened while the guide stands draws over it where they overlap, so a click on its
-- edge reaches it and not the guide's close X. Daylight UI opens its windows (Win.New: MEDIUM,
-- toplevel, one level over UIParent) through Win.Feel.Open, which shows them without raising
-- them; the game opens its panels through ShowUIPanel. A click on the guide brings it up again.

local CP = ProfLost
local S, W, P, GP = CP.Style, CP.Window, CP.Panel, CP.GatherPanel
local LW = 165
local DUROTAR = 1411

-- The free guide window with its gathering panel attached, through the visual world, with
-- Daylight UI's skins. Feel.Open stands in for Daylight UI's: it shows the frame and no more.
local function scene()
    Visual.begin()
    DaylightWorld.begin({ plugin = true })
    Visual.Skin()
    MapWorld.begin({ zone = DUROTAR, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = 100 } })
    local core = DaylightWorld.state.addon
    core.Win.Feel = { Open = function(f) f:Show() end }
    World.set(_G, "ShowUIPanel", function(f) f:Show() end)
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.db, "windowLocked", nil)
    World.set(CP.db, "windowCollapsed", nil)
    World.set(CP.db, "collect", true)
    World.set(CP.db, "gatherAttached", true)
    World.set(CP.db, "gatherOpen", true)
    World.set(CP.db, "gatherPanelClosed", nil)
    World.set(CP.db, "gatherPoint", nil)
    World.set(CP.db, "windowPoint", { "TOPLEFT", "BOTTOMLEFT", 100, 900 })
    World.set(W.managed, "mover", false)
    World.set(GP.managed, "mover", false)
    World.onEnd(function()
        CP.db.gatherAttached = true
        GP.ModeChanged()
        W.opened = false
        GP.anchor:ClearAllPoints()
        W.Update()
    end)
    GP.anchor:ClearAllPoints()
    W.PlaceAnchor()
    W.Update()
    P:Refresh()
    T.advance(0.5)
    if W.HookYield then W.HookYield() end
    return core.Win.Feel
end

-- A window as Daylight UI's Win.New makes one: MEDIUM, toplevel, hidden, at its default level.
local function window(strata)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata(strata or "MEDIUM")
    f:SetToplevel(true)
    f:SetSize(520, 540)
    f:SetPoint("TOPLEFT", P.frame, "TOPRIGHT", -3, 0)
    f:Hide()
    World.onEnd(function() f:Hide() end)
    return f
end

T.test("a Daylight UI window opened over the guide stands over its close X", function()
    local Feel = scene()
    T.ok(P.frame:IsVisible(), "the guide shows")
    local npc = window()
    T.ok(Visual.Over(W.closeButton, npc), "before it opens, the guide's X is the higher")
    Feel.Open(npc)
    T.ok(Visual.Over(npc, P.frame), "the vendor window over the guide")
    T.ok(Visual.Over(npc, W.closeButton), "and over the guide's close X, so its edge takes the click")
    T.ok(Visual.Over(npc, GP.sheet), "and over the attached gathering panel")
    W.Update()
    P:Refresh()
    T.advance(0.5)
    T.ok(Visual.Over(npc, W.closeButton), "updates leave the guide under it")
    Visual.Click(P.body)
    T.ok(Visual.Over(P.frame, npc), "a click on the guide brings it up again")
    T.ok(Visual.Over(W.closeButton, npc), "its X with it")
    Visual.Check("vendor window over the guide")
end)

T.test("a game panel opened over the guide stands over it", function()
    scene()
    local merchant = window()
    ShowUIPanel(merchant)
    T.ok(Visual.Over(merchant, W.closeButton), "the panel over the guide's close X")
    Visual.Click(P.body)
    T.ok(Visual.Over(W.closeButton, merchant), "a click on the guide brings it up again")
end)

T.test("a Daylight UI window opened over the detached gathering panel stands over it", function()
    local Feel = scene()
    World.set(CP.db, "gatherSize", CP.db.gatherSize)
    CP.db.gatherAttached = false
    GP.ModeChanged()
    T.advance(0.5)
    T.ok(GP.sheet:IsVisible(), "the detached panel shows")
    Visual.Click(GP.body)
    local npc = window()
    npc:ClearAllPoints()
    npc:SetPoint("TOPLEFT", GP.sheet, "TOPRIGHT", -3, 0)
    Feel.Open(npc)
    T.ok(Visual.Over(npc, GP.sheet), "the window over the panel")
    T.ok(Visual.Over(npc, GP.body), "and over its content")
    Visual.Click(GP.body)
    T.ok(Visual.Over(GP.sheet, npc), "a click on the panel brings it up again")
end)

T.test("a window in another strata, or one opened with the guide closed, keeps its level", function()
    local Feel = scene()
    local dialog = window("DIALOG")
    local before = dialog:GetFrameLevel()
    Feel.Open(dialog)
    T.eq(dialog:GetFrameLevel(), before, "a DIALOG window is left alone")
    W.Close()
    T.advance(0.5)
    local npc = window()
    before = npc:GetFrameLevel()
    Feel.Open(npc)
    T.eq(npc:GetFrameLevel(), before, "with the guide closed, the window keeps its level")
    W.Open()
    T.advance(0.5)
    T.ok(Visual.Over(W.closeButton, npc), "the guide opened after it stands over it")
end)
