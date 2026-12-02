local _, CP = ...
if CP.stopped then return end

-- The specialization choice: the step card's choice line opens the chooser, a pick asks first in
-- Daylight UI's question box (Options/Widgets.lua W.Ask), and learning or unlearning a
-- specialization in game says so in the same box and replans. Without the box a pick applies
-- at once and the notes go to chat.
--
-- The chooser stands in for the preview window until it is built: Daylight UI's menu (API.Menu)
-- with the same choices the window's footer will offer.

local Specs = CP.Specs

Specs.KEY_PICK, Specs.KEY_NOTE = "proflost:specpick", "proflost:spec"
Specs.CANCEL, Specs.OK = "Cancel", "OK"
Specs.GO_TITLE = "Go with %s?"
Specs.GO_TEXT = "The guide replans and adds the turn-ins. You can pick again until you learn it. "
    .. "Once learned, switching means unlearning at the trainer."
Specs.GO_YES = "Choose %s"
Specs.CLEAR_TITLE = "Clear %s?"
Specs.CLEAR_TEXT = "The guide goes back to regular recipes and drops the turn-in steps. "
    .. "You can choose again before learning one."
Specs.CLEAR_YES = "Clear pick"
Specs.NONE = "No specialization"
Specs.LEARN_NOTE = "%s learned. The guide now plans with %s recipes where they're cheaper."
Specs.CLEARED_NOTE = "Your %s pick is cleared."
Specs.UNLEARN_NOTE = "%s unlearned. The guide is back to regular recipes."

-- Daylight UI's question box, or nil.
local function askBox()
    local dui = rawget(_G, "DaylightUI")
    local W = type(dui) == "table" and dui.Widgets
    if type(W) == "table" and type(W.Ask) == "function" then return W.Ask end
    return nil
end

local function chat(text) CP:Print(text) end

-- A note with one OK, one box per `key` so two notes queue. Chat without the box.
function Specs.Note(text, key)
    local ask = askBox()
    local spec = { key = Specs.KEY_NOTE .. ":" .. tostring(key), text = text, yes = Specs.OK, no = false }
    if ask and pcall(ask, spec) then return end
    chat(text)
end

-- A question with Cancel and `yes`; `onYes` runs on yes. Without the box it runs at once.
local function confirm(title, text, yes, onYes)
    local ask = askBox()
    if ask and pcall(ask, { key = Specs.KEY_PICK, title = title, text = text, yes = yes, no = Specs.CANCEL,
                            onYes = onYes }) then
        return
    end
    onYes()
end

local function redraw()
    if CP.Buying then CP.Buying.Changed() end
    if CP.Panel then CP.Panel:Refresh() end
end

-- Saves `e` as the pick of its group on `line`. The route stays; the guide adds its quest steps.
function Specs.Choose(line, e)
    Specs.SetPick(line, e.group or "main", e.spell)
    redraw()
end

-- Clears group `group`'s pick on `line`.
function Specs.Clear(line, group)
    Specs.SetPick(line, group, nil)
    redraw()
end

-- "Go with <spec>?" Cancel / Choose <spec>.
function Specs.AskChoose(line, e)
    confirm(Specs.GO_TITLE:format(e.name), Specs.GO_TEXT, Specs.GO_YES:format(e.name),
        function() Specs.Choose(line, e) end)
end

-- "Clear <spec>?" Cancel / Clear pick.
function Specs.AskClear(line, group)
    local e = Specs.Picked(line, group)
    if not e then return end
    confirm(Specs.CLEAR_TITLE:format(e.name), Specs.CLEAR_TEXT, Specs.CLEAR_YES,
        function() Specs.Clear(line, group) end)
end

