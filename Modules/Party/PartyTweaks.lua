local _, VV = ...
local addon = VV.Party
-- WoW Forever: decorate Blizzard's frames without replacing their artwork,
-- unit buttons, event handlers, or secure mixin methods.
local ICON_SIZE, ICON_GAP, BUFFS_PER_ROW, MAX_BUFFS = 14, 2, 8, 16
local PLAYER_ICON_SIZE, AURA_SCAN_LIMIT = ICON_SIZE + 5, 40
local ROW_STEP = PLAYER_ICON_SIZE + ICON_GAP
local TOP_INSET = 1
local ROW_HEIGHT = PLAYER_ICON_SIZE * 2 + ICON_GAP
local COMBAT_HEIGHT = ICON_SIZE * 2 + ICON_GAP
-- Blizzard's DebuffTypeColor values (FrameXML/BuffFrame.lua). Prefer the
-- client's table when present, including any accessibility customization.
local debuffColors = {
    Magic = {r=0.20, g=0.60, b=1.00}, Curse = {r=0.60, g=0.00, b=1.00},
    Disease = {r=0.60, g=0.40, b=0}, Poison = {r=0, g=0.60, b=0},
}
local states, lastError = {}, nil
local driver = CreateFrame("Frame")
local ready, elapsed, auraElapsed = false, 0, 0
local refreshQueued = false
local queueRefresh
local colorRecords = setmetatable({}, {__mode="k"})
local desaturationRecords = setmetatable({}, {__mode="k"})
local debuffHooks = setmetatable({}, {__mode="k"})
local partyLayouts = setmetatable({}, {__mode="k"})
local compactLayouts = setmetatable({}, {__mode="k"})
local assignedRoles, rosterRolesPending = {}, false
local colorHealth
local TARGET_GAP, TARGET_ART_SCALE = 8, 0.75
local TARGET_ART_WIDTH, TARGET_ART_HEIGHT = 120, 49
local TARGET_WIDTH = TARGET_ART_WIDTH * TARGET_ART_SCALE
local TARGET_FRAME_LEVEL_OFFSET = 3
local DEBUFF_FRAME_LEVEL_OFFSET = TARGET_FRAME_LEVEL_OFFSET + 5
local DEBUFF_TARGET_ALPHA = 0.5
local ordinaryDebuffGlow = {r=0.8, g=0.35, b=0.15}
local PLAYER_BAR_ATLAS = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
local playerPowerArt = {MANA="Mana", RAGE="Rage", FOCUS="Focus", ENERGY="Energy"}
local popupSuppressed, previousPopupSetting

local function feature(key)
    return VV.IsModuleEnabled("party") and VV.db.party[key]
end

local function updateBuffPopup()
    if feature("buffs") then
        if not popupSuppressed then
            previousPopupSetting = HIDE_PARTY_MEMBER_BUFF_TOOLTIP
            popupSuppressed = true
        end
        HIDE_PARTY_MEMBER_BUFF_TOOLTIP = true
        if PartyMemberBuffTooltip then PartyMemberBuffTooltip:Hide() end
    elseif popupSuppressed then
        HIDE_PARTY_MEMBER_BUFF_TOOLTIP = previousPopupSetting
        popupSuppressed = false
    end
end

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function readable(value)
    if not secret(value) then return value end
    return nil -- Callers such as type() need one result even for a secret value.
end

