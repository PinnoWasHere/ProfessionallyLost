-- "Open with profession window" (hotfix 1.8.1, owner 2026-11-29): each time a profession
-- window opens, whoever draws it, the guide window opens. An attached gathering panel comes
-- with it; a detached one keeps its own close. A guide the player closes while that window is
-- open stays closed until a profession window opens again. Off, only the player opens it.

local CP = ProfLost
local W, P, GP = CP.Window, CP.Panel, CP.GatherPanel
local LW, TAILOR = 165, 197
local DUROTAR = 1411

local function settle() T.advance(0.5) end

local function scene(host, opts)
    opts = opts or {}
    Visual.begin()
    DaylightWorld.begin({ plugin = true, craftWindow = host == "daylight" })
    MapWorld.begin({ zone = DUROTAR, level = 20, side = "Horde", shareSolves = true })
    CraftWorld.begin({ professions = { [LW] = 100, [TAILOR] = 60 } })
    -- An earlier test can leave the open-with latch set; a close event resets it.
    T.fire("TRADE_SKILL_CLOSE")
    World.set(CP.db, "openWithProfession", CP.DEFAULTS.openWithProfession)
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.db, "hideInCombat", true)
    World.set(CP.db, "windowCollapsed", nil)
    World.set(CP.db, "gatherAttached", not opts.detached)
    World.set(CP.db, "gatherOpen", true)
    World.set(CP.db, "gatherPanelClosed", nil)
    World.set(CP.db, "windowPoint", { "TOPLEFT", "BOTTOMLEFT", 100, 900 })
    World.set(CP.db, "gatherPoint", nil)
    World.set(CP.db, "gatherSize", nil)
    World.set(CP.charDB, "guideMode", "one")
    World.set(W.managed, "mover", false)
    World.set(GP.managed, "mover", false)
    World.onEnd(function()
        CraftWorld.Close()
        W.CancelPick()
        W.opened = false
        W.byHand = false
        W.autoOpened = false
        CP.db.windowClosed = nil
        CP.db.gatherPanelClosed = nil
        CP.db.gatherAttached = true
        GP.ModeChanged()
        GP.anchor:ClearAllPoints()
        W.Update()
    end)
    GP.anchor:ClearAllPoints()
    W.PlaceAnchor()
    W.Update()
    GP.ModeChanged()
    GP.Layout()
    T.advance(0.5)
end



local function open(line)
    CraftWorld.Open(line or LW)
    settle()
end

local function shut()
    CraftWorld.Close()
    settle()
end

-- The player's close X on the guide window.
local function closeGuide()
    W.closeButton:GetScript("OnClick")(W.closeButton)
    settle()
end

T.test("the setting is on by default and listed under the guide window's settings", function()
    T.eq(CP.DEFAULTS.openWithProfession, true, "on by default")
    local row = CP.Settings.Find("openWithProfession")
    T.ok(row ~= nil, "a settings row")
    T.eq(row.kind, "toggle")
    T.eq(row.group, "Guide window")
end)

for _, host in ipairs({ "game", "daylight" }) do
    T.test(("%s window: a closed guide opens with the profession window, the attached panel too"):format(host), function()
        scene(host)
        closeGuide()
        T.ok(not P.frame:IsShown() and W.Closed(), "closed")
        T.ok(not GP.Showing(), "the attached panel went with it")
        open()
        T.ok(P.frame:IsShown(), "the guide opens with the profession window")
        T.ok(not W.Closed(), "and counts as open")
        T.ok(GP.Showing(), "the attached gathering panel opens with it")
    end)
end

T.test("the first open after login, its data a moment late, still opens the guide", function()
    scene("game")
    closeGuide()
    CraftWorld.Open(LW, true)
    settle()
    CraftWorld.DataArrives()
    settle()
    T.ok(P.frame:IsShown(), "its data arrives: the guide opens")
    closeGuide()
    T.fire("TRADE_SKILL_LIST_UPDATE")
    settle()
    T.ok(not P.frame:IsShown(), "closed by the player, the window's updates leave it closed")
end)

T.test("a detached gathering panel the player closed stays closed", function()
    scene("game", { detached = true })
    GP.Close()
    settle()
    closeGuide()
    T.ok(not P.frame:IsShown() and not GP.Showing(), "both closed")
    open()
    T.ok(P.frame:IsShown(), "the guide opens")
    T.ok(not GP.Showing() and GP.Closed(), "the detached panel stays closed")
end)

