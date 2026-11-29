local _, VV = ...
local PlayerAuras = {}
VV.PlayerAuras = PlayerAuras

local hiddenIDs = {}
local hooked = {}
local refreshPending

local function parseIDs(text)
    local ids, normalized = {}, {}
    if text:match("^%s*$") then return ids, "" end
    for field in (text .. ","):gmatch("([^,]*),") do
        local digits = field:match("^%s*(%d+)%s*$")
        local id = digits and tonumber(digits)
        if not id or id < 1 or id > 2147483647 then return nil end
        if not ids[id] then
            ids[id] = true
            normalized[#normalized + 1] = tostring(id)
        end
    end
    return ids, table.concat(normalized, ", ")
end

local function isSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function readSpellID(instanceID)
    local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", instanceID)
    if not isSecret(aura) and aura then return aura.spellId end
end

local function shouldHide(info)
    if isSecret(info) then return false end
    local instanceID = info.auraInstanceID
    if isSecret(instanceID) or not instanceID then return false end
    local ok, id = pcall(readSpellID, instanceID)
    return ok and not isSecret(id) and id ~= nil and hiddenIDs[id] == true
end

local function filter(frame)
    if not next(hiddenIDs) or not PlayerFrame or PlayerFrame.unit ~= "player"
        or not C_UnitAuras or not C_UnitAuras.GetAuraDataByAuraInstanceID then return end
    local auras = frame.auraInfo
    if isSecret(auras) or not auras then return end

    -- Compact the native list before it assigns buttons. Keep the original
    -- aura indices for tooltips and right-click cancellation.
    local nextSlot = 1
    for _, info in ipairs(auras) do
        if shouldHide(info) then
            if frame == BuffFrame and info.hideUnlessExpanded then
                frame.numHideableBuffs = frame.numHideableBuffs - 1
            end
        else
            auras[nextSlot] = info
            nextSlot = nextSlot + 1
        end
    end
    for index = #auras, nextSlot, -1 do auras[index] = nil end
end

local function hook(frame, method)
    if frame and not hooked[frame] and type(frame[method]) == "function" then
        hooksecurefunc(frame, method, filter)
        hooked[frame] = true
    end
end

local function refresh()
    if InCombatLockdown() then
        refreshPending = true
        return
    end
    refreshPending = nil
    if hooked[BuffFrame] then BuffFrame:Update() end
    if hooked[DebuffFrame] then DebuffFrame:Update() end
end

function PlayerAuras.SetHiddenIDs(text)
    local ids, normalized = parseIDs(text)
    if not ids then return nil, "Enter positive spell IDs separated by commas." end
    VV.db.hiddenAuraSpellIDs = normalized
    hiddenIDs = ids
    refresh()
    return normalized
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        hiddenIDs = parseIDs(VV.db.hiddenAuraSpellIDs) or {}
        hook(BuffFrame, "UpdatePlayerBuffs")
        hook(DebuffFrame, "UpdateAuras")
        if next(hiddenIDs) then refresh() end
    elseif refreshPending then
        refresh()
    end
end)
