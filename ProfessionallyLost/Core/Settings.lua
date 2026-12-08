local _, CP = ...
if CP.stopped then return end

-- Every setting a player can change, in one list; Daylight UI's options page for
-- ProfLost is built from it (UI/Plugin.lua). Each entry: `key` in CP.db, `label`,
-- `desc`, `kind` ("toggle", "choice" with `values` or a `choices()` giving values and order,
-- or "slider" with `min`, `max`, `step`), `group` (the heading it sits under) and `apply()`
-- (what changes right away).
-- `plans` marks a setting that changes what guides plan: true for every guide, or a set of
-- the guides' skill lines. The simulator's influence check tries only these as a
-- profession's coupling switch. `couples` names the profession (skill line) whose coupling
-- the setting switches, and `affects(guideKey)` (optional) says whether it can change that
-- guide; the guide window's header offers it as "with <profession>" (Settings.Switches).
-- `disabled(get)` dims a row and ignores its clicks; a greyed toggle draws off (Settings.Shown),
-- except a toggle without a key, which always draws its own `get()`.
-- `shown()` (toggles) overrides the position the switch draws. `when()` (toggles and buttons)
-- lists the row only while true; `confirm` (buttons) asks for a second click. A row
-- without a key stores its value elsewhere through `get()`, `set(v)` and `default()`.

local Settings = {}
CP.Settings = Settings

local REGISTER = "RegisterPlugin"   -- Daylight UI's method names, not game APIs
Settings.DAYLIGHT_CALLS = { plugin = REGISTER, module = "RegisterModule" }

local function refreshPanel()
    if CP.Plan and CP.Plan.Invalidate then CP.Plan.Invalidate() end
    if CP.Panel then CP.Panel:Refresh() end
end
local function refreshList() if CP.GatherList then CP.GatherList.Refresh() end end

-- The route menu's reset wording, by which gathering professions the player has (Gather.ResetKind).
Settings.RESET_LABEL = {
    herb = "모든 약초 표시", ore = "모든 광석 표시", leather = "모든 가죽 표시",
    both = "모든 약초와 광석 표시", herb_leather = "모든 약초와 가죽 표시",
    ore_leather = "모든 광석과 가죽 표시", all = "모든 약초, 광석, 가죽 표시",
}

-- "Plan for Enchanting": on by default. Init.lua's defaults are read at ADDON_LOADED,
-- after this file loads.
CP.DEFAULTS.deEnchant = true
CP.DEFAULTS.mapzRoute = true


-- True when the character has Enchanting, so "Plan for Enchanting" does something.
function Settings.HasEnchanting()
    return CP.Sourcing ~= nil and CP.Sourcing.PlayerSkills()[CP.Shared.ENCHANTING] == true
end

-- True when the character has Enchanting and another profession whose crafts disenchant, so
-- "Plan for Enchanting" has something to change.
function Settings.CanPlanEnchanting()
    if not Settings.HasEnchanting() then return false end
    for line, has in pairs(CP.Sourcing.PlayerSkills()) do
        if has and line ~= CP.Shared.ENCHANTING and Settings.Disenchants(line) then return true end
    end
    return false
end

-- True when the character has the profession (skill line) that setting `s` couples in, or `s`
-- couples none. Daylight UI's options page hides a coupling row while this is false.
function Settings.HasCoupled(s)
    if not (s and s.couples) then return true end
    return CP.Sourcing ~= nil and CP.Sourcing.PlayerSkills()[s.couples] == true
end

-- "Fish for Cooking" counts only while "Gather it yourself" is on.
function Settings.FishCook()
    return CP.db ~= nil and CP.db.fishCook == true and CP.db.collect ~= false
end

