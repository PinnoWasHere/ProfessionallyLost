-- supplement (owner, 2026-11-28): the supplements under the current step
-- (Plan.Supplement). Each look, for the guide's plan:
--   * at most Rules.SUPPLEMENT_MAX, most points first;
--   * each for the current step only: its key starts with that step's saved key;
--   * each a recipe the world says is orange or yellow at the skill, not the step's own, and either known
--     (no fee) or not known and taught now by a trainer that serves the character, at the world's fee;
--   * the held stock it uses is in the world's bags and bank, beyond what every plan still needs plus
--     what the step's crafts its points remove would use of it directly (never more than the needs
--     hold), at every craft count, so stopping partway leaves the step enough (owner, 2026-11-29); and
--     none of it is a material the solve reads as held (prep, craft-only gear, a rare byproduct), so the
--     stock can move no step;
--   * its points end no later than the step's end.
--
-- ctx: CP, line, live (the plan), list (Plan.Supplement's answer), held(item) (bags and bank),
-- known(id) (the world's known recipes), trainable(id, skill) (the world's lowest fee from a trainer that
-- serves the character and teaches it at that skill, nil when none does), colour(id, skill) (the world's colour on the truth's recipe:
-- "orange", "yellow", "green" or "grey", nil when the truth lacks it), needs (Impromptu.Needs's answer).

setfenv(1, Rules.ENV)

-- The crafts of step `cur` (recipe `main`) the needs count from `skill`, less those still left once
-- `pts` points land (counted from the whole skill reached) and never below what later steps keep.
local function freedCrafts(CP, cur, main, skill, pts)
    local from = math.max(skill, cur.from)
    local counted = CP.Guide.Crafts(main, from, cur.to)
    if counted == math.huge then return 0 end
    local reach = skill + pts
    local left = reach >= cur.to - 1e-9 and 0 or CP.Guide.Crafts(main, math.max(from, math.floor(reach + 1e-9)), cur.to)
    local made = cur.first and cur.committed and cur.committed.made or 0
    local keep = math.max(0, CP.Guide.KeepCrafts(main, cur.keep or cur.keepCount) - made)
    return math.max(0, counted - math.max(left, keep))
end

Rules.SUPPLEMENT_MAX = 2   -- owner, 2026-11-28: "at most 2 supplement rows, most points first"

-- @rule[Supplement] self: known, trainable and colour come from the world; the plans' needs, the current step's key and the chances and crafts the step's credit counts from the addon
function Rules.Supplement(ctx)
    local CP, live, list = ctx.CP, ctx.live, ctx.list or {}
    local out = {}
    if #list == 0 then return out end
    if not (live and live.guide and live.plan) then
        out[#out + 1] = ("%d supplements with no plan"):format(#list)
        return out
    end
    local guide, skill = live.guide, live.prof.skill
    if #list > Rules.SUPPLEMENT_MAX then
        out[#out + 1] = ("%d supplements, at most %d"):format(#list, Rules.SUPPLEMENT_MAX)
    end
    local cur
    for _, st in ipairs(live.plan) do
        if st.spell and st.to > skill then cur = st break end
    end
    if not cur then
        out[#out + 1] = "supplements with no current step"
        return out
    end
    local stepKey = CP.Plan.SupplementKey(cur, 0):gsub(">0$", ">")
    local supply = {}
    for _, set in ipairs({ guide.prep or {}, guide.craftOnly or {} }) do
        for item in pairs(set) do supply[item] = true end
    end
    for item, info in pairs(guide.items or {}) do
        if info[5] then supply[item] = true end
    end
    for i, s in ipairs(list) do
        local r = guide.recipes[s.guideID]
        local name = r and r.name or tostring(s.guideID)
        if i > 1 and s.points > list[i - 1].points + 1e-9 then
            out[#out + 1] = ("%s (%.1f points) after one with %.1f: most points first"):format(name, s.points, list[i - 1].points)
        end
        if s.key:sub(1, #stepKey) ~= stepKey then
            out[#out + 1] = ("%s keyed %s, not under the current step %s"):format(name, s.key, stepKey)
        end
        if s.guideID == cur.spell then out[#out + 1] = name .. " is the step's own recipe" end
        local known = ctx.known(s.guideID) or ctx.known(s.spell)
        if known and s.train then
            out[#out + 1] = name .. " is offered to train, but the character knows it"
        elseif not known then
            local fee = ctx.trainable and ctx.trainable(s.guideID, skill)
            if not fee then
                out[#out + 1] = ("%s is offered, but the character doesn't know it and no trainer teaches it at %d"):format(name, skill)
            elseif not s.train then
                out[#out + 1] = name .. " is offered as known, but the character must train it"
            elseif s.train.fee ~= fee then
                out[#out + 1] = ("%s costs %d to train, offered at %d"):format(name, fee, s.train.fee)
            end
        end
        local c = ctx.colour(s.guideID, skill)
        if c and c ~= "orange" and c ~= "yellow" then
            out[#out + 1] = ("%s is %s at %d"):format(name, tostring(c), skill)
        end
        local main = guide.recipes[cur.spell]
        local stepUse = {}
        for _, pair in ipairs(main and main.reagents or {}) do stepUse[pair[1]] = (stepUse[pair[1]] or 0) + pair[2] end
        -- A covered step's saved needs leave out its crafts (Plan.SetCover); the credit counts them all.
        local dropped = 0
        if main and cur.left then
            local all = CP.Guide.Crafts(main, math.max(skill, cur.from), cur.to)
            if all < math.huge then dropped = math.max(0, all - cur.left) end
        end
        for _, u in ipairs(s.uses or {}) do
            local have = ctx.held(u.itemID)
            local need = (ctx.needs[u.itemID] or 0) + dropped * (stepUse[u.itemID] or 0)
            local per, pts, sk = u.count / math.max(1, s.crafts), 0, skill
            for k = 1, s.crafts do
                local p = r and CP.Guide.Chance(r, math.floor(sk)) * (r.ups or 1) or 1
                pts, sk = math.min(pts + p, cur.to - skill), sk + p
                local credit = main and math.min(need, freedCrafts(CP, cur, main, skill, pts) * (stepUse[u.itemID] or 0)) or 0
                if k * per > math.max(0, have - need) + credit + 1e-9 then
                    out[#out + 1] = ("%s uses %d of item %d at craft %d, but only %d of the %d held are beyond the plans' needs and %d more the step's removed crafts use"):format(
                        name, k * per, u.itemID, k, math.max(0, have - need), have, credit)
                    break
                end
            end
            if supply[u.itemID] then
                out[#out + 1] = ("%s uses item %d, which the solve reads as held"):format(name, u.itemID)
            end
        end
        if skill + s.points > cur.to + 1e-6 then
            out[#out + 1] = ("%s claims %.1f points from %d, past the step's end %d"):format(name, s.points, skill, cur.to)
        end
    end
    return out
end
