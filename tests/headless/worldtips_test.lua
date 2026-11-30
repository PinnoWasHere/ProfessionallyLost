-- World node tooltips: a fishing pool, ore vein or herb gets ProfLost's lines under the game's.

local CP = ProfLost
local G = CP.Gather
local WT = CP.WorldTips

local ALTERAC = 1416   -- fishing base 130
local SAGEFISH, MITHRIL_ORE, MITHRIL_BAR, KINGSBLOOD, PEACEBLOOM = 21153, 3858, 3860, 3356, 2447
local NAMES = {
    [SAGEFISH] = "Raw Greater Sagefish", [MITHRIL_ORE] = "Mithril Ore", [MITHRIL_BAR] = "Mithril Bar",
    [KINGSBLOOD] = "Kingsblood", [PEACEBLOOM] = "Peacebloom",
}

-- A tooltip that records each added line as "left|right" and its colours.
local function fakeTip()
    local tip = { added = {}, colours = {}, shown = 0 }
    function tip:AddLine(l, r, g, b)
        self.added[#self.added + 1] = l
        self.colours[#self.colours + 1] = { { r, g, b } }
    end
    function tip:AddDoubleLine(l, rt, lr, lg, lb, rr, rg, rb)
        self.added[#self.added + 1] = l .. "|" .. rt
        self.colours[#self.colours + 1] = { { lr, lg, lb }, { rr, rg, rb } }
    end
    function tip:Show() self.shown = self.shown + 1 end
    return tip
end

local function data(...)
    local lines = {}
    for i, t in ipairs({ ... }) do lines[i] = { leftText = t } end
    return { type = 4, lines = lines }
end

-- The player, their guides and the prices. `o.skills` is Gather.Skills' map.
local function world(o)
    World.set(G, "Skills", function() return o.skills or {} end)
    World.set(G, "MaxRank", function() return 300 end)
    World.set(G, "PlayerZone", function() return o.zone or ALTERAC end)
    World.set(CP.db, "routeMode", o.farm and "farm" or nil)
    World.set(CP.db, "itemTooltip", true)
    World.set(CP.Pricing, "SaleValue", function(item) return nil, (o.prices or {})[item] end)
    World.set(CP.ItemTooltip, "Needs", function(item) return (o.needs or {})[item] or {} end)
    World.set(CP.Purchases, "Have", function(item) return (o.have or {})[item] or 0 end)
    World.patch("C_Item.GetItemNameByID", function(id) return NAMES[id] end)
end

-- The lines ProfLost adds for a hovered node, after the spacer and the header.
local function render(...)
    local tip = fakeTip()
    World.set(_G, "GameTooltip", tip)
    WT.OnObject(tip, data(...))
    return tip
end

local function body(tip)
    local out = {}
    for i = 3, #tip.added do out[#out + 1] = tip.added[i] end
    return out
end

local function show(tip) return table.concat(body(tip), "\n") end

local function same(c, want)
    return math.abs(c[1] - want[1]) < 1e-6 and math.abs(c[2] - want[2]) < 1e-6 and math.abs(c[3] - want[3]) < 1e-6
end

T.test("world tips: the probe is gone and the module is there", function()
    T.ok(WT ~= nil, "CP.WorldTips")
    T.ok(CP.TooltipProbe == nil, "the developer probe was removed")
end)

T.test("world tips: a pool at skill shows its catch, price, guide need, bites and casts", function()
    world({ skills = { [G.FISHING] = 150, [G.COOKING] = 100 }, prices = { [SAGEFISH] = 110 },
        needs = { [SAGEFISH] = { { name = "Cooking", need = 68 } } } })
    local tip = render("Greater Sagefish School", "Fishing")
    T.ok(tip.added[1] == " " and tip.added[2]:find(CP.Gradient("Professionally Lost"), 1, true), "spacer and header")
    T.eq(body(tip), {
        "Raw Greater Sagefish|85%",
        "Auction|1s 10c each",
        "Cooking needs 68|have 0",
        "Catch chance|25% · 100% at 225",
        "Casts for 68|~320",
    }, show(tip))
    T.eq(tip.shown, 1, "the tooltip is resized once")
end)

T.test("world tips: a pool below skill reads from and 100% at in red", function()
    world({ skills = { [G.FISHING] = 5 }, prices = { [SAGEFISH] = 110 },
        needs = { [SAGEFISH] = { { name = "Cooking", need = 68 } } } })
    local tip = render("Greater Sagefish School", "Fishing")
    T.eq(body(tip), {
        "Raw Greater Sagefish|85%",
        "Auction|1s 10c each",
        "Catch chance|from 126 · 100% at 225",
    }, show(tip))
    local c = CP.Style.color
    T.ok(same(tip.colours[3][1], c.muted), "the catch is muted while no bite lands")
    T.ok(same(tip.colours[5][2], c.bad), "from / 100% at in red")
end)

T.test("world tips: a vein shows skill-up, yield, price and the bars a guide needs, never the game's Requires", function()
    world({ skills = { [G.MINING] = 180 }, prices = { [MITHRIL_ORE] = 3800 },
        needs = { [MITHRIL_BAR] = { { name = "Blacksmithing", need = 40 } } }, have = { [MITHRIL_BAR] = 12 } })
    local tip = render("Mithril Deposit", "Requires Mining (175)")
    T.eq(body(tip), {
        "Skill-up|orange until 200",
        "Mithril Ore|~1.0 each",
        "Auction|38s each",
        "Blacksmithing needs 40 Mithril Bar|have 12 · ~28 veins",
    }, show(tip))
    for _, line in ipairs(tip.added) do
        T.ok(not line:find("Requires", 1, true) and not line:find("(175)", 1, true), "no repeat of the game's line: " .. line)
    end
end)

T.test("world tips: a vein below skill shows the price and the need muted", function()
    world({ skills = { [G.MINING] = 150 }, prices = { [MITHRIL_ORE] = 3800 },
        needs = { [MITHRIL_BAR] = { { name = "Blacksmithing", need = 40 } } }, have = { [MITHRIL_BAR] = 12 } })
    local tip = render("Mithril Deposit", "Requires Mining (175)")
    T.eq(body(tip), {
        "Auction|38s each",
        "Blacksmithing needs 40 Mithril Bar|have 12",
    }, show(tip))
    local c = CP.Style.color
    T.ok(same(tip.colours[4][1], c.muted) and same(tip.colours[4][2], c.muted), "muted on both sides")
end)

T.test("world tips: a herb a guide needs counts the herbs to go", function()
    world({ skills = { [G.HERBALISM] = 130 }, prices = { [KINGSBLOOD] = 950 },
        needs = { [KINGSBLOOD] = { { name = "Alchemy", need = 24 } } }, have = { [KINGSBLOOD] = 5 } })
    local tip = render("Kingsblood", "Requires Herbalism (125)")
    T.eq(body(tip), {
        "Skill-up|orange until 150",
        "Kingsblood|~2.0 each",
        "Auction|9s 50c each",
        "Alchemy needs 24|have 5 · ~10 herbs",
    }, show(tip))
end)

T.test("world tips: a grey herb no guide needs shows only its price", function()
    world({ skills = { [G.HERBALISM] = 150 }, prices = { [PEACEBLOOM] = 14 } })
    local tip = render("Peacebloom", "Herbalism")
    T.eq(body(tip), { "Auction|14c each" }, show(tip))
end)

T.test("world tips: no price and no guide line adds nothing", function()
    world({ skills = { [G.HERBALISM] = 150 } })
    local tip = render("Peacebloom", "Herbalism")
    T.eq(#tip.added, 0, show(tip))
    T.eq(tip.shown, 0)
    T.eq(#render("Not A Node", "Herbalism").added, 0, "an unknown name adds nothing")
end)

T.test("world tips: Farm mode keeps the price and skill-up and drops guide needs", function()
    world({ farm = true, skills = { [G.HERBALISM] = 130 }, prices = { [KINGSBLOOD] = 950 },
        needs = { [KINGSBLOOD] = { { name = "Alchemy", need = 24 } } } })
    local tip = render("Kingsblood", "Requires Herbalism (125)")
    T.eq(body(tip), {
        "Skill-up|orange until 150",
        "Kingsblood|~2.0 each",
        "Auction|9s 50c each",
    }, show(tip))
    world({ farm = true, skills = { [G.FISHING] = 150 }, prices = { [SAGEFISH] = 110 },
        needs = { [SAGEFISH] = { { name = "Cooking", need = 68 } } } })
    T.eq(body(render("Greater Sagefish School", "Fishing")), {
        "Raw Greater Sagefish|85%",
        "Auction|1s 10c each",
        "Catch chance|25% · 100% at 225",
    })
end)

T.test("world tips: only GameTooltip, only with item tooltips on", function()
    world({ skills = { [G.HERBALISM] = 150 }, prices = { [PEACEBLOOM] = 14 } })
    local tip = fakeTip()
    WT.OnObject(tip, data("Peacebloom"))
    T.eq(#tip.added, 0, "another tooltip is left alone")
    T.ok(WT.Add(tip, "Peacebloom"), "WT.Add fills any tooltip it is handed")
    T.eq(tip.added[3], "Auction|14c each")
    World.set(CP.db, "itemTooltip", false)
    T.ok(not WT.Add(fakeTip(), "Peacebloom"), "WT.Add is off with Item tooltips")
    T.eq(#render("Peacebloom").added, 0, "off with Item tooltips")
end)

T.test("world tips: Daylight UI's coins when it is loaded", function()
    world({ skills = { [G.HERBALISM] = 150 }, prices = { [PEACEBLOOM] = 950 } })
    local dui = rawget(_G, "DaylightUI")
    local fake = setmetatable({ Widgets = { Money = function(c) return "<coins " .. c .. ">" end } },
        { __index = type(dui) == "table" and dui or nil })
    World.set(_G, "DaylightUI", fake)
    T.eq(body(render("Peacebloom")), { "Auction|<coins 950> each" })
end)

T.test("world tips: the post call is registered for object tooltips", function()
    local registered = {}
    World.set(TooltipDataProcessor, "AddTooltipPostCall", function(t, fn) registered[t] = fn end)
    WT.Register(true)
    T.ok(registered[Enum.TooltipDataType.Object] == WT.OnObject, "Object post call")
end)

T.test("world tips: a profession the character does not know adds no lines", function()
    local prices = { [SAGEFISH] = 110, [MITHRIL_ORE] = 3800, [PEACEBLOOM] = 14 }
    world({ skills = { [G.SKINNING] = 100, [G.FISHING] = 150 }, prices = prices })
    T.eq(#render("Mithril Deposit", "Requires Mining (175)").added, 0, "no vein lines without Mining")
    T.eq(#render("Peacebloom", "Herbalism").added, 0, "no herb lines without Herbalism")
    T.ok(#render("Greater Sagefish School", "Fishing").added > 0, "a pool still shows for Fishing")
    world({ skills = { [G.MINING] = 180 }, prices = prices })
    T.eq(body(render("Mithril Deposit", "Requires Mining (175)")), { "Skill-up|orange until 200",
        "Mithril Ore|~1.0 each", "Auction|38s each" }, "Mining keeps its vein lines")
end)