-- The price addon pick, kept in CP.db.priceSource, not by key. Its choices are read each time
-- the dropdown opens (Pricing.Listed), so an addon switched on later shows up.
local priceRow = {
    kind = "choice", group = "가격",
    label = "가격 애드온",
    desc = "어느 애드온의 경매장 가격을 사용할지 정합니다. 자동: 가격이 있는 첫 번째 애드온을 사용합니다. "
        .. "프로페셔널리 로스트 자체: 경매장의 가격 스캔 버튼으로 얻은 가격을 사용합니다. "
        .. "선택한 애드온에 가격이 없는 아이템은 다른 애드온의 가격을 사용합니다.",
    choices = function() return CP.Pricing.Listed() end,
    get = function() return CP.Pricing.Selected() end,
    set = function(key) return CP.Pricing.Choose(key) end,
    default = function() return CP.Pricing.config.automatic end,
    apply = function() end,
}

-- One of Glowey's Recipes' six hand-off switches (Core/Glowey.lua), with its label. The row keeps
-- no value of ProfLost's own: it reads and writes Glowey's Recipes' saved switch, so both pages
-- show the same. A job that follows the guide greys while Leveling guide is off, as on its page.
local function gloweyRow(job, label, desc)
    return { kind = "toggle", group = "전문 기술", label = label, desc = desc,
             when = function() return CP.Glowey.Loaded() end,
             disabled = function() return CP.Glowey.Idle(job) end,
             get = function() return CP.Glowey.Ours(job) end,
             set = function(v) return CP.Glowey.Set(job, v) end,
             default = function() return false end,
             apply = function() end }
end

