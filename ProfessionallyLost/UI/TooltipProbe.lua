local _, CP = ...
if CP.stopped then return end

-- Developer probe (/proflost probe tooltips): prints to chat what the game hands an
-- object tooltip, so a pool, vein or herb node can be checked on a client. Off until
-- switched on, and every handler stops at once when it is off.

local Probe = {}
CP.TooltipProbe = Probe

local on = false
local hookedPost, hookedShow = false, false

-- tostring that survives secret values and odd types.
local function str(v)
    local ok, s = pcall(tostring, v)
    return ok and s or "?"
end

-- The first line of a tooltip's data, or of the tooltip itself.
local function firstLine(tooltip, data)
    local text
    local lines = type(data) == "table" and data.lines
    if type(lines) == "table" and type(lines[1]) == "table" then text = lines[1].leftText end
    if text == nil and tooltip and tooltip.GetName then
        local name = tooltip:GetName()
        local left = name and _G[name .. "TextLeft1"]
        if left and left.GetText then
            local ok, t = pcall(left.GetText, left)
            if ok then text = t end
        end
    end
    return text
end

-- One chat line for an Object post call.
function Probe.OnObject(tooltip, data)
    if not on then return end
    local keys = {}
    if type(data) == "table" then
        for k in pairs(data) do keys[#keys + 1] = str(k) end
        table.sort(keys)
    end
    CP:Print(("probe object: first line %s, type %s, id %s, guid %s, keys %s"):format(
        str(firstLine(tooltip, data)), str(data and data.type), str(data and data.id),
        str(data and data.guid), table.concat(keys, ",")))
end

-- One chat line when GameTooltip shows with no unit and no item.
function Probe.OnShow(tooltip)
    if not on then return end
    local unit, item
    if tooltip.GetUnit then
        local ok, _, u = pcall(tooltip.GetUnit, tooltip)
        if ok then unit = u end
    end
    if tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok then item = link end
    end
    if unit ~= nil or item ~= nil then return end
    CP:Print(("probe show: first line %s, GetUnit nil, GetItem nil"):format(str(firstLine(tooltip))))
end

function Probe.IsOn()
    return on
end

-- Switches the probe and says what it hooked.
function Probe.Set(value)
    on = value and true or false
    if not on then
        CP:Print("tooltip probe off.")
        return
    end
    local types = _G.Enum and _G.Enum.TooltipDataType
    if not (types and types.Object) then
        CP:Print("tooltip probe on, but Enum.TooltipDataType.Object does not exist here; only the no-data-type path is watched.")
    elseif not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then
        CP:Print("tooltip probe on, but TooltipDataProcessor.AddTooltipPostCall does not exist here.")
    elseif not hookedPost then
        hookedPost = true
        TooltipDataProcessor.AddTooltipPostCall(types.Object, Probe.OnObject)
    end
    if not hookedShow and GameTooltip then
        hookedShow = true
        GameTooltip:HookScript("OnShow", Probe.OnShow)
    end
    CP:Print("tooltip probe on: hover a pool, vein and herb node and paste the chat lines.")
end
