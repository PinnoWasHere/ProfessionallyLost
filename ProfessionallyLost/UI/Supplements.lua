local _, CP = ...
if CP.stopped then return end

-- Extras under the guide's current step (Plan.Supplement): which show
-- now, which circle, and the stock they use, which reads "Guide Required" in item tooltips and bag
-- marks. The extras showing now are saved per character, so a login or /reload with the same extras
-- circles none. An extra that goes leaves the saved list, so it circles again when it comes back.

local Supplements = {}
CP.Supplements = Supplements

local S = CP.Style

-- How long a new extra circles, in seconds (owner, 2026-11-28).
Supplements.CIRCLE_SECONDS = 10

-- The tooltip line for stock a shown extra uses, and its right side: "x48 for Dusky Bracers".
Supplements.REQUIRED = "Guide Required"
Supplements.REQUIRED_FOR = "x%d for %s"

-- This session's circles: key -> GetTime() the circle ends. `fresh` holds the keys that are new
-- and not drawn yet; the circle starts when a row first draws one.
local circleUntil, fresh = {}, {}

-- The saved extras by profession id: { keys = { [key] = true }, uses = { [item] = { n, name } } }.
local function saved()
    if not CP.charDB then return nil end
    CP.charDB.supplements = CP.charDB.supplements or {}
    return CP.charDB.supplements
end

local function sameUses(a, b)
    a, b = a or {}, b or {}
    for item, u in pairs(a) do
        local v = b[item]
        if not v or v.n ~= u.n or v.name ~= u.name then return false end
    end
    for item in pairs(b) do
        if not a[item] then return false end
    end
    return true
end

-- Saves `list` (Plan.Supplement's answer) as profession `id`'s extras showing now. A key not saved
-- before is new and circles when drawn; a key gone from the list stops circling. `holds` (optional,
-- Plan.CoverHolds) is the covered step's held stock, saved under the step's name `step`.
function Supplements.Note(id, list, holds, step)
    local all = saved()
    if not (all and id) then return end
    local was = all[id]
    local before = was and was.keys or {}
    local keys, uses, any = {}, {}, false
    for _, s in ipairs(list or {}) do
        keys[s.key], any = true, true
        if not before[s.key] then fresh[s.key] = true end
        for _, u in ipairs(s.uses or {}) do
            local have = uses[u.itemID]
            if not have or u.count > have.n then uses[u.itemID] = { n = u.count, name = s.name } end
        end
    end
    for _, u in ipairs(holds or {}) do
        local have = uses[u.itemID]
        if not have or u.count > have.n then uses[u.itemID], any = { n = u.count, name = step }, true end
    end
    for key in pairs(before) do
        if not keys[key] then fresh[key], circleUntil[key] = nil, nil end
    end
    local changed = not sameUses(was and was.uses, uses)
    all[id] = any and { keys = keys, uses = uses } or nil
    if changed and CP.NeededMarks then CP:Soon("neededMarks", CP.NeededMarks.Refresh) end
end

-- The extras for `live` (Plan.Current or Plan.Shut), saved as its profession's extras showing now,
-- with the covered step's held stock (Plan.CoverHolds). An extra that starts or stops covering the
-- rest of the step (Plan.SetCover) saves the guide's needs again at once, and redraws the panel once
-- the draw that found it ends.
function Supplements.For(live)
    local id = live and live.prof and (CP.Window and CP.Window.KeyOf(live) or live.prof.id)
    if not id then return {} end
    local list = live.guide and live.plan and CP.Plan.Supplement(live) or {}
    local changed = live.guide and CP.Plan.SetCover(live, list)
    local holds, step
    if live.guide then holds, step = CP.Plan.CoverHolds(live) end
    Supplements.Note(id, list, holds, step)
    if changed then
        CP.Gather.SaveNeeds({ guide = live.guide, prof = live.prof, plan = live.plan, learned = live.learned,
                              shapedBy = live.shapedBy })
        CP:Soon("supplementCover", function()
            if CP.Panel and CP.Panel.frame and CP.Panel.frame:IsShown() then CP.Panel:Refresh() end
        end)
    end
    return list
end

-- What the shown extras use of `item`: { { prof, n, name } }, most first.
function Supplements.Uses(item)
    local out = {}
    for id, e in pairs(saved() or {}) do
        local u = e.uses and e.uses[item]
        if u then out[#out + 1] = { prof = id, n = u.n, name = u.name } end
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.prof < b.prof
    end)
    return out
end

-- Seconds left of `key`'s circle; a new key's circle starts now. 0 when it does not circle.
function Supplements.CircleLeft(key)
    if not key then return 0 end
    local now = GetTime()
    if fresh[key] then
        fresh[key] = nil
        circleUntil[key] = now + Supplements.CIRCLE_SECONDS
    end
    local ends = circleUntil[key]
    if not ends then return 0 end
    if ends <= now + 0.01 then
        circleUntil[key] = nil
        return 0
    end
    return ends - now
end

-- Runs Daylight UI's circle round `frame` while `key`'s circle lasts, then stops it; nil `key` stops
-- it at once. Without Daylight UI's glow, `pulse` (the row itself) breathes for the same time. A pooled
-- row drawn for another key, or for no extra, never keeps the circle it had.
function Supplements.Paint(frame, pulse, key)
    local left = Supplements.CircleLeft(key)
    if left > 0 and frame.supKey == key and frame.supTimer then return end
    if frame.supTimer then
        frame.supTimer:Cancel()
        frame.supTimer = nil
    end
    frame.supKey = key
    if left <= 0 then
        if frame.supCircling then
            frame.supCircling = nil
            S.Glow(frame, false, "circle")
            S.Pulse(pulse, false)
        end
        return
    end
    if not frame.supCircling then
        frame.supCircling = true
        if S.GlowReady() then S.Glow(frame, true, "circle") else S.Pulse(pulse, true) end
    end
    frame.supTimer = C_Timer.NewTimer(left, function()
        frame.supTimer = nil
        Supplements.Paint(frame, pulse, frame.supKey)
    end)
end

-- True while `frame` circles.
function Supplements.Circling(frame) return frame.supCircling == true end

-- Drops this session's circles, as a fresh login starts. The saved extras stay. The test worlds
-- call it to play a /reload.
function Supplements.Forget()
    circleUntil, fresh = {}, {}
end

-- Saved extras whose stock went while the guide was not drawn: each profession that has some is
-- counted again after a bag change, so a sold stock leaves the list and circles when it returns.
-- The open window's profession is counted too, so stock looted for it can start a cover.
local function recount()
    for id in pairs(saved() or {}) do
        local live = CP.Window and CP.Window.LiveFor(id)
        if live then Supplements.For(live) else saved()[id] = nil end
    end
    local open = CP.Window and CP.Window.OpenID()
    if open and not saved()[open] then
        local live = CP.Window.LiveFor(open)
        if live then Supplements.For(live) end
    end
end

CP:On("BAG_UPDATE_DELAYED", function()
    if next(saved() or {}) or (CP.Window and CP.Window.OpenID()) then CP:Soon("supplements", recount) end
end)
