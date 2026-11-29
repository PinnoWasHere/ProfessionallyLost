local _, CP = ...
if CP.stopped then return end

-- World node tooltips: hovering a fishing pool, ore vein or herb adds terse two-column lines
-- under the game's own, only for a gathering profession the character knows. Every such node
-- with an auction price shows it, Farm or not. Skill-ups,
-- fishing bites and what the guides need show beside it; Farm leaves out the guide needs.
-- The game's object tooltip data holds no id, so the node is found by its first line's name.
-- The game's own "Requires Mining (175)" line is never repeated.

local WT = {}
CP.WorldTips = WT

local G = CP.Gather
local S = CP.Style

-- The game's gathering bands over a node's skill: orange, yellow and green end this far over it.
local BANDS = { { 25, "orange" }, { 50, "yellow" }, { 100, "green" } }

-- Fishing bites: the first skill that lands any sits this far under the water's level, and
-- every bite lands this far over it (Gather.LandChance).
local FIRST_BITE, ALL_BITES = 5, 95

-- What each node is counted in, per profession.
local UNIT = { [G.MINING] = "veins", [G.HERBALISM] = "herbs" }

local function readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- The colour of a have / need count.
local function countColour(have, need)
    return S.Ramp(have, need)
end

-- Money as Daylight UI's coins while it is loaded, else "9s 50c" (gold drops the copper).
local function money(copper)
    local dui = rawget(_G, "DaylightUI")
    local W = type(dui) == "table" and dui.Widgets
    if type(W) == "table" and type(W.Money) == "function" then
        local ok, text = pcall(W.Money, copper)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    copper = math.floor(copper + 0.5)
    if copper >= 10000 then return CP.Pricing.Format(copper) end
    local s, c = math.floor(copper / 100), copper % 100
    if s == 0 then return ("%dc"):format(c) end
    return c > 0 and ("%ds %dc"):format(s, c) or ("%ds"):format(s)
end
WT.Money = money

WT.EACH, WT.SEEN_SEP = " each", " · "

-- An Auction line's price, as Daylight UI's tooltip shows it: "<coins> each", then
-- " · Seen 22 h ago" when `seen` (Pricing.Seen) has its age.
function WT.Price(copper, seen)
    local text = money(copper) .. WT.EACH
    return seen and text .. WT.SEEN_SEP .. seen or text
end

-- GatherMate2's node names in the player's language back to the English ones the data uses.
local english
local function fromLocale(name)
    if not english then
        local stub = rawget(_G, "LibStub")
        local ace = stub and stub("AceLocale-3.0", true)
        local ok, L = false, nil
        if ace then ok, L = pcall(ace.GetLocale, ace, "GatherMate2Nodes", true) end
        if not (ok and type(L) == "table") then return nil end
        english = {}
        for key, text in pairs(L) do
            if type(key) == "string" and type(text) == "string" then english[text] = key end
        end
    end
    return english[name]
end

-- The data's node entry for a tooltip's first line.
function WT.Entry(name)
    if not readable(name) or type(name) ~= "string" then return nil end
    local entry = G.NodeEntry(name)
    if entry then return entry end
    local key = fromLocale(name)
    return key and G.NodeEntry(key) or nil
end

local function itemName(id)
    return CP.ItemName(id) or ("item " .. id)
end