local function attempt(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then lastError = tostring(result) end
    return ok, result
end

local function visible(member)
    local ok, value = attempt(member.IsVisible, member)
    if ok then return readable(value) end
end

local function auraField(aura, key)
    local ok, value = attempt(function() return aura[key] end)
    if ok then return readable(value) end
end

local function raidStyle()
    local manager = _G.EditModeManagerFrame
    if manager and manager.UseRaidStylePartyFrames then
        local ok, value = attempt(manager.UseRaidStylePartyFrames, manager)
        if ok and readable(value) ~= nil then return readable(value) == true end
    end
    if GetCVarBool then
        local ok, value = attempt(GetCVarBool, "useCompactPartyFrames")
        if ok and readable(value) == true then return true end
    end
    local compact = _G.CompactPartyFrame
    return compact and visible(compact) == true or false
end

local function hideIcon(icon)
    if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
    icon.unit, icon.auraID, icon.auraIndex = nil, nil, nil
    icon:Hide()
end

local function clearRow(state)
    for _, icon in ipairs(state.icons) do hideIcon(icon) end
    if state.nativeBuffs then
        attempt(state.nativeBuffs.SetEnabled, state.nativeBuffs, false)
        state.nativeBuffs:Hide()
        attempt(state.nativeBuffs.SetUnit, state.nativeBuffs, "none")
        state.nativeBuffUnit = nil
    end
    state.row:Hide()
end

local function tooltip(icon)
    if not icon.unit then return end
    GameTooltip:SetOwner(icon, "ANCHOR_BOTTOMRIGHT")
    local ok
    if icon.auraID and GameTooltip.SetUnitBuffByAuraInstanceID then
        ok = attempt(GameTooltip.SetUnitBuffByAuraInstanceID, GameTooltip, icon.unit, icon.auraID)
    elseif icon.auraIndex and GameTooltip.SetUnitBuff then
        ok = attempt(GameTooltip.SetUnitBuff, GameTooltip, icon.unit, icon.auraIndex, "HELPFUL")
    end
    if ok then GameTooltip:Show() else GameTooltip:Hide() end
end

local function createState(member)
    local row = CreateFrame("Frame", nil, member)
    row:SetSize(BUFFS_PER_ROW * ROW_STEP - ICON_GAP, ROW_HEIGHT)
    row:SetFrameLevel(member:GetFrameLevel() + 5)
    row:Hide()
    local state = { member = member, row = row, icons = {}, baseHeight = member:GetHeight() }
    for index = 1, MAX_BUFFS do
        local icon = CreateFrame("Frame", nil, row)
        icon:SetSize(ICON_SIZE, ICON_SIZE)
        icon:SetPoint("TOPLEFT", row, "TOPLEFT", ((index - 1) % BUFFS_PER_ROW) * (ICON_SIZE + ICON_GAP),
            -math.floor((index - 1) / BUFFS_PER_ROW) * ROW_STEP)
        icon.border = icon:CreateTexture(nil, "BACKGROUND")
        icon.border:SetAllPoints()
        icon.border:SetColorTexture(0.08, 0.08, 0.08, 1)
        icon.borderStyle, icon.borderInset = "plain", 1
        icon.texture = icon:CreateTexture(nil, "ARTWORK")
        icon.texture:SetPoint("TOPLEFT", 1, -1)
        icon.texture:SetPoint("BOTTOMRIGHT", -1, 1)
        icon.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        icon.cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
        icon.cooldown:SetAllPoints(icon.texture)
        icon.cooldown:SetReverse(true)
        icon.cooldown:SetDrawEdge(false)
        icon.cooldown:SetHideCountdownNumbers(true)
        local cover = CreateFrame("Frame", nil, icon)
        cover:SetAllPoints(icon)
        cover:SetFrameLevel(icon.cooldown:GetFrameLevel() + 1)
        icon.count = cover:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        icon.count:SetPoint("BOTTOMRIGHT", 1, -1)
        icon:EnableMouse(true)
        -- Hover tooltips work; targeting and click-casting pass through.
        icon:SetMouseClickEnabled(false)
        icon:SetScript("OnEnter", tooltip)
        icon:SetScript("OnLeave", function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        icon:Hide()
        state.icons[index] = icon
    end
    states[member] = state
    return state
end

local function memberUnit(member)
    local unit = readable(member.displayedUnit) or readable(member.overrideUnit) or readable(member.unit)
        or readable(member.unitToken)
    if type(unit) == "string" then return unit end
end

-- Match the player frame's texture sampling so the stock border can blend
-- between texels when Edit Mode or UI scale puts it between screen pixels.
local borderSampling = setmetatable({}, {__mode="k"})
local borderTextures = {"Texture", "Flash"}
local function updateBorderSampling(member, enabled)
    if InCombatLockdown() then return end
    for _, key in ipairs(borderTextures) do
        local texture = member[key]
        local original = texture and borderSampling[texture]
        if enabled and texture and texture.IsSnappingToPixelGrid and texture.GetTexelSnappingBias
            and texture.SetSnapToPixelGrid and texture.SetTexelSnappingBias then
            local snap, bias = texture:IsSnappingToPixelGrid(), texture:GetTexelSnappingBias()
            if snap or bias ~= 0 then
                borderSampling[texture] = original or {snap=snap, bias=bias}
                texture:SetTexelSnappingBias(0)
                texture:SetSnapToPixelGrid(false)
            end
        elseif original then
            texture:SetTexelSnappingBias(original.bias)
            texture:SetSnapToPixelGrid(original.snap)
            borderSampling[texture] = nil
        end
    end
end

local function createLevelBadge(parent, size)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetFrameLevel(parent:GetFrameLevel() + 3)
    badge:SetSize(size, size)

    local background = badge:CreateTexture(nil, "ARTWORK")
    background:SetAllPoints()
    local content = _G.PlayerLevelText and _G.PlayerLevelText:GetParent()
    local circle = content and content.LevelBackgroundCircle
    local atlas = circle and circle:GetAtlas()
    if atlas then
        background:SetAtlas(atlas)
    elseif circle and circle:GetTexture() then
        background:SetTexture(circle:GetTexture())
        background:SetTexCoord(circle:GetTexCoord())
    else
        background:SetAtlas("CircleMask")
        background:SetVertexColor(0.69, 0.53, 0.33)
        local center = badge:CreateTexture(nil, "ARTWORK", nil, 1)
        center:SetAtlas("CircleMask")
        center:SetVertexColor(0.13, 0.10, 0.08)
        center:SetPoint("TOPLEFT", 1.5, -1.5)
        center:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    end

    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge.text:SetPoint("CENTER")
    return badge
end

local function updateLevelBadge(state, portraitStyle)
    local badge, member = state.levelBadge, state.member
    local portrait = member.Portrait or member.portrait
    local level
    if portraitStyle and state.active and portrait and visible(member) then
        local unit = readable(member.unit) or memberUnit(member)
        if type(unit) == "string" then
            local ok, value = attempt(UnitLevel, unit)
            if ok then level = readable(value) end
        end
    end
    if type(level) ~= "number" or level <= 0 then
        if badge then badge:Hide() end
        return
    end
    if not badge then
        if InCombatLockdown() then return end
        badge = createLevelBadge(member, 21)
        badge:SetPoint("CENTER", portrait, "BOTTOMLEFT", 5, 5)
        state.levelBadge = badge
    end
    badge.text:SetText(level)
    badge:Show()
end

-- Read the native member's unit on each refresh so pooled and sorted frames
-- follow the roster. The artwork can update independently of protected clicks.
local function targetUnit(member)
    local unit = memberUnit(member)
    if not unit then return end
    if unit == "player" or unit:match("^party[1-4]$") then return unit .. "target" end
end

local function portraitCenterY(member)
    local portrait = member.Portrait or member.portrait
    if portrait and portrait.GetTop and member.GetTop then
        local ok, offset = attempt(function()
            local top, memberTop = readable(portrait:GetTop()), readable(member:GetTop())
            local height = readable(portrait:GetHeight())
            if type(top) == "number" and type(memberTop) == "number" and type(height) == "number" then
                return top - height / 2 - memberTop
            end
        end)
        if ok and type(offset) == "number" then return offset end
    end
    return -24.5
end

local function targetBar(parent, atlas, textSize, splitText)
    local bar = CreateFrame("StatusBar", nil, parent)
    local fill = bar:CreateTexture(nil, "BORDER")
    fill:SetAtlas(atlas)
    bar:SetStatusBarTexture(fill)
    bar:EnableMouse(false)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    if textSize then
        local function label(point, x)
            local text = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
            text:SetTextHeight(textSize)
            text:SetPoint(point, bar, point, x, 0)
            return text
        end
        bar.centerText = label("CENTER", 0)
        if splitText then
            bar.leftText = label("LEFT", 4)
            bar.rightText = label("RIGHT", -2)
        end
    end
    return bar
end

local function targetMask(parent, texture, atlas)
    local mask = parent:CreateMaskTexture()
    mask:SetAtlas(atlas, true)
    texture:AddMaskTexture(mask)
    return mask
end

local function fitPortraitTargetMask(bar, atlas, x, y, originalHeight)
    local mask = targetMask(bar, bar:GetStatusBarTexture(), atlas)
    local scaleX, scaleY = bar:GetWidth() / 70, bar:GetHeight() / originalHeight
    mask:SetSize(mask:GetWidth() * scaleX, mask:GetHeight() * scaleY)
    -- Resize with the bar so the rounded corners stay fixed as it fills.
    mask:SetPoint("TOPLEFT", bar, "TOPLEFT", x * scaleX, y * scaleY)
end

local function targetName(parent, font)
    local name = parent:CreateFontString(nil, "OVERLAY", font)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    return name
end

local function createPortraitTarget(frame)
    -- The native TargetofTargetFrameTemplate calls into the TargetFrame
    -- controller. Use its artwork and dimensions on our own display regions.
    local art = CreateFrame("Frame", nil, frame)
    art:SetSize(TARGET_ART_WIDTH, TARGET_ART_HEIGHT)
    art:SetScale(TARGET_ART_SCALE)
    art:SetPoint("CENTER", frame)
    art:EnableMouse(false)

    frame.portrait = art:CreateTexture(nil, "BACKGROUND", nil, 1)
    frame.portrait:SetSize(37, 37)
    frame.portrait:SetPoint("TOPLEFT", 5, -5)
    targetMask(art, frame.portrait, "CircleMask"):SetAllPoints(frame.portrait)

    frame.chrome = art:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.chrome:SetAtlas("UI-HUD-UnitFrame-TargetofTarget-PortraitOn", true)
    frame.chrome:SetPoint("CENTER")

    local barLeft, barWidth = 44.5, 71.25
    frame.health = targetBar(art, PLAYER_BAR_ATLAS .. "Health", 8, true)
    frame.health:SetSize(barWidth, 14.25)
    frame.health:SetPoint("TOPLEFT", art, "TOPLEFT", barLeft, -16.375)
    fitPortraitTargetMask(frame.health, "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask", -29, 3, 10)

    frame.power = targetBar(art, PLAYER_BAR_ATLAS .. "Mana", 7, true)
    frame.power:SetSize(barWidth, 8.5)
    frame.power:SetPoint("TOPLEFT", art, "TOPLEFT", barLeft, -29)
    fitPortraitTargetMask(frame.power, "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask", -31, 4, 7)

    frame.name = targetName(art, "GameFontNormalSmall")
    frame.name:SetPoint("LEFT", art, "LEFT", 50, 12)
    frame.name:SetPoint("RIGHT", art, "RIGHT", -8, 12)
    frame.levelBadge = createLevelBadge(art, 19)
    frame.levelBadge.text:SetTextHeight(9)
    frame.levelBadge:SetPoint("CENTER", frame.portrait, "BOTTOMLEFT", 5, 5)
end

local function createCompactTarget(frame)
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetAtlas("raidframe-hp-bg-white")
    frame.background:SetVertexColor(0.18, 0.18, 0.18)
    frame.background:SetAllPoints()

    frame.health = targetBar(frame, "RaidFrame-Hp-Fill", 8)
    frame.power = targetBar(frame, "_RaidFrame-Resource-Fill")
    local powerBackground = frame.power:CreateTexture(nil, "BACKGROUND")
    powerBackground:SetAtlas("_RaidFrame-Resource-Background")
    powerBackground:SetAllPoints()

    frame.levelBadge = createLevelBadge(frame, 13)
    frame.levelBadge.text:SetTextHeight(7)
    frame.levelBadge:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    frame.name = targetName(frame, "GameFontHighlightSmall")
    frame.name:SetPoint("LEFT", frame, "TOPLEFT", 3, -7)
    frame.name:SetPoint("RIGHT", frame.levelBadge, "LEFT", -2, 0)
end

local function createPartyTarget(state)
    local member = state.member
    local frame = CreateFrame("Frame", nil, member)
    frame:EnableMouse(false)
    frame:SetFrameLevel(member:GetFrameLevel() + TARGET_FRAME_LEVEL_OFFSET)
    frame:Hide()
    if state.compact then
        createCompactTarget(frame)
        frame.health:SetStatusBarColor(0.17, 0.77, 0.18)
    else
        createPortraitTarget(frame)
        frame.health:SetStatusBarColor(1, 1, 1)
    end
    state.targetFrame = frame
    return frame
end

local function screenBounds(frame)
    local left, bottom, width, height = frame:GetRect()
    left, bottom, width, height = readable(left), readable(bottom), readable(width), readable(height)
    local scale = readable(frame:GetEffectiveScale())
    if type(left) == "number" and type(bottom) == "number" and type(width) == "number"
        and type(height) == "number" and type(scale) == "number" and scale > 0 then
        return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
    end
end

local function prepareTargetClick(state, unit, layout)
    if InCombatLockdown() or not RegisterUnitWatch or not UnregisterUnitWatch then return end
    local button, frame, member = state.targetClick, state.targetFrame, state.member
    if not button then
        -- Use the already protected native unit button for positioning and
        -- inherited visibility. Never anchor to the unprotected artwork.
        if not member.IsProtected or not select(2, member:IsProtected()) then return end
        button = CreateFrame("Button", nil, member, "SecureUnitButtonTemplate")
        button:SetFrameLevel(math.max(0, member:GetFrameLevel() - 2))
        button:Hide()
        button:EnableMouse(true)
        button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
        button:SetAttribute("*type1", "target")

        -- Mouse flags on secure buttons are also protected in combat. This
        -- child absorbs input if a reflow or roster change invalidates the row.
        local cover = CreateFrame("Frame", nil, button)
        cover:SetAllPoints(button)
        cover:SetFrameLevel(button:GetFrameLevel() + 1)
        cover:EnableMouse(true)
        cover:Hide()
        state.targetCover = cover
        state.targetClick = button
        layout = true
    end
    if state.clickUnit ~= unit then
        button:SetAttribute("unit", unit)
        state.clickUnit = unit
    end
    if layout then
        button:ClearAllPoints()
        button:SetPoint(frame:GetPoint())
        button:SetSize(frame:GetWidth(), frame:GetHeight())
    end
end

local function updateTargetMouse(state, unit, displayReady)
    local button = state.targetClick
    if not button then return end
    local manager = _G.EditModeManagerFrame
    local editing = manager and manager.IsEditModeActive and manager:IsEditModeActive()
    local armed = unit ~= nil and state.clickUnit == unit and not editing
    if state.targetWatch ~= armed and not InCombatLockdown() then
        if armed then
            RegisterUnitWatch(button)
        else
            UnregisterUnitWatch(button)
            button:Hide()
        end
        state.targetWatch = armed
    end
    if armed and displayReady then state.targetCover:Hide()
    else state.targetCover:Show() end
end

local function compactTargetClear(state)
    local left, bottom, right, top = screenBounds(state.targetFrame)
    if not left then return false end
    local function overlaps(frame)
        if visible(frame) ~= true then return false end
        local l, b, r, t = screenBounds(frame)
        return l and left < r and right > l and bottom < t and top > b
    end
    for member, other in pairs(states) do
        if other ~= state and other.compact and other.active and overlaps(member) then return false end
    end
    local party = _G.CompactPartyFrame
    for _, pet in ipairs(party and party.petUnitFrames or {}) do
        if overlaps(pet) then return false end
    end
    return true
end

local function layoutPartyTarget(state)
    local frame, member = state.targetFrame, state.member
    if not frame or InCombatLockdown() then return end
    frame:ClearAllPoints()
    if not state.compact then
        frame:SetSize(TARGET_WIDTH, TARGET_ART_HEIGHT * TARGET_ART_SCALE)
        frame:SetPoint("LEFT", member, "TOPRIGHT", TARGET_GAP, portraitCenterY(member))
        return
    end

    local w, h = readable(member:GetWidth()), readable(member:GetHeight())
    local width = type(w) == "number" and math.max(32, w * 0.75) or TARGET_WIDTH
    local height = type(h) == "number" and math.max(28, h * 0.9) or 32
    frame:SetSize(width, height)
    frame:SetPoint("LEFT", member, "RIGHT", TARGET_GAP, 0)
    if not compactTargetClear(state) then
        -- Keep the target beside its owner without moving a native unit button.
        frame:ClearAllPoints()
        frame:SetPoint("TOP", member, "BOTTOM", 0, -TARGET_GAP)
    end

    local powerHeight = math.max(3, math.floor(height * 0.22))
    frame.health:ClearAllPoints()
    frame.health:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -14)
    frame.health:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, powerHeight + 2)
    frame.power:ClearAllPoints()
    frame.power:SetPoint("TOPLEFT", frame.health, "BOTTOMLEFT", 0, -1)
    frame.power:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
end

local function targetTextMode(state)
    if not state.compact then
        if not GetCVar or GetCVar("statusText") == "0" then return end
        local mode = GetCVar("statusTextDisplay")
        if type(mode) == "string" and mode ~= "" then return mode end
        if GetCVar("statusText") == "1" then return "NUMERIC" end
        return
    end
    local member = state.member
    local options = member.optionTable
    local mode = options and (CompactUnitFrame_GetOptionHealthText
        and CompactUnitFrame_GetOptionHealthText(member, options) or options.healthText)
    return mode or (GetCVar and GetCVar("raidFramesHealthText"))
end

local function abbreviated(value)
    if AbbreviateNumbers then
        local ok, text = attempt(AbbreviateNumbers, value)
        if ok then return text end
    end
    return value
end

local function setTargetBarText(label, format, ...)
    if not attempt(label.SetFormattedText, label, format, ...) then label:SetText("") end
end