-- The options page reads in this order: groups by first appearance, most used first, and a
-- switch that greys another sits right above it. Labels are four words or fewer. Values are
-- saved by `key`, so a new label or order keeps every player's choice.
Settings.LIST = {
    { key = "collect", group = "가이드", kind = "toggle", plans = true,
      label = "직접 채집",
      desc = "가이드가 경매장 없이 직접 채집하고 획득한 재료를 기준으로 계획을 세웁니다. 끄면 경매장 가격을 기준으로 계획하고 구매할 목록을 보여 줍니다.",
      apply = function() refreshPanel(); refreshList() end },
    -- Under it, what the current choice does. Daylight UI's text row reads it again on
    -- every setting change.
    { kind = "note", group = "가이드", text = function() return Settings.CollectNote(Settings.Current("collect")) end },
    { key = "fishCook", group = "가이드", kind = "toggle", plans = { [185] = true }, couples = 356,
      label = "요리용 낚시",
      desc = "낚시를 배웠다면 요리 가이드가 생선 요리법을 계획하고, 낚시 숙련도를 올리는 동안 생선을 저렴한 재료로 계산하며, "
          .. "채집 창에서 낚시 장소를 찾아 줍니다. 직접 채집이 켜져 있을 때만 적용됩니다.",
      disabled = function(get) return get("collect") == false end,
      apply = function() refreshPanel(); refreshList() end },
    { key = "deEnchant", group = "가이드", kind = "toggle", plans = true, couples = 333,
      affects = function(key) return Settings.Disenchants(key) end,
      label = "마법부여 고려",
      desc = "다른 가이드가 마법부여에 필요한 재료를 얻기 위해 마력 추출이 가능한 제작품을 우선하므로 재료가 더 많이 쓰입니다. "
          .. "마법부여와, 만든 아이템을 마력 추출할 수 있는 전문 기술을 함께 익히기 전에는 비활성화됩니다.",
      showAlways = true,
      disabled = function() return not Settings.CanPlanEnchanting() end,
      -- Greyed out, the switch reads off; the saved choice stays.
      shown = function() return Settings.CanPlanEnchanting() and Settings.Current("deEnchant") ~= false end,
      apply = function() refreshPanel(); refreshList() end },
    { key = "mapzRoute", group = "가이드", kind = "toggle",
      label = "Mapzeroth로 경로 안내",
      desc = "경로 지점 핀을 누르면 그곳까지의 Mapzeroth 경로를 계획하고 시작합니다. 끄면 게임 자체의 경로 지점을 설정합니다. Mapzeroth 애드온이 필요합니다.",
      disabled = function() return not CP.Mapz.Loaded() end,
      apply = function() end },
    -- The corner grip's vertical drag sets the same value in whole rows (Window.Resize).
    { key = "guideSteps", group = "가이드 창", kind = "slider", min = 1, max = 15, step = 1,
      label = "표시할 단계 수",
      desc = "가이드 창에 보이는 단계 수이며, 나머지는 스크롤됩니다. 창의 모서리를 위아래로 끌어도 설정됩니다.",
      apply = function() if CP.Panel then CP.Panel:Refresh() end end },
    -- The scale /dui unlock's mouse wheel sets on the guide window's mover: the same stored value.
    { kind = "slider", group = "가이드 창", min = 0.5, max = 2, step = 0.05, unit = "x",
      label = "가이드 창 크기",
      desc = "가이드 창의 크기이며, /dui unlock 상태에서 손잡이 위로 마우스 휠을 돌려 설정할 때와 같습니다. 부착된 채집 창도 이 크기를 따릅니다.",
      get = function() return CP.Window.PieceScale() end,
      set = function(v) CP.Window.SetPieceScale(v) end,
      default = function() return 1 end },
    { key = "textScale", group = "가이드 창", kind = "slider", min = 0.85, max = 1.15, step = 0.05, unit = "x",
      label = "글자 크기",
      desc = "가이드, 쇼핑 목록, 채집 창의 글자입니다.",
      apply = function()
          CP.Style.ApplyScale()
          if CP.Panel then CP.Panel:Refresh() end
          if CP.GatherList then CP.GatherList.Refresh() end
      end },
    { key = "font", group = "가이드 창", kind = "font",
      label = "글꼴",
      desc = "일반은 Daylight UI 글꼴을 사용합니다.",
      apply = function() CP.Style.ApplyFont() end },
    { key = "windowOpacity", group = "가이드 창", kind = "slider", min = 0.2, max = 1, step = 0.05,
      label = "창 불투명도",
      desc = "글자 뒤에서 가이드 창과 채집 창이 얼마나 짙게 보일지 정합니다. 기본값은 Daylight UI의 창 불투명도입니다.",
      apply = function() CP.Style.ApplyOpacity() end },
    { key = "hideInCombat", group = "가이드 창", kind = "toggle",
      label = "전투 중 숨김",
      desc = "전투 중에는 가이드 창을 숨기고 전투가 끝나면 다시 표시합니다. 전문 기술 창에서는 계속 표시됩니다.",
      apply = function() if CP.Window then CP.Window.Update() end end },
    { key = "openWithProfession", group = "가이드 창", kind = "toggle",
      label = "전문 기술 창과 함께 열기",
      desc = "전문 기술 창을 열 때마다 가이드 창을 열고, 그 창을 닫으면 가이드 창도 닫습니다. 직접 연 가이드는 계속 열려 있습니다. 부착된 채집 창도 함께 움직입니다. 직접 닫으면 다음에 전문 기술 창을 열 때까지 닫혀 있습니다.",
      apply = function() end },
    { key = "minimapButton", group = "가이드 창", kind = "toggle",
      label = "미니맵 버튼",
      desc = "미니맵에 버튼을 표시합니다. 왼쪽 클릭은 가이드 창, Shift 클릭은 채집 창, 오른쪽 클릭은 이 설정을 엽니다.",
      apply = function() if CP.Launcher then CP.Launcher.ApplyMinimap() end end },
    { key = "gatherAttached", group = "채집 창", kind = "toggle",
      label = "가이드 창에 부착",
      desc = "채집 창이 가이드 창에서 옆으로 펼쳐집니다. 끄면 독립된 창이 됩니다 (미니맵 버튼을 Shift 클릭하거나 /proflost gather).",
      apply = function() if CP.GatherPanel then CP.GatherPanel.SettingChanged() end end },
    { key = "gatherSide", group = "채집 창", kind = "choice",
      values = { left = "왼쪽", right = "오른쪽" },
      label = "부착 시 위치",
      desc = "부착된 채집 창이 가이드 창의 어느 쪽에서 열릴지 정합니다.",
      apply = function() if CP.GatherPanel then CP.GatherPanel.Layout() end end },
    -- The detached panel's own mover scale. Attached, the panel takes the guide window's scale.
    { kind = "slider", group = "채집 창", min = 0.5, max = 2, step = 0.05, unit = "x",
      label = "채집 창 크기",
      desc = "분리된 채집 창의 크기이며, /dui unlock 상태에서 손잡이 위로 마우스 휠을 돌려 설정할 때와 같습니다. 부착된 동안에는 가이드 창을 따릅니다.",
      disabled = function(get) return get("gatherAttached") ~= false end,
      get = function() return CP.GatherPanel.PieceScale() end,
      set = function(v) CP.GatherPanel.SetPieceScale(v) end,
      default = function() return 1 end },
    { key = "vendorAlerts", group = "채집 창", kind = "toggle",
      label = "도안 상인",
      desc = "현재 지역의 상인에게서 배울 수 있는 도안을 보여 줍니다. 새 도안은 깜박이다가 개수로 표시됩니다.",
      apply = function()
          if CP.VendorWatch.Check then CP.VendorWatch.Check() end
          refreshList()
      end },
    { key = "mapIcons", group = "채집 창", kind = "toggle",
      label = "지도에 아이콘 표시",
      desc = "ProfLost의 아이콘과 경로선을 세계 지도와 미니맵에 표시합니다. 꺼도 요청한 경로 지점과 화살표는 그대로 작동합니다.",
      apply = function()
          if CP.RouteMap then CP.RouteMap.IconsChanged() end
          if CP.VendorWatch then CP.VendorWatch.IconsChanged() end
      end },
    { key = "otherZones", group = "채집 창", kind = "toggle",
      disabled = function(get) return get("mapIcons") == false end,
      label = "다른 지역",
      desc = "레벨을 올리는 동안 같은 대륙의 나머지 경로와 사냥 장소가 흐리게 표시되어 미리 계획할 수 있습니다. "
          .. "현재 지역과 직접 고른 지역은 항상 전부 표시됩니다. 지도에 아이콘 표시가 꺼져 있으면 비활성화됩니다.",
      apply = function() if CP.RouteMap then CP.RouteMap.Refresh() end end },
    { key = "gatherHideInCombat", group = "채집 창", kind = "toggle",
      label = "전투 중 숨김",
      desc = "전투 중에는 분리된 채집 창을 숨기고 전투가 끝나면 다시 표시합니다. 부착된 상태에서는 가이드 창과 함께 숨겨집니다.",
      apply = function() if CP.Window then CP.Window.Update() end end },
    { key = "vendorButton", group = "상인", kind = "toggle",
      label = "가이드용 구매 버튼",
      desc = "상인 창에 프로페셔널리 로스트의 '가이드용 구매' 버튼을 표시합니다.",
      apply = function() if CP.Buying then CP.Buying.Update() end end },
    { key = "itemTooltip", group = "툴팁 및 가방", kind = "toggle",
      label = "아이템 툴팁",
      desc = "가이드에 아직 필요한 아이템 개수를 표시합니다.",
      apply = function() end },
    { key = "unitTooltip", group = "툴팁 및 가방", kind = "toggle",
      label = "무두질 툴팁",
      desc = "무두질로 얻는 확률, 필요한 숙련도, 모아야 할 개수를 표시합니다.",
      apply = function() end },
    { key = "neededMarks", group = "툴팁 및 가방", kind = "toggle",
      label = "가방 표시",
      desc = "가이드에 필요한 가방 속 아이템에 전문 기술 아이콘을 표시해 실수로 팔지 않도록 합니다.",
      apply = function() if CP.NeededMarks then CP.NeededMarks.Refresh() end end },
    priceRow,
    { kind = "note", group = "가격", text = function() return CP.Pricing.ChoiceNote() end },
    -- Jobs Glowey's Recipes does too, its six switches in its order. The rows show only while it is loaded.
    gloweyRow("guide", "레벨링 가이드",
        "켬: 프로페셔널리 로스트가 레벨링을 안내합니다. 끔: 전문 기술의 레벨링 가이드가 안내하며, 가이드 창은 "
        .. "직접 열기 전까지 닫혀 있고, 제작법에서 단계 표시가 사라집니다."),
    gloweyRow("buy", "구매 목록",
        "켬: 프로페셔널리 로스트의 '가이드용 구매' 버튼이 상인에게서 가이드에 필요한 것을 구매하고, 전문 기술은 "
        .. "제작 대기열에 필요한 것만 표시합니다. 레벨링 가이드가 꺼져 있으면 비활성화됩니다."),
    gloweyRow("trainer", "교관 창",
        "켬: 프로페셔널리 로스트의 가이드가 배울 제작법을 알려 주고, 전문 기술의 교관 표시줄에는 "
        .. "다음 단계만 표시됩니다. 레벨링 가이드가 꺼져 있으면 비활성화됩니다."),
    gloweyRow("tooltip", "아이템 툴팁의 가이드 줄",
        "켬: 프로페셔널리 로스트의 아이템 툴팁 줄이 가이드에 필요한 것을 알려 주고, 전문 기술은 자체 "
        .. "가이드 줄을 표시하지 않습니다. 끔: 전문 기술의 줄이 표시됩니다."),
    gloweyRow("prices", "스캔한 가격",
        "켬: 전문 기술도 프로페셔널리 로스트가 스캔한 경매장 가격을 사용하므로 한 번의 스캔으로 둘 다 해결됩니다."),
    gloweyRow("step", "단계 강조",
        "켬: 프로페셔널리 로스트의 가이드가 진행 중인 제작법을 전문 기술의 제작법 목록에서 강조합니다. "
        .. "레벨링 가이드가 꺼져 있으면 비활성화됩니다."),
    { kind = "button", group = "전문 기술",
      label = "전문 기술 열기", button = "열기",
      desc = "전문 기술 창을 엽니다.",
      when = function() return CP.Glowey.CanOpen() end,
      apply = function() CP.Glowey.Open() end },
    { kind = "button", group = "전문 기술",
      label = "전문 기술 설정", button = "열기",
      desc = "전문 기술의 자체 설정 페이지를 엽니다. 이곳과 같은 여섯 개의 스위치가 있습니다.",
      when = function() return CP.Glowey.CanOpenSettings() end,
      apply = function() CP.Glowey.OpenSettings() end },
    { kind = "button", group = "전문 기술",
      label = "모두 되돌리기", button = "되돌리기", confirm = true,
      desc = "여섯 개를 모두 켜서 프로페셔널리 로스트가 모든 작업을 맡습니다.",
      when = function() return CP.Glowey.Loaded() end,
      apply = function() CP.Glowey.PutBack() end },
    { kind = "button", group = "도움말",
      label = "버그 신고",
      desc = "버전 정보, 현재 위치, 가이드 단계, 최근 오류가 담긴 복사용 보고서를 엽니다.",
      apply = function() if CP.BugReport then CP.BugReport.Show() end end },
    { key = "whatsNew", group = "도움말", kind = "toggle",
      label = "새 소식 표시",
      desc = "업데이트 후 한 번 표시합니다.",
      apply = function() end },
    -- `button` is the word on the button; the label sits beside it (UI/Plugin.lua).
    { kind = "button", group = "도움말",
      label = "새 소식", button = "보기",
      desc = "이번 버전의 변경 사항입니다.",
      apply = function() if CP.News then CP.News.Show(true) end end },
    { key = "newerNotice", group = "도움말", kind = "toggle",
      label = "새 버전 알림",
      desc = "길드원, 파티원 또는 근처의 누군가가 더 새로운 Professionally Lost를 사용 중이면 접속 한 번당 한 번 알려 줍니다.",
      apply = function() end },
    -- Shown only while Daylight UI has its tour engine (UI/Tour.lua).
    { kind = "button", group = "도움말",
      label = "둘러보기",
      desc = "가이드 창의 주요 부분을 짧게 안내합니다. 가이드 창이 닫혀 있으면 먼저 엽니다.",
      when = function() return CP.Tour ~= nil and CP.Tour.Engine() ~= nil end,
      apply = function() if CP.Tour then CP.Tour.Replay() end end },
}

