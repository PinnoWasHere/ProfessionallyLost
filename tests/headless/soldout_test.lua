-- A limited-stock pattern's card says what to do if the vendor is sold out: its "or" rows, the
-- patterns the plan would use instead, and an end that can't sell out (a recipe no vendor caps, or
-- the auction house for a pattern that can be traded). It ends with when the vendor restocks.

local CP = ProfLost
local P, G = CP.Plan, CP.Guide
local LW = 165
local WICKED, CHIMERIC, RUNIC, FROSTSABER = 19049, 19053, 19082, 19066
local HERBALIST = 9146

local function step(spell, from, to)
    return { spell = spell, from = from, to = to, crafts = to - from, cost = 0 }
end

-- A Horde Leatherworker at `skill` in Level-as-you-go, every trainer recipe up to it known.
local function lwLive(plan, skill)
    World.patch("UnitFactionGroup", function(unit)
        if unit == "player" then return "Horde", "Horde" end
        return World.PASS
    end)
    World.set(CP.db, "collect", true)
    CraftWorld.begin({ professions = { [LW] = skill } })
    local guide = CP.Guides[LW]
    local learned, recipes = {}, {}
    for id, r in pairs(guide.recipes) do
        if (r.src == "trainer" or r.src == "auto") and r.learn <= skill then
            learned[id] = true
            recipes[#recipes + 1] = { id = id, learned = true, craftable = 0 }
        end
    end
    return { guide = guide, learned = learned, recipes = recipes, plan = plan, sides = {}, alias = {}, dead = {},
             prof = { id = LW, skill = skill, max = 300 } }
end

-- The card of plan step `i`.
local function card(live, i)
    local st = live.plan[i]
    return P.AlternativesText(live, { spell = st.spell, recipe = live.guide.recipes[st.spell], from = st.from,
                                      to = st.to, planIndex = i })
end

-- The guide recipes a card names, "Name (" or "Name,"/"Name." in its text.
local function named(guide, text)
    local out = {}
    for id, r in pairs(guide.recipes) do
        local at = text:find(r.name, 1, true)
        local after = at and text:sub(at + #r.name, at + #r.name)
        if after == " " or after == "," or after == "." then out[#out + 1] = id end
    end
    return out
end

-- True when a card names something that can't sell out: an "or" row, the auction house, or a recipe
-- no vendor caps that gives points where the step starts.
local function ends(live, i, text)
    if text:find('"or" row', 1, true) or text:find("auction house", 1, true) then return true end
    local from = live.plan[i].from
    for _, id in ipairs(named(live.guide, text)) do
        local r = live.guide.recipes[id]
        if not r.limited and r.learn <= from and G.Chance(r, from) > 0 then return true end
    end
    return false
end

-- Owner report, 2026-11-29: Leatherworking in Level-as-you-go, Frostsaber Boots seen sold out. Wicked
-- Leather Gauntlets (235-263), Chimeric Gloves (263-270) and Runic Leather Headband (270-295) are all
-- limited, and their cards pointed only at each other.
T.test("the owner's three Leatherworking cards end in something that can't sell out", function()
    World.set(CP.VendorWatch, "IsSoldOut", function(item) return item == CP.Guides[LW].recipes[FROSTSABER].pattern end)
    local live = lwLive({ step(WICKED, 235, 263), step(CHIMERIC, 263, 270), step(RUNIC, 270, 295) }, 235)
    P.AddFallbacks(live)
    local texts = { card(live, 1), card(live, 2), card(live, 3) }
    for i, text in ipairs(texts) do
        T.ok(text ~= nil, "a card for step " .. i)
        T.ok(ends(live, i, text or ""), "card " .. i .. " ends in something that can't sell out: " .. tostring(text))
        T.ok(not (text or ""):find("auction house", 1, true), "the pattern binds on pickup: " .. tostring(text))
    end
    T.ok(texts[1]:find("Restocks every ~2-2.5 h.", 1, true), texts[1])
    T.ok(texts[2]:find("Restocks every ~2 h.", 1, true), texts[2])
    T.ok(texts[3]:find("Restocks every ~1 h.", 1, true), texts[3])
end)

-- Runic Leather Headband's last resort was Supple Scorpid Bracers, whose Heavy Scorpid Scale only
-- Skinning gets. A Leatherworker without Skinning can't make it, so the card offers a recipe whose
-- materials they can get (Blue Suede Shoulders: Rugged Leather they make, Rune Thread and Blue Dye sold).
T.test("a sold-out card's last resort needs only materials the player can get", function()
    -- Client classes (Item table): Trade Goods > Leather, Trade Goods > Cloth.
    GatherWorld.AnswerClasses({ [15408] = { 7, 6 }, [8170] = { 7, 6 }, [14341] = { 7, 5 } })
    local SUPPLE = 1254991
    local live = lwLive({ step(WICKED, 235, 265), step(RUNIC, 265, 295) }, 265)
    T.eq(live.guide.recipes[SUPPLE].name, "Supple Scorpid Bracers")
    T.ok(not CP.Sourcing.CanGet(live.guide, 15408, CP.Sourcing.PlayerSkills()), "Heavy Scorpid Scale needs Skinning")
    local out = P.SoldOut(live, { spell = RUNIC, recipe = live.guide.recipes[RUNIC], from = 265, to = 295, planIndex = 2 })
    T.ok(out.last ~= nil, "the card still ends in something that can't sell out")
    for _, alt in ipairs(out.names) do
        for _, pair in ipairs(alt.recipe.reagents) do
            T.ok(CP.Sourcing.CanGet(live.guide, pair[1], CP.Sourcing.PlayerSkills()),
                ("%s needs %d, which the player can't get"):format(alt.recipe.name, pair[1]))
        end
    end
    local text = card(live, 2)
    T.ok(not text:find("Supple Scorpid Bracers", 1, true), text)
    T.ok(text:find("Blue Suede Shoulders (pattern)", 1, true), text)
end)

-- Simulator gate, 1.10.0: an Engineer without Mining in Level-as-you-go reaches Thorium Tube (290-300).
-- No recipe that gives points there uses only materials they can get, so the plan levels on Thorium
-- Bars anyway. The card's last resort does the same and names Thorium Shells, not only Masterwork
-- Target Dummy, which sells out too.
T.test("a sold-out card falls back to a learnable recipe when none uses only materials the player can get", function()
    local ENG, TUBE, DUMMY, THORIUM_BAR = 202, 19795, 19814, 12359
    -- Client class (Item table): Trade Goods > Metal & Stone.
    GatherWorld.AnswerClasses({ [THORIUM_BAR] = { 7, 7 } })
    World.patch("UnitFactionGroup", function(unit)
        if unit == "player" then return "Horde", "Horde" end
        return World.PASS
    end)
    World.set(CP.db, "collect", true)
    CraftWorld.begin({ professions = { [ENG] = 290 } })
    local guide = CP.Guides[ENG]
    local learned = {}
    for id, r in pairs(guide.recipes) do
        if (r.src == "trainer" or r.src == "auto") and r.learn <= 290 then learned[id] = true end
    end
    local live = { guide = guide, learned = learned, recipes = {}, plan = { step(DUMMY, 285, 290), step(TUBE, 290, 300) },
                   sides = {}, alias = {}, dead = {}, prof = { id = ENG, skill = 290, max = 300 } }
    T.ok(not CP.Sourcing.CanGet(guide, THORIUM_BAR, CP.Sourcing.PlayerSkills()), "Thorium Bar needs Mining")
    local out = P.SoldOut(live, { spell = TUBE, recipe = guide.recipes[TUBE], from = 290, to = 300, planIndex = 2 })
    T.ok(out.last ~= nil, "the card ends in something that can't sell out")
    local text = card(live, 2)
    T.ok(text:find("Thorium Shells (pattern)", 1, true), text)
end)

T.test("the client data marks these patterns bound, with their sellers' restock intervals", function()
    local r = CP.Guides[LW].recipes
    T.eq(r[WICKED].bound, true)
    T.eq(r[WICKED].restock, 7200, "Werg Thickblade restocks every 2 h")
    T.eq(r[WICKED].restockMax, 9000, "Leonard Porter every 2.5 h")
    T.eq(r[CHIMERIC].restock, 7200)
    T.eq(r[RUNIC].restock, 3600)
end)

T.test("a tradeable limited pattern's card offers the auction house, with the price the player sees", function()
    local r = CP.Guides[LW].recipes[HERBALIST]
    T.ok(r.limited and r.pattern and not r.bound, "Herbalist's Gloves: a limited pattern that can be traded")
    local live = lwLive({ step(HERBALIST, 116, 125) }, 116)
    World.set(CP.Pricing, "AuctionShown", function(item) if item == r.pattern then return 12000 end end)
    local text = card(live, 1)
    T.ok(text:find("or the auction house (1g 20s).", 1, true), text)
    World.set(CP.Pricing, "AuctionShown", function() return nil end)
    live.alts = nil
    text = card(live, 1)
    T.ok(text:find("the auction house.", 1, true) and not text:find("auction house (", 1, true), text)
end)

T.test("restock wording", function()
    T.eq(P.RestockText({}), "Restocks over time.")
    T.eq(P.RestockText({ restock = 3600 }), "Restocks every ~1 h.")
    T.eq(P.RestockText({ restock = 900 }), "Restocks every ~15 min.")
    T.eq(P.RestockText({ restock = 7200, restockMax = 9000 }), "Restocks every ~2-2.5 h.")
    T.eq(P.RestockText({ restock = 2700, restockMax = 7200 }), "Restocks every ~45 min-2 h.")
    T.eq(P.RestockText({ restock = 604800 }), "Restocks every ~7 days.")
end)

-- The audit as a test: in both modes and on both sides, no limited pattern's card in any guide points
-- only at other patterns that can sell out while a recipe no vendor caps gives points there.
T.test("every guide, both modes: a limited pattern's card never ends in patterns that sell out too", function()
    local checked = 0
    for _, collect in ipairs({ true, false }) do
        for _, side in ipairs({ "Horde", "Alliance" }) do
            World.patch("UnitFactionGroup", function(unit)
                if unit == "player" then return side, side end
                return World.PASS
            end)
            World.set(CP.db, "collect", collect)
            for _, key in ipairs(World.keys(CP.Guides)) do
                local guide = CP.Guides[key]
                CraftWorld.begin({ professions = { [key] = 1 } })
                local live = P.Offline(guide, ("soldout%s%s%s"):format(key, side, tostring(collect)), 1, 300, {})
                for i, st in ipairs(live.plan) do
                    local r = st.spell and guide.recipes[st.spell]
                    if r and r.limited and r.pattern then
                        local text = card(live, i)
                        checked = checked + 1
                        T.ok(text and text:find("Restocks ", 1, true), tostring(text))
                        local out = P.SoldOut(live, { spell = st.spell, recipe = r, from = st.from, to = st.to, planIndex = i })
                        local ended = out.any or out.auction ~= nil
                        for _, alt in ipairs(out.names) do
                            ended = ended or not alt.recipe.limited and alt.recipe.learn <= st.from
                                and G.Chance(alt.recipe, st.from) > 0
                        end
                        T.ok(ended, ("%s %s %s %d-%d %s: %s"):format(guide.name, side, collect and "lay" or "buy",
                            st.from, st.to, r.name, tostring(text)))
                    end
                end
            end
        end
    end
    T.ok(checked > 0, "some guide leads with a limited pattern")
end)