-- The chooser's lines for group `group` of `line`: { key, text, hint } in order. Learned, it
-- only says so. Else each specialization's Choose, then Clear pick while a pick stands, else
-- No specialization.
function Specs.MenuLines(line, group)
    local held = Specs.Held(line, group)
    if held then return { { key = "held", text = Specs.LEARNED:format(held.name), hint = true } } end
    local out = {}
    for _, e in ipairs(Specs.InGroup(line, group)) do
        out[#out + 1] = { key = "choose:" .. e.spell, text = Specs.GO_YES:format(e.name), entry = e }
    end
    if Specs.Picked(line, group) then
        out[#out + 1] = { key = "clear", text = Specs.CLEAR_YES }
    else
        out[#out + 1] = { key = "none", text = Specs.NONE }
    end
    return out
end

-- Runs chooser line `key` of group `group` on `line`.
function Specs.MenuPick(line, group, key)
    for _, m in ipairs(Specs.MenuLines(line, group)) do
        if m.key == key and not m.hint then
            if m.entry then
                local picked = Specs.Picked(line, group)
                if not (picked and picked.spell == m.entry.spell) then Specs.AskChoose(line, m.entry) end
            elseif key == "clear" then
                Specs.AskClear(line, group)
            end
            return true
        end
    end
    return false
end

-- Opens the chooser for profession `prof` (a line id), group `group` (main by default), under
-- `owner`. The preview window takes its place in a later lane. False when nothing opened.
function Specs.OpenPreview(prof, group, owner)
    group = group or "main"
    local lines = Specs.MenuLines(prof, group)
    local API = CP.Style.Daylight()
    if not (API and type(API.Menu) == "function" and owner) then return false end
    local keys, values, hints, current = {}, {}, {}, nil
    local picked = Specs.Picked(prof, group)
    for i, m in ipairs(lines) do
        keys[i], values[m.key] = m.key, m.text
        if m.hint then hints[m.key] = true end
        if picked and m.entry and m.entry.spell == picked.spell then current = m.key end
    end
    Specs.menu = { prof = prof, group = group, owner = owner }
    local ok = pcall(API.Menu, owner, keys, values, current, function(key) Specs.MenuPick(prof, group, key) end,
        nil, { hints = hints })
    return ok
end

-- Learned and unlearned --------------------------------------------------------------

-- What the player held at the last scan, spell -> line; nil before the first. The first scan
-- of a session is quiet, and so is the session's first SPELLS_CHANGED, which may be the first
-- read with the spellbook loaded: learning before ProfLost was installed shows no popup.
local held
local spellsSeen = false

-- Forgets the last scan; the next one is quiet again.
function Specs.Forget() held, spellsSeen = nil, false end

-- Every specialization spell the player holds now, spell -> line.
local function holding()
    local now = {}
    for line, list in pairs(rawget(CP, "SpecData") or Specs.SEED) do
        for _, e in ipairs(list) do
            if CP.Professions.Holds(e.spell) then now[e.spell] = line end
        end
    end
    return now
end

-- A learned specialization wins over its group's pick: the pick goes.
local function settle(now)
    for spell, line in pairs(now) do
        local e = Specs.Info(spell)
        if e and Specs.Picked(line, e.group or "main") then Specs.SetPick(line, e.group or "main", nil) end
    end
end

local function same(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

-- Reads what the player holds after `event`. A change from the last scan says so and replans;
-- a quiet scan replans without a word. Returns the notes shown, in order.
function Specs.Scan(event)
    local now = holding()
    local quiet = held == nil or (event == "SPELLS_CHANGED" and not spellsSeen)
    if event == "SPELLS_CHANGED" then spellsSeen = true end
    if quiet then
        local moved = held ~= nil and not same(held, now)
        held = now
        settle(now)
        if moved then
            CP:Emit("ProfLost_SKILLS")
            redraw()
        end
        return {}
    end
    local notes = {}
    local sorted = {}
    for spell in pairs(now) do if not held[spell] then sorted[#sorted + 1] = spell end end
    table.sort(sorted)
    for _, spell in ipairs(sorted) do
        local e, line = Specs.Info(spell)
        local picked = Specs.Picked(line, e.group or "main")
        local text = Specs.LEARN_NOTE:format(e.name, e.name)
        if picked and picked.spell ~= spell then text = text .. " " .. Specs.CLEARED_NOTE:format(picked.name) end
        notes[#notes + 1] = { text = text, spell = spell }
    end
    local gone = {}
    for spell in pairs(held) do if not now[spell] then gone[#gone + 1] = spell end end
    table.sort(gone)
    for _, spell in ipairs(gone) do
        local e = Specs.Info(spell)
        notes[#notes + 1] = { text = Specs.UNLEARN_NOTE:format(e and e.name or tostring(spell)), spell = spell }
    end
    held = now
    if #notes == 0 then return {} end
    settle(now)
    local texts = {}
    for i, n in ipairs(notes) do
        texts[i] = n.text
        Specs.Note(n.text, n.spell)
    end
    CP:Emit("ProfLost_SKILLS")
    redraw()
    return texts
end

-- The client has no unlearn event of its own (its API documentation lists none): SPELLS_CHANGED
-- covers a spell removed.
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED",
                         "SKILL_LINES_CHANGED" }) do
    CP:On(event, function() Specs.Scan(event) end)
end
