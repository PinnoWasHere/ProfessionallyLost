-- The specialization row's look (owner, 2026-12-02): its name in ProfLost's gradient; while it reads
-- "Specialization available" a soft light runs across it every few seconds through Daylight UI's
-- Motion.Sweep, and once more on hover; never once picked or learned, with Daylight UI's motion off,
-- in combat, or without Daylight UI. The card's link always wears its hover look.

local CP = ProfLost
local LW = 165
local DUROTAR = 1411
local ELEMENTAL, TRIBAL = 10658, 10660
local Specs, GT, S = CP.Specs, CP.GuideTab, CP.Style

local held

-- A Horde Leatherworker at 225 holding `spells`. `dui` is DaylightWorld's spec, or false for none.
local function scene(spells, dui)
    held = {}
    for _, s in ipairs(spells or {}) do held[s] = true end
    Visual.begin()
    MapWorld.begin({ zone = DUROTAR, level = 60, side = "Horde" })
    if dui ~= false then DaylightWorld.begin(dui or { plugin = true, motion = true }) end
    CraftWorld.begin({ professions = { [LW] = { rank = 225, max = 300 } } })
    World.set(CP.db, "windowClosed", nil)
    World.set(CP.charDB, "guideMode", "one")
    World.patch("C_SpellBook.IsSpellKnown", function(id) return held[id] == true end)
    World.patch("IsPlayerSpell", function(id) return held[id] == true end)
    Specs.Forget()
    World.onEnd(function()
        Specs.Forget()
        CraftWorld.Close()
    end)
    T.fire("PLAYER_ENTERING_WORLD", false, false)
    T.fire("SPELLS_CHANGED")
end

-- A step row button drawn for the main group's specialization row now.
local function rowButton()
    local row = Specs.Rows(LW, 225)[1]
    local btn = CreateFrame("Button", nil, UIParent)
    btn:SetSize(300, 20)
    GT.InitRow(btn, row)
    World.onEnd(function() S.Shine(btn, btn.name, false) end)
    return btn, row
end

local function sweeps() return DaylightWorld.state and #DaylightWorld.state.sweeps or 0 end

-- The gradient -----------------------------------------------------------------------------

T.test("the row's name is in ProfLost's gradient, as the Buy for guide label", function()
    scene()
    local btn, row = rowButton()
    T.eq(row.state, "available")
    T.eq(btn.name:GetText(), CP.Gradient("Specialization available"))
    Specs.SetPick(LW, "main", TRIBAL)
    World.onEnd(function() Specs.SetPick(LW, "main", nil) end)
    btn, row = rowButton()
    T.eq(btn.name:GetText(), CP.Gradient(Specs.PICKED:format("Tribal Leatherworking")), "picked too")
end)

-- The shine -------------------------------------------------------------------------------

T.test("while available a light runs across the name every few seconds and once on hover", function()
    scene()
    local btn = rowButton()
    T.eq(S.Shining(), true, "the ticker runs")
    T.eq(sweeps(), 0)
    T.advance(S.SHINE.every + 0.1)
    T.eq(sweeps(), 1, "one light a period")
    local run = DaylightWorld.state.sweeps[1]
    T.eq(run.tex, btn.shine.tex)
    T.eq(run.over, btn.shine.over)
    T.eq(run.tex.file, S.Media("glow.png"), "Daylight UI's glow")
    T.eq(run.opts.dur, S.SHINE.dur)
    T.advance(S.SHINE.every)
    T.eq(sweeps(), 2)
    btn:GetScript("OnEnter")(btn)
    T.eq(sweeps(), 3, "one more on hover")
end)

T.test("picked or learned, the row never shines", function()
    scene()
    Specs.SetPick(LW, "main", TRIBAL)
    World.onEnd(function() Specs.SetPick(LW, "main", nil) end)
    local btn, row = rowButton()
    T.eq(row.state, "picked")
    T.advance(S.SHINE.every * 2 + 0.1)
    btn:GetScript("OnEnter")(btn)
    T.eq(sweeps(), 0, "picked")
    T.eq(S.Shining(), false)

    scene({ ELEMENTAL })
    btn, row = rowButton()
    T.eq(row.state, "learned")
    T.advance(S.SHINE.every * 2 + 0.1)
    btn:GetScript("OnEnter")(btn)
    T.eq(sweeps(), 0, "learned")
end)

T.test("a row reused for a pick stops shining", function()
    scene()
    local btn = rowButton()
    Specs.SetPick(LW, "main", TRIBAL)
    World.onEnd(function() Specs.SetPick(LW, "main", nil) end)
    GT.InitRow(btn, Specs.Rows(LW, 225)[1])
    T.eq(S.Shining(), false, "no shining row is left")
    T.advance(S.SHINE.every + 0.1)
    T.eq(sweeps(), 0)
end)

T.test("no light with Daylight UI's motion off, in combat, or without its Motion", function()
    scene()
    DaylightWorld.state.motionOn = false
    local btn = rowButton()
    T.advance(S.SHINE.every + 0.1)
    btn:GetScript("OnEnter")(btn)
    T.eq(sweeps(), 0, "motion off")
    T.eq(S.Shining(), false, "and the ticker stops")

    DaylightWorld.state.motionOn = true
    S.Shine(btn, btn.name, false)
    btn = rowButton()
    World.patch("InCombatLockdown", function() return true end)
    T.advance(S.SHINE.every + 0.1)
    btn:GetScript("OnEnter")(btn)
    T.eq(sweeps(), 0, "in combat")

    S.Shine(btn, btn.name, false)
    scene(nil, { plugin = true })
    btn = rowButton()
    T.eq(btn.shine, nil, "Daylight UI without Motion.Sweep")
    T.eq(S.Shining(), false)
end)

T.test("the ticker stops once no shining row shows", function()
    scene()
    local btn = rowButton()
    btn:Hide()
    T.advance(S.SHINE.every + 0.1)
    T.eq(sweeps(), 0)
    T.eq(S.Shining(), false)
    btn:Show()
    T.eq(S.Shining(), true, "showing again starts it")
end)

-- The card's link ------------------------------------------------------------------------------

T.test("the card's link wears Daylight UI's hover look at rest, and a leave keeps it", function()
    scene()
    local CPW = CP.Window
    CraftWorld.Open(LW)
    T.advance(1)
    CP.Panel.tabs.guide.button:GetScript("OnClick")()
    CPW.Update()
    CP.Panel:Refresh()
    local row
    for _, r in ipairs(GT.ui.drawn or {}) do
        if r.specRow then row = r end
    end
    GT.Pick(row)
    local b
    for _, l in ipairs(GT.SpecLinks()) do
        if l:IsShown() then b = l end
    end
    T.ok(b and b.daylight, "Daylight UI's link")
    T.eq(b.lit, true, "its hover look")
    T.eq(b.line:IsShown(), true, "the underline")
    T.eq({ b.text:GetTextColor() }, { 0.25, 0.6, 1, 1 }, "the accent")
    local leave = b:GetScript("OnLeave")
    if leave then leave(b) end
    T.eq(b.lit, true, "a leave keeps it")
    b.SetLabel("See what each specialization unlocks")
    T.eq(b.lit, true, "a new label keeps it")
end)

T.test("without Daylight UI the link is accent text with an accent underline", function()
    Visual.begin()
    local parent = CreateFrame("Frame", nil, UIParent)
    local b = S.LinkLit(S.Link(parent, "small"))
    b.SetLabel("See what each specialization unlocks")
    T.eq(b.daylight, nil)
    T.eq(b.underline:IsShown(), true)
    T.ok(b.underline:GetWidth() > 1, "as wide as the text")
end)
