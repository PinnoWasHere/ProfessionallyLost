local _, CP = ...
if CP.stopped then return end

-- Item tooltips name what each of the player's guides still needs of the item against what the
-- bags, bank and mail hold, what a guide's current step needs of it, the best zone to farm it for
-- profit and its auction price. An ore names the guides' need of the bar it smelts into and how
-- much ore is left to mine after the ore held.

local ItemTooltip = {}
CP.ItemTooltip = ItemTooltip

local S = CP.Style
local G = CP.Gather

local function readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- Bags, bank, mail and purchases not yet in the mailbox, as the checklist counts them.
local function have(item) return CP.Purchases.Have(item) end
ItemTooltip.Have = have

-- What each guide still needs of `item`: { { name, need, made } }, largest first. `made` marks
-- an item the guide's own crafts make (Bolt of Linen Cloth), which its raw materials already cover.
function ItemTooltip.Needs(item)
    local out = {}
    for key, needs in pairs(CP.charDB and CP.charDB.gatherNeeds or {}) do
        local n = needs[item]
        local guide = CP.Guides and CP.Guides[key]
        if n and n > 0 and guide then out[#out + 1] = { name = guide.name, need = n, made = guide.prep and guide.prep[item] ~= nil or nil } end
    end
    table.sort(out, function(a, b) return a.need > b.need end)
    return out
end

-- The guides' raw need of `item`: the sum of Needs less what their own crafts make.
local function rawNeed(item)
    local total = 0
    for _, n in ipairs(ItemTooltip.Needs(item)) do
        if not n.made then total = total + n.need end
    end
    return total
end

-- Item -> the smelts (GatherData.smelt) that take it: { { spell, r = recipe, count } }, built once.
local smeltsUsing
local function usedBy(item)
    if not smeltsUsing then
        smeltsUsing = {}
        for spell, r in pairs(CP.GatherData and CP.GatherData.smelt or {}) do
            for _, pair in ipairs(r.reagents or {}) do
                local list = smeltsUsing[pair[1]] or {}
                smeltsUsing[pair[1]] = list
                list[#list + 1] = { spell = spell, r = r, count = pair[2] }
            end
        end
        for _, list in pairs(smeltsUsing) do table.sort(list, function(a, b) return a.spell < b.spell end) end
    end
    return smeltsUsing[item]
end

-- What the guides still need of bar `bar` as Mining smelts it: { needs = Needs(bar), chain =
-- { { item, n } }, total, held, short }. `chain` holds the bars smelted from it (Bronze Bar takes a
-- Copper Bar), each with the bars of `bar` its shortfall asks. Each stage counts what the bags,
-- bank and mail hold of its own bar first, BAR_DEPTH deep.
ItemTooltip.BAR_DEPTH = 3
function ItemTooltip.BarNeed(bar, depth)
    depth = depth or 1
    local out = { needs = ItemTooltip.Needs(bar), chain = {}, total = rawNeed(bar), held = have(bar) }
    for _, s in ipairs(depth < ItemTooltip.BAR_DEPTH and usedBy(bar) or {}) do
        local into = ItemTooltip.BarNeed(s.r.makes, depth + 1)
        if into.short > 0 then
            local n = math.ceil(into.short / (s.r.yield or 1)) * s.count
            out.chain[#out.chain + 1] = { item = s.r.makes, n = n }
            out.total = out.total + n
        end
    end
    out.short = math.max(0, out.total - out.held)
    return out
end

-- The ore a bar shortfall of `short` takes by smelt `s`, less `held` ore: ore, mine.
function ItemTooltip.OreShort(s, short, held)
    local ore = math.ceil(short / (s.r.yield or 1)) * s.count
    return ore, math.max(0, ore - held)
end

-- "(40 ore held, mine 30)", "(mine 70 ore)" or "(70 ore held, smelt them)".
function ItemTooltip.OreText(ore, mine)
    local held = ore - mine
    if held <= 0 then return ("(mine %d ore)"):format(mine) end
    if mine <= 0 then return ("(%d ore held, smelt them)"):format(ore) end
    return ("(%d ore held, mine %d)"):format(held, mine)
end

-- An ore's lines: for each bar it smelts into that a guide needs, who needs how many, the bars held,
-- and the ore the shortfall takes less the ore held ("Have 30 · short x70 (40 ore held, mine 30)").
-- `left` is the ore held beyond the guides' own need of it. Returns the ore still to mine.
local function smeltLines(item, lines, left)
    local c, mined = S.color, 0
    -- An ore is mined from a node and no smelt makes it; a bar or Coal takes no lines here.
    if CP.Farm.SmeltsOf(item) or not CP.Sourcing.FromNodes(item) then return 0 end
    for _, s in ipairs(usedBy(item) or {}) do
        local bar = s.r.makes
        local need = ItemTooltip.BarNeed(bar)
        if need.total > 0 then
            lines[#lines + 1] = { ("Smelts into %s"):format(CP.ItemName(bar) or "a bar"), nil, c.text }
            for _, n in ipairs(need.needs) do
                if not n.made then lines[#lines + 1] = { ("%s needs x%d"):format(n.name, n.need), nil, c.label } end
            end
            for _, ch in ipairs(need.chain) do
                lines[#lines + 1] = { ("x%d more for %s"):format(ch.n, CP.ItemName(ch.item) or "another bar"), nil, c.label }
            end
            local ore, mine = ItemTooltip.OreShort(s, need.short, left)
            left = math.max(0, left - ore)
            lines[#lines + 1] = need.short > 0
                and { ("Have %d · short x%d %s"):format(need.held, need.short, ItemTooltip.OreText(ore, mine)), nil,
                      S.Ramp(need.held, need.total) }
                or { ("Have %d · enough"):format(need.held), nil, c.good }
            mined = mined + mine
        end
    end
    return mined
end

-- What each guide's current step (charDB.nextStep) needs of `item` for its crafts:
-- { { name, need } }, most first.
function ItemTooltip.StepNeeds(item)
    local out = {}
    for key, st in pairs(CP.charDB and CP.charDB.nextStep or {}) do
        local guide = CP.Guides and CP.Guides[key]
        local r = guide and st.spell and guide.recipes[st.spell]
        local crafts = st.crafts or 0
        if r and crafts > 0 and crafts < math.huge then
            for _, pair in ipairs(r.reagents or {}) do
                if pair[1] == item then out[#out + 1] = { name = guide.name, need = pair[2] * crafts } end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.need ~= b.need then return a.need > b.need end
        return a.name < b.name
    end)
    return out
end

ItemTooltip.CURRENT_STEP = "Current step"
ItemTooltip.FARM = "Farm for profit"
ItemTooltip.AUCTION = "Auction"
ItemTooltip.MADE = "The guide makes these"

-- The lines for `item`: { { left, right, leftColor, rightColor } }. A held material of a current
-- step reads "Current step  6 / 30"; each guide that needs it, "Leatherworking  248 / 400". An ore
-- also gets the guide need of the bars it smelts into.
function ItemTooltip.Lines(item)
    local needs = ItemTooltip.Needs(item)
    local c = S.color
    local lines, total = {}, 0
    local held = have(item)
    if held > 0 then
        for _, st in ipairs(ItemTooltip.StepNeeds(item)) do
            lines[#lines + 1] = { ItemTooltip.CURRENT_STEP, ("%d / %d"):format(held, st.need), c.text, S.Ramp(held, st.need) }
        end
    end
    local made = #needs > 0
    for _, n in ipairs(needs) do
        if not n.made then total, made = total + n.need, false end
        lines[#lines + 1] = { n.name, ("%d / %d"):format(held, n.need), c.text, n.made and c.label or S.Ramp(held, n.need) }
    end
    if made then lines[#lines + 1] = { ItemTooltip.MADE, nil, c.label } end
    local short = total - held
    short = math.max(0, short) + smeltLines(item, lines, math.max(0, -short))
    if #lines == 0 then return lines end
    -- The farm zone comes from what is already known; a new search runs in the background
    -- and the line says so until it is done.
    if short > 0 then
        local best, known = CP.Farm.Find(item, {
            level = G.PlayerLevel(), side = UnitFactionGroup("player"), skills = G.Skills(),
            continent = (CP.Waypoint.PlayerWorld()),
        })
        if best then
            local info = C_Map.GetMapInfo(best.zone)
            local here = best.zone == G.PlayerZone()
            lines[#lines + 1] = { ItemTooltip.FARM, here and "you're here" or (info and info.name or "?"),
                c.text, here and c.good or c.label }
        elseif not known then
            lines[#lines + 1] = { ItemTooltip.FARM, CP.GatherGuide.WARM.waiting, c.text, c.muted }
        end
    end
    -- One item's auction price as world tooltips show it: Daylight UI's tooltip number and age
    -- when the price is its (Pricing.SaleValue, WorldTips.Price).
    -- The line is left out while Daylight UI's own tooltip line already shows the price.
    local _, ah, _, source, age = CP.Pricing.SaleValue(item)
    if readable(ah) and ah and ah > 0 and not CP.Pricing.DaylightLineShown(item) then
        lines[#lines + 1] = { ItemTooltip.AUCTION, CP.WorldTips.Price(ah, CP.Pricing.Seen(source, age)), c.text, c.text }
    end
    return lines
end

-- Nothing while the lines are left to Glowey's Recipes.
function ItemTooltip.Add(tooltip, item)
    if not (CP.db and CP.db.itemTooltip) or not readable(item) then return false end
    if CP.Glowey and CP.Glowey.Handed("tooltip") then return false end
    local lines = ItemTooltip.Lines(item)
    if #lines == 0 then return false end
    tooltip:AddLine(" ")
    S.TipHeader(tooltip)
    for _, l in ipairs(lines) do
        local lc, rc = l[3] or S.color.text, l[4] or S.color.muted
        if l[2] then
            tooltip:AddDoubleLine(l[1], l[2], lc[1], lc[2], lc[3], rc[1], rc[2], rc[3])
        else
            tooltip:AddLine(l[1], lc[1], lc[2], lc[3])
        end
    end
    tooltip:Show()
    return true
end

-- Registered at login, after every addon loaded with the UI has added its own, so
-- ProfLost's lines come last.
local registered = false
function ItemTooltip.Register()
    local types = _G.Enum and _G.Enum.TooltipDataType
    if registered or not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and types and types.Item) then
        return
    end
    registered = true
    TooltipDataProcessor.AddTooltipPostCall(types.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= rawget(_G, "ItemRefTooltip") then return end
        local id = data and data.id
        if readable(id) then ItemTooltip.Add(tooltip, id) end
    end)
end
CP:On("PLAYER_LOGIN", ItemTooltip.Register)
