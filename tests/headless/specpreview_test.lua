-- The specialization preview window (owner, 2026-12-02): one tab per specialization of a group,
-- every item each one lets the player craft as item buttons by source, the game's item tooltip with
-- ProfLost's lines, and a footer with the quest and the choice. Learned reads only; another held
-- specialization of the group cannot be chosen. The row that opens it: specchoice_test.lua.

local CP = ProfLost
local LW, BS = 165, 164
local DUROTAR = 1411
local DRAGONSCALE, ELEMENTAL, TRIBAL, WEAPON = 10656, 10658, 10660, 9787
local Specs, Preview = CP.Specs, CP.SpecPreview

-- The spellbook's specializations, which a test changes as the game would.
local held

-- Daylight UI's question boxes asked, in order.
local asked

-- A Horde character with `line` at `rank` holding `spells`; Daylight UI at API `minor`. `visual`
-- lays frames out (tests/world/visual.lua), for the footer's rects.
local function scene(line, rank, spells, minor, visual)
    held = {}
    for _, s in ipairs(spells or {}) do held[s] = true end
    asked = {}
    if visual then Visual.begin() end
    MapWorld.begin({ zone = DUROTAR, level = 60, side = "Horde" })
    DaylightWorld.begin({ plugin = true, minor = minor })
    World.set(DaylightUI.Widgets, "Ask", function(spec) asked[#asked + 1] = spec end)
    CraftWorld.begin({ professions = { [line] = { rank = rank, max = 300 } } })
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.charDB, "guideMode", "one")
    World.patch("C_SpellBook.IsSpellKnown", function(id) return held[id] == true end)
    World.patch("IsPlayerSpell", function(id) return held[id] == true end)
    Specs.Forget()
    World.onEnd(function()
        Preview.Close()
        Specs.Forget()
        CraftWorld.Close()
    end)
    T.fire("PLAYER_ENTERING_WORLD", false, false)
    T.fire("SPELLS_CHANGED")
end

-- The window's shown tabs' labels, in order.
local function tabs()
    local out = {}
    for _, t in ipairs(Preview.ui.frame.tabs) do
        if t:IsShown() then out[#out + 1] = t.label:GetText() end
    end
    return out
end

-- The shown item buttons' items, in order.
local function shownItems()
    local out = {}
    for _, b in ipairs(Preview.ui.frame.items) do
        if b:IsShown() then out[#out + 1] = b.it.item end
    end
    return out
end

local function shownHeads()
    local out = {}
    for _, h in ipairs(Preview.ui.frame.heads) do
        if h:IsShown() then out[#out + 1] = h:GetText() end
    end
    return out
end

-- Counted from the data file on its own: spec `spell`'s recipes that make an item, split by whether
-- a trainer teaches them.
local function counts(spell)
    local trainer, other = 0, 0
    for _, r in pairs(CP.Specializations.specs[spell].recipes) do
        if r.makes then
            local taught = false
            for _, s in ipairs(r.sources or {}) do
                if s.kind == "trainer" then taught = true end
            end
            if taught then trainer = trainer + 1 else other = other + 1 end
        end
    end
    return trainer, other
end

local function click(b) b:GetScript("OnClick")(b) end

-- Tabs and sections --------------------------------------------------------------------

T.test("the window opens with a tab per specialization and the data's items by source", function()
    scene(LW, 225)
    T.eq(Specs.OpenPreview(LW, "main"), true)
    local f = Preview.ui.frame
    T.eq(f:IsShown(), true)
    T.eq(f.title:GetText(), "Leatherworking specializations")
    T.eq(tabs(), { "Dragonscale", "Elemental", "Tribal" })
    local trainer, other = counts(DRAGONSCALE)
    T.ok(trainer > 0 and other > 0, "Dragonscale has both kinds")
    T.eq(shownHeads(), { "From the Dragonscale trainer", "Patterns" })
    T.eq(#shownItems(), trainer + other, "every recipe's item, not only the guide's")
    T.eq(Preview.ui.sections[1].items[1].r.learn <= Preview.ui.sections[1].items[#Preview.ui.sections[1].items].r.learn,
        true, "by skill")
    click(f.tabs[3])
    trainer, other = counts(TRIBAL)
    T.eq(#shownItems(), trainer + other, "Tribal's tab shows Tribal's items")
    T.eq(UISpecialFrames[#UISpecialFrames], Preview.NAME, "Escape closes it")
end)

T.test("Weaponsmith's tab adds the master schools with their items", function()
    scene(BS, 200)
    Specs.OpenPreview(BS, "main")
    T.eq(tabs(), { "Armorsmith", "Weaponsmith" })
    click(Preview.ui.frame.tabs[2])
    local heads = shownHeads()
    T.eq({ heads[1], heads[2], heads[3] }, { "From the Weaponsmith trainer", "Patterns", "Master schools" })
    T.eq({ heads[4], heads[5], heads[6] }, { "Master Axesmith", "Master Hammersmith", "Master Swordsmith" })
    local want = 0
    for _, spell in ipairs({ WEAPON, 17041, 17040, 17039 }) do
        local a, b = counts(spell)
        want = want + a + b
    end
    T.eq(#shownItems(), want)
    click(Preview.ui.frame.tabs[1])
    T.eq(shownHeads()[3], nil, "Armorsmith has no master schools")
end)

T.test("with Weaponsmith held the schools' own window has a tab per school", function()
    scene(BS, 250, { WEAPON })
    Specs.OpenPreview(BS, "master")
    T.eq(Preview.ui.frame.title:GetText(), "Weaponsmith master schools")
    T.eq(tabs(), { "Axesmith", "Hammersmith", "Swordsmith" })
end)

T.test("with API 1.18 the tabs and the footer rule are Daylight UI's API.Tab and API.Rule", function()
    scene(LW, 225, nil, 21)
    Specs.OpenPreview(LW, "main")
    local st = DaylightWorld.state
    T.eq(#st.tabs, 3, "API.Tab made each tab")
    T.eq(Preview.ui.frame.tabs[1], st.tabs[1])
    T.eq(st.tabs[1].picked, true, "the first tab picked")
    T.eq(st.rules[Preview.ui.frame.rule], true, "the rule is Daylight UI's")
end)

-- Item buttons and the tooltip ----------------------------------------------------------

T.test("an item the game has not loaded shows a question mark and fills in when it loads", function()
    scene(LW, 225)
    local first = Specs.Sections(LW, Specs.Info(DRAGONSCALE))[1].items[1].item
    local loaded = false
    World.patch("C_Item.GetItemIconByID", function(id)
        if id == first and not loaded then return nil end
        return 134000 + id
    end)
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    T.eq(b.it.item, first)
    T.eq(b.icon.file, Preview.QUESTION)
    T.eq(b.waiting, true)
    loaded = true
    T.fire("GET_ITEM_INFO_RECEIVED", first, true)
    T.eq(b.icon.file, 134000 + first, "its icon once loaded")
    T.eq(b.waiting, nil)
end)

T.test("an item button's edge takes its quality's colour", function()
    scene(LW, 225)
    World.patch("C_Item.GetItemQualityColor", function(q) return q / 10, 0.5, 0.25, "x" end)
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    local q = b.it.r.quality
    T.ok(q, "the data gives its quality")
    T.eq(b.edgeColor, { q / 10, 0.5, 0.25 })
end)

T.test("the tooltip: the game's item, then the recipe, materials have / need and cost, how to learn it, the route", function()
    scene(LW, 225)
    local e = Specs.Info(DRAGONSCALE)
    local it = Specs.Sections(LW, e)[1].items[1]
    World.set(CP.Pricing, "Get", function() return 150 end)
    local first = it.r.reagents[1]
    World.set(CP.Purchases, "Have", function(id) return id == first[1] and 2 or 0 end)
    local lines = Preview.TipLines(LW, it)
    T.eq(lines[1][1], ("Dragonscale Leatherworking recipe · learn at %d"):format(it.r.learn))
    T.eq(lines[2][2], ("2 / %d"):format(first[2]), "the first material, have / need")
    local total = 0
    for _, pair in ipairs(it.r.reagents) do total = total + 150 * pair[2] end
    local cost = lines[#it.r.reagents + 2]
    T.eq({ cost[1], cost[2] }, { "Materials cost", CP.Pricing.FormatColored(total) }, "from the player's price source")
    local learn = lines[#it.r.reagents + 3][1]
    T.ok(learn:find("^Recipe: ") and learn:find(" at ", 1, true), "a trainer's fee and name: " .. learn)
    T.eq(lines[#lines][1], "Not on your route", "a specialization recipe without it")

    -- A planned step of the recipe.
    World.set(CP.GuideTab, "RowsOf", function()
        return { { spell = it.recipe, recipe = it.r, from = 230, to = 241 } }
    end)
    World.set(CP.Window, "LiveFor", function() return { guide = CP.Guides[LW] } end)
    lines = Preview.TipLines(LW, it)
    T.eq(lines[#lines][1], "Skill-up on your route: 230-241")

    -- The game's tooltip first.
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    local link
    World.set(GameTooltip, "SetHyperlink", function(_, l) link = l end)
    b:GetScript("OnEnter")(b)
    T.eq(link, "item:" .. b.it.item)
end)

T.test("a pattern's tooltip line says how it is found, and a price with its seller", function()
    scene(LW, 225)
    local drop = { r = { name = "X", learn = 250, reagents = {},
                         sources = { { kind = "drop", item = 1, skill = 250, how = "Drops from Grizzle (100%)" } } } }
    T.eq(Preview.RecipeCost(drop.r), "Recipe: Drops from Grizzle (100%)")
    local rep = { name = "Y", learn = 300, reagents = {},
                  sources = { { kind = "reputation", npcs = { 12944 }, fee = 70000, item = 2, skill = 300, faction = 59,
                                standing = 7 } } }
    local text = Preview.RecipeCost(rep)
    T.ok(text:find("Lokhtos Darkbargainer", 1, true) and text:find("Thorium Brotherhood", 1, true)
        and text:find("Revered", 1, true), text)
end)

-- The footer -----------------------------------------------------------------------------

-- `text` without colour codes.
local function plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

T.test("the footer: the quest, then No specialization and Choose; No specialization closes and changes nothing", function()
    scene(LW, 225)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    click(f.tabs[2])
    T.eq(f.quest:GetText(), "Elemental Leatherworking quest · level 40")
    local target = Preview.Giver(Specs.Quest(Specs.Info(ELEMENTAL)))
    T.eq(target.name, "Brumn Winterhoof")
    T.ok(f.giver:GetText():find("^Brumn Winterhoof · %a"), f.giver:GetText())
    T.ok(not f.giver:GetText():find("(", 1, true), "no coordinates in the line: " .. f.giver:GetText())
    T.eq(f.pin:IsShown(), true, "the waypoint pin")
    local names = {}
    for _, pair in ipairs(Specs.TurnIns(Specs.Info(ELEMENTAL))) do
        names[#names + 1] = ("0/%d %s"):format(pair[2], CP.ItemName(pair[1]))
    end
    T.eq(plain(f.turnin:GetText()), "Turn in: " .. table.concat(names, ", "))
    T.ok(f.turnin:GetText():find(CP.Style.Hex(CP.Style.Ramp(0, 2)) .. "0/2|r", 1, true), "have / need in its colour")
    T.eq(f.none.label:GetText(), "No specialization")
    T.eq(f.choose.label:GetText(), "Choose Elemental", "the short name")
    click(f.none)
    T.eq(f:IsShown(), false, "closed")
    T.eq(#asked, 0)
    T.eq(Specs.Picked(LW, "main"), nil)
end)

T.test("Choose asks first; then the footer offers Clear pick, which asks too", function()
    scene(LW, 225)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    click(f.tabs[3])
    click(f.choose)
    T.eq(asked[1].title, "Go with Tribal Leatherworking?")
    asked[1].onYes()
    T.eq(Specs.Picked(LW, "main").spell, TRIBAL)
    T.eq(f.none.label:GetText(), "Clear pick", "the window redraws with the pick")
    T.eq(f.choose.label:GetText(), "Chosen")
    T.eq(CP.Style.IsOn(f.choose), false)
    click(f.choose)
    T.eq(#asked, 1, "Chosen asks nothing")
    click(f.tabs[1])
    T.eq(f.choose.label:GetText(), "Choose Dragonscale", "another may replace the pick")
    click(f.none)
    T.eq(asked[2].title, "Clear Tribal Leatherworking?")
    T.eq(asked[2].yes, "Clear pick")
    asked[2].onYes()
    T.eq(Specs.Picked(LW, "main"), nil)
    T.eq(f.none.label:GetText(), "No specialization")
end)

T.test("opened on a pick, the window starts on its tab", function()
    scene(LW, 225)
    Specs.Choose(LW, Specs.Info(TRIBAL))
    Specs.OpenPreview(LW, "main")
    T.eq(Preview.ui.tab, 3)
end)

T.test("learned, the window reads only; another tab cannot be chosen", function()
    scene(LW, 250, { ELEMENTAL })
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    T.eq(Preview.ui.tab, 2, "it opens on the learned one")
    T.eq(f.status:GetText(), "Elemental Leatherworking learned")
    T.eq(f.status:IsShown(), true)
    T.eq(f.none:IsShown(), false)
    T.eq(f.choose:IsShown(), false)
    click(f.tabs[1])
    T.eq(f.status:GetText(), "Elemental Leatherworking learned. Unlearn it at its trainer to choose another.")
    T.eq(f.none:IsShown(), false)
    T.eq(CP.Style.IsOn(f.choose), false, "Choose stays off")
    click(f.choose)
    T.eq(#asked, 0, "and asks nothing")
end)

T.test("the footer's buttons sit on their own row under its text, right-aligned and apart", function()
    scene(LW, 225, nil, nil, true)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    local function check(label)
        local lowest = math.huge
        for _, fs in ipairs({ f.quest, f.giver, f.turnin, f.status }) do
            if fs:IsShown() then lowest = math.min(lowest, fs:GetBottom()) end
        end
        for _, b in ipairs({ f.none, f.choose }) do
            if b:IsShown() then
                T.ok(b:GetTop() <= lowest, ("%s: %s's top %s is under the text's bottom %s"):format(label,
                    b.label:GetText(), b:GetTop(), lowest))
            end
        end
        T.ok(f.none:GetRight() < f.choose:GetLeft(), label .. ": the buttons stand apart")
        T.ok(math.abs(f.choose:GetRight() - (f:GetRight() - Preview.PAD)) < 0.5, label .. ": right-aligned")
        T.ok(f.rule:GetBottom() >= f.quest:GetTop(), label .. ": the rule is over the footer")
        T.ok(f.scroll:GetBottom() > f.rule:GetBottom(), label .. ": the items stay above the rule")
        local pinL, giverR = f.pin:GetLeft(), f.giver:GetRight()
        T.ok(pinL >= giverR and pinL - giverR <= Preview.FOOT.pin + 0.5, label .. ": the pin follows the giver")
    end
    for i = 1, 3 do
        click(f.tabs[i])
        check(Preview.ui.list[i].name)
    end
    click(f.tabs[2])
    T.ok(f.turnin:GetNumLines() >= 2, "Elemental's turn-ins wrap")
    -- The footer grows with its text: a longer turn-in list makes a taller footer.
    click(f.tabs[2])
    local tall = f.footH
    World.set(CP.ItemNames, 7077, nil)
    World.patch("C_Item.GetItemNameByID", function(id) return id == 7077 and string.rep("Long Name ", 12) or nil end)
    Preview.Refresh()
    T.ok(f.footH > tall, ("the footer grew: %s > %s"):format(f.footH, tall))
    check("long names")
end)

T.test("learned, the footer drops its button row and ends under its note", function()
    scene(LW, 250, { ELEMENTAL }, nil, true)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    T.eq(f.status:IsShown(), true)
    T.ok(f.status:GetBottom() >= f:GetBottom() + Preview.FOOT.bottom - 0.5, "the note ends the footer")
end)

T.test("the giver pin's tooltip says where and how far, and its click sets the waypoint", function()
    scene(LW, 225)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    click(f.tabs[2])
    local lines = {}
    World.set(GameTooltip, "SetText", function(_, text) lines[#lines + 1] = text end)
    World.set(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
    f.pin:GetScript("OnEnter")(f.pin)
    T.eq(lines[1], "Brumn Winterhoof")
    T.eq(lines[2], CP.Waypoint.Describe(f.pin.target), "the spot and the trip")
    T.eq(lines[3], CP.GuideTab.NAV_CLICK)
    local placed
    World.set(CP.Waypoint, "Place", function(target) placed = target end)
    click(f.pin)
    T.eq(placed, f.pin.target)
end)

-- Item data -------------------------------------------------------------------------------

T.test("an icon shows without the item cache: the client's item table, then GetItemInfoInstant", function()
    scene(LW, 225)
    World.patch("C_Item.GetItemInfo", function() return nil end)
    World.patch("C_Item.GetItemIconByID", function(id) return 135000 + id end)
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    T.eq(b.icon.file, 135000 + b.it.item)
    -- The question mark it gives an item it lacks counts as none; GetItemInfoInstant then answers.
    World.patch("C_Item.GetItemIconByID", function() return 134400 end)
    World.patch("C_Item.GetItemInfoInstant", function(id) return id, "Armor", "Leather", "INVTYPE_CHEST", 136000 + id, 4, 2 end)
    Preview.Refresh()
    T.eq(b.icon.file, 136000 + b.it.item)
end)

-- Forever never answers for an item without an ItemSparse row (CraftWorld.ForeverItems), so such an
-- item would show a question mark and a tooltip stuck on "Retrieving item information".
for _, line in ipairs({ BS, LW, 202 }) do
    T.test(("on Forever every item %d's preview shows has its icon and loads"):format(line), function()
        scene(line, 300)
        CraftWorld.ForeverItems()
        T.eq(Specs.OpenPreview(line, "main"), true)
        local f, bad = Preview.ui.frame, {}
        for i, t in ipairs(f.tabs) do
            if t:IsShown() then
                click(t)
                for _, b in ipairs(f.items) do
                    if b:IsShown() and (b.icon.file == Preview.QUESTION or b.waiting
                            or not C_Item.GetItemInfo(b.it.item)) then
                        bad[#bad + 1] = ("%s: %s (%d)"):format(t.label:GetText(), b.it.r.name or "?", b.it.item)
                    end
                end
            end
        end
        T.eq(table.concat(bad, "; "), "")
    end)
end

T.test("on Forever the globals GetItemInfo and GetItemInfoInstant are nil, and an icon still shows", function()
    scene(LW, 225)
    CraftWorld.ForeverItems()
    T.eq(GetItemInfo, nil)
    T.eq(GetItemInfoInstant, nil)
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    T.eq(b.icon.file, 135000 + b.it.item)
    T.eq(b.waiting, nil)
end)

T.test("opening a tab asks the client for every item it shows or names", function()
    scene(LW, 225)
    local asks = {}
    World.patch("C_Item.GetItemInfo", function() return nil end)
    World.patch("C_Item.RequestLoadItemDataByID", function(id) asks[id] = true end)
    Specs.OpenPreview(LW, "main")
    click(Preview.ui.frame.tabs[2])
    for _, b in ipairs(Preview.ui.frame.items) do
        if b:IsShown() then
            for _, id in ipairs(Preview.TipItems(b.it)) do T.ok(asks[id], "asked for " .. id) end
        end
    end
    for _, pair in ipairs(Specs.TurnIns(Specs.Info(ELEMENTAL))) do T.ok(asks[pair[1]], "asked for turn-in " .. pair[1]) end
end)

T.test("the hovered button's tooltip draws again when its item or a material loads", function()
    scene(LW, 225)
    Specs.OpenPreview(LW, "main")
    local b = Preview.ui.frame.items[1]
    local draws = 0
    World.set(GameTooltip, "SetHyperlink", function() draws = draws + 1 end)
    b:GetScript("OnEnter")(b)
    T.eq(draws, 1)
    T.fire("GET_ITEM_INFO_RECEIVED", b.it.item, true)
    T.eq(draws, 2, "its item loaded")
    T.fire("GET_ITEM_INFO_RECEIVED", b.it.r.reagents[1][1], true)
    T.eq(draws, 3, "a material loaded")
    T.fire("GET_ITEM_INFO_RECEIVED", 1, true)
    T.eq(draws, 3, "another item changes nothing")
    b:GetScript("OnLeave")(b)
    T.fire("GET_ITEM_INFO_RECEIVED", b.it.item, true)
    T.eq(draws, 3, "no tooltip once the mouse left")
end)

T.test("a turn-in's name that loads late fills the footer in", function()
    scene(LW, 225)
    local first = Specs.TurnIns(Specs.Info(ELEMENTAL))[1][1]
    local loaded = false
    World.set(CP.ItemNames, first, nil)
    World.patch("C_Item.GetItemNameByID", function(id) return (id ~= first or loaded) and ("Item " .. id) or nil end)
    Specs.OpenPreview(LW, "main")
    local f = Preview.ui.frame
    click(f.tabs[2])
    T.ok(plain(f.turnin:GetText()):find("0/2 …", 1, true), f.turnin:GetText())
    loaded = true
    T.fire("GET_ITEM_INFO_RECEIVED", first, true)
    T.ok(plain(f.turnin:GetText()):find("0/2 Item " .. first, 1, true), f.turnin:GetText())
end)
