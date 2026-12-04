-- A rank the character's level can't train yet cuts the step at its cap (hotfix 1.10.2). Player's
-- report: Blacksmithing 140 at level 10, Green Iron Bracers shown as one step through 175 with
-- materials to 175, while Expert Blacksmithing (cap 150) needs level 20. The rank rode the trainer
-- visit at 140, so nothing cut the step at 150.

local CP = ProfLost
local G, GT = CP.Guide, CP.GuideTab
local BS, BRACERS, ENCHANTING = 164, 3501, 333

-- Every trainer recipe below 140: Green Iron Bracers (learn 140) is still to train.
local function known()
    local out = {}
    for id, r in pairs(CP.Guides[BS].recipes) do
        if (r.src == "trainer" or r.src == "auto") and (r.learn or 1) < 140 then out[#out + 1] = id end
    end
    return out
end

-- Blacksmithing at `skill` (140) and character `level`. `enchanting`: Enchanting 1 too, its window
-- opened first, so the plan has a plain twin (the coupling's comparison).
local function scene(level, skill, enchanting)
    MapWorld.begin({ zone = 1411, level = level, side = "Horde" })
    local profs = { [BS] = { rank = skill or 140, max = 150, known = known() } }
    if enchanting then profs[ENCHANTING] = { rank = 1, max = 75 } end
    CraftWorld.begin({ professions = profs })
    World.set(CP.charDB, "committed", nil)
    World.set(CP.charDB, "lastPlan", nil)
    if enchanting then
        World.set(CP.db, "collect", true)
        CraftWorld.Open(ENCHANTING)
        T.advance(1)
        CP.Plan.Current()
        CraftWorld.Close()
        T.advance(1)
    end
    CraftWorld.Open(BS)
    T.advance(0.5)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    return GT.ui.rows, GT.ui.details
end

local function layout(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.rank then
            out[#out + 1] = "rank " .. row.rank.name .. " @" .. row.at
        elseif row.train then
            out[#out + 1] = "train " .. row.train.skill
        elseif row.spell and not row.side then
            out[#out + 1] = ("%s %d-%d%s"):format(row.recipe.name, row.from, row.to, row.current and " current" or "")
        end
    end
    return table.concat(out, "; ")
end

local function rowIndex(rows, test)
    for i, row in ipairs(rows) do
        if test(row) then return i end
    end
end

local function firstStep(plan)
    for _, st in ipairs(plan) do
        if st.spell then return st end
    end
end

T.test("level 10: the current step stops at 150 and Expert stands at the cap", function()
    local rows = scene(10)
    local text = layout(rows)
    local live = CP.Plan.Current()
    local st = firstStep(live.plan)
    T.eq({ st.spell, st.from, st.to }, { BRACERS, 140, 150 }, "the plan's current step: " .. text)
    T.ok(text:find("Green Iron Bracers 140-150 current; rank Expert Blacksmithing @150; Green Iron Bracers 150-", 1, true) ~= nil, text)

    -- Its crafts, and so its materials, reach only the cap.
    local want = G.Crafts(CP.Guides[BS].recipes[BRACERS], 140, 150)
    local cur = rows[rowIndex(rows, function(r) return r.current end)]
    T.eq(cur.crafts, want, "the row's crafts")
    local next = CP.Gather.NextStep(CP.Guides[BS], { skill = 140, max = 150 }, live.plan, live.learned)
    T.eq({ next.to, next.crafts }, { 150, want }, "Gathering's next step")
    T.eq(GT.Selected(live, false).to, 150, "the Buy row")
    CraftWorld.Close()
end)

T.test("level 10: the rank row reads its level and the rows after it are dimmed", function()
    local rows = scene(10)
    local i = rowIndex(rows, function(r) return r.rank and r.rank.name == "Expert Blacksmithing" end)
    local rank = rows[i]
    T.eq(rank.levelShort and rank.levelShort.need, 20)
    T.eq(select(3, GT.RowTexts(rank)), "level 20", "its right-hand word")
    for j = 1, i do T.ok(not rows[j].levelLocked, "row " .. j .. " before it is not dimmed") end
    for j = i + 1, #rows do T.ok(rows[j].levelLocked, "row " .. j .. " after it is dimmed") end

    local btn = CreateFrame("Button")
    GT.PaintRow(btn, rows[i - 1])
    for _, fs in ipairs({ btn.name, btn.info, btn.range }) do
        World.set(fs, "SetAlpha", function(self, a) self.alpha = a end)
    end
    GT.PaintRow(btn, rows[i + 1])
    T.eq({ btn.name.alpha, btn.info.alpha, btn.range.alpha }, { CP.Style.UNLEARNED_ALPHA, CP.Style.UNLEARNED_ALPHA,
        CP.Style.UNLEARNED_ALPHA }, "a row after it")
    GT.PaintRow(btn, rows[i - 1])
    -- Its recipe is still to train, so only its range is dimmed, as for any unlearned recipe.
    T.eq({ btn.name.alpha, btn.info.alpha }, { 1, 1 }, "the current row stays bright")
    CraftWorld.Close()
end)

T.test("level 20: Expert rides the visit at 140 and the step stays whole", function()
    local rows = scene(20)
    local text = layout(rows)
    T.ok(text:find("rank Expert Blacksmithing @140; train 140; Green Iron Bracers 140-175 current", 1, true) == 1, text)
    local rank = rows[rowIndex(rows, function(r) return r.rank ~= nil end)]
    T.eq(rank.levelShort, nil)
    T.eq(select(3, GT.RowTexts(rank)), G.RankTag(rank.rank), "the fee, not a level")
    for _, row in ipairs(rows) do T.ok(not row.levelLocked, "nothing dimmed") end
    CraftWorld.Close()
end)

T.test("a plan saved at level 20 is cut at 150 once the level is short", function()
    scene(20, 140, true)
    local whole = firstStep(CP.Plan.Current().plan)
    T.ok(whole.from == 140 and whole.to > 150, ("saved whole: %d-%d"):format(whole.from, whole.to))
    MapWorld.SetLevel(10)
    CP.Plan.Invalidate()
    CP.Panel:Refresh()
    T.advance(0.3)
    local live = CP.Plan.Current()
    local st = firstStep(live.plan)
    T.eq({ st.from, st.to }, { 140, 150 }, layout(GT.ui.rows))
    T.eq(CP.Plan.StepCrafts(st), G.Crafts(CP.Guides[BS].recipes[BRACERS], 140, 150), "its crafts from the skill")
    local c = CP.Plan.Committed(BS)
    T.eq({ c.steps[1][1], c.steps[1][2] }, { 140, 150 }, "the saved plan holds the cut")
    T.ok(c.plain ~= nil, "a plain twin is saved")
    T.eq(c.plain and c.plain[1][2], 150, "its plain twin too, so no row reads as changed by a coupling")
    CraftWorld.Close()
end)

T.test("only the rank at the player's cap waits on the level", function()
    local ranks = CP.Guides[BS].ranks
    local expert, artisan = ranks[2], ranks[3]
    T.eq(G.LevelLocked(expert, 150, 10), true, "Expert at cap 150, level 10")
    T.eq(G.LevelLocked(expert, 150, 20), false, "level 20")
    T.eq(G.LevelLocked(expert, 150, nil), false, "level unknown")
    T.eq(G.LevelLocked(artisan, 150, 10), false, "Artisan is not the cap yet")
    T.eq(G.LevelLocked(artisan, 225, 30), true, "Artisan at cap 225, level 30")
end)

T.test("Plan.CutLevelCaps cuts only at the caps the level can't train past", function()
    local guide = CP.Guides[BS]
    local steps = { { 120, 175, BRACERS, nil, 40, 3, { "x" }, 4000, 40 } }
    T.eq(CP.Plan.CutLevelCaps(guide, steps, 120, 150, 20), steps, "level 20: whole")
    T.eq(CP.Plan.CutLevelCaps(guide, steps, 120, 225, 10), steps, "Expert trained: whole")
    local out = CP.Plan.CutLevelCaps(guide, steps, 140, 150, 10)
    local r = guide.recipes[BRACERS]
    T.eq(#out, 2)
    T.eq({ out[1][1], out[1][2], out[1][5], out[1][6] }, { 120, 150, G.Crafts(r, 140, 150), 3 }, "the part to the cap, from the skill, makes the keeps")
    T.eq({ out[2][1], out[2][2], out[2][5], out[2][6] }, { 150, 175, G.Crafts(r, 150, 175), nil }, "the part past it keeps none")
end)

-- The Whirring Bronze Gizmo shape: later steps keep more of the product than the points need, so the
-- step's count is its keeps. The two parts together make what the whole step made.
T.test("Plan.CutLevelCaps splits a step's keeps between its parts", function()
    local guide = CP.Guides[BS]
    local r = guide.recipes[BRACERS]
    local whole = 50
    T.ok(whole > G.Crafts(r, 140, 175), "the keeps drive the step's count")
    local old = { 140, 175, BRACERS, nil, G.Crafts(r, 140, 175), whole, { "x" }, 5000, whole }
    local out = CP.Plan.CutLevelCaps(guide, { old }, 140, 150, 10)
    T.eq(#out, 2)
    local head, tail = out[1], out[2]

    -- Each part's count as its row reads it: the saved count, at least what it keeps.
    local function shown(f) return math.max(f[9] or 0, G.KeepCrafts(r, f[6])) end
    local made = shown(head) + shown(tail)
    T.ok(made >= whole and made <= whole + 1, ("head %d + tail %d against %d"):format(shown(head), shown(tail), whole))
    T.eq((head[6] or 0) + (tail[6] or 0), whole, "the keeps add up")

    -- Materials: the parts ask for no more than the whole step did.
    for _, pair in ipairs(r.reagents) do
        T.ok(pair[2] * made <= pair[2] * (whole + 1), ("reagent %d"):format(pair[1]))
        T.ok(pair[2] * shown(tail) <= pair[2] * (whole - shown(head) + 1), ("reagent %d past the cap"):format(pair[1]))
    end
end)

T.test("at the locked cap the card names the rank and the level it needs", function()
    local _, d = scene(10, 150)
    local status = tostring(d.status:GetText())
    T.ok(status:find("Skill capped at 150. Expert Blacksmithing needs level 20 (you're 10).", 1, true) == 1, status)
    T.eq(d.title:GetText(), "Train Expert Blacksmithing")
    CraftWorld.Close()
end)
