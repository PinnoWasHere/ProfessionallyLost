-- The developer tooltip probe: silent until switched on, one chat line per object tooltip.

local CP = ProfLost
local P = CP.TooltipProbe

local function capture(fn)
    local said, was = {}, CP.Print
    CP.Print = function(_, msg) said[#said + 1] = msg end
    local ok, err = pcall(fn)
    CP.Print = was
    if not ok then error(err, 0) end
    return said
end

T.test("probe: off by default, on registers an Object post call, a fake call prints one line", function()
    T.eq(P.IsOn(), false)
    local fake = { lines = { { leftText = "Copper Vein" } }, type = 4, id = 1731, guid = "GameObject-0-1-2-3-1731-0" }
    T.eq(#capture(function() P.OnObject(GameTooltip, fake) end), 0, "off prints nothing")

    local registered = {}
    World.set(TooltipDataProcessor, "AddTooltipPostCall", function(t, fn)
        registered[t] = registered[t] or {}
        registered[t][#registered[t] + 1] = fn
    end)
    local said = capture(function() P.Set(true) end)
    T.ok(P.IsOn())
    T.ok(#said >= 1)
    local calls = registered[Enum.TooltipDataType.Object]
    T.ok(calls and #calls == 1, "one Object post call registered")

    said = capture(function() calls[1](GameTooltip, fake) end)
    T.eq(#said, 1)
    T.ok(said[1]:find("Copper Vein", 1, true), said[1])
    T.ok(said[1]:find("type 4", 1, true), said[1])
    T.ok(said[1]:find("id 1731", 1, true), said[1])
    T.ok(said[1]:find("GameObject-0-1-2-3-1731-0", 1, true), said[1])
    T.ok(said[1]:find("guid,id,lines,type", 1, true), "top-level keys listed: " .. said[1])

    capture(function() P.Set(true) end)
    T.eq(#registered[Enum.TooltipDataType.Object], 1, "switching on twice registers once")

    said = capture(function() P.Set(false) end)
    T.eq(P.IsOn(), false)
    T.eq(#said, 1)
    T.eq(#capture(function() calls[1](GameTooltip, fake) end), 0, "off prints nothing again")
end)

T.test("probe: a shown tooltip with no unit and no item prints its first line", function()
    local tip = { GetUnit = function() end, GetItem = function() end,
        GetName = function() return "ProbeTip" end }
    World.set(_G, "ProbeTipTextLeft1", { GetText = function() return "School of Fish" end })
    capture(function() P.Set(true) end)
    local said = capture(function() P.OnShow(tip) end)
    T.eq(#said, 1)
    T.ok(said[1]:find("School of Fish", 1, true), said[1])
    tip.GetUnit = function() return "Boar", "mouseover" end
    T.eq(#capture(function() P.OnShow(tip) end), 0, "a unit tooltip is left to the unit path")
    capture(function() P.Set(false) end)
    T.eq(#capture(function() P.OnShow({ GetUnit = function() end, GetItem = function() end }) end), 0)
end)
