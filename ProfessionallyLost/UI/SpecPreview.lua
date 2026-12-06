local _, CP = ...
if CP.stopped then return end

-- The specialization preview window. The step list's specialization row opens it from its card
-- (GuideTab.FillSpec). One tab per specialization of a group; each tab shows every item that
-- specialization lets the player craft, as item buttons by source, and a footer with its quest
-- and the choice. Choose and Clear pick ask first (Specs.AskChoose, Specs.AskClear). A learned
-- specialization reads only.
--
-- The look is Daylight UI's window kit: API.Tab and API.Rule from API 1.18, else its TabLook and
-- Parts.Rule through the Style builders, else plain frames. The shell, title, close X, buttons,
-- link and scroll bar come from the Style builders as on every ProfLost window.

local Specs, S = CP.Specs, CP.Style

local Preview = {}
CP.SpecPreview = Preview

Preview.NAME = "ProfLost_SpecPreview"
Preview.W, Preview.H = 440, 500
Preview.PAD = 14
Preview.TITLE_Y = 12        -- px from the top to the title
Preview.TABS_Y = 38         -- px from the top to the tab row
Preview.TABS_H = 24
Preview.TAB_PAD, Preview.TAB_MIN, Preview.TAB_GAP = 16, 48, 4
-- The footer, from the rule down: its lines, then the button row; it grows with its text.
Preview.FOOT = { top = 8, gap = 3, buttons = 8, bottom = 12, between = 6, pin = 4, scroll = 6 }
Preview.ICON, Preview.ICON_GAP = 36, 6
Preview.HEAD_H, Preview.SECTION_GAP = 18, 10
Preview.CLOSE = 16
Preview.KIT_MINOR = 18      -- Daylight UI's API minor with the window kit
Preview.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
Preview.CROP = { 0.07, 0.93, 0.07, 0.93 }   -- an item icon's texcoords, inside its baked border

Preview.TITLE = "%s specializations"
Preview.SCHOOLS_TITLE = "%s master schools"
Preview.CHOSEN = "Chosen"
Preview.LEARNED = "%s learned"
Preview.SWITCH = "To switch, unlearn %s at %s"
Preview.HELD_OTHER = "%s learned. Unlearn it at its trainer to choose another."
Preview.QUEST = "%s quest · level %d"
Preview.GIVER = "%s · %s"
Preview.TURN_IN = "Turn in: %s"
Preview.TURN_ITEM = "%s %s"
Preview.COUNT = "%d/%d"
Preview.CHOOSE = "Choose %s"
Preview.NO_QUEST = "Its quest is not in the data yet."
Preview.EMPTY = "No recipes in the data yet."

-- Tooltip words.
Preview.TIP_RECIPE = "%s recipe · learn at %d"
Preview.TIP_COST = "Materials cost"
Preview.TIP_NO_PRICE = "no price"
Preview.TIP_SOME = "%s + %d unpriced"
Preview.TIP_TRAINER = "Recipe: %s at %s"
Preview.TIP_FEE = "Recipe: %s"
Preview.TIP_SOURCE = "Recipe: %s"
Preview.TIP_ROUTE = "Skill-up on your route: %d-%d"
Preview.TIP_OFF_ROUTE = "Not on your route"
Preview.TIP_PATTERN_HIDDEN = "pattern not discovered on Forever yet"

local ui = {}
Preview.ui = ui

-- Daylight UI's API when it has window kit call `name` (API 1.18), else nil.
local function kit(name)
    local API = S.Daylight()
    if API and (tonumber(API.minor) or 0) >= Preview.KIT_MINOR and type(API[name]) == "function" then return API end
    return nil
end

-- The data's names ---------------------------------------------------------------------

-- The guide of profession `line`, or an empty one.
local function guideOf(line)
    return CP.Guides and CP.Guides[line] or {}
end

