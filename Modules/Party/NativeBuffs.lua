local _, VV = ...
local addon = VV.Party
local SIZE, GAP, PER_ROW, LIMIT, TOP_INSET = 14, 2, 8, 16, 1

function addon.NativeBuffsAvailable()
    return type(AuraContainerSortMethod) == "table" and type(CustomAuraContainerGroupDefaultOptions) == "table"
end

local function InitializeButton(button)
    -- This callback only builds presentation. The native container owns aura
    -- assignment, restricted data, updates, visibility, and tooltip scripts.
    button:SetSize(SIZE, SIZE)
    button:EnableMouse(true)
    button:SetMouseClickEnabled(false)
    button:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT")
    button:SetHideTooltipInCombat(false)
    local border = button:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.08, 0.08, 0.08, 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button:SetIcon(icon)
    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon)
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(false)
    cooldown:SetHideCountdownNumbers(true)
    button:SetDurationCooldown(cooldown)
    local cover = CreateFrame("Frame", nil, button)
    cover:SetAllPoints(button)
    cover:SetFrameLevel(cooldown:GetFrameLevel() + 1)
    local count = cover:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", 1, -1)
    button:SetApplicationCount(count)
end

function addon.CreateNativeBuffs(parent)
    if InCombatLockdown() or not addon.NativeBuffsAvailable() then return end
    local container
    local ok, err = pcall(function()
        -- Keep one live list at the ordinary size. The combat renderer cannot
        -- reliably distinguish the player's casts for selective enlargement.
        container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
        container:SetEnabled(false)
        container:Hide()
        -- Keep the first row's border inside the frame's clipped top edge.
        container:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -TOP_INSET)
        container:SetHeight(parent:GetHeight() + TOP_INSET)
        container:SetFrameLevel(parent:GetFrameLevel() + 1)
        container:SetFlowLayoutAnchorPoint("TOPLEFT")
        container:SetFlowLayoutMaximumLineSize(PER_ROW * SIZE + (PER_ROW - 1) * GAP)
        container:AddAuraGroup("buffs", "HELPFUL", {
            maxFrameCount = LIMIT,
            sortMethod = AuraContainerSortMethod.Default,
            initializeFrame = InitializeButton,
            layout = {elementWidth=SIZE, elementHeight=SIZE, elementSpacing=GAP, lineSpacing=GAP},
        })
    end)
    if ok then return container end
    if container then
        pcall(container.SetEnabled, container, false)
        pcall(container.Hide, container)
    end
    return nil, tostring(err)
end
