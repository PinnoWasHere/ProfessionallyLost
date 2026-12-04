local _, CP = ...
if CP.stopped then return end

-- Profession specializations: which ones a profession offers, which the player holds, the
-- pick the player made in the guide, the step list's specialization rows, and the quest steps a
-- pick adds. Pure logic, so it runs headless. The confirmations and the learn popups are
-- UI/SpecChoice.lua's; the preview window is UI/SpecPreview.lua's.
--
-- A pick changes only the quest steps: its turn-in crafts and a "Turn in and learn" step. The
-- route stays the regular one until the specialization is learned; Prof.SpecKey then replans it.

local Specs = {}
CP.Specs = Specs

-- Every specialization by profession line, in this module's shape: spell, name, group ("main", or
-- "master" for the schools that follow `after`), the skill and level its quest asks, the last quest
-- per side (A, H) and the quest chain per side (`chains`, each quest's turn-ins in `items`).
--
-- Data/Specializations.lua (CP.Specializations) is the source; Specs.All reads it. SEED holds the
-- same spells, quests, skills and levels (client DB2 and classic-db, 2026-12-01) for a build without
-- that file. It has no turn-ins.
Specs.SEED = {
    [164] = {
        { spell = 9788, name = "Armorsmith", group = "main", skill = 200, level = 40, quests = { A = 5283, H = 5301 } },
        { spell = 9787, name = "Weaponsmith", group = "main", skill = 200, level = 40, quests = { A = 5284, H = 5302 } },
        { spell = 17041, name = "Master Axesmith", group = "master", after = 9787 },
        { spell = 17040, name = "Master Hammersmith", group = "master", after = 9787 },
        { spell = 17039, name = "Master Swordsmith", group = "master", after = 9787 },
    },
    [165] = {
        { spell = 10656, name = "Dragonscale Leatherworking", group = "main", skill = 225, level = 40,
          quests = { A = 5141, H = 5145 } },
        { spell = 10658, name = "Elemental Leatherworking", group = "main", skill = 225, level = 40,
          quests = { A = 5144, H = 5146 } },
        { spell = 10660, name = "Tribal Leatherworking", group = "main", skill = 225, level = 40,
          quests = { A = 5143, H = 5148 } },
    },
    [202] = {
        { spell = 20219, name = "Gnomish Engineer", group = "main", skill = 200, level = 30,
          quests = { A = 3641, H = 3643 } },
        { spell = 20222, name = "Goblin Engineer", group = "main", skill = 200, level = 30,
          quests = { A = 3639, H = 3639 } },
    },
}

Specs.GROUPS = { "main", "master" }

-- The specialization row's words.
Specs.AVAILABLE = "Specialization available"
Specs.AT_LEVEL = "quest at level %d"
Specs.PICKED = "Specialization: %s · not learned yet"
Specs.LEARNED = "%s learned"
Specs.TURN_IN = "Turn in and learn %s"
Specs.SEP = " · "

-- CP.Specializations.specs in this module's shape, by line, each list by name. A quest entry with no
-- side serves both.
local function fromData(specs)
    local out = {}
    for spell, s in pairs(specs) do
        local e = { spell = spell, name = s.name, group = s.parent and "master" or "main", after = s.parent,
                    skill = s.skill, level = s.level, quests = {}, chains = {} }
        for _, q in ipairs(s.quests or {}) do
            local chain = q.chain or {}
            for _, side in ipairs(q.side and { q.side } or { "A", "H" }) do
                e.quests[side] = chain[#chain] and chain[#chain].id
                e.chains[side] = chain
            end
        end
        out[s.line] = out[s.line] or {}
        table.insert(out[s.line], e)
    end
    for _, list in pairs(out) do
        table.sort(list, function(a, b) return a.name < b.name end)
    end
    return out
end

local built, builtFrom

-- Every specialization, line -> list: the data file's, else SEED.
function Specs.All()
    local data = rawget(CP, "Specializations")
    local specs = type(data) == "table" and data.specs
    if type(specs) ~= "table" then return Specs.SEED end
    if builtFrom ~= specs then built, builtFrom = fromData(specs), specs end
    return built
end

-- Profession `line`'s specializations.
function Specs.List(line)
    return Specs.All()[line] or {}
end

-- What `e`'s quest chain for the player's side asks to turn in, { item, count } in order, each item
-- once.
function Specs.TurnIns(e)
    local side = CP.Sourcing.Side()
    local chain = e.chains and side and e.chains[side] or {}
    local out, at = {}, {}
    for _, q in ipairs(chain) do
        for _, pair in ipairs(q.items or {}) do
            local i = at[pair[1]]
            if i then
                out[i][2] = out[i][2] + pair[2]
            else
                out[#out + 1] = { pair[1], pair[2] }
                at[pair[1]] = #out
            end
        end
    end
    return out
end

-- The specialization of spell `spell` and its profession line, or nil.
function Specs.Info(spell)
    local data = Specs.All()
    for line, list in pairs(data) do
        for _, e in ipairs(list) do
            if e.spell == spell then return e, line end
        end
    end
    return nil
end

-- Group `group`'s specializations of `line`.
function Specs.InGroup(line, group)
    local out = {}
    for _, e in ipairs(Specs.List(line)) do
        if (e.group or "main") == group then out[#out + 1] = e end
    end
    return out
end

-- The lowest of `field` across `list`, or nil when none says.
local function lowest(list, field)
    local low
    for _, e in ipairs(list) do
        local v = e[field]
        if type(v) == "number" and (not low or v < low) then low = v end
    end
    return low
end

-- The skill where group `group` of `line` opens: its quests' lowest skill. A group whose
-- quests name no skill (the master schools) opens at the main group's point.
function Specs.Point(line, group)
    local list = Specs.InGroup(line, group or "main")
    return lowest(list, "skill") or (group ~= "main" and lowest(Specs.InGroup(line, "main"), "skill")) or nil
end

-- The lowest level a quest of group `group` asks, or nil when none says.
function Specs.Level(line, group)
    return lowest(Specs.InGroup(line, group), "level")
end

-- The specialization of group `group` the player holds, or nil.
function Specs.Held(line, group)
    for _, e in ipairs(Specs.InGroup(line, group)) do
        if CP.Professions.Holds(e.spell) then return e end
    end
    return nil
end

-- The specializations of `line` the player holds, main first.
function Specs.Learned(line)
    local out = {}
    for _, group in ipairs(Specs.GROUPS) do
        local e = Specs.Held(line, group)
        if e then out[#out + 1] = e end
    end
    return out
end

-- The guide header's line under the profession name: the learned specializations, never a pick.
function Specs.HeaderText(line)
    local names = {}
    for _, e in ipairs(Specs.Learned(line)) do names[#names + 1] = e.name end
    if #names == 0 then return nil end
    return table.concat(names, Specs.SEP)
end

-- Picks ----------------------------------------------------------------------------

-- The character's picks: charDB.specPicks[line][group] = spell.
local function picks(line, make)
    local db = CP.charDB
    if not db then return nil end
    if make then
        db.specPicks = db.specPicks or {}
        db.specPicks[line] = db.specPicks[line] or {}
    end
    return db.specPicks and db.specPicks[line]
end

-- The picked specialization of group `group`, or nil. A pick the data no longer holds reads as none.
function Specs.Picked(line, group)
    local set = picks(line)
    local spell = set and set[group]
    if not spell then return nil end
    for _, e in ipairs(Specs.InGroup(line, group)) do
        if e.spell == spell then return e end
    end
    return nil
end

-- Saves spell `spell` as group `group`'s pick (nil clears it).
function Specs.SetPick(line, group, spell)
    local set = picks(line, spell ~= nil)
    if set then set[group] = spell end
end

-- The step list's row -------------------------------------------------------------

-- True when group `group` of `line` has specializations to offer: for the master schools, once
-- the specialization they follow is held.
function Specs.Offered(line, group)
    local list = Specs.InGroup(line, group)
    if #list == 0 then return false end
    for _, e in ipairs(list) do
        if e.after and not CP.Professions.Holds(e.after) then return false end
    end
    return true
end

-- True when group `group` of `line` is open at skill `skill`: offered, and at or past its point.
function Specs.Open(line, group, skill)
    if not Specs.Offered(line, group) then return false end
    local point = Specs.Point(line, group)
    return point == nil or (skill or 0) >= point
end

-- The step list's specialization rows for `line` at skill `skill`, one per offered group at any
-- skill: { specRow, key, line, group, state, text, entry, at }. `at` is the group's point, or the
-- player's skill once past it. A learned specialization wins over the pick.
function Specs.Rows(line, skill)
    local out = {}
    for _, group in ipairs(Specs.GROUPS) do
        if Specs.Offered(line, group) then
            local held, picked = Specs.Held(line, group), Specs.Picked(line, group)
            local state, text, entry
            if held then
                state, text, entry = "learned", Specs.LEARNED:format(held.name), held
            elseif picked then
                state, text, entry = "picked", Specs.PICKED:format(picked.name), picked
            else
                state, text = "available", Specs.AVAILABLE
            end
            out[#out + 1] = { specRow = true, key = ("specrow:%d:%s"):format(line, group), line = line,
                              group = group, state = state, text = text, entry = entry,
                              at = math.max(Specs.Point(line, group) or skill or 0, skill or 0) }
        end
    end
    return out
end

-- The data file's table `name` (specs, npcs, foci, factions), or an empty one.
function Specs.Table(name)
    local data = rawget(CP, "Specializations")
    return type(data) == "table" and type(data[name]) == "table" and data[name] or {}
end

-- `e`'s recipes from the data file, recipe spell -> recipe; empty without it.
function Specs.Recipes(e)
    local d = e and Specs.Table("specs")[e.spell]
    return d and d.recipes or {}
end

-- The tab name of `e`: its name without the profession's word or "Master".
function Specs.Short(e)
    local name = e.name:gsub("^Master ", "")
    return (name:gsub(" Leatherworking$", ""):gsub(" Engineer$", ""))
end

-- True when a trainer teaches recipe `r`.
function Specs.Trained(r)
    for _, s in ipairs(r.sources or {}) do
        if s.kind == "trainer" then return true end
    end
    return false
end

-- `e`'s recipes that make an item, { recipe, r, item, spec } in learn order, then name, those a
-- trainer teaches when `trained`, else the rest.
local function itemsOf(e, trained)
    local out = {}
    for id, r in pairs(Specs.Recipes(e)) do
        if r.makes and Specs.Trained(r) == trained then
            out[#out + 1] = { recipe = id, r = r, item = r.makes, spec = e }
        end
    end
    table.sort(out, function(a, b)
        if (a.r.learn or 0) ~= (b.r.learn or 0) then return (a.r.learn or 0) < (b.r.learn or 0) end
        if a.r.name ~= b.r.name then return a.r.name < b.r.name end
        return a.recipe < b.recipe
    end)
    return out
end

Specs.FROM_TRAINER = "From the %s trainer"
Specs.PATTERNS = "Patterns"
Specs.MASTER = "Master schools"

-- The preview's sections for `e` of profession `line`, in order: { key, title, items }, and for
-- the master schools that follow `e`, { key, title, schools = { { entry, items } } }. An empty
-- section is left out.
function Specs.Sections(line, e)
    local out = {}
    local trainer, patterns = itemsOf(e, true), itemsOf(e, false)
    if #trainer > 0 then
        out[#out + 1] = { key = "trainer", title = Specs.FROM_TRAINER:format(Specs.Short(e)), items = trainer }
    end
    if #patterns > 0 then out[#out + 1] = { key = "patterns", title = Specs.PATTERNS, items = patterns } end
    local schools = {}
    for _, m in ipairs(Specs.List(line)) do
        if m.after == e.spell then
            local items = itemsOf(m, true)
            for _, it in ipairs(itemsOf(m, false)) do items[#items + 1] = it end
            if #items > 0 then schools[#schools + 1] = { entry = m, items = items } end
        end
    end
    if #schools > 0 then out[#out + 1] = { key = "master", title = Specs.MASTER, schools = schools } end
    return out
end

-- The last quest of `e`'s chain for the player's side, { id, name, npcs, items }, or nil.
function Specs.Quest(e)
    local side = CP.Sourcing.Side()
    local chain = e.chains and side and e.chains[side]
    return chain and chain[#chain] or nil
end

-- Quest steps ---------------------------------------------------------------------

-- The guide recipe that makes `item`, or nil; the lowest spell id when several do.
local function maker(guide, item)
    local best
    for id, r in pairs(guide.recipes or {}) do
        if r.makes == item and (not best or id < best) then best = id end
    end
    return best
end

-- Skill points `crafts` crafts of `recipe` give from `from`, by each craft's chance; none once grey.
function Specs.Ups(recipe, from, crafts)
    local s = from
    for _ = 1, crafts do
        local p = CP.Guide.Chance(recipe, math.floor(s))
        if p <= 0 then break end
        s = s + p * math.max(1, recipe.ups or 1)
    end
    return math.floor(s - from)
end

-- The quest steps for `live`'s picks not yet learned, each group's at its point (or the player's
-- skill, once past it): the turn-in crafts the bags, bank and mail don't cover yet, then "Turn in
-- and learn <name>". A grey turn-in is still a step, since the quest asks for it.
function Specs.QuestRows(live)
    local p, guide = live and live.prof, live and live.guide
    if not (p and guide) then return {} end
    local out = {}
    local alias, learned = live.alias or {}, live.learned or {}
    local craftable = {}
    for _, r in ipairs(live.recipes or {}) do craftable[r.id] = r.craftable end
    for _, group in ipairs(Specs.GROUPS) do
        local e = Specs.Open(p.id, group, p.skill) and not Specs.Held(p.id, group) and Specs.Picked(p.id, group)
        if e then
            local at = math.max(Specs.Point(p.id, group) or p.skill, p.skill)
            for _, pair in ipairs(Specs.TurnIns(e)) do
                local id = maker(guide, pair[1])
                local r = id and guide.recipes[id]
                local short = pair[2] - CP.Purchases.Have(pair[1])
                if r and short > 0 then
                    local crafts = math.ceil(short / (r.yield or 1))
                    local live_id = alias[id] or id
                    out[#out + 1] = {
                        key = ("spec:%d:%d"):format(e.spell, id), turnin = e, spell = id, recipe = r,
                        from = at, to = at + Specs.Ups(r, at, crafts), crafts = crafts,
                        learned = learned[live_id] == true, craftable = craftable[live_id] or 0,
                    }
                end
            end
            out[#out + 1] = { key = "spec:" .. e.spell, specQuest = e, at = at }
        end
    end
    return out
end

-- The turn-in craft rows of Specs.QuestRows.
function Specs.QuestCrafts(live)
    local out = {}
    for _, row in ipairs(Specs.QuestRows(live)) do
        if row.turnin then out[#out + 1] = row end
    end
    return out
end

-- The "Turn in and learn" row of Specs.QuestRows (`extra`, read when nil) that is `live`'s current
-- step: no turn-in craft is left, the bags, bank and mail hold every turn-in, and the level allows the
-- quest. Nil while the route leads, so the guide never waits on a quest the player can't hand in.
function Specs.Ready(live, extra)
    for _, q in ipairs(extra or Specs.QuestRows(live)) do
        if q.turnin then return nil end
        if q.specQuest then
            local e = q.specQuest
            local turnins = Specs.TurnIns(e)
            if #turnins == 0 then return nil end
            for _, pair in ipairs(turnins) do
                if CP.Purchases.Have(pair[1]) < pair[2] then return nil end
            end
            local level = CP.Guide.PlayerLevel()
            if e.level and level and level < e.level then return nil end
            return q
        end
    end
    return nil
end

-- `live`'s plan with the turn-in crafts ahead of its steps, as plan steps (`quest` the
-- specialization, `left` the crafts). Next up, the All mode card, the launcher and the saved needs
-- read their current step from it, so they name the turn-in the step list leads with.
function Specs.Lead(live)
    local plan = live and live.plan
    local crafts = plan and Specs.QuestCrafts(live) or {}
    if #crafts == 0 then return plan end
    local out = {}
    for _, row in ipairs(crafts) do
        out[#out + 1] = { spell = row.spell, from = row.from, to = row.to, crafts = row.crafts, left = row.crafts,
                          quest = row.turnin.spell }
    end
    for _, st in ipairs(plan) do out[#out + 1] = st end
    return out
end

-- What the quest steps of `line` hang on, as one string: each pick and what is held of its turn-ins.
function Specs.QuestKey(line)
    local parts = {}
    for _, group in ipairs(Specs.GROUPS) do
        local e = Specs.Picked(line, group)
        if e then
            parts[#parts + 1] = e.spell
            for _, pair in ipairs(Specs.TurnIns(e)) do
                parts[#parts + 1] = pair[1] .. "x" .. CP.Purchases.Have(pair[1])
            end
        end
    end
    return table.concat(parts, ",")
end

-- Where a row stands on the skill line, for placing the quest steps and the specialization rows.
local function rowAt(row)
    if row.side or row.supplement then return nil end
    if row.specQuest then return row.at end
    if row.rank or row.train then return row.at or (row.rank or row.train).skill end
    return row.from
end
Specs.RowAt = rowAt

-- `rows` with the specialization rows for `line` at `skill` (Specs.Rows), each before the first
-- row at or past its skill.
function Specs.WithRows(line, skill, rows)
    local extra = Specs.Rows(line, skill)
    if #extra == 0 then return rows end
    local out, i = {}, 1
    for _, row in ipairs(rows) do
        local here = rowAt(row)
        while extra[i] and here and here >= extra[i].at do
            out[#out + 1] = extra[i]
            i = i + 1
        end
        out[#out + 1] = row
    end
    for j = i, #extra do out[#out + 1] = extra[j] end
    return out
end

-- `live`'s quest steps as rows: the trainer visits and patterns the turn-in crafts' made materials
-- ask (Guide.WithStops; the route's own rows hold its ranks), the crafts, then the learn steps.
-- The first craft is the current step unless `capped`: the rank comes first then.
local function questBlock(live, extra, capped)
    local crafts, out = {}, {}
    for _, q in ipairs(extra) do
        if q.turnin then crafts[#crafts + 1] = q end
    end
    if #crafts > 0 then
        local p = live.prof
        for _, row in ipairs(CP.Guide.WithStops(live.guide, crafts, live.learned or {}, p.skill, p.max)) do
            if row.train then
                row.key = ("spec:%d:%s"):format(crafts[1].turnin.spell, row.key)
                row.questStop = crafts[1].turnin
                out[#out + 1] = row
            elseif row.turnin then
                out[#out + 1] = row
            end
        end
        crafts[1].current = not capped or nil
    end
    for _, q in ipairs(extra) do
        if q.specQuest then out[#out + 1] = q end
    end
    return out, #crafts > 0 and not capped
end

-- `rows` with `live`'s quest steps placed before the first row at or past their skill, and never
-- after the current step: the quest is open now. While a turn-in craft leads, it is the current step.
-- Once the learn step is ready (Specs.Ready), it heads the list as the current step.
-- A skill at its cap greys the turn-ins, so the quest steps follow the rank that lifts it, and the
-- route keeps the current step until that rank is learned.
function Specs.WithQuest(live, rows)
    local extra = Specs.QuestRows(live)
    if #extra == 0 then return rows end
    local capRow
    for _, row in ipairs(rows) do
        if row.rank and row.capped then capRow = row end
    end
    local block, leads = questBlock(live, extra, capRow ~= nil)
    local ready = Specs.Ready(live, extra)
    local out, placed = {}, false
    if ready then
        ready.current, leads = true, true
        for _, q in ipairs(block) do out[#out + 1] = q end
        placed = true
    end
    local at = extra[#extra].at
    local waiting = capRow
    for _, row in ipairs(rows) do
        local here = rowAt(row)
        local step = row.spell and row.recipe and not row.side and not (row.rank or row.train)
        if not (placed or waiting) and ((here and here >= at) or step) then
            for _, q in ipairs(block) do out[#out + 1] = q end
            placed = true
        end
        if leads and row.current then row.current = nil end
        out[#out + 1] = row
        if row == waiting then waiting = nil end
    end
    if not placed then
        for _, q in ipairs(block) do out[#out + 1] = q end
    end
    return out
end
