local _, CP = ...
if CP.stopped then return end

-- The first-run tour: nine cards (ten while an extra shows) over the guide window on Daylight UI's own tour card
-- (DaylightUI.Tour), so the dim, the light, the card, Back, Next and Skip tour are
-- Daylight UI's. The mouse reaches the window the whole time.
--
-- It comes with the first show of the guide window on each character. Done, Skip tour and
-- Escape save CP.charDB.tourSeen. A fight, the window closing or a /reload end it without
-- saving, so the next show brings it again. The options page's Take the tour runs it again.
--
-- The tour opens what its cards talk about: One view, the window unfolded, the Shop tab, the
-- gathering panel in Follow the guide. However it ends, it puts each of these back.
--
-- Every engine call goes through Tour.Engine(), the one seam a standalone ProfLost fills
-- with its own engine.

local Panel, Window, GP = CP.Panel, CP.Window, CP.GatherPanel
local panel = Panel.frame

local Tour = {}
CP.Tour = Tour

Tour.KEY = "proflost"

-- After the window shows, before the first card: the window lays itself out first.
Tour.DELAY = 0.5

-- How often a waiting start looks again while another tour runs.
Tour.POLL = 0.5

-- Seconds a card waits after switching a tab or the view, so the light finds the new layout.
Tour.SETTLE = 0.2

-- The gathering panel's card waits for the panel's slide.
Tour.GATHER_SETTLE = GP.SLIDE + 0.1

-- The engine's calls ProfLost uses (Daylight UI internals).
Tour.CALLS = { "Run", "Running", "Stop", "Pop" }

-- Daylight UI's tour engine as { Run, Running, Stop, Pop }, or nil when it lacks any of them.
function Tour.Engine()
    local dui = rawget(_G, "DaylightUI")
    local engine = type(dui) == "table" and dui.Tour
    if type(engine) ~= "table" then return nil end
    local out = {}
    for _, name in ipairs(Tour.CALLS) do
        if type(engine[name]) ~= "function" then return nil end
        out[name] = engine[name]
    end
    return out
end

-- `text` in the tour's accent, as its cards name a button.
local function pop(text)
    local E = Tour.Engine()
    local ok, out = false, nil
    if E then ok, out = pcall(E.Pop, text) end
    return ok and type(out) == "string" and out or text
end

-- Every word the cards show. %s slots take accented names.
Tour.WORDS = {
    welcome = { title = "프로페셔널리 로스트에 오신 것을 환영합니다",
        text = "가이드 창을 간단히 살펴봅니다. %s, %s(으)로 카드를 넘기고, %s(으)로 닫습니다." },
    profession = { title = "내 전문 기술",
        text = "드롭다운에서 가이드가 보여 줄 전문 기술을 고릅니다. %s은(는) 한 전문 기술의 단계를, %s은(는) 전문 기술별 카드를 보여 줍니다." },
    steps = { title = "단계",
        text = "현재 숙련도부터 최대치까지 제작할 것을 순서대로 보여 줍니다. 단계를 클릭하면 아래에 자세히 표시됩니다.",
        key = "단계를 클릭하면 아래에 자세히 표시됩니다" },
    extras = { title = "추가 제작",
        text = "추가 제작은 가진 재료를 사용해 단계보다 저렴하게 만듭니다. 하나를 제작하면 단계 진행에도 포함됩니다.",
        key = "하나를 제작하면 단계 진행에도 포함됩니다" },
    details = { title = "단계 카드",
        text = "선택한 단계의 재료, 보유량과 부족한 양, 그리고 제작하거나 전문 기술 창을 여는 버튼입니다.",
        key = "부족한 양" },
    shop = { title = "상점",
        text = "가이드에 필요해서 구매해야 하는 모든 것을 경매장 가격으로 보여 줍니다. 경매장에서 구매하면 목록에서 체크됩니다.",
        key = "가이드에 필요해서 구매해야 하는 모든 것",
        hidden = "%s이(가) 꺼져 있으면 가이드가 경매장 가격을 기준으로 계획하고, %s 탭에 구매할 목록이 표시됩니다." },
    gather = { title = "채집 창",
        text = "이 지역에서 채집할 수 있는 것과 지도 위의 경로를 보여 줍니다. %s은(는) 가이드에 필요한 것을 채집합니다.",
        key = "지도 위의 경로",
        none = "채집 전문 기술을 익히면 이 창에 현재 지역에서 채집할 수 있는 것이 표시되고 경로가 그려집니다.",
        noneKey = "현재 지역에서 채집할 수 있는 것" },
    zone = { title = "지역 이름",
        text = "지역 이름을 클릭하면 다른 지역을 계획할 수 있습니다. 오른쪽 클릭하면 현재 지역으로 돌아갑니다.",
        key = "오른쪽 클릭하면 현재 지역으로 돌아갑니다" },
    mode = { title = "가이드 따르기 또는 파밍",
        text = "이 메뉴로 경로를 전환합니다. %s은(는) 가이드에 필요한 것을 채집하고, %s은(는) 골드를 벌기 위해 직접 고른 것을 채집합니다.",
        key = "골드를 벌기 위해" },
    settings = { title = "설정",
        text = "제목을 오른쪽 클릭하면 설정이 열립니다. 그곳의 %s을(를) 누르면 이 둘러보기를 다시 볼 수 있습니다.",
        key = "제목을 오른쪽 클릭하면 설정이 열립니다" },
    skipped = "둘러보기를 건너뛰었습니다. 프로페셔널리 로스트 설정의 %s을(를) 누르면 다시 볼 수 있습니다.",
    replay = "둘러보기",
}