local function setTargetPercent(label, unit, isPower, value, maximum)
    if not secret(value) and not secret(maximum) then
        label:SetFormattedText("%d%%", math.ceil(value * 100 / maximum))
        return
    end
    local curve = CurveConstants and CurveConstants.ScaleTo100
    local ok, percent
    if curve and isPower and UnitPowerPercent then
        ok, percent = attempt(UnitPowerPercent, unit, nil, false, curve)
    elseif curve and not isPower and UnitHealthPercent then
        ok, percent = attempt(UnitHealthPercent, unit, false, curve)
    end
    if ok and (secret(percent) or type(percent) == "number") then
        setTargetBarText(label, "%.0f%%", percent)
    end
end

local function updateTargetBarText(bar, mode, unit, powerToken, value, maximum)
    if not bar.centerText then return end
    bar.centerText:SetText("")
    if bar.leftText then
        bar.leftText:SetText("")
        bar.rightText:SetText("")
    end
    if not secret(maximum) and maximum == nil then return end
    if mode == "NUMERIC" then
        setTargetBarText(bar.centerText, "%s / %s", abbreviated(value), abbreviated(maximum))
    elseif mode == "PERCENT" or mode == "perc" then
        setTargetPercent(bar.centerText, unit, powerToken ~= nil, value, maximum)
    elseif mode == "BOTH" and bar.rightText then
        setTargetBarText(bar.rightText, "%s", abbreviated(value))
        if not powerToken or powerToken == "MANA" then
            setTargetPercent(bar.leftText, unit, powerToken ~= nil, value, maximum)
        end
    elseif mode == "health" then
        setTargetBarText(bar.centerText, "%s", abbreviated(value))
    elseif mode == "losthealth" then
        if not secret(value) and not secret(maximum) and maximum > value then
            setTargetBarText(bar.centerText, "-%s", abbreviated(maximum - value))
        end
    end
end

local function updateTargetBar(bar, maximum, current, unit, mode, powerToken)
    -- Forward restricted numeric values straight to the native status bar.
    -- Never compare, divide, or stringify them. If the client rejects the
    -- operation, hide the target rather than show a stale health value.
    local okMax, max = attempt(maximum, unit)
    local okValue, value = attempt(current, unit)
    if not okMax or not okValue then return false end
    if not secret(max) and type(max) ~= "number" then return false end
    if not secret(value) and type(value) ~= "number" then return false end
    if not secret(max) and max <= 0 then
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        updateTargetBarText(bar)
        return true
    end
    local okRange = attempt(bar.SetMinMaxValues, bar, 0, max)
    local okFill = attempt(bar.SetValue, bar, value)
    updateTargetBarText(bar, mode, unit, powerToken, value, max)
    return okRange and okFill
end

local function updateTargetLevel(badge, unit)
    local label = badge.text
    local ok, level = attempt(UnitLevel, unit)
    level = readable(level)
    if not ok or type(level) ~= "number" or level == 0 then
        label:SetText("")
        badge:Hide()
        return
    end
    badge:Show()
    if level < 0 then
        label:SetText("??")
        label:SetTextColor(1, 0.1, 0.1)
        return
    end
    local color
    if C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer and GetDifficultyColor then
        local read, difficulty = attempt(C_PlayerInfo.GetContentDifficultyCreatureForPlayer, unit)
        difficulty = readable(difficulty)
        if read and type(difficulty) == "number" then
            local _, nativeColor = attempt(GetDifficultyColor, difficulty)
            color = readable(nativeColor)
        end
    end
    if not color and GetQuestDifficultyColor then
        local _, nativeColor = attempt(GetQuestDifficultyColor, level)
        color = readable(nativeColor)
    end
    label:SetText(level)
    if type(color) == "table" then label:SetTextColor(color.r, color.g, color.b)
    else label:SetTextColor(1, 0.82, 0) end
end

local function hidePartyTarget(state, unit)
    updateTargetMouse(state, unit, false)
    if state.targetFrame then state.targetFrame:Hide() end
end

local function updateTargetPowerArt(frame, token)
    local color = PowerBarColor and PowerBarColor[token]
    if frame.portrait then
        if frame.powerArtToken == token then return end
        local suffix = color and color.atlasElementName or playerPowerArt[token]
        local atlas = suffix and PLAYER_BAR_ATLAS .. suffix
        if atlas and C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(atlas) then
            atlas = nil
        end
        local fill = frame.power:GetStatusBarTexture()
        fill:SetAtlas(atlas or "RaidFrame-Hp-Fill")
        frame.power:SetStatusBarTexture(fill)
        frame.powerArtToken = token
        if atlas then
            -- Player bar art already contains its color and shading.
            frame.power:SetStatusBarColor(1, 1, 1)
            return
        end
    end
    if color then frame.power:SetStatusBarColor(color.r, color.g, color.b)
    else frame.power:SetStatusBarColor(0.1, 0.35, 0.9) end
end

local function updatePartyTarget(state, layout)
    local frame = state.targetFrame
    if not feature("showTargets") or not state.active or (state.compact == true) ~= raidStyle()
        or visible(state.member) ~= true then
        hidePartyTarget(state)
        return
    end
    local unit = targetUnit(state.member)
    if not unit then
        hidePartyTarget(state)
        return
    end
    if not frame then
        if InCombatLockdown() then return end
        frame = createPartyTarget(state)
        layout = true
    end
    if layout then layoutPartyTarget(state) end
    prepareTargetClick(state, unit, layout)
    local ok, exists = attempt(UnitExists, unit)
    local restrictedExistence = secret(exists)
    if not ok or (not restrictedExistence and exists ~= true) or (state.compact and not compactTargetClear(state)) then
        hidePartyTarget(state, unit)
        return
    end
    local alpha = state.debuffStyles and next(state.debuffStyles) and DEBUFF_TARGET_ALPHA or 1
    if restrictedExistence then
        -- The client applies restricted existence to both the alpha and the
        -- secure unit watcher's visibility.
        if not frame.SetAlphaFromBoolean or not attempt(frame.SetAlphaFromBoolean, frame, exists, alpha, 0) then
            hidePartyTarget(state, unit)
            return
        end
        frame.restrictedExistence = true
    elseif frame.restrictedExistence or frame.debuffAlpha ~= alpha then
        frame:SetAlpha(alpha)
        frame.restrictedExistence = nil
    end
    frame.debuffAlpha = alpha
    local mode = readable(targetTextMode(state))
    if not updateTargetBar(frame.health, UnitHealthMax, UnitHealth, unit, mode) then
        hidePartyTarget(state, unit)
        return
    end
    local okPower, _, token = pcall(UnitPowerType, unit)
    token = readable(token)
    local powerToken = okPower and type(token) == "string" and token or "UNKNOWN"
    updateTargetPowerArt(frame, powerToken)
    if not updateTargetBar(frame.power, UnitPowerMax, UnitPower, unit, mode, powerToken) then
        frame.power:SetMinMaxValues(0, 1)
        frame.power:SetValue(0)
        updateTargetBarText(frame.power)
    end
    if frame.portrait then
        local guidOK, guid = attempt(UnitGUID, unit)
        guid = readable(guid)
        if not guidOK or type(guid) ~= "string" or frame.portraitGUID ~= guid or not frame:IsShown() then
            if attempt(SetPortraitTexture, frame.portrait, unit) then
                frame.portraitGUID = type(guid) == "string" and guid or nil
            else
                frame.portrait:SetTexture("Interface\\\\Icons\\\\INV_Misc_QuestionMark")
                frame.portraitGUID = nil
            end
        end
    end
    local okName, name = attempt(UnitName, unit)
    if not okName or not attempt(frame.name.SetText, frame.name, name) then frame.name:SetText("") end
    updateTargetLevel(frame.levelBadge, unit)
    frame:Show()
    updateTargetMouse(state, unit, true)
end

-- Fade textures and aura children, never the secure unit button or its bars.
-- Remember native alpha writes (including the low-health portrait pulse) so
-- disabling range fading restores the current native appearance.
local fades = setmetatable({}, {__mode = "k"})
local function applyFade(widget, factor)
    if not widget or not widget.SetAlpha or not widget.GetAlpha then return end
    local fade = fades[widget]
    if not fade then
        if factor == 1 then return end
        local ok, alpha = attempt(widget.GetAlpha, widget)
        if not ok then return end
        fade = {alpha=alpha, factor=1}
        fades[widget] = fade
        if hooksecurefunc then
            hooksecurefunc(widget, "SetAlpha", function(_, alpha)
                if fade.setting then return end
                fade.alpha = alpha
                local value = readable(alpha)
                if fade.factor < 1 and type(value) == "number" then
                    fade.setting = true
                    attempt(widget.SetAlpha, widget, value * fade.factor)
                    fade.setting = nil
                end
            end)
        end
    end
    fade.factor = factor
    local alpha = readable(fade.alpha)
    if factor < 1 and type(alpha) ~= "number" then return end
    fade.setting = true
    if factor == 1 then attempt(widget.SetAlpha, widget, fade.alpha)
    else attempt(widget.SetAlpha, widget, alpha * factor) end
    fade.setting = nil
end

local function restoreRange(state)
    for widget in pairs(state.rangeWidgets or {}) do applyFade(widget, 1) end
    state.rangeWidgets = nil
end

local function updateRange(state)
    local ns, config = VV.Nameplates, VV.db.nameplates
    local unit = memberUnit(state.member)
    if state.compact or raidStyle() or not state.active or visible(state.member) == false
        or not feature("rangeFade") or type(config.friendly) ~= "string" or config.friendly == "" or not unit or not ns.SpellInRange
        or ns.SpellInRange(config.friendly, unit) ~= false then
        restoreRange(state)
        return
    end
    local opacity = readable(config.rangeOpacity)
    if type(opacity) ~= "number" or opacity ~= opacity or opacity < 0 or opacity > 1 then opacity = 0.5 end
    local widgets = {}
    local function fade(widget)
        if widget then widgets[widget] = true; applyFade(widget, opacity) end
    end
    fade(state.member.Portrait or state.member.portrait)
    -- Dim the number while the badge still covers the portrait border.
    if state.levelBadge then fade(state.levelBadge.text) end
    fade(state.row)
    local pool = state.member.AuraFramePool
    if pool and pool.EnumerateActive then
        for icon in pool:EnumerateActive() do
            if readable(icon.isBuff) == true then fade(icon) end
        end
    end
    for widget in pairs(state.rangeWidgets or {}) do
        if not widgets[widget] then applyFade(widget, 1) end
    end
    state.rangeWidgets = widgets
end

local function restoreColor(state)
    if not state.tint then return end
    if InCombatLockdown() then return end
    local tint = state.tint
    tint.setting = true
    local desaturation = tint.desaturation
    if tint.texture and desaturation then
        desaturation.setting = true
        attempt(tint.texture.SetDesaturated, tint.texture, unpack(desaturation.value))
        desaturation.setting = nil
    end
    if tint.color then attempt(tint.bar.SetStatusBarColor, tint.bar, unpack(tint.color)) end
    tint.setting = nil
    if tint.state == state then tint.state = nil end
    if desaturation and desaturation.tint == tint then desaturation.tint = nil end
    state.tint = nil
    -- Native UpdateMember also rebinds units and rewrites health update state.
    -- Never run that routine from a cosmetic toggle, even via securecallfunction.
    -- Normal Blizzard events handle pooled-unit and artwork changes.
