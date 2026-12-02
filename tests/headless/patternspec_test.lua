-- Leatherworking patterns enforce their specialization: Pattern: Storm Gauntlets reads "Requires
-- Elemental Leatherworking" (owner, in game, 2026-12-01; Forever ItemSparse RequiredAbility 10658).
-- The guide plans such a recipe only for a character holding that specialization.

local CP = ProfLost
local LW = 165
local DUROTAR = 1411
local ELEMENTAL, TRIBAL = 10658, 10660
local STORM = 16661
local RANK = 275

-- Every recipe that could give points at RANK leaves the guide except Storm Gauntlets, so the plan
-- takes Storm Gauntlets wherever the character may learn it.
local function onlyStorm()
    local recipes = CP.Guides[LW].recipes
    for _, id in ipairs(World.keys(recipes)) do
        local r = recipes[id]
        if id ~= STORM and r.grey > RANK then World.set(recipes, id, nil) end
    end
end

-- The plan's rows for a Horde Leatherworker at RANK holding `spec` (a spell, or nil).
local function rowsFor(spec)
    MapWorld.begin({ zone = DUROTAR, level = 60, side = "Horde" })
    CraftWorld.begin({ professions = { [LW] = { rank = RANK, max = 300 } } })
    World.set(CP.db, "collect", false)
    World.patch("C_SpellBook.IsSpellKnown", function(id) return spec ~= nil and id == spec end)
    onlyStorm()
    CraftWorld.Open(LW)
    T.advance(1)
    return CP.GuideTab.RowsOf(CP.Plan.Current())
end

local function planned(rows, spell)
    for _, row in ipairs(rows) do
        if row.spell == spell then return true end
        for _, r in ipairs(row.train and row.train.recipes or {}) do
            if r == CP.Guides[LW].recipes[spell] then return true end
        end
    end
    return false
end

T.test("the guide data names the specialization Storm Gauntlets' pattern asks", function()
    T.eq(CP.Guides[LW].recipes[STORM].spec, ELEMENTAL, "Storm Gauntlets asks Elemental")
end)

T.test("a Leatherworker without Elemental is never planned Storm Gauntlets", function()
    T.eq(planned(rowsFor(nil), STORM), false, "no specialization")
    T.eq(planned(rowsFor(TRIBAL), STORM), false, "Tribal")
end)

T.test("an Elemental Leatherworker can be planned Storm Gauntlets", function()
    T.eq(planned(rowsFor(ELEMENTAL), STORM), true, "Elemental")
end)

T.test("Storm Gauntlets is learnable only while the spellbook holds Elemental", function()
    local guide, storm = CP.Guides[LW], CP.Guides[LW].recipes[STORM]
    World.patch("C_SpellBook.IsSpellKnown", function() return false end)
    T.eq(CP.Sourcing.CanLearn(guide, STORM, storm, {}, "H"), false, "without Elemental")
    T.eq(CP.Sourcing.CanLearn(guide, STORM, storm, { [STORM] = true }, "H"), true, "a known recipe stays usable")
    World.patch("C_SpellBook.IsSpellKnown", function(id) return id == ELEMENTAL end)
    T.eq(CP.Sourcing.CanLearn(guide, STORM, storm, {}, "H"), true, "with Elemental")
end)
