-- Raw loot (Impromptu.IsRaw) and what the plans still need (Impromptu.Needs), which the extras under
-- the current step read (Plan.Supplement): gathered, skinned, fished and looted goods and vendor goods
-- are raw; anything a guide recipe makes is not.

local CP = ProfLost
local LW, COOK = 165, 185
local LIGHT_LEATHER, COARSE_THREAD, CURED_LIGHT_HIDE = 2318, 2320, 4231
local WOLF_MEAT, SMALL_EGG, SMALLFISH, BOAR_MEAT, SPICES = 2672, 6889, 6291, 769, 2678

local function scene()
    MapWorld.begin({ zone = 1411, level = 20, side = "Horde" })
    CraftWorld.begin({ professions = { [COOK] = { rank = 40, max = 75, known = { 2538, 2539, 2540, 8604, 7751 } } }, bags = {} })
    World.set(CP.db, "collect", false)
    CraftWorld.Open(COOK)
    T.advance(1)
end

T.test("loot, fish and vendor goods are raw; made goods are not", function()
    scene()
    local lw, cook = CP.Guides[LW], CP.Guides[COOK]
    T.ok(CP.Impromptu.IsRaw(lw, LIGHT_LEATHER), "Light Leather is skinned")
    T.ok(CP.Impromptu.IsRaw(lw, COARSE_THREAD), "Coarse Thread is a vendor good")
    T.ok(not CP.Impromptu.IsRaw(lw, CURED_LIGHT_HIDE), "Cured Light Hide is made")
    for _, item in ipairs({ WOLF_MEAT, SMALL_EGG, SMALLFISH, BOAR_MEAT }) do
        T.ok(CP.Impromptu.IsRaw(cook, item), ("item %d is loot or fish"):format(item))
    end
    T.ok(CP.Impromptu.IsRaw(cook, SPICES), "Mild Spices is a vendor good")
    CraftWorld.Close()
end)

T.test("Needs holds what the plans still need", function()
    scene()
    T.ok((CP.Impromptu.Needs()[BOAR_MEAT] or 0) > 0, "the Cooking plan needs Chunk of Boar Meat")
    T.eq(CP.Impromptu.Needs()[WOLF_MEAT], CP.Gather.Needs()[WOLF_MEAT], "a raw need is the guides' own")
    CraftWorld.Close()
end)

-- Leatherworking 160: Green Leather Bracers takes Cured Heavy Hide, which the guide cures from Heavy
-- Hide. The saved needs already count the hides for those cures (Gather.PrepShort).
local HEAVY_HIDE, CURED_HEAVY_HIDE = 4235, 4236

T.test("hides for a guide's own cured hides count once", function()
    MapWorld.begin({ zone = 1411, level = 40, side = "Horde" })
    local known = {}
    for id, r in pairs(CP.Guides[LW].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) <= 160 then known[#known + 1] = id end
    end
    CraftWorld.begin({ professions = { [LW] = { rank = 160, max = 225, known = known } }, bags = {} })
    World.set(CP.db, "collect", false)
    CraftWorld.Open(LW)
    T.advance(1)
    local saved = CP.charDB.gatherNeeds[LW]
    T.ok((saved[CURED_HEAVY_HIDE] or 0) > 0, "the plan needs Cured Heavy Hide")
    T.ok((saved[HEAVY_HIDE] or 0) > 0, "the saved needs count Heavy Hide for the cures")
    T.eq(CP.Impromptu.Needs()[HEAVY_HIDE], CP.Gather.Needs()[HEAVY_HIDE], "Heavy Hide counts once")
    CraftWorld.Close()
end)
