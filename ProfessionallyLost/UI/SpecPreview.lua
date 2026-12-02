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
Preview.FOOT_H = 96         -- the footer's height, rule to bottom edge
Preview.ICON, Preview.ICON_GAP = 36, 6
Preview.HEAD_H, Preview.SECTION_GAP = 18, 10
Preview.CLOSE = 16
Preview.KIT_MINOR = 18      -- Daylight UI's API minor with the window kit
Preview.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

Preview.TITLE = "%s specializations"
Preview.SCHOOLS_TITLE = "%s master schools"
Preview.CHOSEN = "Chosen"
Preview.LEARNED = "%s learned"
Preview.HELD_OTHER = "%s learned. Unlearn it at its trainer to choose another."
Preview.QUEST = "%s · level %d"
Preview.TURN_IN = "Turn in: %s"
Preview.TURN_ITEM = "%s %d / %d"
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
    local s = sources[1]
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

-- The game's item tooltip for button `b`'s item, then ProfLost's lines.
function Preview.Tip(b)
    local it = b.it
    if not it then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. it.item)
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

-- The footer for `e` of group `group` on `line`: { quest, turnin, status, statusColor, none, choose }.
-- `none` is { label, kind = "none" | "clear" }; `choose` is { label, on }. A learned specialization
-- shows neither; another one held in its group leaves only a disabled Choose.
function Preview.Footer(line, group, e)
    local out = {}
    local quest = Specs.Quest(e)
    if quest and quest.name then
        out.quest = Preview.QUEST:format(quest.name, e.level or 0)
        local giver = CP.GuideTab.GiverText and CP.GuideTab.GiverText(quest)
        if giver then out.quest = out.quest .. " · " .. giver end
        local parts = {}
        for _, pair in ipairs(Specs.TurnIns(e)) do
            parts[#parts + 1] = Preview.TURN_ITEM:format(CP.ItemName(pair[1]) or "…", CP.Purchases.Have(pair[1]), pair[2])
        end
        if #parts > 0 then out.turnin = Preview.TURN_IN:format(table.concat(parts, ", ")) end
    else
        out.quest = Preview.NO_QUEST
    end
    local held, picked = Specs.Held(line, group), Specs.Picked(line, group)
    if held and held.spell == e.spell then
        out.status, out.statusColor = Preview.LEARNED:format(e.name), S.color.good
        return out
    end
    if held then
        out.status, out.statusColor = Preview.HELD_OTHER:format(held.name), S.color.warn
        out.choose = { label = Specs.GO_YES:format(e.name), on = false }
        return out
    end
    out.none = picked and { label = Specs.CLEAR_YES, kind = "clear" } or { label = Specs.NONE, kind = "none" }
    if picked and picked.spell == e.spell then
        out.choose = { label = Preview.CHOSEN, on = false }
    else
        out.choose = { label = Specs.GO_YES:format(e.name), on = true }
    end
    return out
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
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.edges = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "BORDER")
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        b.edges[i] = t
    end
    b:SetScript("OnEnter", Preview.Tip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    S.Interactive(b)
    return b
end

-- Paints item button `b` from its item: the icon, and the edge in its quality's colour. An item
-- the game has not loaded yet shows its icon (or a question mark) and a muted edge until it loads.
local function paintItem(b)
    local it = b.it
    local icon = C_Item.GetItemIconByID(it.item)
    b.icon.file = icon or Preview.QUESTION
    b.icon:SetTexture(b.icon.file)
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
    if b.waiting then CP.RequestItem(it.item) end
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
    scroll:SetPoint("BOTTOMRIGHT", -(P.PAD + room), P.FOOT_H + 6)
    f.content:SetWidth(P.W - 2 * P.PAD - room)
    f.heads, f.items = {}, {}
    f.empty = S.Text(f.content, "small", S.color.muted)
    f.empty:SetPoint("TOPLEFT", 0, 0)
    f.empty:SetText(P.EMPTY)

    f.quest = S.Text(f, "small", S.color.label)
    f.quest:SetPoint("TOPLEFT", f, "BOTTOMLEFT", P.PAD, P.FOOT_H - 8)
    f.quest:SetPoint("RIGHT", -P.PAD, 0)
    f.quest:SetJustifyH("LEFT")
    f.quest:SetWordWrap(true)
    f.turnin = S.Text(f, "small", S.color.label)
    f.turnin:SetPoint("TOPLEFT", f.quest, "BOTTOMLEFT", 0, -3)
    f.turnin:SetPoint("RIGHT", -P.PAD, 0)
    f.turnin:SetJustifyH("LEFT")
    f.turnin:SetWordWrap(true)
    f.status = S.Text(f, "body", S.color.good)
    f.status:SetPoint("BOTTOMLEFT", P.PAD, 16)
    f.status:SetPoint("RIGHT", -P.PAD, 0)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(true)

    f.none = S.Button(f, 120)
    f.none:SetPoint("BOTTOMLEFT", P.PAD, 12)
    f.none:SetScript("OnClick", function(self)
        if self.kind == "clear" then return Specs.AskClear(ui.line, ui.group) end
        hide()
    end)
    f.choose = S.Button(f, 140)
    f.choose:SetPoint("BOTTOMRIGHT", -P.PAD, 12)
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
    f.rule:SetPoint("BOTTOMLEFT", Preview.PAD, Preview.FOOT_H)
    f.rule:SetPoint("BOTTOMRIGHT", -Preview.PAD, Preview.FOOT_H)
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

-- Fills the footer for `e`.
local function fillFooter(f, e)
    local foot = Preview.Footer(ui.line, ui.group, e)
    ui.footer = foot
    f.quest:SetText(foot.quest or "")
    f.turnin:SetText(foot.turnin or "")
    f.turnin:SetShown(foot.turnin ~= nil)
    f.status:SetText(foot.status or "")
    f.status:SetTextColor(unpack(foot.statusColor or S.color.label))
    f.status:SetShown(foot.status ~= nil and foot.choose == nil)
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
    -- Another specialization held: its note stands where No specialization would.
    if foot.choose and foot.status then
        f.status:SetShown(true)
        f.status:ClearAllPoints()
        f.status:SetPoint("BOTTOMLEFT", Preview.PAD, 16)
        f.status:SetPoint("RIGHT", f.choose, "LEFT", -8, 0)
    else
        f.status:ClearAllPoints()
        f.status:SetPoint("BOTTOMLEFT", Preview.PAD, 16)
        f.status:SetPoint("RIGHT", -Preview.PAD, 0)
    end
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
    fillItems(f, e)
    fillFooter(f, e)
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

-- An item loaded: its buttons fill in, and a tooltip open on one of them redraws, since a
-- material's name may be the one that loaded.
CP:On("GET_ITEM_INFO_RECEIVED", function(_, id)
    local f = ui.frame
    if not (f and f:IsShown()) then return end
    for _, b in ipairs(f.items) do
        if b:IsShown() and b.it then
            if b.waiting and b.it.item == id then paintItem(b) end
            if GameTooltip:IsShown() and GameTooltip:GetOwner() == b then Preview.Tip(b) end
        end
    end
end)
