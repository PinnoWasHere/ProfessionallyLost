-- The guide window at a vendor (owner report, 2026-11-29: it closed when a vendor opened).
-- A vendor visit leaves the window as the player left it, on the first visit of a session and
-- after a reopen. The hidden window trace (Window.SetShowTrace) names each hide of the window,
-- each close and each Escape mark, with what Window.Wanted reads and the calls that led there.

local CP = ProfLost
local W = CP.Window
local LW = 165
local DUROTAR = 1411
local SILKEN = 4291

local function shown() return CP.Panel.frame:IsShown() == true end

-- A Leatherworker whose step wants Silken Thread, the window open, no vendor yet.
local function scene()
    MapWorld.begin({ zone = DUROTAR, level = 30, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = 160, max = 225 } } })
    DaylightWorld.begin({ plugin = true })
    VendorWorld.begin({ money = 100000000 })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.db, "windowClosed", nil)
    World.set(W, "byHand", W.byHand)
    W.byHand = false
    World.onEnd(function()
        CP.SetTracing("window", false)
        W.CancelPick()
        W.opened = false
        W.Update()
    end)
    W.Update()
end

-- Opens a vendor selling Silken Thread; true when the window still shows a second later.
local function visit()
    VendorWorld.Open({ entry = 3364, name = "Borya", items = { { item = SILKEN, price = 1000, stack = 1 } } })
    T.advance(1)
    local s = shown()
    VendorWorld.Close()
    T.advance(1)
    return s
end

local function printedSince(before)
    local out = {}
    for i = before + 1, #T.prints() do out[#out + 1] = tostring(T.prints()[i]) end
    return table.concat(out, "\n")
end

T.test("a vendor visit leaves the guide window open, the first time and after a reopen", function()
    scene()
    T.ok(shown(), "open before the vendor")
    T.ok(visit(), "open at the first vendor of the session")
    T.ok(shown(), "and after it closes")
    W.Close()
    W.Open()
    T.ok(visit(), "open at the next vendor after a reopen")
    T.ok(shown())
end)

T.test("the window trace names each hide and close with what Wanted reads, and is silent while off", function()
    scene()
    local before = #T.prints()
    W.Close()
    W.Open()
    T.eq(printedSince(before), "", "off: silent")
    W.SetShowTrace(true)
    T.eq(CP.trace.window, true)
    before = #T.prints()
    W.Close()
    local text = printedSince(before)
    T.ok(text:find("Window.Close; closed false, by hand true", 1, true) ~= nil, "the close, before it saves:\n" .. text)
    T.ok(text:find("the guide window hid; closed true, by hand false, Glowey's false, combat-hidden false, shown false",
        1, true) ~= nil, "the hide, with Wanted's reads:\n" .. text)
    W.Open()
    W.SetShowTrace(false)
    T.eq(CP.trace.window, nil)
end)

T.test("the window trace names an Escape mark and its take", function()
    scene()
    W.SetShowTrace(true)
    local before = #T.prints()
    W.escFrame:Hide()
    local text = printedSince(before)
    T.ok(text:find("ProfLost_GuideEscape hid: an Escape mark", 1, true) ~= nil, text)
    ToggleGameMenu()
    text = printedSince(before)
    T.ok(text:find("Escape takes ProfLost_GuideEscape's mark", 1, true) ~= nil, text)
    T.ok(not shown(), "Escape closed it")
    T.advance(0.1)   -- the mark's drop, a frame later
    W.Open()
end)
