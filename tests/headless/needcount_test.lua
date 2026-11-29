-- The current step's crafts are one number on every surface: the card's (Plan.StepCrafts). The
-- saved needs (Gather.SaveNeeds through Queue.Build), item tooltips, Next up and the Shop list read
-- the same count, never a fresh expected count from the skill (player Mîku on 1.8.1: Blacksmithing
-- 212, Steel Plate Helm 212-215 card "Steel Bar 0 / 70", tooltip "Blacksmithing needs x56").
-- Steel Plate Helm: yellow 210, grey 230, 14 Steel Bar and 1 Solid Grinding Stone a craft.
-- Expected crafts from the skill: 210-215 is 6, 211-215 is 5, 212-215 is 4.

local CP = ProfLost
local GT = CP.GuideTab
local BS, MINING = 164, 186
local HELM, BREASTPLATE, BOOTS = 9935, 9959, 9968
local STEEL, STONE, HAMMER = 3859, 7966, 5956

-- The trainer recipes to `skill`, less Heavy Mithril Breastplate and Boots, so the guide plans the
-- helm from 210 as the player's did.
local function known(skill)
    local out = {}
    for id, r in pairs(CP.Guides[BS].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= skill and id ~= BREASTPLATE and id ~= BOOTS then
            out[#out + 1] = id
        end
    end
    return out
end

local function scene(skill, steel)
    MapWorld.begin({ zone = 1453, level = 40, side = "Alliance" })
    CraftWorld.begin({ professions = { [BS] = { rank = skill, max = 225, known = known(skill) }, [MINING] = { rank = 230, max = 300 } },
                       bags = { [HAMMER] = 1, [STONE] = 14, [STEEL] = steel } })
    World.set(CP.db, "hideInCombat", false)
    World.set(CP.charDB, "guideMode", "one")
    World.onEnd(function() CP.Crafting.Stop() end)
    CraftWorld.Open(BS)
    T.advance(1)
    CP.Panel.frame:Show()
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    T.advance(1)
end

-- One helm cast; `now` runs at once after it, before any frame passes.
local function craft(miss, now)
    if miss then CraftWorld.Miss() end
    C_TradeSkillUI.CraftRecipe(HELM, 1)
    T.ok(CraftWorld.Cast(), "the helm is cast")
    if now then now() end
    T.advance(1)
end

local function currentRow()
    for _, r in ipairs(GT.ui.rows or {}) do
        if r.current and not r.side and not r.supplement then return r end
    end
end

-- The drawn card's "held / need" for `item`.
local function cardCount(item)
    for _, line in ipairs(GT.ui.details.rows) do
        if line:IsShown() and line.itemID == item then return line.count:GetText() end
    end
end

-- The item tooltip's "Blacksmithing  held / need" right text.
local function tipCount(item)
    for _, l in ipairs(CP.ItemTooltip.Lines(item)) do
        if l[1] == "Blacksmithing" then return l[2] end
    end
end

-- Every surface's Steel Bar count for a step of `crafts` crafts, 0 held.
local function agree(crafts, label)
    local row = currentRow()
    T.ok(row ~= nil and row.spell == HELM, label .. ": the current row is Steel Plate Helm")
    if not row then return end
    T.eq(row.crafts, crafts, label .. ": the row's crafts")
    GT.Pick(row)
    T.advance(0.1)
    local need = 14 * crafts
    T.eq(cardCount(STEEL), ("0 / %d"):format(need), label .. ": the card's Steel Bar")
    T.eq(CP.charDB.gatherSoon[BS][STEEL], need, label .. ": the saved needs to the cap")
    T.eq(CP.charDB.gatherNeeds[BS][STEEL], need, label .. ": the saved needs to 300")
    T.eq(tipCount(STEEL), ("0 / %d"):format(need), label .. ": the Steel Bar tooltip")
    local st = CP.charDB.nextStep[BS]
    T.eq(st and st.crafts, crafts, label .. ": Next up's saved step")
    T.eq(st and st.needs and st.needs[STEEL], need, label .. ": Next up's needs to the cap")
end

T.test("a skill-up the step's count did not see: card, saved needs and tooltip all read the card's crafts", function()
    scene(210, 14)
    local row = currentRow()
    T.eq(row and row.crafts, 6, "Steel Plate Helm 210-215 is 6 crafts")
    craft(false)
    -- One craft made, then a point the step's count did not follow: the player's 212 with 5 crafts left.
    CraftWorld.SetSkill(BS, 212)
    T.advance(1)
    T.eq(CP.Guide.Crafts(CP.Guides[BS].recipes[HELM], 212, 215), 4, "expected crafts from 212")
    agree(5, "at 212")
end)

T.test("a missed roll: card, saved needs and tooltip all read the crafts left on the card", function()
    scene(212, 14)
    T.eq(currentRow() and currentRow().crafts, 4, "Steel Plate Helm 212-215 is 4 crafts")
    -- The craft itself saves the needs again: no solve follows a craft that gives no point.
    craft(true, function()
        T.eq(CP.charDB.gatherNeeds[BS][STEEL], 42, "the saved needs to 300 the moment the craft counts")
    end)
    agree(3, "after a miss at 212")
end)
