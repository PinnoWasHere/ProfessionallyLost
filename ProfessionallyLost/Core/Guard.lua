-- Stops a second copy of ProfLost from loading. The stable and the Dev folder share saved
-- variables, so only one may run. The first copy to load sets the global ProfLost (Init.lua).
-- A later copy finds it, sets its namespace's `stopped` flag and prints one line. Every later
-- file of that copy begins "if CP.stopped then return end". The stopped copy makes one frame,
-- which waits for the first PLAYER_ENTERING_WORLD, prints there (chat frames can be rebuilt
-- after addons load and drop earlier lines), and unregisters.

local ADDON, CP = ...

-- True when another copy than `ns` is loaded already.
function CP.Guard(ns, folder)
    local first = rawget(_G, "ProfLost")
    if type(first) ~= "table" or first == ns then return false end
    ns.stopped = true
    local line = ("프로페셔널리 로스트: %s이(가) 이미 로드되어 있으므로 %s은(는) 비활성화 상태로 유지됩니다. 애드온 목록에서 둘 중 하나를 비활성화하세요."):format(
        tostring(first.name), tostring(folder))
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        self:SetScript("OnEvent", nil)
        print(line)
    end)
    return true
end

CP.Guard(CP, ADDON)
