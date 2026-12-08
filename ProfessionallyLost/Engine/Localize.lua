local _, CP = ...
if CP.stopped then return end

-- Korean patch: recipe and rank names come from the game's own spell names, so a localized
-- client reads them in its own language. The English name stays in `en` for code that matches it.
local function spellName(id)
    if not (C_Spell and C_Spell.GetSpellName) then return nil end
    local ok, name = pcall(C_Spell.GetSpellName, id)
    if ok and type(name) == "string" and name ~= "" and name:find("[\128-\255]") then return name end
    return nil
end

local function localize()
    for _, guide in pairs(CP.Guides or {}) do
        for id, r in pairs(guide.recipes or {}) do
            if type(id) == "number" and type(r) == "table" and r.name and not r.en then
                local n = spellName(id)
                if n then r.en, r.name = r.name, n end
            end
        end
        for _, rk in ipairs(guide.ranks or {}) do
            if type(rk) == "table" and rk.spell and rk.name and not rk.en then
                local n = spellName(rk.spell)
                if n then rk.en, rk.name = rk.name, n end
            end
        end
    end
end

localize()
CP:On("PLAYER_LOGIN", localize)