-- The node's loot, likeliest first: { { item, chance, each } }, `each` the count one gather gives.
local function loot(node)
    local out = {}
    for _, l in ipairs(CP.GatherData.loot[node[3]] or {}) do
        out[#out + 1] = { item = l[1], chance = l[2], each = l[2] / 100 * (l[3] or 1) }
    end
    table.sort(out, function(a, b)
        if a.chance ~= b.chance then return a.chance > b.chance end
        return a.item < b.item
    end)
    return out
end

-- The guides' direct needs of `item`: { { name, need } }, the ones their own crafts make left out.
local function directNeeds(item)
    local out, total = {}, 0
    for _, n in ipairs(CP.ItemTooltip.Needs(item)) do
        if not n.made then
            out[#out + 1] = n
            total = total + n.need
        end
    end
    return out, total
end

-- The smelts that take `ore`: { { spell, r, count } }.
local function smeltsOf(ore)
    local out = {}
    for spell, r in pairs(CP.GatherData.smelt or {}) do
        for _, pair in ipairs(r.reagents or {}) do
            if pair[1] == ore then out[#out + 1] = { spell = spell, r = r, count = pair[2] } end
        end
    end
    table.sort(out, function(a, b) return a.spell < b.spell end)
    return out
end

-- Need groups for `item`: { { lines = { { name, need, of } }, have, need, gather } }. `gather` is
-- how many of `item` are still to gather for the group. An ore also gets a group for each bar it
-- smelts into that a guide needs, counted in bars, with the ore held past its direct need applied.
local function needGroups(item)
    local groups = {}
    local held = CP.ItemTooltip.Have(item)
    local direct, total = directNeeds(item)
    if #direct > 0 then
        groups[#groups + 1] = { lines = direct, have = held, need = total, gather = math.max(0, total - held) }
    end
    local left = math.max(0, held - total)
    for _, s in ipairs(smeltsOf(item)) do
        local bar = s.r.makes
        local need = CP.ItemTooltip.BarNeed(bar)
        if need.total > 0 then
            local lines = {}
            for _, n in ipairs(need.needs) do
                if not n.made then lines[#lines + 1] = { name = n.name, need = n.need, of = bar } end
            end
            for _, ch in ipairs(need.chain) do
                lines[#lines + 1] = { name = itemName(ch.item), need = ch.n, of = bar }
            end
            local ore, mine = CP.ItemTooltip.OreShort(s, need.short, left)
            left = math.max(0, left - ore)
            groups[#groups + 1] = { lines = lines, have = need.held, need = need.total, gather = mine }
        end
    end
    return groups
end

-- "orange until 200", or nil when the node gives no skill-up at `rank`.
local function skillUp(prof, rank, need)
    local cap = G.MaxRank(prof)
    if cap and rank >= cap then return nil end
    for _, band in ipairs(BANDS) do
        if rank < need + band[1] then return ("%s until %d"):format(band[2], need + band[1]) end
    end
    return nil
end

-- The lines for node `entry` at the player's skills, in the player's zone:
-- { { left, right, leftColour, rightColour } }. Empty when there is nothing to say.
function WT.Lines(entry)
    local node = CP.GatherData.nodes[entry]
    if not node then return {} end
    local c = S.color
    local prof = node[4]
    local pool = prof == G.FISHING
    local rank = G.Skills()[prof]
    if not rank then return {} end
    local guide = not G.RouteFarming()
    local items = loot(node)
    local top = items[1]
    if not top then return {} end

    -- Fishing: the zone's water level decides the bites; a pool has no skill of its own.
    local base, land
    if pool and rank then
        local z = CP.GatherData.zones[G.PlayerZone() or 0]
        base = z and z.fish and z.fish.base
        land = base and G.LandChance(rank, base)
    end
    local need = not pool and math.max(1, node[2] or 1) or nil
    local can = rank ~= nil and (pool and (land or 0) > 0 or (not pool and rank >= need))

    local head, out = {}, {}
    local up = can and not pool and skillUp(prof, rank, need)
    if up then head[#head + 1] = { "Skill-up", up, c.warn, c.label } end

    local _, price, _, source, age = CP.Pricing.SaleValue(top.item)
    local priced = readable(price) and price and price > 0
    local unit = UNIT[prof] or "nodes"

    -- One block per item: the top one always, the rest only when a guide needs them.
    local guideLines = #head > 0 or land ~= nil
    for i, it in ipairs(items) do
        local groups = guide and needGroups(it.item) or {}
        local lines = {}
        for _, g in ipairs(groups) do
            for j, l in ipairs(g.lines) do
                local last = j == #g.lines
                if can then
                    local left = l.of and ("%s needs %d %s"):format(l.name, l.need, itemName(l.of))
                        or ("%s needs %d"):format(l.name, l.need)
                    local right
                    if last then
                        right = ("have %d"):format(g.have)
                        if not pool and g.gather > 0 then
                            right = right .. (" · ~%d %s"):format(math.ceil(g.gather / it.each - 1e-9), unit)
                        end
                    end
                    lines[#lines + 1] = { left, right or "", c.text, last and countColour(g.have, g.need) or c.label }
                elseif not pool then
                    lines[#lines + 1] = { ("%s needs %d %s"):format(l.name, l.need, itemName(l.of or it.item)),
                        last and ("have %d"):format(g.have) or "", c.muted, c.muted }
                end
            end
        end
        if i == 1 or #lines > 0 then
            guideLines = guideLines or #lines > 0
            local shows = i > 1 or #head > 0 or #lines > 0 or land ~= nil
            if shows and (can or pool) then
                local right = pool and ("%d%%"):format(math.floor(it.chance + 0.5)) or ("~%.1f each"):format(it.each)
                out[#out + 1] = { itemName(it.item), right, can and c.text or c.muted, can and c.label or c.muted }
            end
            if i == 1 and priced then
                out[#out + 1] = { "Auction", WT.Price(price, CP.Pricing.Seen(source, age)), c.label, c.text }
            end
            for _, l in ipairs(lines) do out[#out + 1] = l end
        end
    end

    if land then
        if land > 0 then
            local all = base + ALL_BITES
            local right = land >= 100 and "100%" or ("%d%% · all at %d"):format(land, all)
            out[#out + 1] = { "Bites land", right, c.label, c.label }
            for _, it in ipairs(guide and items or {}) do
                local _, total = directNeeds(it.item)
                local short = total - CP.ItemTooltip.Have(it.item)
                if short > 0 then
                    local casts = math.ceil(short / (land / 100 * it.each) - 1e-9)
                    out[#out + 1] = { ("Casts for %d"):format(short), ("~%d"):format(casts), c.label, c.label }
                end
            end
        else
            out[#out + 1] = { "Bites land", ("from %d · all at %d"):format(base - FIRST_BITE + 1, base + ALL_BITES),
                c.label, c.bad }
        end
    end

    if not (priced or guideLines) then return {} end
    for i = #head, 1, -1 do table.insert(out, 1, head[i]) end
    return out
end

-- The first line of an object tooltip's data, or of the tooltip itself.
local function firstLine(tooltip, data)
    local lines = type(data) == "table" and data.lines
    local text = type(lines) == "table" and type(lines[1]) == "table" and lines[1].leftText or nil
    if not readable(text) and tooltip.GetName then
        local name = tooltip:GetName()
        local left = name and _G[name .. "TextLeft1"]
        if left and left.GetText then
            local ok, t = pcall(left.GetText, left)
            if ok then text = t end
        end
    end
    return readable(text) and text or nil
end

-- Adds the node's lines to `tooltip`. True when it added any.
function WT.Add(tooltip, name)
    if not (CP.db and CP.db.itemTooltip) then return false end
    local entry = WT.Entry(name)
    local lines = entry and WT.Lines(entry) or {}
    if #lines == 0 then return false end
    tooltip:AddLine(" ")
    S.TipHeader(tooltip)
    for _, l in ipairs(lines) do
        local lc, rc = l[3], l[4]
        tooltip:AddDoubleLine(l[1], l[2], lc[1], lc[2], lc[3], rc[1], rc[2], rc[3])
    end
    tooltip:Show()
    return true
end

function WT.OnObject(tooltip, data)
    if tooltip ~= GameTooltip then return end
    WT.Add(tooltip, firstLine(tooltip, data))
end

-- Registered at login, after the addons loaded with the UI added theirs, so ProfLost's lines come
-- last. `again` registers once more (the tests' stubbed TooltipDataProcessor).
local registered = false
function WT.Register(again)
    local types = _G.Enum and _G.Enum.TooltipDataType
    if (registered and not again) or not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and types and types.Object) then
        return
    end
    registered = true
    TooltipDataProcessor.AddTooltipPostCall(types.Object, WT.OnObject)
end
CP:On("PLAYER_LOGIN", function() WT.Register() end)