local W = Tour.WORDS

-- A card's text with its key phrase in the accent, before the %s slots fill.
local function mark(card, text, key)
    local from, to = text:find(key or card.key, 1, true)
    if not from then return text end
    local lit = pop(key or card.key):gsub("%%", "%%%%")
    return text:sub(1, from - 1) .. lit .. text:sub(to + 1)
end

-- What the tour changed, and what it found before: set by the first card, put back at the end.
local before

local function shown(f) return f ~= nil and f:IsVisible() and f or nil end

local function gathering()
    return next(CP.Gather.Skills()) ~= nil
end

-- The window as the tour found it.
local function record()
    if before then return end
    local db, char = CP.db or {}, CP.charDB or {}
    before = {
        tab = Panel.current, mode = char.guideMode,
        collapsed = db.windowCollapsed, collapsedAll = db.windowCollapsedAll,
        gatherShowing = GP.Showing(), gatherOpen = db.gatherOpen, gatherClosed = db.gatherPanelClosed,
        routeMode = db.routeMode,
    }
end

-- One view, unfolded: the dropdown, the step list and the step card all show.
local function openView()
    if Window.Mode() ~= "one" then Window.SetMode("one") end
    if Window.Folded() then Window.SetFolded(false) end
end

local function pickTab(key)
    if Panel.current ~= key then Panel.SelectTab(key) end
end

-- The gathering panel out, routing in Follow the guide.
local function openGather()
    if not gathering() then return end
    if CP.db.routeMode ~= nil then
        CP.db.routeMode = nil
        CP.GatherList.RouteChanged()
    end
    if not GP.Showing() then GP.Open() end
end

-- Puts back everything the tour changed.
function Tour.Restore()
    local b = before
    before = nil
    if not (b and CP.db) then return end
    local db = CP.db
    if db.routeMode ~= b.routeMode then
        db.routeMode = b.routeMode
        CP.GatherList.RouteChanged()
    end
    if GP.Showing() and not b.gatherShowing then GP.Close() end
    db.gatherOpen, db.gatherPanelClosed = b.gatherOpen, b.gatherClosed
    GP.Layout(true)
    if CP.charDB then CP.charDB.guideMode = b.mode end
    db.windowCollapsed, db.windowCollapsedAll = b.collapsed, b.collapsedAll
    if b.tab then pickTab(b.tab) end
    Window.Chrome()
    Panel:Refresh()
end

-- The stops ---------------------------------------------------------------------------

local function guideStop() openView(); pickTab("guide") end

-- The first extra row the step list draws, or nil while none shows.
local function extraRow()
    local ui = CP.GuideTab.ui
    if not (ui.live and (ui.extraCount or 0) > 0 and shown(ui.scroll)) then return nil end
    local found
    if ui.scroll.ForEachFrame then
        ui.scroll:ForEachFrame(function(frame)
            if not found and frame.row and frame.row.supplement and frame:IsVisible() then found = frame end
        end)
    end
    return found or ui.scroll
end

