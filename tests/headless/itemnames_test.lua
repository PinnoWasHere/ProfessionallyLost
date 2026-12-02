-- ITEMNAMES-01: a card names an item from the addon's shipped data while the client's item lookup is
-- still empty, and takes the client's name once it answers.

local CP = ProfLost
local W = CP.Window
local TAILOR, DUROTAR = 197, 1411
local FINE_THREAD = 2321

T.test("shipped data names an item the client has not loaded", function()
    World.patch("C_Item.GetItemNameByID", function() return nil end)
    T.eq(CP.ItemName(FINE_THREAD), "Fine Thread", "the shipped name stands in")
    T.ok(CP.ItemName(990099) == nil, "an item no data knows still reads nil")
end)

T.test("a far trainer's card names its vendor goods while the client answers nothing, then follows the client", function()
    MapWorld.begin({ zone = DUROTAR, x = 0.52, y = 0.43, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [TAILOR] = { rank = 45, max = 75 } } })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function()
        W.opened = false
        W.Update()
    end)
    local client
    World.patch("C_Item.GetItemNameByID", function(id) return client and client[id] or nil end)
    W.Update()
    T.advance(0.1)
    CraftWorld.Open(TAILOR)
    CraftWorld.Close()
    W.Pick(TAILOR)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()

    local ui = CP.GuideTab.ui
    local function shown() return ((ui.details.sale:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    local function trip()
        for _, row in ipairs(ui.rows) do
            if row.rank and row.rank.name == "Journeyman Tailoring" then
                CP.GuideTab.Pick(row)
                return shown()
            end
        end
        return ""
    end

    local text = trip()
    T.ok(text:find("Fine Thread x", 1, true), "named from shipped data: " .. text)
    T.ok(not text:find("item %d"), "no raw item number: " .. text)

    client = { [FINE_THREAD] = "Fine Thread (client)" }
    T.fire("GET_ITEM_INFO_RECEIVED", FINE_THREAD, true)
    T.advance(2)
    text = shown()
    T.ok(text:find("Fine Thread (client) x", 1, true), "the client's name replaces it: " .. text)
end)
