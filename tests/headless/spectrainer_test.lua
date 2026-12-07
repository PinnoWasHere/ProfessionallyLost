-- A specialist trainer teaches only its specialization's recipes. Player report on 1.11.0: at
-- Leatherworking 210 the step card sent an Alliance player in Feralas to Caryssia Moonhunter, the
-- Tribal trainer, for Nightscape Pants, a regular recipe she does not teach.

local CP = ProfLost
local LW = 165
local NIGHTSCAPE_PANTS, CARYSSIA = 10548, 7870
local FERALAS = 1444

T.test("the trainer card for Nightscape Pants never names Caryssia Moonhunter", function()
    MapWorld.begin({ zone = FERALAS, level = 40, side = "Alliance" })
    local g = CP.Guides[LW]
    local r = g.recipes[NIGHTSCAPE_PANTS]
    T.ok(r and r.src == "trainer", "Nightscape Pants is a trainer recipe")
    for _, e in ipairs(r.npcs) do T.ok(e ~= CARYSSIA, "the guide does not list her") end

    local stop = CP.Guide.TrainStops(g, { { spell = NIGHTSCAPE_PANTS, from = 210, to = 225 } }, {}, 210)[1]
    T.ok(stop and stop.recipes and stop.recipes[1], "a train stop for it")
    local npc = CP.Guide.Nearest(g, stop.recipes[1])
    T.ok(npc ~= nil, "a normal trainer serves the Alliance")
    T.ok(npc.entry ~= CARYSSIA, "the nearest trainer is not Caryssia")
    local from = CP.Guide.FromText(g, stop.recipes[1])
    T.ok(not from:find("Caryssia", 1, true), from)
    local text, status = CP.Guide.StopText({ train = stop })
    T.ok(not tostring(text):find("Caryssia", 1, true), tostring(text))
    T.ok(not tostring(status):find("Caryssia", 1, true), tostring(status))
end)
