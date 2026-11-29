-- A character without Fishing never gets a Cooking step that needs a fish (owner, 2026-11-29).
-- Under "Gather it yourself" a fish counts only when Fishing gets it: water and pools are its
-- sources, and the guide lists no creature for an item a profession yields (Gather.Yielded).
-- Buy mode prices fish at the auction house, which anyone can use.

local CP = ProfLost
local COOKING, FISHING, ALCHEMY = 185, 356, 171
local STONESCALE_EEL = 13422
local CAPS = { 75, 150, 225, 300 }

-- Items only Fishing gets: listed by fishing water or a pool, by no herb or ore node, by no
-- creature in the data's farm index, and sold by no vendor in `guide`.
local function fishOnly(guide)
    local D = CP.GatherData
    local fished, other = {}, {}
    for _, z in pairs(D.zones) do
        for _, l in ipairs(z.fish and D.loot[z.fish.loot] or {}) do fished[l[1]] = true end
    end
    for _, n in pairs(D.nodes) do
        local into = n[4] == FISHING and fished or other
        for _, l in ipairs(D.loot[n[3]] or {}) do into[l[1]] = true end
    end
    local farm = D.Index("farm")
    for i = 1, #farm, 5 do other[farm[i]] = true end
    local out = {}
    for item in pairs(fished) do
        local info = guide.items and guide.items[item]
        if not other[item] and not (info and info[2]) then out[item] = true end
    end
    return out
end

local function capOf(skill)
    for _, cap in ipairs(CAPS) do
        if skill < cap then return cap end
    end
    return 300
end

-- `line` (default Cooking) at `skill`, Horde, with the professions in `extra` at `skill`.
local function character(skill, extra, collect, line)
    MapWorld.begin({ zone = 1411, level = 30, side = "Horde" })
    local profs = { [line or COOKING] = { rank = skill, max = capOf(skill) } }
    for _, y in ipairs(extra or {}) do profs[y] = { rank = skill, max = capOf(skill) } end
    CraftWorld.begin({ professions = profs })
    World.set(CP.db, "collect", collect)
    World.set(CP.db, "fishCook", true)
end

-- `line`'s (default Cooking) guide rows from a fresh solve.
local function rows(line)
    CP.charDB.lastPlan = nil
    CP.charDB.committed = nil
    CP.Plan.Invalidate()
    CraftWorld.Open(line or COOKING)
    T.advance(0.5)
    local out = CP.GuideTab.RowsOf(CP.Plan.Current())
    CraftWorld.Close()
    return out
end

-- "<spell> <name> <from>-<to>: <fish>" for each step or "or" row whose recipe takes a fish in `only`.
local function fishSteps(list, only)
    local guide, out = CP.Guides[COOKING], {}
    for _, row in ipairs(list) do
        local r = row.spell and not row.rank and not row.train and guide.recipes[row.spell]
        for _, pair in ipairs(r and r.reagents or {}) do
            if only[pair[1]] then
                out[#out + 1] = ("%s%d %s %d-%d: %d"):format(row.side and "or " or "", row.spell, r.name,
                    row.from or 0, row.to or 0, pair[1])
                break
            end
        end
    end
    return out
end

local SKILLS = { 1, 75, 150, 225, 280 }

-- True when a guide recipe without a fish only Fishing gets stays orange or yellow at `skill`:
-- one the plan could take over the fish step.
local function plainCover(guide, only, skill)
    for _, r in pairs(guide.recipes) do
        local fishy = false
        for _, pair in ipairs(r.reagents or {}) do
            if only[pair[1]] then fishy = true end
        end
        if r.step and not fishy and r.learn <= skill and skill < r.grey and not CP.Solver.IsGreen(r, skill) then
            return r.name
        end
    end
end

