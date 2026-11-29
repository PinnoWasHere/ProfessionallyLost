-- A Skill-ups row's "skill N" is the skill a target needs. A beast's need is
-- Gather.CorpseSkill of its level, so a row for beasts of several levels names the need of
-- the highest level the player can skin, never the player's own skill.

local CP = ProfLost
local G, GL = CP.Gather, CP.GatherList
local SKIN = 393
local BARRENS = 1413

local function beasts(lo, hi)
    return { kind = "mob", name = "Test beast", minLevel = lo, maxLevel = hi,
             req = G.CorpseSkill(lo), reqHi = G.CorpseSkill(hi), spawns = 1 }
end

T.test("beasts of levels 20 to 25 at skill 112: the level 22 beast's 110", function()
    local t = beasts(20, 25)
    T.eq(G.TargetReq(t, 112), 110)
    T.eq(G.TargetReq(t, 100), 100, "at the lowest need")
    T.eq(G.TargetReq(t, 124), 120)
    T.eq(G.TargetReq(t, 130), 125, "above them all: the highest need")
    T.eq(G.TargetReq(t, 99), nil, "below them all: none")
end)

T.test("beasts of levels 12 to 18 at skill 47: the level 14 beast's 40", function()
    local t = beasts(12, 18)
    T.eq(G.TargetReq(t, 47), 40)
    T.eq(G.TargetReq(t, 19), nil)
end)

T.test("beasts of level 10 and below need 1", function()
    T.eq(G.TargetReq(beasts(5, 10), 30), 1)
    T.eq(G.TargetReq(beasts(5, 13), 25), 20, "the level 12 beast")
end)

T.test("a node's need is its own", function()
    T.eq(G.TargetReq({ kind = "node", req = 75, reqHi = 75 }, 112), 75)
    T.eq(G.TargetReq({ kind = "node", req = 75, reqHi = 75 }, 74), nil)
end)

T.test("every Barrens Skinning skill-up names a need one of its beasts has", function()
    MapWorld.begin({ zone = BARRENS, level = 20, side = "Horde" })
    local seen = 0
    for rank = 1, 300 do
        for _, s in ipairs(GL.SkillUps(BARRENS, SKIN, rank)) do
            local t, hit = s.target, false
            for level = t.minLevel, t.maxLevel do
                if G.CorpseSkill(level) == s.req then hit = true end
            end
            T.ok(hit and s.req <= rank, ("%s at %d: skill %d"):format(t.name, rank, s.req))
            seen = seen + 1
        end
    end
    T.ok(seen > 0, "the Barrens has beasts to skin")
end)
