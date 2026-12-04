-- The shared rules (tests/rules/, decision 0009 1.4) exist, see no world, and judge a state handed to
-- them in ctx alone. The play-throughs fire each rule's plant; this file holds the rules to their shape.

-- Decision 0009's table in 1.4: every row's rule.
local TABLE = { "Known", "Knowledge", "Learnable", "Cooldown", "RankPlace", "SplitRows", "RowPoints", "Locked",
                "Causes", "LevelRow", "Tool", "CardNeed", "Colour", "Cloth" }

T.test("every rule in decision 0009's table is a function in the rules' sandbox", function()
    for _, name in ipairs(TABLE) do
        T.eq(type(Rules[name]), "function", "Rules." .. name)
        if type(Rules[name]) == "function" then
            T.ok(getfenv(Rules[name]) == Rules.ENV, "Rules." .. name .. " runs in Rules.ENV")
        end
    end
end)

T.test("a rule that reads or sets a global raises", function()
    local read = setfenv(function() return GameWorld end, Rules.ENV)
    local ok, err = pcall(read)
    T.ok(not ok and tostring(err):find("GameWorld", 1, true) ~= nil, "a read of GameWorld raises: " .. tostring(err))
    local write = setfenv(function() RulesLeak = 1 end, Rules.ENV)
    ok, err = pcall(write)
    T.ok(not ok and rawget(_G, "RulesLeak") == nil, "a global write raises and leaks nothing: " .. tostring(err))
end)