-- Each group's line under its heading on the options page.
Settings.GROUP_DESC = {
    ["가이드"] = "현재 숙련도부터 최대치까지 각 전문 기술의 단계와 제작, 구매, 채집할 것을 보여 줍니다.",
    ["채집 창"] = "가이드 창 옆의 창으로, 현재 지역에서 채집할 수 있는 것과 경로를 보여 줍니다.",
    ["가이드 창"] = "잠금 해제 모드(/dui unlock)에서 이동하거나, 잠금이 열려 있을 때 제목 표시줄을 끌어 이동합니다.",
    ["상인"] = "프로페셔널리 로스트가 상인 창에 추가하는 것입니다.",
    ["툴팁 및 가방"] = "가이드가 게임의 툴팁과 가방에 추가하는 줄입니다.",
    ["가격"] = "게임에서는 한 번에 한 애드온만 경매장을 스캔할 수 있습니다. 프로페셔널리 로스트가 가격을 가져올 애드온을 고르세요. 나머지는 빈틈을 채웁니다.",
    ["전문 기술"] = "전문 기술도 이 작업들을 할 수 있으며, 그 설정 페이지에 같은 스위치가 있습니다. "
        .. "켬: 프로페셔널리 로스트가 해당 작업을 맡습니다.",
    ["도움말"] = "문제가 있나요? 보고서에 원인을 찾는 데 필요한 정보가 담겨 있습니다.",
}