T.test("off: a profession window leaves a closed guide closed", function()
    scene("game")
    CP.Settings.Set("openWithProfession", false)
    closeGuide()
    open()
    T.ok(not P.frame:IsShown() and W.Closed(), "the guide stays closed")
    shut()
    open(TAILOR)
    T.ok(not P.frame:IsShown(), "and with the next profession window")
end)

T.test("closed while the profession window is open, it stays closed until the next open", function()
    scene("game")
    open()
    T.ok(P.frame:IsShown(), "open with the profession window")
    closeGuide()
    T.ok(not P.frame:IsShown(), "the player closes it")
    T.fire("TRADE_SKILL_LIST_UPDATE")
    T.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
    settle()
    T.ok(not P.frame:IsShown(), "the open window's updates leave it closed")
    open(TAILOR)
    T.ok(not P.frame:IsShown(), "another profession in the same window leaves it closed")
    shut()
    T.ok(not P.frame:IsShown(), "closing the profession window leaves it closed")
    open()
    T.ok(P.frame:IsShown(), "the next profession window opens it again")
end)

T.test("a /reload with a profession window open leaves a closed guide closed", function()
    scene("game")
    open()
    closeGuide()
    World.set(CP.Professions, "tradeSkillOpen", false)
    T.fire("PLAYER_ENTERING_WORLD", false, true)
    settle()
    T.ok(not P.frame:IsShown(), "the reload reopens no profession window")
end)

-- Closing with the profession window (owner 2026-11-29) ---------------------------------

for _, host in ipairs({ "game", "daylight" }) do
    T.test(("%s window: the guide it opened closes with the profession window, the attached panel too, saved"):format(host), function()
        scene(host)
        closeGuide()
        open()
        T.ok(P.frame:IsShown() and GP.Showing(), "opened with the profession window")
        shut()
        T.ok(not P.frame:IsShown(), "the guide closes with it")
        T.ok(not GP.Showing(), "the attached panel follows")
        T.eq(CP.db.windowClosed, true, "saved as closed")
        open()
        T.ok(P.frame:IsShown() and GP.Showing(), "the next profession window opens it again")
    end)
end

T.test("the close with the profession window is saved, so a /reload keeps the guide closed", function()
    scene("game")
    closeGuide()
    open()
    T.ok(P.frame:IsShown(), "the profession window opens the guide")
    shut()
    T.ok(not P.frame:IsShown(), "closing it hides the guide")
    T.eq(CP.db.windowClosed, true, "saved as closed")
    -- A reload resets the session flags and runs the login path.
    W.autoOpened = false
    World.set(CP.Professions, "tradeSkillOpen", false)
    T.fire("PLAYER_ENTERING_WORLD", false, true)
    settle()
    T.ok(not P.frame:IsShown(), "the guide stays closed after the reload")
    open()
    T.ok(P.frame:IsShown(), "the next profession window opens it again")
end)

T.test("a guide opened by hand before the profession window stays open after a reload too", function()
    scene("game")
    W.Open()
    settle()
    open()
    shut()
    T.ok(P.frame:IsShown(), "stays open")
    T.ok(not CP.db.windowClosed, "and nothing is saved as closed")
    T.fire("PLAYER_ENTERING_WORLD", false, true)
    settle()
    T.ok(P.frame:IsShown(), "still open after the reload")
end)

T.test("a detached gathering panel is left alone when the guide closes with the window", function()
    scene("game", { detached = true })
    closeGuide()
    open()
    T.ok(P.frame:IsShown() and GP.Showing(), "both open")
    shut()
    T.ok(not P.frame:IsShown(), "the guide closes")
    T.ok(GP.Showing(), "the detached panel stays")
end)

T.test("a guide opened by hand stays open when the profession window closes", function()
    scene("game")
    W.Open()
    settle()
    open()
    shut()
    T.ok(P.frame:IsShown(), "opened before the window: stays")
    closeGuide()
    open()
    W.Close()
    W.Open()
    settle()
    shut()
    T.ok(P.frame:IsShown(), "opened by hand during the window: stays")
end)

T.test("switching profession in the window keeps the guide open", function()
    scene("game")
    closeGuide()
    open()
    open(TAILOR)
    T.ok(P.frame:IsShown(), "tab switch keeps it")
    T.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
    settle()
    T.ok(P.frame:IsShown(), "a data change keeps it")
end)

T.test("off: the guide never closes with the profession window", function()
    scene("game")
    closeGuide()
    open()
    CP.Settings.Set("openWithProfession", false)
    shut()
    T.ok(P.frame:IsShown(), "stays open")
end)