end

local function restoreHeight(state)
    if not state.layoutApplied or InCombatLockdown() then return false end
    state.member:SetHeight(state.baseHeight)
    state.layoutApplied = false
    return true
end

local function reapplyColor(tint)
    local state = tint and tint.state
    if state and state.active and state.tint == tint and feature("classColors") then
        attempt(colorHealth, state)
    end
end

colorHealth = function(state)
    if not feature("classColors") then restoreColor(state); return end
    local member, unit = state.member, memberUnit(state.member)
    if not unit then return end
    local _, class = UnitClass(unit)
    class = readable(class)
    if type(class) ~= "string" then return end
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local container = member.HealthBarContainer
    local bar = container and container.HealthBar or member.healthBar or member.healthbar or member.HealthBar
    if bar and color then
        -- Do not read/compare health, percentages, or Blizzard's secret colors.
        local texture = bar:GetStatusBarTexture()
        if state.tint and (state.tint.bar ~= bar or state.tint.texture ~= texture) then
            restoreColor(state)
            if state.tint then return end -- Restoration waits for combat to end.
        end
        if not state.tint then
            -- Store display values without comparisons/arithmetic. Widget
            -- setters can consume secret color channels when restoring them.
            local tint = colorRecords[bar]
            if not tint then
                tint = {bar=bar}
                colorRecords[bar] = tint
                hooksecurefunc(bar, "SetStatusBarColor", function(_, ...)
                    if tint.setting then return end
                    tint.color = {...}
                    -- Native health changes can reset this bar on any frame.
                    -- Correct the display before returning, not on a timer.
                    reapplyColor(tint)
                end)
            end
            tint.color = bar.GetStatusBarColor and {bar:GetStatusBarColor()} or nil
            tint.texture, tint.desaturation = texture, nil
            state.tint = tint
            -- A wrapper records presence without branching on a secret boolean.
            if texture and texture.IsDesaturated then
                local record = desaturationRecords[texture]
                if not record then
                    record = {}
                    desaturationRecords[texture] = record
                    hooksecurefunc(texture, "SetDesaturated", function(_, ...)
                        if record.setting then return end
                        record.value = {...}
                        reapplyColor(record.tint)
                    end)
                end
                record.value = {texture:IsDesaturated()}
                record.tint = tint
                tint.desaturation = record
            end
        end
        local tint = state.tint
        tint.state = state
        tint.setting = true
        if tint.desaturation then tint.desaturation.setting = true end
        if texture then attempt(texture.SetDesaturated, texture, true) end
        attempt(bar.SetStatusBarColor, bar, color.r, color.g, color.b)
        if tint.desaturation then tint.desaturation.setting = nil end
        tint.setting = nil
    end
end

local function setAura(icon, unit, aura, index, instanceID)
    icon.unit = unit
    icon.auraID = instanceID or auraField(aura, "auraInstanceID")
    icon.auraIndex = index
    -- Textures and widget setters can consume secret display values directly.
    icon.texture:SetTexture(aura.icon)
    attempt(icon.count.SetText, icon.count, "")
    local count = auraField(aura, "applications")
    if type(count) == "number" then
        if count > 1 then attempt(icon.count.SetText, icon.count, count) end
    elseif icon.auraID and C_UnitAuras.GetAuraApplicationDisplayCount then
        local ok, display = attempt(C_UnitAuras.GetAuraApplicationDisplayCount, unit, icon.auraID, 2)
        if ok then attempt(icon.count.SetText, icon.count, display) end
    end
    -- A refused cosmetic setter must not discard the buff texture too.
    attempt(icon.cooldown.Clear, icon.cooldown)
    local duration, expiration = auraField(aura, "duration"), auraField(aura, "expirationTime")
    if type(duration) == "number" and type(expiration) == "number" then
        if duration > 0 then attempt(icon.cooldown.SetCooldown, icon.cooldown, expiration - duration, duration) end
    elseif icon.auraID and C_UnitAuras.GetAuraDuration and icon.cooldown.SetCooldownFromDurationObject then
        local ok, object = attempt(C_UnitAuras.GetAuraDuration, unit, icon.auraID)
        if ok then attempt(icon.cooldown.SetCooldownFromDurationObject, icon.cooldown, object, true) end
    end
    icon:Show()
    if GameTooltip:IsOwned(icon) then tooltip(icon) end
end

local restNames
local function spellName(id)
    local api = C_Spell and C_Spell.GetSpellName
    if api then
        local ok, name = attempt(api, id)
        if ok and type(readable(name)) == "string" then return readable(name) end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = attempt(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" then
            local name = auraField(info, "name")
            if type(name) == "string" then return name end
        end
    end
    if GetSpellInfo then
        local ok, name = attempt(GetSpellInfo, id)
        if ok and type(readable(name)) == "string" then return readable(name) end
    end
end

local function resting(aura)
    -- Food and Drink ranks share their localized aura names. Match active
    -- recovery effects, never lasting Well Fed bonuses or arbitrary names
    -- containing "food". Unknown/restricted names retain normal priority.
    if not restNames then
        restNames = {Food="food", Drink="drink"}
        for _, entry in ipairs({{433, "food"}, {430, "drink"}}) do
            local name = spellName(entry[1])
            if name then restNames[name] = entry[2] end
        end
    end
    local name = auraField(aura, "name")
    if type(name) ~= "string" then
        local id = auraField(aura, "spellId")
        if type(id) == "number" then name = spellName(id) end
    end
    return type(name) == "string" and restNames[name] or nil
end

local function instanceBuffs(unit)
    if not C_UnitAuras.GetUnitAuraInstanceIDs or not C_UnitAuras.GetAuraDataByAuraInstanceID then return end
    -- The instance list is separate from GetUnitAuras' conditionally secret
    -- contents. Only public IDs are passed back to aura APIs from addon code.
    local ok, result = attempt(function()
        local ids = C_UnitAuras.GetUnitAuraInstanceIDs(unit, "HELPFUL", AURA_SCAN_LIMIT)
        if type(ids) ~= "table" then return end
        local auras, instances = {}, {}
        for index = 1, AURA_SCAN_LIMIT do
            local id = ids[index]
            if secret(id) then return end
            if id == nil then break end
            if type(id) ~= "number" or id <= 0 then return end
            local aura = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, id)
            if type(aura) == "table" then
                auras[index], instances[index] = aura, id
            elseif secret(aura) then return end
            -- A removed aura can disappear between enumeration and lookup.
        end
        return {auras=auras, ids=instances}
    end)
    if ok then return result end
end

local function prepareNativeBuffs(state)
    if not state.nativeBuffs and not state.nativeBuffsAttempted and not InCombatLockdown()
        and VV.IsModuleEnabled("party") and addon.NativeBuffsAvailable and addon.NativeBuffsAvailable() then
        state.nativeBuffsAttempted = true
        state.nativeBuffs, state.nativeBuffsError = addon.CreateNativeBuffs(state.row)
    end
end

local function castByPlayer(unit, aura, instanceID)
    local source = auraField(aura, "sourceUnit")
    if source == "player" then return true end
    if type(source) == "string" and UnitIsUnit then
        local ok, same = attempt(UnitIsUnit, source, "player")
        if ok and type(readable(same)) == "boolean" then return same end
    end
    -- Some readable auras have no caster unit token. Use the caster's exact
    -- identity when available, even for spells another party member can cast.
    if InCombatLockdown() or not C_UnitAuras.GetAuraCasterGUID or not UnitGUID then return false end
    local id = instanceID or auraField(aura, "auraInstanceID")
    if type(id) ~= "number" or id <= 0 then return false end
    local ok, caster = pcall(C_UnitAuras.GetAuraCasterGUID, unit, id)
    caster = ok and readable(caster)
    if type(caster) ~= "string" or caster == "" then return false end
    local playerOK, player = pcall(UnitGUID, "player")
    return playerOK and caster == readable(player)
end

local function styleBuffBorder(icon, own, drinking, pixel)
    local style = drinking and "drink" or own and "gold" or "plain"
    if icon.borderStyle ~= style then
        if drinking then icon.border:SetColorTexture(0.5, 0.9, 1, 1)
        elseif own then icon.border:SetColorTexture(1, 0.82, 0.25, 1)
        else icon.border:SetColorTexture(0.08, 0.08, 0.08, 1) end
        icon.borderStyle = style
    end
    local inset = (own or drinking) and pixel or 1
    if icon.borderInset ~= inset then
        icon.texture:ClearAllPoints()
        icon.texture:SetPoint("TOPLEFT", inset, -inset)
        icon.texture:SetPoint("BOTTOMRIGHT", -inset, inset)
        icon.borderInset = inset
    end
end