-- Groups in the order their first setting appears.
function Settings.Groups()
    local order, byName = {}, {}
    for _, s in ipairs(Settings.LIST) do
        if not byName[s.group] then
            byName[s.group] = {}
            order[#order + 1] = { name = s.group, desc = Settings.GROUP_DESC[s.group], items = byName[s.group] }
        end
        table.insert(byName[s.group], s)
    end
    return order
end

-- The "Gather it yourself" note for `on`, the setting's value.
Settings.COLLECT_NOTE = {
    on = "참고: 경매장 없이 직접 채집하고 획득한 재료를 기준으로 계획합니다. 가이드 단계는 채집한 재료를 우선하며 상점 탭은 숨겨집니다.",
    off = "참고: 경매장 가격을 기준으로 계획하며 구매할 목록을 상점 탭에 표시합니다.",
}

function Settings.CollectNote(on)
    return on and Settings.COLLECT_NOTE.on or Settings.COLLECT_NOTE.off
end

-- A setting's value now: Daylight UI's saved one while it is loaded (it is set before
-- ProfLost hears of the change), else CP.db's.
function Settings.Current(key)
    local DUI = Settings.Daylight()
    local v = DUI and DUI.API.GetSetting and DUI.API.GetSetting("ProfLost", key)
    if v ~= nil then return v end
    return CP.db and CP.db[key]
end

-- True when guide `key` has a recipe whose product disenchants: "Plan for Enchanting" can
-- change it. Kept per guide.
local disenchants = {}
function Settings.Disenchants(key)
    if disenchants[key] == nil then
        local guide = CP.Guides and CP.Guides[key]
        local any = false
        for _, r in pairs(guide and guide.recipes or {}) do
            if #CP.Shared.DEYield(r) > 0 then any = true break end
        end
        disenchants[key] = any
    end
    return disenchants[key]
end

-- The coupling switches for guide `key`: { { setting, line, on } } for each setting that
-- `couples` a profession the character has into this guide and is not greyed out.
function Settings.Switches(key)
    local out = {}
    local skills = CP.Sourcing and CP.Sourcing.PlayerSkills() or {}
    local function get(k) return Settings.Current(k) end
    for _, s in ipairs(Settings.LIST) do
        local plans = s.plans == true or (type(s.plans) == "table" and s.plans[key])
        if s.couples and plans and key ~= s.couples and skills[s.couples]
            and not (s.disabled and s.disabled(get)) and not (s.affects and not s.affects(key)) then
            out[#out + 1] = { setting = s, line = s.couples, on = Settings.Current(s.key) ~= false }
        end
    end
    return out
end

-- The position toggle `s` draws. Its own `shown()` when it has one, else off while the row is
-- greyed out (`disabled`), else the saved value. The saved choice is never changed here.
function Settings.Shown(s)
    if s.shown then return s.shown() end
    if s.disabled and s.disabled(function(k) return Settings.Current(k) end) then return false end
    return Settings.Current(s.key) ~= false
end

-- Saves setting `key` the way the options page does, for any control outside it. Through
-- Daylight UI's saved settings while it is loaded (its SettingChanged applies the value, and
-- Plugin.Sync reads it back at login), else here. Returns Daylight UI's answer when it took
-- the value (an options row treats an explicit false as a refusal), else Settings.Set's.
function Settings.Save(key, value)
    local DUI = Settings.Daylight()
    local viaDUI = DUI and type(DUI.Set) == "function"
    local took
    if viaDUI then took = DUI:Set("ProfLost", key, value) end
    local changed = Settings.Set(key, value)
    if viaDUI then return took end
    return changed
end

-- Turns toggle `key` over, through Settings.Save.
function Settings.Toggle(key)
    local v = not (Settings.Current(key) ~= false)
    Settings.Save(key, v)
    return v
end

-- Slider `key`'s nearest value to `v`: on its steps, between its min and max.
function Settings.Bound(key, v)
    local s = Settings.Find(key)
    v = math.floor((v - s.min) / s.step + 0.5) * s.step + s.min
    return math.max(s.min, math.min(s.max, v))
end

function Settings.Find(key)
    if key == nil then return nil end   -- buttons have no key
    for _, s in ipairs(Settings.LIST) do
        if s.key == key then return s end
    end
end

-- Sets a setting and applies it. Returns true when it changed.
function Settings.Set(key, value)
    local s = Settings.Find(key)
    if not s or not CP.db or CP.db[key] == value then return false end
    CP.db[key] = value
    -- The player's own pick now.
    if key == "hideInCombat" then CP.db.hideInCombatCarried = nil end
    if key == "hideInCombat" or key == "gatherHideInCombat" then CP.db.gatherHideCarried = nil end
    if key == "gatherSide" then CP.db.gatherSideCarried = nil end
    s.apply()
    return true
end

-- Daylight UI's plugin API (1.1 or later) is there: always in game (a required
-- dependency), never in the headless tests unless they put in a stand-in.
local DAYLIGHT = "DaylightUI"  -- the addon's global; an optional dependency, not a game API

-- Daylight UI's addon table when its plugin API can be used, else nil.
function Settings.Daylight()
    local addon = _G[DAYLIGHT]
    local API = addon and addon.API
    if API and API.major == 1 and (API.minor or 0) >= 1 and type(addon[REGISTER]) == "function" then return addon end
end

function Settings.InDaylight()
    return Settings.Daylight() ~= nil
end
