-- Data/Specializations.lua: every profession specialization, how it is learned and every recipe it
-- unlocks, generated with the guides. Storm Gauntlets is Elemental's, from Magnus Frostwake's pattern.

local CP = ProfLost
local ELEMENTAL, WEAPONSMITH, SWORDSMITH = 10658, 9787, 17039
local STORM, PATTERN, MAGNUS = 16661, 12703, 11278

T.test("the specialization data loads with the addon", function()
    T.eq(type(CP.Specializations), "table", "CP.Specializations")
    local lines = {}
    for _, spec in pairs(CP.Specializations.specs) do lines[spec.line] = (lines[spec.line] or 0) + 1 end
    T.eq(lines[164], 5, "Blacksmithing: Armorsmith, Weaponsmith and three master schools")
    T.eq(lines[165], 3, "Leatherworking: Dragonscale, Elemental, Tribal")
    T.eq(lines[202], 2, "Engineering: Gnomish, Goblin")
end)

T.test("Storm Gauntlets sits under Elemental with its reagents and pattern source", function()
    local elemental = CP.Specializations.specs[ELEMENTAL]
    T.eq(elemental.name, "Elemental Leatherworking", "name")
    local storm = elemental.recipes[STORM]
    T.eq(storm.name, "Storm Gauntlets", "recipe")
    T.eq(storm.makes, 12632, "crafted item")
    T.eq(#storm.reagents, 5, "five reagents")
    T.eq(storm.reagents[1][1], 8170, "Rugged Leather")
    T.eq(storm.reagents[1][2], 20, "twenty of it")
    local src = storm.sources[1]
    T.eq(src.kind, "vendor", "a vendor sells the pattern")
    T.eq(src.item, PATTERN, "Pattern: Storm Gauntlets")
    T.eq(src.npcs[1], MAGNUS, "Magnus Frostwake")
    T.eq(src.anyone, nil, "the pattern asks Elemental")
    T.eq(CP.Specializations.npcs[MAGNUS][1], "Magnus Frostwake", "the seller is placed")
end)

T.test("each side's Elemental quest names its giver and turn-ins", function()
    local quests = CP.Specializations.specs[ELEMENTAL].quests
    T.eq(#quests, 2, "Alliance and Horde")
    for _, q in ipairs(quests) do
        local last = q.chain[#q.chain]
        T.eq(#last.items, 4, q.side .. " turn-ins")
        T.eq(CP.Specializations.npcs[last.npcs[1]] ~= nil, true, q.side .. " giver placed")
    end
end)

T.test("a master school asks Weaponsmith and has no known quest", function()
    local sword = CP.Specializations.specs[SWORDSMITH]
    T.eq(sword.parent, WEAPONSMITH, "parent")
    T.eq(sword.quests, nil, "how Forever teaches it is unknown")
end)
