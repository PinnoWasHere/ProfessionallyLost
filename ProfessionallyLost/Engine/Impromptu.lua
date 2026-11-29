local _, CP = ...
if CP.stopped then return end

-- Raw loot and what the plans still need of it, for the extras under the guide's current step
-- (Plan.Supplement). Spare means beyond what the plans still need, so an extra never takes a
-- material a step will want.

local Impromptu = {}
CP.Impromptu = Impromptu

local TRADE_GOODS = 7

-- Trade goods subclasses that are raw loot when no recipe makes them: cloth and meat (eggs too).
-- Leather, hides, scales, ore, stone, herbs and fish count through the gathering loot instead,
-- so smelted bars and cured hides never do.
Impromptu.LOOT_SUBCLASS = { [5] = true, [8] = true }

-- Every item the gathering data lists as loot (skinning, nodes, pools, creature drops), and
-- every item a guide recipe makes, built once.
local looted, made
local function sets()
    if looted then return looted, made end
    looted, made = {}, {}
    local D = CP.GatherData
    for _, item in ipairs(D and D.Index("looted") or {}) do looted[item] = true end
    for _, g in pairs(CP.Guides or {}) do
        for _, r in pairs(g.recipes or {}) do
            if r.makes then made[r.makes] = true end
        end
    end
    return looted, made
end

-- The one rule for raw material. Raw is what the player gathers, skins, fishes, loots or buys
-- from a vendor without limit (thread, dye, salt, vials). Bars, bolts, cured hides, potions,
-- greens and every other made item are not.
function Impromptu.IsRaw(guide, itemID)
    local item = guide and guide.items and guide.items[itemID]
    if item and item[2] then return true end
    local loot, makes = sets()
    if loot[itemID] then return true end
    if CP.Pricing and CP.Pricing.IsFish(itemID) then return true end
    if makes[itemID] then return false end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    return classID == TRADE_GOODS and Impromptu.LOOT_SUBCLASS[subclassID] == true
end

-- What the plans still need, every guided profession summed (Gather.Needs, to 300): { [itemID] = count }.
-- A guide's saved needs already count what its own prep is made from (Gather.PrepShort). A made
-- material that another guide makes (a bolt Tailoring weaves) adds what it is made from here.
-- `swap` (optional) = { [guide key] = needs } stands in for those guides' saved needs.
function Impromptu.Needs(swap)
    local saved = {}
    for key, needs in pairs(CP.charDB and CP.charDB.gatherNeeds or {}) do saved[key] = needs end
    for key, needs in pairs(swap or {}) do saved[key] = needs end
    local out = {}
    for _, needs in pairs(saved) do
        for item, n in pairs(needs) do out[item] = (out[item] or 0) + n end
    end
    local direct = {}
    for key, needs in pairs(saved) do
        local own = CP.Guides and CP.Guides[key]
        for item, n in pairs(needs) do
            if not (own and own.prep and own.prep[item]) then direct[item] = (direct[item] or 0) + n end
        end
    end
    for item, n in pairs(direct) do
        for _, g in pairs(CP.Guides or {}) do
            local maker = g.prep and g.prep[item] and g.recipes[g.prep[item]]
            if maker then
                local runs = math.ceil(n / (maker.yield or 1))
                for _, pair in ipairs(maker.reagents or {}) do
                    out[pair[1]] = (out[pair[1]] or 0) + pair[2] * runs
                end
                break
            end
        end
    end
    return out
end