T.test("rankplace judges rows handed in ctx, with no world", function()
    local rank = { rank = { name = "Journeyman", skill = 50, cap = 150 } }
    local early = { spell = 1, recipe = { name = "Early" }, from = 60, to = 80 }
    local late = { spell = 2, recipe = { name = "Late" }, from = 150, to = 170 }
    local bad = Rules.RankPlace({ rows = { rank, early, late } })
    T.eq(#bad, 1, "a rank before a row that starts under its cap fires")
    T.ok(bad[1] and bad[1]:find("needed only at 150", 1, true) ~= nil, tostring(bad[1]))
    local done = { spell = 1, recipe = { name = "Early" }, from = 100, to = 150 }
    T.eq(#Rules.RankPlace({ rows = { done, rank, late } }), 0, "a rank at its cap holds")
end)

T.test("cardneed counts a made material in its raw material's units", function()
    local BOLT, CLOTH, MAKER = 900001, 900002, 900003
    local guide = { items = {}, prep = { [BOLT] = MAKER },
                    recipes = { [MAKER] = { yield = 1, reagents = { { CLOTH, 2 } } } } }
    local need = Rules.CardNeed({ guide = guide, card = { { item = BOLT, have = 0, need = 3 } },
                                  learned = { [MAKER] = true },
                                  count = function(id) return id == CLOTH and 1 or 0 end })
    T.ok(need ~= nil, "the card is short")
    if need then
        T.eq(need.item, BOLT, "the card's material")
        T.eq(need.short, 3, "short by need less have")
        T.eq(need.raw, CLOTH, "the raw material it is made from")
        T.eq(need.rawShort, 5, "three runs of two, less the one held")
    end
end)

T.test("levelrow fires on a level row the character has outgrown", function()
    local row = { from = 1, to = 50, levelGate = { need = 10, have = 5 }, gather = { zone = 12 } }
    local zoneName = function() return "Elwynn Forest" end
    local bad = Rules.LevelRow({ row = row, level = 12, zoneName = zoneName })
    T.eq(#bad, 1, "a level row for level 10 at level 12")
    T.ok(bad[1] and bad[1]:find("Elwynn Forest (12)", 1, true) ~= nil, tostring(bad[1]))
    T.eq(#Rules.LevelRow({ row = row, level = 9, zoneName = zoneName }), 0, "under the gate it holds")
end)

-- Rules.Locked over two looks handed in ctx: a fake addon whose rows are `first`, then `second`, whose
-- route costs its crafts, and whose one rank caps at 150. Returns what the second look reports.
local function lockedLooks(first, second)
    local CURRENT, LATER = 900011, 900012
    local recipes = {
        [CURRENT] = { name = "Current", learn = 1, reagents = {} },
        [LATER] = { name = "Later", learn = 1, reagents = {} },
    }
    local guide = { recipes = recipes, ranks = { { cap = 150 } } }
    local function rowsOf(list)
        local out = {}
        for i, s in ipairs(list) do
            local spell = s[1] == "A" and CURRENT or LATER
            out[i] = { spell = spell, recipe = recipes[spell], from = s[2], to = s[3], crafts = s[4],
                       key = i, planIndex = i, learned = true }
        end
        return out
    end
    local CP = {
        GuideTab = { RowsOf = function(live) return live.rows end },
        Settings = { LIST = {} }, db = {}, charDB = {}, Shared = { ENCHANTING = 333 },
        Guide = { Chance = function() return 1 end },
        VendorWatch = { IsSoldOut = function() return false end },
        Plan = {
            Dropped = {}, BETTER_BY = 0.1,
            RouteCost = function(_, steps, skill)
                local cost, points = 0, 0
                for _, st in ipairs(steps) do
                    cost, points = cost + st.crafts, points + st.to - math.max(st.from, skill)
                end
                return cost, points
            end,
        },
    }
    local st = {}
    local function look(list)
        local live = { guide = guide, plan = {}, prof = { skill = 110 }, rows = rowsOf(list) }
        return Rules.Locked({ CP = CP, line = 164, guide = guide, live = live, st = st, casts = {},
                              held = function() return 0 end })
    end
    look(first)
    return look(second)
end

T.test("locked holds a step cut at a rank cap into parts that make its crafts", function()
    local whole = { { "A", 100, 120, 10 }, { "B", 120, 175, 30 } }
    local bad = lockedLooks(whole, { { "A", 100, 120, 10 }, { "B", 120, 150, 12 }, { "B", 150, 175, 18 } })
    T.eq(#bad, 0, "the cut holds: " .. tostring(bad[1]))
    bad = lockedLooks(whole, { { "A", 100, 120, 10 }, { "B", 120, 150, 12 }, { "B", 150, 175, 19 } })
    T.eq(#bad, 0, "one more craft from rounding each part holds: " .. tostring(bad[1]))
end)

T.test("locked fires on a cut whose parts make more than the step did, or that misses a cap", function()
    local whole = { { "A", 100, 120, 10 }, { "B", 120, 175, 30 } }
    local bad = lockedLooks(whole, { { "A", 100, 120, 10 }, { "B", 120, 150, 12 }, { "B", 150, 175, 30 } })
    T.eq(#bad, 1, "12 + 30 against 30 fires")
    T.ok(bad[1] and bad[1]:find("for less than", 1, true) ~= nil, tostring(bad[1]))
    bad = lockedLooks(whole, { { "A", 100, 120, 10 }, { "B", 120, 140, 12 }, { "B", 140, 175, 18 } })
    T.eq(#bad, 1, "a cut off any rank cap fires")
end)

T.test("locked holds parts cut at a rank cap that rejoin into one step", function()
    local cut = { { "A", 100, 120, 10 }, { "B", 120, 150, 12 }, { "B", 150, 175, 18 } }
    local bad = lockedLooks(cut, { { "A", 100, 120, 10 }, { "B", 120, 175, 30 } })
    T.eq(#bad, 0, "the rejoin holds: " .. tostring(bad[1]))
    bad = lockedLooks(cut, { { "A", 100, 120, 10 }, { "B", 120, 175, 29 } })
    T.eq(#bad, 0, "one craft fewer, the parts' rounding gone, holds: " .. tostring(bad[1]))
end)

T.test("locked fires on a rejoin that makes more than its parts did, or joins off a cap", function()
    local cut = { { "A", 100, 120, 10 }, { "B", 120, 150, 12 }, { "B", 150, 175, 18 } }
    local bad = lockedLooks(cut, { { "A", 100, 120, 10 }, { "B", 120, 175, 31 } })
    T.eq(#bad, 1, "30 crafts rejoined as 31 fires")
    T.ok(bad[1] and bad[1]:find("for less than", 1, true) ~= nil, tostring(bad[1]))
    bad = lockedLooks({ { "A", 100, 120, 10 }, { "B", 120, 140, 12 }, { "B", 140, 175, 18 } },
        { { "A", 100, 120, 10 }, { "B", 120, 175, 30 } })
    T.eq(#bad, 1, "parts joined off any rank cap fire")
end)