local function updateBuffs(state)
    state.buffCount, state.buffSource, state.buffReadFailed, state.buffHeight = 0, nil, false, 0
    if not feature("buffs") then state.buffStatus = "buffs disabled"; clearRow(state); return end
    if state.compact or raidStyle() then state.buffStatus = "raid-style party frames"; clearRow(state); return end
    local unit = memberUnit(state.member)
    if not state.active or visible(state.member) == false or not unit then
        state.buffStatus = not state.active and "inactive frame" or not unit and "no readable unit" or "hidden frame"
        clearRow(state)
        return
    end
    -- An unknown/restricted existence result cannot be used as a Lua condition.
    -- The aura APIs can still supply permitted display data for this unit token.
    if readable(UnitExists(unit)) == false then state.buffStatus = "unit unavailable"; clearRow(state); return end
    prepareNativeBuffs(state)
    if state.nativeBuffs then
        local container = state.nativeBuffs
        local ok = attempt(function()
            if state.nativeBuffUnit ~= unit then
                container:SetUnit(unit)
                state.nativeBuffUnit = unit
            end
            if InCombatLockdown() then
                for _, icon in ipairs(state.icons) do hideIcon(icon) end
                state.row:Show()
                container:Show()
                container:SetEnabled(true)
            else
                container:SetEnabled(false)
                container:Hide()
            end
        end)
        if InCombatLockdown() then
            state.buffSource = "native container"
            state.buffStatus = ok and "native combat buffs (up to 16)" or "native combat display refused"
            if not ok then clearRow(state) end
            return
        end
    end
    if not C_UnitAuras then state.buffStatus = "aura APIs unavailable"; clearRow(state); return end
    local list, indexed, instances
    local byInstance = instanceBuffs(unit)
    if byInstance then
        list, instances = byInstance.auras, byInstance.ids
        state.buffSource = "instances"
    end
    -- The list API exposes buffs in Forever even when the index API refuses.
    if not list and C_UnitAuras.GetUnitAuras then
        local ok, result = attempt(C_UnitAuras.GetUnitAuras, unit, "HELPFUL", AURA_SCAN_LIMIT)
        if ok and type(result) == "table" then
            -- The list can contain secret AuraData references. Attempt numeric
            -- indexing without comparing those references; if indexing itself
            -- is refused, use the independent indexed API below.
            local copied, values = attempt(function()
                local values = {}
                for index = 1, AURA_SCAN_LIMIT do values[index] = result[index] end
                return values
            end)
            if copied then list = values; state.buffSource = "list" end
        end
    end
    if not list and C_UnitAuras.GetAuraDataByIndex and not VV.AurasRestricted() then
        list, indexed = {}, true
        state.buffSource = "index"
        for index = 1, AURA_SCAN_LIMIT do
            local ok, aura = attempt(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
            if not ok then state.buffReadFailed = true; break end
            if type(aura) ~= "table" then break end
            list[#list + 1] = aura
        end
    end
    if not list then state.buffStatus = "aura read unavailable/refused"; clearRow(state); return end
    -- Stable priority groups are built before applying the display limit:
    -- active food/drink, the player's buffs, then other buffs in native order.
    local recovery, ownBuffs, others = {}, {}, {}
    for index = 1, AURA_SCAN_LIMIT do
        local aura = list[index]
        if type(aura) == "table" then
            local instanceID = instances and instances[index]
            local own = castByPlayer(unit, aura, instanceID)
            local entry = {aura=aura, index=index, own=own, instanceID=instanceID, recovery=resting(aura)}
            local destination = entry.recovery and recovery or own and ownBuffs or others
            destination[#destination + 1] = entry
        end
    end
    local ordered = recovery
    for _, entry in ipairs(ownBuffs) do ordered[#ordered + 1] = entry end
    for _, entry in ipairs(others) do ordered[#ordered + 1] = entry end
    local rowHeights = {0, 0}
    for index = 1, MAX_BUFFS do
        local entry = ordered[index]
        if entry then
            entry.size = (entry.own or entry.recovery == "drink") and PLAYER_ICON_SIZE or ICON_SIZE
            local row = math.floor((index - 1) / BUFFS_PER_ROW) + 1
            rowHeights[row] = math.max(rowHeights[row], entry.size)
        end
    end
    state.buffHeight = rowHeights[1] + (rowHeights[2] > 0 and ICON_GAP + rowHeights[2] or 0)
    local received = 0
    local x = 0
    local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor
        and PixelUtil.GetPixelToUIUnitFactor() / state.row:GetEffectiveScale() or 1
    for index, icon in ipairs(state.icons) do
        local entry = ordered[index]
        local aura = entry and entry.aura
        -- AuraData records may themselves be secret references in combat.
        -- Do not compare or filter them: attempt permitted field-to-widget
        -- display, retaining the guards on secret counts, IDs, and durations.
        if type(aura) == "table" then
            if (index - 1) % BUFFS_PER_ROW == 0 then x = 0 end
            received = received + 1
            local drinking = entry.recovery == "drink"
            local size = entry.size
            icon:SetSize(size, size)
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", state.row, "TOPLEFT", x,
                -TOP_INSET - (index > BUFFS_PER_ROW and rowHeights[1] + ICON_GAP or 0))
            x = x + size + ICON_GAP
            if attempt(setAura, icon, unit, aura, indexed and entry.index or nil, entry.instanceID) then
                styleBuffBorder(icon, entry.own, drinking, pixel)
                state.buffCount = state.buffCount + 1
            else hideIcon(icon) end
        else
            hideIcon(icon)
        end
    end
    state.buffStatus = received == 0 and (state.buffReadFailed and "aura read refused" or "no buffs returned")
        or state.buffCount == 0 and "buff rendering refused"
        or (state.buffCount .. " buff icons displayed")
    state.row:Show()
end

local function layoutRow(state)
    if state.compact or raidStyle() or not feature("buffs") then return restoreHeight(state) end
    if InCombatLockdown() then return false end
    local member = state.member
    if not state.layoutApplied then state.baseHeight = member:GetHeight() end
    -- Follow the native bars: align horizontally with health, seven pixels
    -- below mana. Convert the left edges to the row's scale before comparing.
    state.row:ClearAllPoints()
    local container = member.HealthBarContainer
    local health = container and container.HealthBar or member.healthBar or member.healthbar or member.HealthBar
    local mana = member.ManaBar or member.manabar
    if health and mana then
        local healthLeft, manaLeft = readable(health:GetLeft()), readable(mana:GetLeft())
        local offset = 4
        if type(healthLeft) == "number" and type(manaLeft) == "number" then
            offset = (healthLeft * health:GetEffectiveScale() - manaLeft * mana:GetEffectiveScale())
                / state.row:GetEffectiveScale()
        end
        state.row:SetPoint("TOPLEFT", mana, "BOTTOMLEFT", offset, -7)
    elseif health then
        state.row:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -7)
    else
        state.row:SetPoint("TOPLEFT", member, "TOPLEFT", 7, -(state.baseHeight + 2))
    end
    -- Keep room for all sixteen standard-size native combat buffs without
    -- reserving two enlarged rows when only a few personal buffs are present.
    -- Without a native container, the fallback can still show enlarged buffs
    -- during combat and needs the full reservation.
    local buffHeight = math.max(state.nativeBuffs and COMBAT_HEIGHT or ROW_HEIGHT, state.buffHeight or 0)
    if state.row:GetHeight() ~= buffHeight then state.row:SetHeight(buffHeight) end
    local height = state.baseHeight + buffHeight + 2
    if member.GetTop and state.row.GetTop then
        local top, rowTop = readable(member:GetTop()), readable(state.row:GetTop())
        local scale, rowScale = member:GetEffectiveScale(), state.row:GetEffectiveScale()
        if type(top) == "number" and type(rowTop) == "number" and scale > 0 then
            height = math.max(state.baseHeight, top - rowTop * rowScale / scale + buffHeight * rowScale / scale + 2)
        end
    end
    local changed = member:GetHeight() ~= height
    if changed then member:SetHeight(height) end
    state.layoutApplied = true
    return changed
end

local function points(frame)
    local result = {}
    for index = 1, frame:GetNumPoints() do result[index] = {frame:GetPoint(index)} end
    return result
end

local function samePoints(a, b)
    if #a ~= #b then return false end
    for index, point in ipairs(a) do
        for field = 1, 5 do if point[field] ~= b[index][field] then return false end end
    end
    return true
end

local function setPoints(frame, value)
    -- Edit Mode wraps these methods to update shared snap tables and its
    -- anchor-dirty flag. Cosmetic growth must not taint that native state:
    -- later Edit Mode callbacks also rebuild trackers that read secret auras.
    -- Its base methods change only the physical anchor, leaving the saved
    -- position and native snapping relationship under Blizzard's ownership.
    local clear = frame.ClearAllPointsBase or frame.ClearAllPoints
    local set = frame.SetPointBase or frame.SetPoint
    clear(frame)
    for _, point in ipairs(value) do set(frame, unpack(point, 1, 5)) end
end

local function growthAnchorHeight(party, anchor, height)
    local point, relative, relativePoint, x, y = unpack(anchor, 1, 5)
    local name = type(relative) == "string" and relative or relative and relative.GetName and relative:GetName()
    if not name or type(point) ~= "string" or type(relativePoint) ~= "string"
        or type(readable(x)) ~= "number" or type(readable(y)) ~= "number" then return height end
    -- Edit Mode saves offsets at scale 1 and reloads them rounded to tenths.
    -- Match in that coordinate space so rounding does not change the baseline.
    local scale = party.GetScale and party:GetScale() or 1
    x, y = x * scale, y * scale
    local key = ("%s:%s:%s"):format(point, name, relativePoint)
    local saved = VV.db.partyGrowthAnchor
    if type(saved) == "table" and type(saved.key) == "string"
        and type(saved.height) == "number" and saved.height >= 0 and saved.height < math.huge then
        local savedX, savedY
        if saved.key == key then
            savedX, savedY = saved.x, saved.y
        elseif saved.key:sub(1, #key + 1) == key .. ":" then
            -- Older records put the unscaled offsets in the key.
            local oldX, oldY = saved.key:sub(#key + 2):match("^(-?%d+%.%d+):(-?%d+%.%d+)$")
            if oldX then savedX, savedY = tonumber(oldX) * scale, tonumber(oldY) * scale end
        end
        if type(savedX) == "number" and type(savedY) == "number"
            and math.abs(savedX - x) <= 0.051 and math.abs(savedY - y) <= 0.051 then
            if saved.key == key then return saved.height end
            height = saved.height
        end
    end
    -- This is a character's Edit Mode position, separate from shared profiles.
    VV.db.partyGrowthAnchor = {key = key, x = x, y = y, height = height}
    return height
end

local function partyIsDragging(party)
    return party and party.IsEditModeDragging and party:IsEditModeDragging()
end

local function editModeAnchor(party)
    local system = party.systemInfo
    local anchor = system and system.anchorInfo
    if not anchor or system.anchorInfo2 or system.isInDefaultPosition then return end
    local relative = anchor.relativeTo
    if type(relative) == "string" then relative = _G[relative] end
    if not relative or type(anchor.point) ~= "string" or type(anchor.relativePoint) ~= "string"
        or type(anchor.offsetX) ~= "number" or type(anchor.offsetY) ~= "number" then return end
    local scale = party:GetScale()
    return {{anchor.point, relative, anchor.relativePoint, anchor.offsetX / scale, anchor.offsetY / scale}}
end

local function memberGUID(unit)
    if unit and UnitGUID then
        local ok, value = attempt(UnitGUID, unit)
        value = ok and readable(value)
        if type(value) == "string" and value ~= "" then return value end
    end
end

local function memberFullName(unit)
    local getName = UnitFullName or UnitName
    if not getName then return end
    local ok, name, realm = pcall(getName, unit)
    if not ok or secret(name) or secret(realm) or type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT
        or (realm ~= nil and type(realm) ~= "string") then return end
    return name .. "-" .. (realm or "")
end

local function pruneAssignedRoles()
    if not rosterRolesPending or InCombatLockdown() then return end
    local current, identified = {}, 0
    for index = 0, 4 do
        local guid = memberGUID(index == 0 and "player" or "party" .. index)
        if guid and not current[guid] then
            current[guid] = assignedRoles[guid] or {}
            identified = identified + 1
        end
    end
    -- A roster event can arrive while an existing member is still loading.
    -- Only a complete roster can tell us which identities actually left.
    local getCount = GetNumSubgroupMembers or GetNumGroupMembers
    if getCount then
        local ok, count = attempt(getCount)
        count = ok and readable(count)
        if type(count) ~= "number" then return end
        local expected = GetNumSubgroupMembers and count + 1 or math.max(1, count)
        if identified ~= expected then return end
    end
    rosterRolesPending = false
    assignedRoles = current
end

local function memberRole(unit)
    if not unit then return end
    local role
    -- Match the native assigned-role icon before consulting the string API.
    if UnitGroupRolesAssignedEnum and Enum and Enum.LFGRole then
        local ok, value = attempt(UnitGroupRolesAssignedEnum, unit)
        value = ok and readable(value)
        if value ~= nil then
            role = value == Enum.LFGRole.Tank and "TANK" or value == Enum.LFGRole.Healer and "HEALER"
                or value == Enum.LFGRole.Damage and "DAMAGER" or nil
        end
    end
    if not role and UnitGroupRolesAssigned then
        local ok, value = attempt(UnitGroupRolesAssigned, unit)
        value = ok and readable(value)
        if value == "TANK" or value == "HEALER" or value == "DAMAGER" then role = value end
    end
    -- Zoning can temporarily hide both role and GUID. Use the full name only
    -- if it was previously seen with a GUID and identifies a single member.
    local guid, name = memberGUID(unit), memberFullName(unit)
    local record = guid and assignedRoles[guid]
    if guid and (role or name) then
        record = record or {}
        record.role, record.name = role or record.role, name or record.name
        assignedRoles[guid] = record
    elseif not guid and not role and name then
        for _, known in pairs(assignedRoles) do
            if known.name == name then
                if record then return end
                record = known
            end
        end
    end
    return role or record and record.role
end

local function saveCombatLayout(layout, party, members, desired, minimumVisible)
    layout.combatAnchors = nil
    local watcher = layout.combatWatcher
    if not desired then
        if watcher and watcher:GetAttribute("members") then watcher:SetAttribute("members", nil) end
        return
    end
    if not SecureHandlerSetFrameRef or not RegisterStateDriver then return end

    -- Cache the member anchors while they are readable. Blizzard's secure
    -- group header signals roster refreshes, and the state driver runs the
    -- restore after the native event handlers have finished their layout.
    if not watcher then
        watcher = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        watcher:SetAttribute("_onstate-vvparty", [[
            if newstate ~= "combat" then return end
            local count = self:GetAttribute("members")
            if not count then return end
            local frames = newtable()
            local changed = false
            for index = 1, count do
                local frame = self:GetFrameRef("member" .. index)
                local key = "slot" .. index
                local unit = self:GetAttribute(key .. "unit")
                if frame:IsVisible() ~= (unit ~= nil) or (unit and frame:GetAttribute("unit") ~= unit) then return end
                if self:GetAttribute(key .. "point") then
                    frames[index] = frame
                    local point, relative, edge, x, y = frame:GetPoint(1)
                    if point ~= self:GetAttribute(key .. "point")
                        or relative ~= (self:GetFrameRef(key .. "relative") or frame:GetParent())
                        or edge ~= self:GetAttribute(key .. "edge")
                        or x ~= self:GetAttribute(key .. "x") or y ~= self:GetAttribute(key .. "y") then
                        changed = true
                    end
                end
            end
            if not changed then return end
            for _, frame in pairs(frames) do frame:ClearAllPoints() end
            for index, frame in pairs(frames) do
                local key = "slot" .. index
                frame:SetPoint(self:GetAttribute(key .. "point"),
                    self:GetFrameRef(key .. "relative") or "$parent", self:GetAttribute(key .. "edge"),
                    self:GetAttribute(key .. "x"), self:GetAttribute(key .. "y"))
            end
        ]])
        local header = CreateFrame("Frame", nil, UIParent, "SecureGroupHeaderTemplate")
        header:SetAttribute("showParty", true)
        header:SetAttribute("showPlayer", true)
        header:SetAttribute("template", "SecureHandlerAttributeTemplate")
        SecureHandlerSetFrameRef(header, "watcher", watcher)
        header:SetAttribute("initialConfigFunction", [[
            self:SetWidth(0)
            self:SetHeight(0)
            self:SetAttribute("refreshUnitChange", [=[
                local header = self:GetParent()
                local watcher = header and header:GetFrameRef("watcher")
                if watcher then watcher:SetAttribute("state-vvparty", "pending") end
            ]=])
        ]])
        header:Show()
        RegisterStateDriver(watcher, "vvparty", "[group:party,combat] combat; idle")
        layout.combatWatcher = watcher
    end
    watcher:SetAttribute("members", nil)
    local count, anchorsByMember = 0, {}
    for index, member in ipairs(members) do
        if not member.IsProtected or not select(2, member:IsProtected()) then return end
        local key = "slot" .. index
        SecureHandlerSetFrameRef(watcher, "member" .. index, member)
        local unit
        if readable(member:IsShown()) == true then
            unit = member.GetAttribute and readable(member:GetAttribute("unit"))
            if type(unit) ~= "string" then return end
            count = count + 1
        end
        local anchors = desired[member]
        watcher:SetAttribute(key .. "unit", unit)
        watcher:SetAttribute(key .. "point", nil)
        if anchors then
            if #anchors ~= 1 then return end
            local point, relative, edge, x, y = unpack(anchors[1], 1, 5)
            if secret(point) or secret(relative) or secret(edge) or secret(x) or secret(y) then return end
            relative = type(relative) == "string" and _G[relative] or relative
            if relative ~= party and (not relative or not relative.IsProtected or not select(2, relative:IsProtected())) then return end
            if relative == party then watcher:SetAttribute("frameref-" .. key .. "relative", nil)
            else SecureHandlerSetFrameRef(watcher, key .. "relative", relative) end
            watcher:SetAttribute(key .. "point", point)
            watcher:SetAttribute(key .. "edge", edge)
            watcher:SetAttribute(key .. "x", x or 0)
            watcher:SetAttribute(key .. "y", y or 0)
            anchorsByMember[member] = anchors
        elseif unit then
            return
        end
    end
    watcher:SetAttribute("members", count >= minimumVisible and #members or nil)
    layout.combatAnchors = count >= minimumVisible and anchorsByMember or nil
end

local function captureCompactLayout(party, frames)
    local layout = {}
    -- Blizzard anchors the first slot to the party and each remaining slot
    -- to its predecessor. A mixed native and pinned layout can put two
    -- members at the same edge, so only cache a complete native chain.
    local previous = party
    for _, member in ipairs(party.memberUnitFrames) do
        local anchors = points(member)
        if #anchors ~= 1 then return end
        local relative = anchors[1][2]
        if type(relative) == "string" then relative = _G[relative] end
        if relative ~= previous then return end
        layout[member] = anchors
        previous = member
    end
    for _, frame in ipairs(frames) do
        if not layout[frame] then layout[frame] = points(frame) end
    end
    return layout
end

local function arrangeCompactParty(party, nativeLayout)
    party = party or _G.CompactPartyFrame
    if not party then return end
    if InCombatLockdown() then
        if nativeLayout and compactLayouts[party] then compactLayouts[party].combatRefresh = true end
        return
    end
    if partyIsDragging(_G.PartyFrame)
        or not party.memberUnitFrames or type(party.updateLayoutFunc) ~= "function" then return end
    local layout = compactLayouts[party]
    if not layout then
        layout = {}
        compactLayouts[party] = layout
        -- Never replace flowSortFunc or call native unit setup/refresh methods:
        -- addon execution there taints subsequent restricted health updates.
        -- This alias is the entry point used by native member and border layouts.
        hooksecurefunc(party, "updateLayoutFunc", function(self) arrangeCompactParty(self, true) end)
    end
    local mode = VV.db.party.rolePin
    local enabled = VV.IsModuleEnabled("party") and raidStyle() and (mode == "top" or mode == "bottom")
    if not enabled and not layout.applied then layout.native = nil; return end
    local frames, members = {}, {}
    for _, member in ipairs(party.memberUnitFrames) do
        frames[#frames + 1] = member
        if readable(member:IsShown()) == true then members[#members + 1] = member end
    end
    for _, pet in ipairs(party.petUnitFrames or {}) do frames[#frames + 1] = pet end
    if party.borderFrame then frames[#frames + 1] = party.borderFrame end
    local combatRefresh = layout.combatRefresh
    layout.combatRefresh = nil
    if nativeLayout or combatRefresh or not layout.native then
        layout.native = captureCompactLayout(party, frames) or layout.native
    end
    if not layout.native then return end
    local mapping = {}
    if enabled then
        local tanks, healers, others = {}, {}, {}
        for _, member in ipairs(members) do
            local role = memberRole(memberUnit(member))
            local group = role == "TANK" and tanks or role == "HEALER" and healers or others
            group[#group + 1] = member
        end
        local ordered = {}
        local groups = mode == "top" and {tanks, healers, others} or {others, tanks, healers}
        for _, group in ipairs(groups) do for _, member in ipairs(group) do ordered[#ordered + 1] = member end end
        for index, member in ipairs(members) do mapping[member] = ordered[index] end
    end
    local desired, changed = {}, false
    for _, frame in ipairs(frames) do
        local target, anchors = mapping[frame] or frame, {}
        for index, point in ipairs(layout.native[frame] or {}) do
            local relative = type(point[2]) == "string" and _G[point[2]] or point[2]
            anchors[index] = {point[1], mapping[relative] or point[2], point[3], point[4], point[5]}
        end
        desired[target] = anchors
        if not samePoints(points(target), anchors) then changed = true end
    end
    if changed then
        -- Clear the whole anchor graph before reconnecting it, preventing
        -- temporary cycles when swapping frames in Blizzard's chained layout.
        for _, frame in ipairs(frames) do frame:ClearAllPoints() end
        for _, frame in ipairs(frames) do
            for _, point in ipairs(desired[frame]) do frame:SetPoint(unpack(point, 1, 5)) end
        end
    end
    if changed or nativeLayout or combatRefresh or enabled ~= layout.applied then
        saveCombatLayout(layout, party, party.memberUnitFrames, enabled and desired or nil, 2)
    end
    layout.applied = enabled
end

local function arrangeParty(party, nativeLayout)
    if InCombatLockdown() or not party.GetNumPoints or partyIsDragging(party) then return end
    local layout = partyLayouts[party]
    if not layout then return end
    if party.IsInitialized and not party:IsInitialized() then return end
    local manager = _G.EditModeManagerFrame
    local editing = manager and manager.IsEditModeActive and manager:IsEditModeActive()
    local enabled = VV.IsModuleEnabled("party") and not raidStyle()
    if not enabled and not layout.applied then return end
    local members, active = {}, {}
    for member in party.PartyMemberFramePool:EnumerateActive() do
        active[#active + 1] = member
        local index = readable(member.layoutIndex)
        if type(index) == "number" and readable(member:IsShown()) == true then members[#members + 1] = member end
    end
    table.sort(members, function(a, b) return a.layoutIndex < b.layoutIndex end)
    local current = points(party)
    -- Edit Mode can move the container after our last arrangement. Keep that
    -- new position as the restore point instead of snapping to an old layout.
    local customAnchor = not editing and editModeAnchor(party)
    if customAnchor then
        -- Layout refreshes can replace the live point. Edit Mode's active
        -- layout still owns the user's custom position.
        if not layout.anchor or not samePoints(customAnchor, layout.anchor) then
            layout.anchor, layout.anchorHeight = customAnchor, party:GetHeight()
        end
    elseif not layout.anchor or not layout.appliedAnchor or not samePoints(current, layout.appliedAnchor) then
        layout.anchor, layout.anchorHeight = current, party:GetHeight()
    end
    if nativeLayout or not layout.height or not layout.applied then
        layout.height = party:GetHeight()
        layout.members = {}
        for _, member in ipairs(members) do layout.members[member] = points(member) end
    end
    if not enabled then
        for _, member in ipairs(members) do
            if layout.members[member] then setPoints(member, layout.members[member]) end
        end
        party:SetHeight(layout.height)
        if layout.appliedAnchor and not editing then setPoints(party, layout.anchor) end
        layout.appliedAnchor = nil
        if layout.background and party.Background then setPoints(party.Background, layout.background) end
        layout.applied = false
        saveCombatLayout(layout, party)
        return
    end
    local config = VV.db.party
    if config.rolePin == "top" or config.rolePin == "bottom" then
        -- Build physical top-to-bottom order, then convert back to the growth
        -- direction. Secure unit bindings and native layout indices stay put.
        local tanks, healers, others = {}, {}, {}
        for position = 1, #members do
            local member = members[config.growUp and #members + 1 - position or position]
            local role = memberRole(memberUnit(member))
            local group = role == "TANK" and tanks or role == "HEALER" and healers or others
            group[#group + 1] = member
        end
        local ordered = {}
        local groups = config.rolePin == "top" and {tanks, healers, others} or {others, tanks, healers}
        for _, group in ipairs(groups) do for _, member in ipairs(group) do ordered[#ordered + 1] = member end end
        for index = 1, #members do members[index] = ordered[config.growUp and #ordered + 1 - index or index] end
    end
    local gap = config.spacing or 4
    local top, bottom = party.topPadding or 0, party.bottomPadding or 0
    local left, height = party.leftPadding or 0, top + bottom
    local ok, showPets
    if GetCVarBool then ok, showPets = attempt(GetCVarBool, "showPartyPets") end
    showPets = not ok or readable(showPets) ~= false
    local extraBuffs = feature("buffs")
    local petOwners, petClearance = {}, {}
    for index, member in ipairs(members) do
        if index > 1 then height = height + gap end
        local unit = memberUnit(member)
        local owner = memberGUID(unit) or unit or member
        -- Keep space for a pet already seen in this roster when its frame
        -- hides on death or dismissal. Don't carry it over to a new owner.
        if showPets and member.PetFrame and (readable(member.PetFrame:IsShown()) == true
            or (layout.petOwners and layout.petOwners[owner])) then
            petOwners[owner] = true
        end
        petClearance[member] = not extraBuffs and petOwners[owner] and 16 or 0
        height = height + member:GetHeight() + petClearance[member]
    end
    layout.petOwners = petOwners
    local anchor = layout.anchor[1]
    if not editing and (config.growUp or customAnchor) and #members > 0 and anchor and #layout.anchor == 1 then
        local point, relative, relativePoint, x, y = unpack(anchor, 1, 5)
        if type(point) == "string" and type(readable(y)) == "number" then
            local factor = point:find("TOP", 1, true) and 1 or point:find("BOTTOM", 1, true) and 0 or 0.5
            local edge = config.growUp and "BOTTOM" or "TOP"
            local suffix = point:find("RIGHT", 1, true) and "RIGHT"
                or point:find("LEFT", 1, true) and "LEFT" or ""
            local referenceHeight = growthAnchorHeight(party, anchor, layout.anchorHeight)
            local grown = {{edge .. suffix, relative, relativePoint, x,
                y + referenceHeight * (config.growUp and -factor or (1 - factor))}}
            if not samePoints(current, grown) then
                setPoints(party, grown)
                current = points(party)
            end
            layout.appliedAnchor = current
        end
    elseif not editing and not config.growUp and layout.appliedAnchor then
        setPoints(party, layout.anchor)
        layout.appliedAnchor = nil
    end
    height = math.max(1, height)
    if party:GetHeight() ~= height then party:SetHeight(height) end
    local offset = config.growUp and bottom or top
    local edge = config.growUp and "BOTTOMLEFT" or "TOPLEFT"
    local desired = {}
    local changed = false
    for _, member in ipairs(members) do
        local petHeight = petClearance[member]
        local anchors = {{edge, party, edge, left, config.growUp and offset + petHeight or -offset}}
        desired[member] = anchors
        if not samePoints(points(member), anchors) then setPoints(member, anchors) end
        local saved = layout.combatAnchors and layout.combatAnchors[member]
        if not saved or not samePoints(saved, anchors) then changed = true end
        offset = offset + member:GetHeight() + petHeight + gap
    end
    if not editing and #members > 0 then
        if changed or nativeLayout then saveCombatLayout(layout, party, active, desired, 1) end
    elseif layout.combatAnchors then
        saveCombatLayout(layout, party)
    end
    if party.Background then
        if not layout.background then layout.background = points(party.Background) end
        party.Background:ClearAllPoints()
        party.Background:SetPoint("TOPLEFT", party, "TOPLEFT", -5, 6)
        party.Background:SetPoint("BOTTOMLEFT", party, "BOTTOMLEFT", -5, -5)
    end
    layout.applied = true
end

local function installPartyLayout()
    local party = _G.PartyFrame
    if not party or not party.PartyMemberFramePool or not party.GetNumPoints
        or type(party.Layout) ~= "function" or partyLayouts[party] then return end
    partyLayouts[party] = {}
    hooksecurefunc(party, "Layout", function(self) arrangeParty(self, true) end)
    if party.OnDragStop then hooksecurefunc(party, "OnDragStop", queueRefresh) end
    if party.UpdatePartyMemberBackground then
        hooksecurefunc(party, "UpdatePartyMemberBackground", function(self)
            local layout = partyLayouts[self]
            if not InCombatLockdown() and self.Background then
                layout.background = points(self.Background)
                arrangeParty(self, false)
            end
        end)
    end
end

local function stopDebuffGlow(icon)
    if not icon.vvDebuffGlow then return end
    icon.vvDebuffGlow.pulse:Stop()
    icon.vvDebuffGlow:Hide()
end

local function showDebuffGlow(icon, color)
    local glow = icon.vvDebuffGlow
    if not glow then
        glow = icon:CreateTexture(nil, "OVERLAY")
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        glow:SetBlendMode("ADD")
        glow:SetPoint("CENTER", icon, "CENTER")
        glow.pulse = glow:CreateAnimationGroup()
        local alpha = glow.pulse:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0.35)
        alpha:SetToAlpha(1)
        alpha:SetDuration(0.6)
        alpha:SetSmoothing("IN_OUT")
        glow.pulse:SetLooping("BOUNCE")
        icon.vvDebuffGlow = glow
    end
    glow:SetSize(icon:GetWidth() * 1.8, icon:GetHeight() * 1.8)
    glow:SetVertexColor(color.r, color.g, color.b)
    glow:Show()
    if not glow.pulse:IsPlaying() then glow.pulse:Play() end
end

local function restoreDebuff(icon, original)
    stopDebuffGlow(icon)
    attempt(icon.SetSize, icon, original.width, original.height)
    attempt(function()
        icon:ClearAllPoints()
        for _, point in ipairs(original.points) do icon:SetPoint(unpack(point)) end
    end)
    if original.level then attempt(icon.SetFrameLevel, icon, original.level) end
    if original.color and icon.DebuffBorder then
        attempt(icon.DebuffBorder.SetVertexColor, icon.DebuffBorder, unpack(original.color))
    end
end

local function restoreDebuffs(state)
    if not state.debuffStyles then return end
    for icon, original in pairs(state.debuffStyles) do restoreDebuff(icon, original) end
    state.debuffStyles = nil
end

local function updateDebuffs(state)
    local member = state.member
    if state.compact or raidStyle() or not state.active or visible(member) == false or not feature("buffs") then
        restoreDebuffs(state)
        return
    end
    local unit, pool = memberUnit(member), member.AuraFramePool
    if not unit or not pool or not pool.EnumerateActive then
        restoreDebuffs(state)
        return
    end
    local container = member.AuraFrameContainer
    if container and container.Layout and state.debuffContainer ~= container then
        state.debuffContainer = container
        -- Run after native pooling and layout finish, including in combat.
        hooksecurefunc(container, "Layout", queueRefresh)
    end
    -- RAID is the client's capability filter for harmful auras the player can
    -- dispel; this follows learned spells rather than guessing from class.
    local dispellable = {}
    if not InCombatLockdown() and C_UnitAuras and C_UnitAuras.GetUnitAuras then
        local ok, list = attempt(C_UnitAuras.GetUnitAuras, unit, "HARMFUL|RAID", AURA_SCAN_LIMIT)
        if ok and type(list) == "table" then
            for index = 1, AURA_SCAN_LIMIT do
                local read, aura = attempt(function() return list[index] end)
                if read and type(aura) == "table" then
                    local id = auraField(aura, "auraInstanceID")
                    if type(id) == "number" then dispellable[id] = auraField(aura, "dispelName") end
                end
            end
        end
    end
    local icons = {}
    for icon in pool:EnumerateActive() do
        -- Native portrait frames can leave showBuffs/isBuff nil for debuffs.
        -- In combat, isBuff can become restricted. The native RAID filter is
        -- still readable on capability-filtered debuffs, so keep styling those
        -- icons even when their buff flag cannot be inspected.
        local isBuff = readable(icon.isBuff)
        local isRaidDebuff = readable(icon.filter) == "RAID"
        if (isRaidDebuff or (not secret(icon.isBuff) and isBuff ~= true)) and visible(icon) ~= false then
            local id = readable(icon.auraInstanceID)
            local kind = type(id) == "number" and dispellable[id] or nil
            local color = kind and ((DebuffTypeColor and DebuffTypeColor[kind]) or debuffColors[kind])
            -- Native Setup marks capability-filtered debuffs with RAID and
            -- supplies their border color. Use only readable display state;
            -- never call a restricted aura reader from addon code in combat.
            if not color and isRaidDebuff and icon.DebuffBorder then
                local ok, nativeColor = attempt(function()
                    return {icon.DebuffBorder:GetVertexColor()}
                end)
                if ok and type(readable(nativeColor[1])) == "number"
                    and type(readable(nativeColor[2])) == "number" and type(readable(nativeColor[3])) == "number" then
                    color = {r=nativeColor[1], g=nativeColor[2], b=nativeColor[3]}
                end
            end
            local order = readable(icon.layoutIndex)
            icons[#icons + 1] = {icon=icon, color=color, order=type(order) == "number" and order or #icons + 1}
        end
    end
    table.sort(icons, function(a, b) return a.order < b.order end)
    state.debuffStyles = state.debuffStyles or {}
    local centerY = portraitCenterY(member)
    -- The target's artwork and level badge sit above its root frame.
    local overlapLevel = feature("showTargets") and member:GetFrameLevel() + DEBUFF_FRAME_LEVEL_OFFSET
    local previous
    for _, entry in ipairs(icons) do
        local icon, color = entry.icon, entry.color
        -- These are native aura children, not secure unit buttons. Do not
        -- replace Setup/UpdateMember or invoke native container layout code.
        attempt(function()
            local original = state.debuffStyles[icon]
            if not original then
                local width, height = readable(icon:GetWidth()), readable(icon:GetHeight())
                if type(width) ~= "number" or type(height) ~= "number" then return end
                original = {width=width, height=height, points={}}
                for index = 1, icon:GetNumPoints() do original.points[index] = {icon:GetPoint(index)} end
                if icon.DebuffBorder and icon.DebuffBorder.GetVertexColor then
                    original.color = {icon.DebuffBorder:GetVertexColor()}
                end
                state.debuffStyles[icon] = original
                if not debuffHooks[icon] then
                    debuffHooks[icon] = true
                    icon:HookScript("OnHide", function()
                        local saved = state.debuffStyles and state.debuffStyles[icon]
                        if not saved then return end
                        -- OnHide also runs when the parent disappears. Restore
                        -- the entire decoration here; the pool's resetter then
                        -- clears anchors before another aura acquires the frame.
                        restoreDebuff(icon, saved)
                        state.debuffStyles[icon] = nil
                    end)
                end
            end
            icon:SetSize(original.width * (color and 2 or 1), original.height * (color and 2 or 1))
            icon:ClearAllPoints()
            if previous then icon:SetPoint("LEFT", previous, "RIGHT", 8, 0)
            else icon:SetPoint("LEFT", member, "TOPRIGHT", 8, centerY) end
            local level = readable(icon:GetFrameLevel())
            if overlapLevel and type(level) == "number" and level < overlapLevel then
                icon:SetFrameLevel(overlapLevel)
                original.level = original.level or level
            elseif not overlapLevel and original.level then
                icon:SetFrameLevel(original.level)
                original.level = nil
            end
            if icon.DebuffBorder then
                if color then icon.DebuffBorder:SetVertexColor(color.r, color.g, color.b, 1)
                elseif original.color then icon.DebuffBorder:SetVertexColor(unpack(original.color)) end
            end
            showDebuffGlow(icon, color or ordinaryDebuffGlow)
        end)
        previous = icon
    end
end

local function visitMembers(callback)
    local party = _G.PartyFrame
    if party and party.PartyMemberFramePool then
        for member in party.PartyMemberFramePool:EnumerateActive() do callback(member) end
    else
        for index = 1, 4 do
            local member = _G["PartyMemberFrame" .. index]
            if member then callback(member) end
        end
    end
    local compact = _G.CompactPartyFrame
    if compact and compact.memberUnitFrames then
        for _, member in ipairs(compact.memberUnitFrames) do callback(member, true) end
    else
        for index = 1, 5 do
            local member = _G["CompactPartyFrameMember" .. index]
            if member then callback(member, true) end
        end
    end
end

local function refresh()
    updateBuffPopup()
    -- Resizing the moving frame or relaying out its children can shift the
    -- point Blizzard is dragging, even with Edit Mode snapping disabled.
    if partyIsDragging(_G.PartyFrame) then return end
    pruneAssignedRoles()
    local layoutChanged = false
    local portraitStyle = not raidStyle()
    local smoothBorders = portraitStyle and VV.IsModuleEnabled("party")
    local showLevels = portraitStyle and feature("showLevels")
    for _, state in pairs(states) do state.active = false end
    visitMembers(function(member, compact)
        local state = states[member]
        if not state and VV.IsModuleEnabled("party") then
            if compact then
                state = {member=member, compact=true, buffStatus="raid-style party frames; native auras"}
                states[member] = state
            elseif not InCombatLockdown() then state = createState(member) end
        end
        if state then
            state.active = true
            if not compact then prepareNativeBuffs(state) end
            colorHealth(state)
            if not compact then
                updateBuffs(state)
                if layoutRow(state) then layoutChanged = true end
                updateDebuffs(state)
                updateBorderSampling(member, smoothBorders)
                updateLevelBadge(state, showLevels)
            end
            updateRange(state)
        end
    end)
    for _, state in pairs(states) do
        if not state.active then
            if state.row then updateBorderSampling(state.member, false) end
            if state.levelBadge then state.levelBadge:Hide() end
            if state.row then clearRow(state) end
            if restoreHeight(state) then layoutChanged = true end
            restoreColor(state)
            restoreDebuffs(state)
            restoreRange(state)
        end
    end
    installPartyLayout()
    if layoutChanged and _G.PartyFrame and _G.PartyFrame.Layout then
        attempt(_G.PartyFrame.Layout, _G.PartyFrame)
    elseif _G.PartyFrame then
        arrangeParty(_G.PartyFrame, false)
    end
    arrangeCompactParty()
    for _, state in pairs(states) do updatePartyTarget(state, true) end
end

queueRefresh = function()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        refresh()
    end)
end

if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.SavedLayouts", function()
        if InCombatLockdown() or not ready or not VV.IsModuleEnabled("party") or raidStyle() then return end
        local party = _G.PartyFrame
        local layout = party and partyLayouts[party]
        if not layout then return end
        local current = points(party)
        local saved = editModeAnchor(party) or current
        if #saved == 1 and (not layout.appliedAnchor or not samePoints(current, layout.appliedAnchor)) then
            growthAnchorHeight(party, saved[1], party:GetHeight())
        end
    end, addon)
    EventRegistry:RegisterCallback("EditMode.Exit", queueRefresh, addon)
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "UNIT_AURA", "UNIT_CONNECTION", "UNIT_LEVEL", "UNIT_PET", "CVAR_UPDATE", "EDIT_MODE_LAYOUTS_UPDATED",
    "PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM", "UNIT_TARGET", "PLAYER_TARGET_CHANGED" }) do
    driver:RegisterEvent(event)
end
driver:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then ready = true end
    if not ready then return end
    if event == "UNIT_LEVEL" and not feature("showLevels") then return end
    if event == "GROUP_ROSTER_UPDATE" then rosterRolesPending = true end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        for _, state in pairs(states) do if state.row then updateBuffs(state) end end
        queueRefresh()
    elseif event == "UNIT_TARGET" or event == "PLAYER_TARGET_CHANGED" then
        if event == "PLAYER_TARGET_CHANGED" then unit = "player" end
        if feature("showTargets") then
            for _, state in pairs(states) do
                if state.active and (secret(unit) or memberUnit(state.member) == unit) then
                    updatePartyTarget(state, false)
                end
            end
        end
    elseif event == "UNIT_AURA" then
        if not feature("buffs") or partyIsDragging(_G.PartyFrame) then return end
        if secret(unit) then
            -- Refresh known units without inspecting the restricted event token.
            for _, state in pairs(states) do if state.row then updateBuffs(state); updateDebuffs(state); updateRange(state) end end
            queueRefresh()
            return
        end
        local relevant = false
        for _, state in pairs(states) do
            if state.row and memberUnit(state.member) == unit then
                relevant = true
                updateBuffs(state); updateDebuffs(state); updateRange(state)
            end
        end
        if relevant then queueRefresh() end
    else
        -- Run after Blizzard has processed this event and assigned pooled units.
        queueRefresh()
    end
end)
driver:SetScript("OnUpdate", function(_, delta)
    if not ready or not VV.IsModuleEnabled("party") then return end
    elapsed, auraElapsed = elapsed + delta, auraElapsed + delta
    if elapsed < 0.2 then return end
    elapsed = 0
    -- No assignments to Blizzard's secure methods/mixins. Reapply
    -- class colors after native health updates and discover newly pooled frames.
    if auraElapsed >= 1 then
        auraElapsed = 0
        refresh()
    else
        for _, state in pairs(states) do
            if state.active then
                if visible(state.member) ~= false then colorHealth(state) end
                updateRange(state)
                updatePartyTarget(state, false)
            end
        end
    end
end)

local function Status()
    local count, pending = 0, 0
    visitMembers(function(member)
        if not states[member] and visible(member) ~= false then pending = pending + 1 end
    end)
    for _, state in pairs(states) do
        if state.active and visible(state.member) ~= false then count = count + 1 end
    end
    VV.Print(count .. " default party frames; up to " .. MAX_BUFFS .. " buffs per member.")
    print("Party module: " .. (VV.IsModuleEnabled("party") and "on" or "off")
        .. "; buffs: " .. (VV.db.party.buffs and "on" or "off")
        .. "; range fading: " .. (VV.db.party.rangeFade and "on" or "off")
        .. "; targets: " .. (VV.db.party.showTargets and "on" or "off")
        .. "; combat: " .. (InCombatLockdown() and "yes" or "no"))
    if VV.conflicts.party then print("Party module suppressed by loaded " .. VV.conflicts.party) end
    for _, state in pairs(states) do
        if state.active then
            print((memberUnit(state.member) or "unknown unit") .. ": " .. (state.buffStatus or "not updated")
                .. "; source: " .. (state.buffSource or "none")
                .. (state.row and ("; native combat renderer: " .. (state.nativeBuffs and "ready" or state.nativeBuffsError or "unavailable")) or "")
                .. "; layout: " .. (state.compact and "native raid-style" or state.layoutApplied and "ready" or "no extra row"))
        end
    end
    if pending > 0 then
        print(pending .. " party frames awaiting buff-row initialization"
            .. (InCombatLockdown() and "; leave combat to prepare their protected layout." or "; waiting for refresh."))
    elseif count == 0 then
        print("Join a party and use portrait-style party frames in Edit Mode. A unit-frame replacement can hide them.")
    end
    if lastError then print("Last client API error: " .. lastError) end
end

function addon.SetOption(key, value)
    if key == "rolePin" then
        if value ~= "off" and value ~= "top" and value ~= "bottom" then return false end
    elseif key == "spacing" then
        if type(value) ~= "number" or value ~= value or value < 0 or value > 40 then return false end
        value = math.floor(value + 0.5)
    elseif (key ~= "buffs" and key ~= "classColors" and key ~= "rangeFade" and key ~= "growUp" and key ~= "showLevels" and key ~= "showTargets") or type(value) ~= "boolean" then return false end
    VV.db.party[key] = value
    refresh()
    if VV.RefreshOptions then VV.RefreshOptions() end
    return true
end

function addon.HandleSlash(message)
    local key, mode = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if key == "options" or key == "settings" then VV.OpenOptions("party"); return end
    key = ({buffs = "buffs", colors = "classColors", classcolors = "classColors", range = "rangeFade", targets = "showTargets"})[key] or key
    if key == "spacing" then addon.SetOption("spacing", tonumber(mode))
    elseif key == "grow" and (mode == "up" or mode == "down") then addon.SetOption("growUp", mode == "up")
    elseif key == "roles" then addon.SetOption("rolePin", mode) end
    if (key == "buffs" or key == "classColors" or key == "rangeFade" or key == "showTargets") and (mode == "on" or mode == "off" or mode == "toggle") then
        addon.SetOption(key, mode == "on" or mode == "toggle" and not VV.db.party[key])
    end
    if key == "help" then
        VV.Print("/vv party range on | off | toggle fades portraits and buffs using the friendly spell and range opacity.")
        VV.Print("/vv party spacing <0-40>; /vv party grow up | down adjusts portrait-style member layout.")
        VV.Print("/vv party roles off | top | bottom pins tanks before healers at the chosen edge.")
        VV.Print("/vv party targets on | off | toggle shows party members' current targets.")
    end
    Status()
end

addon.RefreshModule = refresh