-- Owner, 2026-11-29: without Fishing a Cooking step needs a fish only where no orange or yellow
-- recipe without one covers its points. Its card says to buy or catch the fish, and its "or" row
-- is the recipe without a fish the plan would use instead.
T.test("Cooking without Fishing: a fish step only where nothing else stays orange or yellow", function()
    local guide = CP.Guides[COOKING]
    local only = fishOnly(guide)
    T.ok(next(only) ~= nil, "the data has fish only Fishing gets")
    for _, skill in ipairs(SKILLS) do
        character(skill, nil, true)
        local list = rows()
        T.ok(#list > 0, "Cooking " .. skill .. " has a guide")
        for i, row in ipairs(list) do
            local r = row.spell and not row.rank and not row.train and guide.recipes[row.spell]
            local fish
            for _, pair in ipairs(r and r.reagents or {}) do
                if only[pair[1]] then fish = pair[1] end
            end
            if fish then
                local label = ("Cooking %d: %s %d-%d"):format(skill, r.name, row.from, row.to)
                T.ok(not row.side, label .. " is a main step, never an \"or\" row")
                local cover = plainCover(guide, only, row.from)
                T.ok(cover == nil, label .. ": " .. tostring(cover) .. " covers it without a fish")
                T.eq(CP.Plan.FishNote({ guide = guide }, row),
                    ("Buy the %s or fish it yourself"):format(CP.ItemName(fish) or ("item " .. fish)), label .. "'s note")
                local side = list[i + 1]
                T.ok(side and side.side and side.noFish, label .. " has an \"or\" row without the fish")
                if side and side.side then
                    T.eq(#fishSteps({ side }, only), 0, label .. "'s \"or\" row needs no fish")
                end
            end
        end
    end
end)

T.test("Cooking with Fishing: fish steps appear, so the check above can see one", function()
    local only = fishOnly(CP.Guides[COOKING])
    local seen = 0
    for _, skill in ipairs(SKILLS) do
        character(skill, { FISHING }, true)
        local found = fishSteps(rows(), only)
        seen = seen + #found
    end
    T.ok(seen > 0, "a fisher's Cooking guide takes fish")
end)

T.test("Cooking without Fishing in buy mode prices fish at the auction house, not by casts", function()
    character(150, nil, false)
    local guide = CP.Guides[COOKING]
    for item in pairs(fishOnly(guide)) do
        local _, how = CP.Pricing.Get(item, guide.items and guide.items[item])
        T.ok(how ~= "fishing" and how ~= "collect", ("fish %d buys at %s"):format(item, tostring(how)))
    end
end)

-- A row as the influence check compares it.
local function sig(row)
    if row.rank then return "rank " .. tostring(row.rank.name) end
    if row.train then return "train at " .. row.train.skill end
    return ("%s%s %d-%d x%.2f"):format(row.side and "or " or "", tostring(row.spell), row.from, row.to, row.crafts or 0)
end

local function sigs(list)
    local out = {}
    for i, row in ipairs(list) do out[i] = sig(row) end
    return table.concat(out, "; ")
end

-- Simulator finding alchemy-horde-collect-influence224/280-s1: Fishing cheapened Stonescale Eel, the
-- Stonescale Oil prep's fish, so Alchemy's plan moved and said nothing. Only Cooking pairs with Fishing.
T.test("a fish is cheap while Fishing levels for Cooking only", function()
    character(280, { FISHING }, true, ALCHEMY)
    local alchemy, cooking = CP.Guides[ALCHEMY].items[STONESCALE_EEL], CP.Guides[COOKING].items[STONESCALE_EEL]
    T.ok(CP.Pricing.FishingFree(), "Fishing 280 levels")
    local effort, how = CP.Pricing.GetCollect(STONESCALE_EEL, alchemy)
    T.eq(how, "collect", "Alchemy costs the eel by casts")
    T.eq(effort, CP.Pricing.Effort(alchemy), "at its own effort")
    if cooking then
        T.eq(select(2, CP.Pricing.GetCollect(STONESCALE_EEL, cooking)), "fishing", "Cooking counts it as nearly free")
    end
end)

T.test("Alchemy 280 with Fishing plans as Alchemy alone", function()
    character(280, nil, true, ALCHEMY)
    local solo = sigs(rows(ALCHEMY))
    character(280, { FISHING }, true, ALCHEMY)
    T.eq(sigs(rows(ALCHEMY)), solo, "the same rows")
end)
