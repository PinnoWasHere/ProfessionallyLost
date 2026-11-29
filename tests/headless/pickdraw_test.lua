-- A pick in the guide's step list draws the step card once: no second redraw a frame later
-- from the profession window's echo of the same pick.

local CP = ProfLost
local W, P = CP.Window, CP.Panel
local TAILOR = 197
local DUROTAR = 1411

-- Tailoring in One mode, read once in the game's window and shut.
local function tailoring()
    MapWorld.begin({ zone = DUROTAR, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [TAILOR] = 60 } })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.db, "windowClosed", nil)
    World.onEnd(function()
        W.CancelPick()
        W.opened = false
        W.Update()
    end)
    CraftWorld.Open(TAILOR)
    CraftWorld.Close()
    World.set(CP.charDB, "guideMode", "one")
    W.Pick(TAILOR)
    P.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
    return CP.GuideTab.ui
end

-- Picks a learned row past the current step and counts the card's draws until the clock has
-- run a second on. Returns the draws and the picked row.
local function pickAndCount(ui)
    local row
    for i = 2, #ui.rows do
        local r = ui.rows[i]
        if r.learned and r.spell and not (r.rank or r.train or r.side) then
            row = r
            break
        end
    end
    T.ok(row ~= nil, "a learned row past the current step")
    local draws = 0
    local title = ui.details.title
    local setText = title.SetText
    World.set(title, "SetText", function(self, ...)
        draws = draws + 1
        return setText(self, ...)
    end)
    CP.GuideTab.Pick(row)
    T.advance(1)
    return draws, row
end

T.test("no profession window open: a pick draws the card once", function()
    local ui = tailoring()
    local draws, row = pickAndCount(ui)
    T.eq(draws, 1, "card draws")
    T.eq(CP.GuideTab.PickKey(), TAILOR .. ":" .. row.key, "the pick holds")
end)

T.test("the game's window open: a pick draws the card once", function()
    local ui = tailoring()
    CraftWorld.Open(TAILOR)
    T.advance(0.5)
    local draws, row = pickAndCount(ui)
    T.eq(draws, 1, "card draws")
    T.eq(CP.GuideTab.PickKey(), TAILOR .. ":" .. row.key, "the pick holds")
    T.eq(ui.details.title:GetText(), row.recipe.name, "the card shows the pick")
end)

T.test("Daylight UI's window open: a pick draws the card once", function()
    local ui = tailoring()
    DaylightWorld.begin({ plugin = true })
    CraftWorld.Open(TAILOR)
    T.advance(0.5)
    T.eq(CP.Host.Holder(), "daylight")
    local draws, row = pickAndCount(ui)
    T.eq(draws, 1, "card draws")
    T.eq(CP.GuideTab.PickKey(), TAILOR .. ":" .. row.key, "the pick holds")
    T.eq(ui.details.title:GetText(), row.recipe.name, "the card shows the pick")
end)