Tour.STEPS = {
    { id = "welcome", title = W.welcome.title,
      text = function() return W.welcome.text:format(pop("Next"), pop("Back"), pop("Skip tour")) end,
      enter = function() record(); openView() end, settle = Tour.SETTLE },
    { id = "profession", title = W.profession.title,
      text = function() return W.profession.text:format(pop(Window.VIEW_WORDS.one), pop(Window.VIEW_WORDS.all)) end,
      enter = openView, settle = Tour.SETTLE,
      part = function() return shown(Window.pickButton), shown(Window.switchButton) end },
    { id = "steps", title = W.steps.title,
      text = function() return mark(W.steps, W.steps.text) end,
      enter = guideStop, settle = Tour.SETTLE,
      part = function()
          if not CP.GuideTab.ui.live then return nil end
          return shown(CP.GuideTab.ui.scroll)
      end },
    { id = "extras", title = W.extras.title,
      text = function() return mark(W.extras, W.extras.text) end,
      available = function() return (CP.GuideTab.ui.extraCount or 0) > 0 end,
      enter = guideStop, settle = Tour.SETTLE,
      part = function() return extraRow() end },
    { id = "details", title = W.details.title,
      text = function() return mark(W.details, W.details.text) end,
      enter = guideStop, settle = Tour.SETTLE,
      part = function() return shown(CP.GuideTab.ui.details) end },
    { id = "shop", title = W.shop.title,
      text = function()
          local tab = Panel.tabs.shop
          if tab and tab.content:IsVisible() then return mark(W.shop, W.shop.text) end
          return W.shop.hidden:format(pop(CP.Settings.Find("collect").label), pop(W.shop.title))
      end,
      enter = function() openView(); pickTab("shop") end, settle = Tour.SETTLE,
      part = function()
          local tab = Panel.tabs.shop
          local content = tab and shown(tab.content)
          if not content then return nil end
          return content, shown(tab.button)
      end },
    { id = "gather", title = W.gather.title,
      text = function()
          if not gathering() then return mark(W.gather, W.gather.none, W.gather.noneKey) end
          return mark(W.gather, W.gather.text):format(pop(CP.GatherList.MODE_LABEL.level))
      end,
      enter = openGather, settle = Tour.GATHER_SETTLE,
      part = function()
          if not gathering() then return nil end
          return shown(GP.sheet)
      end },
    { id = "zone", title = W.zone.title,
      text = function() return mark(W.zone, W.zone.text) end,
      available = gathering,
      enter = openGather, settle = Tour.SETTLE,
      part = function()
          if not (gathering() and GP.Showing()) then return nil end
          return shown(CP.GatherList.head.zone)
      end },
    { id = "mode", title = W.mode.title,
      text = function() return mark(W.mode, W.mode.text):format(CP.GatherList.MODE_LABEL.level, pop("파밍")) end,
      enter = openGather, settle = Tour.SETTLE,
      part = function()
          if not (gathering() and GP.Showing()) then return nil end
          return shown(CP.GatherList.head.filter)
      end },
    { id = "settings", title = W.settings.title,
      text = function() return mark(W.settings, W.settings.text):format(pop(W.replay)) end,
      part = function() return shown(Panel.logo), shown(Panel.title) end },
}

-- The engine leaves a stop with no next one only as the tour ends, however it ends.
for _, step in ipairs(Tour.STEPS) do
    step.leave = function(nextStep)
        if nextStep == nil then Tour.Restore() end
    end
end

-- Running -----------------------------------------------------------------------------

local waiting   -- the token of a start waiting for its delay or another tour

function Tour.Running()
    local E = Tour.Engine()
    return E ~= nil and E.Running(Tour.KEY) == true
end

function Tour.Waiting() return waiting ~= nil end

function Tour.Seen() return CP.charDB ~= nil and CP.charDB.tourSeen == true end

-- The cards this player gets, in order. A card with an `available` test that fails is left out.
function Tour.List()
    local out = {}
    for _, step in ipairs(Tour.STEPS) do
        if not step.available or step.available() then out[#out + 1] = step end
    end
    return out
end

local function run(E)
    -- The extras card is in the list only while the step list shows an extra, so the guide
    -- shows first.
    record()
    guideStop()
    local ok = E.Run(Tour.List(), {
        key = Tour.KEY,
        through = true,
        skipped = W.skipped:format(pop(W.replay)),
        finished = function() if CP.charDB then CP.charDB.tourSeen = true end end,
    })
    if not ok then Tour.Restore() end
    return ok == true
end

-- Starts once the window shows, out of a fight, with no other tour running.
local function try(token)
    if waiting ~= token then return end
    local E = Tour.Engine()
    if not (E and panel:IsShown()) or InCombatLockdown() then
        waiting = nil
        return
    end
    if E.Running() then
        C_Timer.After(Tour.POLL, function() try(token) end)
        return
    end
    waiting = nil
    run(E)
end

local function queue()
    local token = {}
    waiting = token
    C_Timer.After(Tour.DELAY, function() try(token) end)
end

-- The guide window showed: the first time on this character, the tour comes with it.
function Tour.Offer()
    if not CP.charDB or Tour.Seen() or waiting or Tour.Running() then return end
    if CP.Preview and CP.Preview.On() then return end
    if InCombatLockdown() or not Tour.Engine() then return end
    queue()
end

-- Runs the tour again from its first card, opening the guide window if it is shut. False in
-- a fight, while it runs, or without the engine.
function Tour.Replay()
    if not Tour.Engine() or InCombatLockdown() or Tour.Running() then return false end
    if not panel:IsShown() then Window.Open() end
    if not panel:IsShown() then return false end
    if not waiting then queue() end
    return true
end

-- Ends the tour, or a start still waiting, without saving.
function Tour.End()
    waiting = nil
    local E = Tour.Engine()
    if E and Tour.Running() then E.Stop() end
end

panel:HookScript("OnShow", function() Tour.Offer() end)
panel:HookScript("OnHide", function() Tour.End() end)
CP:On("PLAYER_REGEN_DISABLED", function() Tour.End() end)
