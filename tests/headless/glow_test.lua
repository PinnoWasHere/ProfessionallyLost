-- Daylight UI's glow styles replace the alpha pulses: shine on the new-patterns header and on a
-- pattern the player can learn now (Style.OwnedRow), circle on the Scan button. Without API 1.9
-- (or without Daylight UI) the old pulse and breathing tint stay.

local CP = ProfLost
local S, GL, VW = CP.Style, CP.GatherList, CP.VendorWatch
local ALCHEMY, HERB = 171, 182
local DUROTAR = 1411

-- Daylight UI at `minor` with a GlowAround that records each call into `calls` (a new list when
-- left out). Answers the list. MapWorld.begin drops Daylight UI, so a scene is set first.
local function daylight(minor, withGlow, calls)
    DaylightWorld.begin({ minor = minor })
    calls = calls or {}
    if withGlow then
        World.set(DaylightWorld.state.addon.API, "GlowAround", function(frame, on, opts)
            calls[#calls + 1] = { frame = frame, on = on, opts = opts }
            return true
        end)
    end
    return calls
end

local function frame() return CreateFrame("Frame", nil, UIParent) end

T.test("Style.Glow hands a style and colour to API.GlowAround, and off stops it", function()
    local calls = daylight(9, true)
    local f = frame()
    T.eq(S.Glow(f, true, "circle"), true)
    T.eq(#calls, 1)
    T.eq(calls[1].frame, f)
    T.eq(calls[1].on, true)
    T.eq(calls[1].opts, { style = "circle" }, "no colour: Daylight takes the accent's two ends")
    T.ok(S.Pulsing(f), "reads as running")
    T.ok(not f.profLostPulse, "no alpha pulse beside it")

    S.Glow(f, true, "shine", { 0.1, 0.2, 0.3 })
    T.eq(calls[2].opts, { style = "shine", r = 0.1, g = 0.2, b = 0.3 })

    S.Glow(f, false, "shine")
    T.eq(calls[3].on, false, "off reaches Daylight as false, not nil")
    T.ok(not S.Pulsing(f))
    S.Glow(f, false, "shine")
    T.eq(#calls, 3, "off again asks nothing")
end)

T.test("Style.Glow pulses the frame when Daylight UI lacks API 1.9 or is not loaded", function()
    local calls = daylight(8, true)
    local f = frame()
    T.eq(S.Glow(f, true, "circle"), false)
    T.eq(#calls, 0, "API 1.8: no GlowAround call")
    T.ok(f.profLostPulse ~= nil, "pulses instead")
    S.Glow(f, false, "circle")
    T.ok(f.profLostPulse == nil, "off stops the pulse")

    calls = daylight(9, false)
    S.Glow(f, true, "circle")
    T.ok(f.profLostPulse ~= nil, "API 1.9 without the call: pulses")
    S.Glow(f, false, "circle")

    World.set(_G, "DaylightUI", nil)
    T.ok(not S.GlowReady())
    S.Glow(f, true, "circle")
    T.ok(f.profLostPulse ~= nil, "no Daylight UI: pulses")
    S.Glow(f, false, "circle")
    T.ok(f.profLostPulse == nil)
end)

-- Durotar with Alchemy at `skill` and one watched pattern of skill `need`, as patternpulse_test.
local function scene(skill, need)
    MapWorld.begin({ zone = DUROTAR, level = 20, side = "Horde" })
    World.set(CP.charDB, "panelProf", nil)
    World.set(CP.charDB, "learned", {})
    World.set(CP.charDB, "gatherNeeds", {})
    World.set(CP.charDB, "gatherSoon", nil)
    World.set(C_SkillInfo, "GetSkillLineInfoByID", function(id)
        if id == ALCHEMY then return { skillID = id, rank = skill, modifier = 0, maxRank = 300 } end
        if id == HERB then return { skillID = id, rank = 50, modifier = 0, maxRank = 300 } end
    end)
    World.patch("C_Item.GetItemCount", function() return 0 end)
    World.set(CP.Gather, "UpdateAllNeeds", function() end)
    local pattern
    for spell, r in pairs(CP.Guides[ALCHEMY].recipes) do
        if r.pattern and (not pattern or spell < pattern.spell) then pattern = { spell = spell, r = r } end
    end
    local buy = { item = pattern.r.pattern, name = "Pattern", skill = need, npcs = {} }
    World.set(CP.charDB, "vendorWatch", { [ALCHEMY] = { buy } })
    World.set(VW, "current", { zone = DUROTAR, found = { { buy = buy, target = { name = "V", continent = 1, x = 1, y = 1 } } } })
    World.set(GL, "patternsOpen", true)
end

local function drawn(kind)
    GL.Refresh()
    local _, rows = GL.Drawn()
    for _, r in ipairs(rows) do
        if r:IsShown() and r.line and r.line.kind == kind then return r end
    end
end

T.test("a learnable pattern keeps its green tint still and shines green; a reused row stops shining", function()
    scene(175, 175)
    local calls = daylight(9, true)
    local r = drawn("pattern")
    T.ok(r and r.owned, "learnable")
    T.ok(r.ownTint:IsShown(), "tint stays")
    T.ok(not next(S.ownedRows), "no breathing driver")
    local last = calls[#calls]
    T.eq(last.frame, r)
    T.eq(last.on, true)
    local good = S.color.good
    T.eq(last.opts, { style = "shine", r = good[1], g = good[2], b = good[3] })

    -- The same pooled row, drawn again for a pattern the skill no longer reaches.
    scene(174, 175)
    daylight(9, true, calls)
    local again = drawn("pattern")
    T.eq(again, r, "the row was reused")
    T.ok(not again.owned)
    T.eq(calls[#calls].frame, r)
    T.eq(calls[#calls].on, false, "its glow went off")
    T.ok(not S.Pulsing(r))
end)

T.test("a learnable pattern still breathes without Daylight's glow", function()
    scene(175, 175)
    daylight(8, true)
    local r = drawn("pattern")
    T.ok(r.owned and r.ownTint:IsShown())
    T.ok(S.ownedRows[r], "breathing from the shared driver")
    T.ok(not r.profLostGlow)
end)

T.test("the new patterns header shines while patterns are new, beside the red count too; it stops once seen", function()
    scene(80, 175)
    local calls = daylight(9, true)
    local now = 1000
    World.set(_G, "GetTime", function() return now end)
    World.set(GL, "pulseUntil", now + 20)
    World.set(GL, "unseen", 1)
    World.onEnd(function() GL.pulseUntil, GL.unseen = 0, 0 end)
    local r = drawn("section")
    T.ok(r.line.pulse, "announcing")
    T.eq(calls[#calls].frame, r)
    T.eq(calls[#calls].on, true)
    T.eq(calls[#calls].opts, { style = "shine" }, "the accent: no colour")
    T.ok(not r.pulse:IsShown(), "no pulsing fill beside the glow")
    now = now + 21
    r = drawn("section")
    T.ok(not r.line.pulse)
    T.eq(r.line.badge, "1", "the red count shows")
    T.eq(calls[#calls].frame, r)
    T.eq(calls[#calls].on, true, "the glow goes on beside the count")
    GL.unseen = 0
    r = drawn("section")
    T.ok(not r.line.badge)
    T.eq(calls[#calls].on, false, "seen: the glow stops")
end)

T.test("the new patterns header pulses its fill without Daylight's glow", function()
    scene(80, 175)
    daylight(8, true)
    World.set(GL, "pulseUntil", GetTime() + 20)
    World.onEnd(function() GL.pulseUntil = 0 end)
    local r = drawn("section")
    T.ok(r.pulse:IsShown() and S.Pulsing(r.pulse), "fill breathes")
end)