-- The nearest of `npcs` (entries in the data file's creature table): { name, ... }, or nil.
local function nearest(npcs)
    if not (npcs and #npcs > 0) then return nil end
    return CP.Waypoint.NearestFor({ npcs = Specs.Table("npcs") }, { npcs = npcs })
end

-- The guide's source word for a data source kind, for Guide.LearnText.
local SRC = { drop = "pattern", vendor = "vendor", reputation = "reputation", quest = "quest", trainer = "trainer" }

-- What learning recipe `r` costs: its trainer's fee and the nearest trainer, or the pattern's
-- price, seller and standing, or how the pattern is found.
function Preview.RecipeCost(r)
    local sources = r.sources or {}
    for _, s in ipairs(sources) do
        if s.kind == "trainer" then
            local fee = CP.Pricing.FormatColored(r.feeForever or s.fee or 0)
            local who = nearest(s.npcs)
            return who and Preview.TIP_TRAINER:format(fee, who.name) or Preview.TIP_FEE:format(fee)
        end
    end
    -- A source whose pattern Forever has not shown yet comes last.
    local s
    for _, src in ipairs(sources) do
        if not (src.item and CP.Undiscovered(src.item)) then
            s = src
            break
        end
    end
    s = s or sources[1]
    if not s then return nil end
    local how = CP.Guide.LearnText({ how = s.how, src = SRC[s.kind] or "pattern", learn = s.skill or r.learn or 0 })
    local parts = {}
    if (s.kind == "vendor" or s.kind == "reputation") and (s.fee or 0) > 0 then
        local who = nearest(s.npcs)
        parts[1] = CP.Pricing.FormatColored(s.fee) .. (who and (" at " .. who.name) or "")
    else
        parts[1] = how
    end
    if s.faction then
        parts[#parts + 1] = CP.Guide.StandingText({ factions = Specs.Table("factions") },
            { faction = s.faction, standing = s.standing })
    end
    if s.item and CP.Undiscovered(s.item) then parts[#parts + 1] = Preview.TIP_PATTERN_HIDDEN end
    return Preview.TIP_SOURCE:format(table.concat(parts, "  ·  "))
end

-- The route's step that crafts recipe `id` of profession `line`: { from, to }, or nil.
function Preview.RouteStep(line, id)
    local live = CP.Window.LiveFor(line)
    if not (live and live.guide) then return nil end
    local alias = live.alias or {}
    for _, row in ipairs(CP.GuideTab.RowsOf(live)) do
        local same = row.spell == id or alias[row.spell] == id
        if same and row.recipe and not row.side and not row.turnin and row.to and row.from and row.to > row.from then
            return row
        end
    end
    return nil
end

-- Asks the client for item `id`'s data; its GET_ITEM_INFO_RECEIVED redraws what shows it.
local function request(id)
    if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
end

-- The items item button `it`'s tooltip names: its item, then its materials.
function Preview.TipItems(it)
    local out = { it.item }
    for _, pair in ipairs(it.r.reagents or {}) do out[#out + 1] = pair[1] end
    return out
end

-- Item button `it`'s tooltip lines after the game's own: { text, color } or { left, right, lc, rc }.
function Preview.TipLines(line, it)
    local r, C = it.r, S.color
    local out = { { Preview.TIP_RECIPE:format(it.spec.name, r.learn or 0), C.accent } }
    local items = guideOf(line).items or {}
    local total, unpriced = 0, 0
    for _, pair in ipairs(r.reagents or {}) do
        local id, need = pair[1], pair[2]
        local have = CP.Purchases.Have(id)
        out[#out + 1] = { CP.ItemName(id) or "…", ("%d / %d"):format(have, need), C.text, S.Ramp(have, need) }
        local price = CP.Pricing.Get(id, items[id])
        if price then total = total + price * need else unpriced = unpriced + 1 end
    end
    if #(r.reagents or {}) > 0 then
        local cost
        if total == 0 and unpriced > 0 then
            cost = Preview.TIP_NO_PRICE
        elseif unpriced > 0 then
            cost = Preview.TIP_SOME:format(CP.Pricing.FormatColored(total), unpriced)
        else
            cost = CP.Pricing.FormatColored(total)
        end
        out[#out + 1] = { Preview.TIP_COST, cost, C.label, C.text }
    end
    local learn = Preview.RecipeCost(r)
    if learn then out[#out + 1] = { learn, C.label } end
    local step = Preview.RouteStep(line, it.recipe)
    if step then
        out[#out + 1] = { Preview.TIP_ROUTE:format(step.from, step.to), C.good }
    else
        out[#out + 1] = { Preview.TIP_OFF_ROUTE, C.muted }
    end
    return out
end

-- The game's item tooltip for button `b`'s item, then ProfLost's lines. An item or material the
-- client has not loaded is asked for, and its GET_ITEM_INFO_RECEIVED draws the tooltip again. An
-- item the server has not described opens on the recipe's name instead (Style.ItemTip).
function Preview.Tip(b)
    local it = b.it
    if not it then return end
    for _, id in ipairs(Preview.TipItems(it)) do
        if not C_Item.GetItemInfo(id) then request(id) end
    end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    S.ItemTip(GameTooltip, it.item, nil, it.r.name)
    S.TipHeader(GameTooltip)
    for _, l in ipairs(Preview.TipLines(ui.line, it)) do
        if l[3] then
            GameTooltip:AddDoubleLine(l[1], l[2], l[3][1], l[3][2], l[3][3], l[4][1], l[4][2], l[4][3])
        else
            GameTooltip:AddLine(l[1], l[2][1], l[2][2], l[2][3], true)
        end
    end
    GameTooltip:Show()
end

-- The footer ------------------------------------------------------------------------

-- The nearest giver of `quest`: the waypoint target and "Name · Zone", or nil. Where it stands
-- exactly and how long the trip takes go on the pin's tooltip (Preview.PinTip).
function Preview.Giver(quest)
    local target = nearest(quest and quest.npcs)
    if not target then return nil end
    local mapID = CP.Waypoint.Locate(target)
    local info = mapID and C_Map.GetMapInfo(mapID)
    local zone = info and info.name
    return target, zone and Preview.GIVER:format(target.name, zone) or target.name
end

-- "0/2 Heart of Fire": the count in its have / need colour, the name in the line's ink.
local function turnItem(pair)
    local have = CP.Purchases.Have(pair[1])
    local count = S.Hex(S.Ramp(have, pair[2])) .. Preview.COUNT:format(have, pair[2]) .. "|r"
    return Preview.TURN_ITEM:format(count, CP.ItemName(pair[1]) or "…")
end

-- The choose button's label for `e`: its short name ("Choose Elemental").
function Preview.ChooseLabel(e)
    return Preview.CHOOSE:format(Specs.Short(e))
end

-- The footer for `e` of group `group` on `line`: { quest, giver, target, turnin, turnins, status,
-- statusColor, none, choose }. `none` is { label, kind = "none" | "clear" }; `choose` is { label, on }.
-- A learned specialization shows neither; another one held in its group leaves only a disabled Choose.
function Preview.Footer(line, group, e)
    local out = {}
    local quest = Specs.Quest(e)
    if quest and quest.name then
        out.quest = Preview.QUEST:format(e.name, e.level or 0)
        out.target, out.giver = Preview.Giver(quest)
        out.turnins = Specs.TurnIns(e)
        local parts = {}
        for _, pair in ipairs(out.turnins) do parts[#parts + 1] = turnItem(pair) end
        if #parts > 0 then out.turnin = Preview.TURN_IN:format(table.concat(parts, ", ")) end
    else
        out.quest = Preview.NO_QUEST
    end
    local held, picked = Specs.Held(line, group), Specs.Picked(line, group)
    if held and held.spell == e.spell then
        out.status, out.statusColor = Preview.LEARNED:format(e.name), S.color.good
        -- The giver line says where to unlearn it; the pin goes to the same specialist.
        if out.target then out.giver = Preview.SWITCH:format(e.name, out.target.name) end
        return out
    end
    if held then
        out.status, out.statusColor = Preview.HELD_OTHER:format(held.name), S.color.warn
        out.choose = { label = Preview.ChooseLabel(e), on = false }
        return out
    end
    out.none = picked and { label = Specs.CLEAR_YES, kind = "clear" } or { label = Specs.NONE, kind = "none" }
    if picked and picked.spell == e.spell then
        out.choose = { label = Preview.CHOSEN, on = false }
    else
        out.choose = { label = Preview.ChooseLabel(e), on = true }
    end
    return out
end

-- The giver pin's tooltip: who, where exactly and how far, and what a click does.
function Preview.PinTip(pin)
    Preview.TargetTip(pin, pin.target)
end

-- The same tooltip for `target` on `pin`, for a pin that keeps its giver elsewhere (the guide card's).
function Preview.TargetTip(pin, target)
    if not target then return end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(target.name, 1, 1, 1)
    GameTooltip:AddLine(CP.Waypoint.Describe(target), nil, nil, nil, true)
    GameTooltip:AddLine(CP.GuideTab.NAV_CLICK, nil, nil, nil, true)
    GameTooltip:Show()
end

-- The window ------------------------------------------------------------------------

-- A tab: Daylight UI's API.Tab (1.18), else a button with its TabLook (Style.TabLook), else plain.
-- t.Set(text), t.Pick(on).
local function makeTab(parent)
    local API = kit("Tab")
    local t
    if API then
        local ok, b = pcall(API.Tab, parent, "", {})
        if ok and b then
            t = b
            t.label = b.text
            function t.Set(text)
                b.text:SetText(text)
                b.FitWidth(Preview.TAB_PAD, Preview.TAB_MIN)
            end
            function t.Select(on) b.Pick(on, false) end
        end
    end
    if not t then
        t = CreateFrame("Button", nil, parent)
        t:SetHeight(Preview.TABS_H)
        t.label = S.Text(t, "body", S.color.label)
        t.label:SetPoint("CENTER", 0, 1)
        local look = S.TabLook(t, t.label)
        function t.Set(text)
            t.label:SetText(text)
            t:SetWidth(math.max(Preview.TAB_MIN, S.Measure(text, "body") + Preview.TAB_PAD))
        end
        function t.Select(on)
            if look then return look.Pick(on, false) end
            t.label:SetTextColor(unpack(on and S.color.accent or S.color.label))
        end
    end
    t:SetScript("OnClick", function(self) Preview.ShowTab(self.index) end)
    return t
end

-- A 1 px rule: Daylight UI's API.Rule (1.18), else Style.Divider.
local function makeRule(parent)
    local API = kit("Rule")
    if API then
        local ok, t = pcall(API.Rule, parent)
        if ok and t then return t end
    end
    return S.Divider(parent)
end

-- An item button: the item's icon inside a 1 px edge in its quality's colour, the row hover and
-- the item tooltip.
local function makeItem(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(Preview.ICON, Preview.ICON)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(unpack(Preview.CROP))
    b.edges = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "BORDER")
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        b.edges[i] = t
    end
    b:SetScript("OnEnter", function(self)
        ui.hovered = self
        Preview.Tip(self)
    end)
    b:SetScript("OnLeave", function(self)
        if ui.hovered == self then ui.hovered = nil end
        GameTooltip_Hide()
    end)
    S.Interactive(b)
    return b
end

-- The padlock an undiscovered item shows without an icon of its own: Daylight UI's, else ours.
function Preview.LockIcon()
    if S.Daylight() then return S.Media(S.LOCK_ICONS.daylight[1]) end
    return S.LOCK_ICONS.own[1]
end

-- Paints an item Forever has not shown yet: its icon if the client has one, else the padlock, and
-- a muted edge. It waits on nothing; ProfLost_ITEM_STATE paints it again once it turns known.
local function paintUndiscovered(b)
    local icon = CP.ItemIcon(b.it.item)
    b.icon.file = icon or Preview.LockIcon()
    b.icon:SetTexture(b.icon.file)
    if icon then b.icon:SetTexCoord(unpack(Preview.CROP)) else b.icon:SetTexCoord(0, 1, 0, 1) end
    local c = S.color.muted
    b.edgeColor = { c[1], c[2], c[3] }
    for _, t in ipairs(b.edges) do t:SetColorTexture(c[1], c[2], c[3], 1) end
    b.waiting, b.undiscovered = nil, true
end

-- Paints item button `b` from its item: the icon, and the edge in its quality's colour. The icon
-- comes from the client's item tables (CP.ItemIcon), so it shows before the item loads; one they
-- lack shows a question mark and a muted edge until it loads. An undiscovered item: paintUndiscovered.
local function paintItem(b)
    local it = b.it
    if CP.Undiscovered(it.item) then return paintUndiscovered(b) end
    b.undiscovered = nil
    local icon = CP.ItemIcon(it.item)
    b.icon.file = icon or Preview.QUESTION
    b.icon:SetTexture(b.icon.file)
    b.icon:SetTexCoord(unpack(Preview.CROP))
    local quality = it.r.quality
    if quality == nil then quality = select(3, C_Item.GetItemInfo(it.item)) end
    local r, g, bl = nil, nil, nil
    if type(quality) == "number" then r, g, bl = C_Item.GetItemQualityColor(quality) end
    if not (r and g and bl) then
        local c = S.color.muted
        r, g, bl = c[1], c[2], c[3]
    end
    b.edgeColor = { r, g, bl }
    for _, t in ipairs(b.edges) do t:SetColorTexture(r, g, bl, 1) end
    b.waiting = (icon == nil or quality == nil) or nil
    if b.waiting then request(it.item) end
end
Preview.PaintItem = paintItem

local function hide() if ui.frame then ui.frame:Hide() end end
Preview.Close = hide

local function build()
    if ui.frame then return ui.frame end
    local P = Preview
    local f = CreateFrame("Frame", P.NAME, UIParent)
    f:SetSize(P.W, P.H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    S.Shell(f, P.TABS_Y + P.TABS_H)
    f.title = S.Text(f, "head", S.color.title)
    f.title:SetPoint("TOPLEFT", P.PAD, -P.TITLE_Y)
    f.close = S.Close(f, hide, P.CLOSE)
    f.close:SetPoint("TOPRIGHT", -P.PAD + 4, -P.TITLE_Y + 2)
    f.tabs = {}

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll = scroll
    f.content = CreateFrame("Frame", nil, scroll)
    f.content:SetSize(P.W - 2 * P.PAD, 10)
    scroll:SetScrollChild(f.content)
    f.bar = S.FrameScroll("Specialization preview", scroll, f)
    local room = S.ScrollRoom(f.bar)
    scroll:SetPoint("TOPLEFT", P.PAD, -(P.TABS_Y + P.TABS_H + 8))
    f.room = room
    f.content:SetWidth(P.W - 2 * P.PAD - room)
    f.heads, f.items = {}, {}
    f.empty = S.Text(f.content, "small", S.color.muted)
    f.empty:SetPoint("TOPLEFT", 0, 0)
    f.empty:SetText(P.EMPTY)

    -- The footer's lines; layoutFooter stacks them and the buttons.
    local function line(size, color, wrap)
        local fs = S.Text(f, size, color)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(wrap)
        return fs
    end
    f.quest = line("small", S.color.label, true)
    f.giver = line("small", S.color.label, false)
    f.pin = S.PinButton(f, function(self)
        if self.target then CP.Waypoint.Place(self.target) end
    end)
    f.pin:HookScript("OnEnter", Preview.PinTip)
    f.pin:HookScript("OnLeave", GameTooltip_Hide)
    f.turnin = line("small", S.color.label, true)
    f.status = line("body", S.color.good, true)

    f.none = S.Button(f, 120)
    f.none:SetScript("OnClick", function(self)
        if self.kind == "clear" then return Specs.AskClear(ui.line, ui.group) end
        hide()
    end)
    f.choose = S.Button(f, 140)
    f.choose:SetScript("OnClick", function()
        if not S.IsOn(f.choose) then return end
        local e = ui.list and ui.list[ui.tab]
        if e then Specs.AskChoose(ui.line, e) end
    end)
    tinsert(UISpecialFrames, P.NAME)
    ui.frame = f
    return f
end

-- Builds the tabs and the footer rule again when Daylight UI's window kit came or went: API.Tab
-- and API.Rule while it has them, the Style builders otherwise.
local function adoptKit(f)
    local has = kit("Tab") ~= nil
    if f.kit == has then return end
    f.kit = has
    for _, t in ipairs(f.tabs) do t:Hide() end
    f.tabs = {}
    if f.rule then f.rule:Hide() end
    f.rule = makeRule(f)
end

-- Sizes footer button `b` to `text`.
local function label(b, text)
    b.label:SetText(text)
    b:SetWidth(S.Measure(text, "body") + S.BUTTON_PAD)
end

-- A section heading in the scroll area, pooled.
local function head(f, i)
    local h = f.heads[i]
    if not h then
        h = S.Text(f.content, "small", S.color.label)
        h:SetJustifyH("LEFT")
        f.heads[i] = h
    end
    return h
end

local function item(f, i)
    local b = f.items[i]
    if not b then
        b = makeItem(f.content)
        f.items[i] = b
    end
    return b
end

-- Lays out tab `ui.tab`'s sections: each heading, then its items in rows across the width.
local function fillItems(f, e)
    local P = Preview
    local width = f.content:GetWidth() or (P.W - 2 * P.PAD)
    local per = math.max(1, math.floor((width + P.ICON_GAP) / (P.ICON + P.ICON_GAP)))
    local y, nh, ni = 0, 0, 0
    ui.sections = Specs.Sections(ui.line, e)
    local function heading(text, color)
        nh = nh + 1
        local h = head(f, nh)
        h:SetText(text)
        h:SetTextColor(unpack(color))
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, y)
        h:Show()
        y = y - P.HEAD_H
    end
    local function grid(items)
        for k, it in ipairs(items) do
            ni = ni + 1
            local b = item(f, ni)
            b.it = it
            paintItem(b)
            local col, row = (k - 1) % per, math.floor((k - 1) / per)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", col * (P.ICON + P.ICON_GAP), y - row * (P.ICON + P.ICON_GAP))
            b:Show()
        end
        y = y - math.ceil(#items / per) * (P.ICON + P.ICON_GAP) - P.SECTION_GAP
    end
    for _, sec in ipairs(ui.sections) do
        heading(sec.title, S.color.label)
        if sec.items then grid(sec.items) end
        for _, school in ipairs(sec.schools or {}) do
            heading(school.entry.name, S.color.muted)
            grid(school.items)
        end
    end
    for i = nh + 1, #f.heads do f.heads[i]:Hide() end
    for i = ni + 1, #f.items do
        f.items[i].it = nil
        f.items[i]:Hide()
    end
    f.empty:SetShown(#ui.sections == 0)
    f.content:SetHeight(math.max(10, -y))
    if f.bar.active and f.bar.dui then f.bar.dui.Update() end
end

-- Px footer line `fs` takes: its wrapped height, at least one line of `size`.
local function lineHeight(fs, size)
    return math.max(tonumber((fs:GetStringHeight())) or 0, S.LineHeight(size))
end

-- `fs`'s text width on one line.
local function textWidth(fs)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
    return math.ceil(tonumber(w) or 0)
end

-- Stacks the footer's shown lines from the rule down and the button row under them, right-aligned,
-- and sizes the footer to hold them. The rule and the scroll area's bottom move with it.
local function layoutFooter(f)
    local P, F = Preview, Preview.FOOT
    local width = P.W - 2 * P.PAD
    for _, fs in ipairs({ f.quest, f.turnin, f.status }) do fs:SetWidth(width) end
    local room = width - (f.pin:IsShown() and (F.pin + S.PIN) or 0)
    f.giver:SetWidth(math.max(1, math.min(room, textWidth(f.giver))))
    local lines, heights, text = {}, {}, F.top
    for _, l in ipairs({ { f.quest, "small" }, { f.giver, "small" }, { f.turnin, "small" }, { f.status, "body" } }) do
        if l[1]:IsShown() then
            lines[#lines + 1] = l[1]
            heights[#lines] = lineHeight(l[1], l[2])
            text = text + heights[#lines] + (#lines > 1 and F.gap or 0)
        end
    end
    local buttons = f.none:IsShown() or f.choose:IsShown()
    local foot = text + (buttons and (F.buttons + (tonumber((f.choose:GetHeight())) or S.BUTTON_H)) or 0) + F.bottom
    local y = foot - F.top
    for i, fs in ipairs(lines) do
        if i > 1 then y = y - F.gap end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "BOTTOMLEFT", P.PAD, y)
        y = y - heights[i]
    end
    f.pin:ClearAllPoints()
    f.pin:SetPoint("LEFT", f.giver, "RIGHT", F.pin, 0)
    f.choose:ClearAllPoints()
    f.choose:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -P.PAD, F.bottom)
    f.none:ClearAllPoints()
    if f.choose:IsShown() then
        f.none:SetPoint("RIGHT", f.choose, "LEFT", -F.between, 0)
    else
        f.none:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -P.PAD, F.bottom)
    end
    f.rule:ClearAllPoints()
    f.rule:SetPoint("BOTTOMLEFT", P.PAD, foot)
    f.rule:SetPoint("BOTTOMRIGHT", -P.PAD, foot)
    f.scroll:SetPoint("BOTTOMRIGHT", -(P.PAD + f.room), foot + F.scroll)
    f.footH = foot
end

-- Fills the footer for `e`.
local function fillFooter(f, e)
    local foot = Preview.Footer(ui.line, ui.group, e)
    ui.footer = foot
    f.quest:SetText(foot.quest or "")
    f.giver:SetText(foot.giver or "")
    f.giver:SetShown(foot.giver ~= nil)
    f.pin.target = foot.target
    f.pin:SetShown(foot.target ~= nil)
    f.turnin:SetText(foot.turnin or "")
    f.turnin:SetShown(foot.turnin ~= nil)
    f.status:SetText(foot.status or "")
    f.status:SetTextColor(unpack(foot.statusColor or S.color.label))
    f.status:SetShown(foot.status ~= nil)
    f.none:SetShown(foot.none ~= nil)
    if foot.none then
        label(f.none, foot.none.label)
        f.none.kind = foot.none.kind
    end
    f.choose:SetShown(foot.choose ~= nil)
    if foot.choose then
        label(f.choose, foot.choose.label)
        S.SetEnabled(f.choose, foot.choose.on)
    end
    layoutFooter(f)
end

-- Asks the client for every item tab `e` shows or names that it has not loaded: the item buttons,
-- their materials and the turn-ins. Their GET_ITEM_INFO_RECEIVED fills the window in.
local function requestTab(e)
    local seen = {}
    local function want(id)
        if id and not seen[id] then
            seen[id] = true
            if not C_Item.GetItemInfo(id) then request(id) end
        end
    end
    for _, sec in ipairs(ui.sections or {}) do
        local lists = { sec.items }
        for _, school in ipairs(sec.schools or {}) do lists[#lists + 1] = school.items end
        for _, items in ipairs(lists) do
            for _, it in ipairs(items or {}) do
                for _, id in ipairs(Preview.TipItems(it)) do want(id) end
            end
        end
    end
    for _, pair in ipairs(Specs.TurnIns(e)) do want(pair[1]) end
end

-- Shows tab `i` of the open group.
function Preview.ShowTab(i)
    local f = ui.frame
    if not (f and ui.list and ui.list[i]) then return end
    ui.tab = i
    for k, t in ipairs(f.tabs) do
        if t:IsShown() then t.Select(k == i) end
    end
    local e = ui.list[i]
    fillFooter(f, e)
    fillItems(f, e)
    requestTab(e)
end

-- Redraws the open window from what the player holds and picked now.
function Preview.Refresh()
    local f = ui.frame
    if not (f and f:IsShown() and ui.list) then return end
    Preview.ShowTab(ui.tab or 1)
end

-- The tab to open on for group `group` of `line`: the one held, else the one picked, else the first.
local function firstTab(list, line, group)
    local want = Specs.Held(line, group) or Specs.Picked(line, group)
    for i, e in ipairs(list) do
        if want and e.spell == want.spell then return i end
    end
    return 1
end

-- Opens the window on group `group` (main by default) of profession `line`. False when the group
-- has no specializations.
function Preview.Open(line, group)
    group = group or "main"
    local list = Specs.InGroup(line, group)
    if #list == 0 then return false end
    local f = build()
    adoptKit(f)
    ui.line, ui.group, ui.list = line, group, list
    local name = guideOf(line).name or ""
    if group == "master" and list[1].after then
        local parent = Specs.Info(list[1].after)
        f.title:SetText(Preview.SCHOOLS_TITLE:format(parent and parent.name or name))
    else
        f.title:SetText(Preview.TITLE:format(name))
    end
    local x = Preview.PAD
    for i, e in ipairs(list) do
        local t = f.tabs[i]
        if not t then
            t = makeTab(f)
            f.tabs[i] = t
        end
        t.index = i
        t:SetHeight(Preview.TABS_H)
        t.Set(Specs.Short(e))
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", x, -Preview.TABS_Y)
        x = x + (t:GetWidth() or Preview.TAB_MIN) + Preview.TAB_GAP
        t:Show()
    end
    for i = #list + 1, #f.tabs do f.tabs[i]:Hide() end
    f:Show()
    S.Front(f, 1)
    Preview.ShowTab(firstTab(list, line, group))
    return true
end

-- Opens the preview for profession `prof` (a line id), group `group`; `owner` is the link that
-- asked. False when nothing opened.
function Specs.OpenPreview(prof, group, owner)
    return Preview.Open(prof, group)
end

-- An item loaded or changed state: its buttons paint again, the tooltip of the hovered button
-- draws again when it names the item, and the footer when a turn-in loaded. `any` repaints a
-- button that was not waiting (an item turned known or undiscovered).
local function itemChanged(id, any)
    local f = ui.frame
    if not (id and f and f:IsShown()) then return end
    for _, b in ipairs(f.items) do
        if b:IsShown() and b.it and (b.waiting or any) and b.it.item == id then paintItem(b) end
    end
    local b = ui.hovered
    if b and b:IsVisible() and b.it then
        for _, item in ipairs(Preview.TipItems(b.it)) do
            if item == id then
                Preview.Tip(b)
                break
            end
        end
    end
    for _, pair in ipairs(ui.footer and ui.footer.turnins or {}) do
        if pair[1] == id then return fillFooter(f, ui.list[ui.tab]) end
    end
end

CP:On("GET_ITEM_INFO_RECEIVED", function(_, id) itemChanged(id, false) end)
CP:On("ProfLost_ITEM_STATE", function(_, id) itemChanged(id, true) end)
