-- The step card lists every material of the step's recipe, however many it has (simulator
-- finding, 2026-11-16: Robe of the Archmage's card left out its seventh, Viridian Dye). The Robe
-- sits at a camp Loom and left the guide (owner, 2026-11-29); The Shatterer has seven too.

local CP = ProfLost
local BS, SHATTERER = 164, 10003

T.test("a recipe with seven materials shows all seven on its card", function()
    local guide = CP.Guides[BS]
    local r = guide.recipes[SHATTERER]
    T.eq(#r.reagents, 7, "The Shatterer uses seven materials")
    local known = { SHATTERER }
    for id, rec in pairs(guide.recipes) do
        if rec.src == "trainer" or rec.src == "auto" then known[#known + 1] = id end
    end
    World.set(CP.db, "collect", false)
    World.set(CP.charDB, "guideMode", "one")
    CraftWorld.begin({ professions = { [BS] = { rank = 236, max = 300, known = known } } })
    CraftWorld.Open(BS)
    T.advance(1)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    -- No plan leads with The Shatterer (it costs too much), so its card is drawn for a step row of it.
    local row = { spell = SHATTERER, recipe = r, from = 236, to = 237, crafts = 1, learned = true, craftable = 0 }
    CP.GuideTab.FillDetails(row)
    local d = CP.GuideTab.ui.details
    local shown = {}
    for _, line in ipairs(d.rows) do
        if line:IsShown() and line.itemID then shown[line.itemID] = true end
    end
    for _, pair in ipairs(r.reagents) do
        T.ok(shown[pair[1]], ("the card shows %s"):format(CP.ItemName(pair[1]) or pair[1]))
    end
    T.ok(shown[r.reagents[7][1]], "the seventh is on the card")
end)
