-- supplement (owner, 2026-11-28): the supplements under the current step
-- (Plan.Supplement). Each look, for the guide's plan:
--   * at most Rules.SUPPLEMENT_MAX, most points first;
--   * each for the current step only: its key starts with that step's saved key;
--   * each a recipe the world says is orange or yellow at the skill, not the step's own, and either known
--     (no fee) or not known and taught now by a trainer that serves the character, at the world's fee;
--   * the held stock it uses is in the world's bags and bank, beyond what every plan still needs, and
--     none of it is a material the solve reads as held (prep, craft-only gear, a rare byproduct), so the
--     stock can move no step;
--   * its points end no later than the step's end.
--
-- ctx: CP, line, live (the plan), list (Plan.Supplement's answer), held(item) (bags and bank),
-- known(id) (the world's known recipes), trainable(id, skill) (the world's lowest fee from a trainer that
-- serves the character and teaches it at that skill, nil when none does), colour(id, skill) (the world's colour on the truth's recipe:
-- "orange", "yellow", "green" or "grey", nil when the truth lacks it), needs (Impromptu.Needs's answer).

setfenv(1, Rules.ENV)

Rules.SUPPLEMENT_MAX = 2   -- owner, 2026-11-28: "at most 2 supplement rows, most points first"

-- @rule[Supplement] self: known, trainable and colour come from the world, the plans' needs and the current step's key from the addon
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
        for _, u in ipairs(s.uses or {}) do
            local have, need = ctx.held(u.itemID), ctx.needs[u.itemID] or 0
            if have - need < u.count then
                out[#out + 1] = ("%s uses %d of item %d, but only %d of the %d held are beyond the plans' needs"):format(
                    name, u.count, u.itemID, math.max(0, have - need), have)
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
