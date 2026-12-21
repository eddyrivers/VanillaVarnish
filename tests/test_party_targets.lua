local vv = VV_TEST_NS
local checks = 0
local function check(value, reason)
    assert(value, reason)
    checks = checks + 1
end

local targets = {
    party1target = {guid="wolf", name="Wolf", level=23, difficulty=4, health=45, power=16, powerType="RAGE"},
    party2target = {guid="mage", name="Mage", level=19, difficulty=2, health=75, power=62, friendly=true},
    playertarget = {guid="bear", name="Bear", level=-1, health=38, power=22, powerType="RAGE"},
}
local nativeExists, nativeClass = UnitExists, UnitClass
local restrictedExistence
function UnitExists(unit)
    if unit == "party1target" and restrictedExistence then return restrictedExistence end
    if unit:match("target$") then return targets[unit] ~= nil end
    return nativeExists(unit)
end
function UnitClass(unit)
    if targets[unit] then return "Mage", "MAGE" end
    return nativeClass(unit)
end
function UnitHealthMax() return 100 end
function UnitHealth(unit) return targets[unit].health end
function UnitPowerMax(unit) return targets[unit].power and 100 or 0 end
function UnitPower(unit) return targets[unit].power or 0 end
function UnitPowerType(unit) return 0, targets[unit].powerType or "MANA" end
function UnitIsFriend(_, unit) return targets[unit].friendly == true end
function UnitIsPlayer(unit) return targets[unit].friendly == true end
function UnitGUID(unit) return targets[unit] and targets[unit].guid end
function UnitName(unit) return targets[unit] and targets[unit].name end
function UnitLevel(unit) return targets[unit] and targets[unit].level end
local difficult, easy = {r=1, g=0.5, b=0.25}, {r=0.25, g=0.75, b=0.25}
C_PlayerInfo = {GetContentDifficultyCreatureForPlayer=function(unit) return targets[unit].difficulty end}
function GetDifficultyColor(difficulty) return difficulty == 4 and difficult or easy end
function GetQuestDifficultyColor() return easy end
function SetPortraitTexture(texture, unit)
    if restrictedExistence and unit == "party1target" then error("portrait refused") end
    texture:SetTexture(targets[unit].guid)
end
PowerBarColor = {RAGE={r=1, g=0, b=0, atlasElementName="Rage"},
    MANA={r=0, g=0.35, b=1}, FOCUS={r=1, g=0.5, b=0.25, atlasElementName="Focus"}}
C_Texture = {GetAtlasInfo=function(atlas) return not atlas:match("Focus$") and {} or nil end}
local statusText, statusMode, raidMode = "1", "BOTH", "none"
function GetCVar(name)
    if name == "statusText" then return statusText end
    if name == "statusTextDisplay" then return statusMode end
    if name == "raidFramesHealthText" then return raidMode end
end

local function display(member)
    for _, frame in ipairs(Mock.frames) do
        if frame.parent == member and frame.health and frame.power then return frame end
    end
end

local stockCreateFrame = CreateFrame
local hitboxes = {}
local watched = {}
local function nativeUnitWatch()
    for button in pairs(watched) do
        local unit = button.attributes.unit
        local exists = UnitExists(unit)
        if issecretvalue(exists) then exists = exists.testExists end
        button.hidden = not exists
    end
end
function RegisterUnitWatch(button)
    assert(not Mock.combat and button.attributes.unit)
    watched[button] = true
    nativeUnitWatch()
end
function UnregisterUnitWatch(button)
    assert(not Mock.combat)
    watched[button] = nil
end
local function clickFor(unit)
    for _, button in ipairs(hitboxes) do
        if button.attributes.unit == unit and button:IsVisible() and button.mouseEnabled
            and not button.cover:IsVisible() then return button end
    end
end

function CreateFrame(kind, name, parent, template)
    local frame = stockCreateFrame(kind, name, parent, template)
    local createMask = frame.CreateMaskTexture
    function frame:CreateMaskTexture()
        local mask = createMask(self)
        mask:SetSize(128, 32)
        return mask
    end
    if kind == "Button" and template == "SecureUnitButtonTemplate" then
        assert(not Mock.combat and select(2, parent:IsProtected()))
        hitboxes[#hitboxes + 1] = frame
        local function guard(method)
            local original = frame[method]
            frame[method] = function(self, ...)
                assert(not Mock.combat, "Addon code cannot mutate a hitbox in combat: " .. method)
                return original(self, ...)
            end
        end
        for _, method in ipairs({"Show", "Hide", "SetPoint", "ClearAllPoints", "SetSize", "EnableMouse"}) do guard(method) end
        frame.attributes = {}
        function frame:SetAttribute(key, value)
            assert(not Mock.combat)
            self.attributes[key] = value
        end
        function frame:RegisterForClicks(...) self.registeredClicks = {...} end
    end
    if kind == "Frame" and parent and parent.template == "SecureUnitButtonTemplate" then parent.cover = frame end
    if kind == "Frame" and parent and parent.native then
        check(not Mock.combat, "Never create a display or a buff row under a native member in combat")
        local setPoint = frame.SetPoint
        function frame:SetPoint(...)
            assert(not (self.health and self.power and Mock.combat), "Target anchors must wait for combat to end")
            setPoint(self, ...)
        end
        function frame:GetFrameStrata() return "LOW" end
        function frame:SetAlphaFromBoolean(value, ifTrue, ifFalse)
            assert(issecretvalue(value))
            self.alpha = value.testExists and ifTrue or ifFalse
        end
        function frame:GetRect()
            local point, member, anchor, x, y = unpack(self.point or {})
            if not member then return end
            if not member.GetRect then return end
            local left, bottom, width, height = member:GetRect()
            if point == "LEFT" and anchor == "RIGHT" then
                return left + width + x, bottom + (height - self.height) / 2, self.width, self.height
            elseif point == "TOP" and anchor == "BOTTOM" then
                return left + (width - self.width) / 2, bottom + y - self.height, self.width, self.height
            elseif point == "LEFT" and anchor == "TOPRIGHT" then
                return left + width + x, bottom + height + y - self.height / 2, self.width, self.height
            end
        end
    end
    return frame
end

local portrait = Mock.Member("party1")
function portrait:IsProtected() return true, true end
portrait.top, portrait.Portrait.top = 200, 194
portrait.Portrait:SetSize(37, 37)
portrait.scale = 1.25
function portrait:GetRect() return 40, self.top - self:GetHeight(), 180, self:GetHeight() end
local debuff = stockCreateFrame("Frame", nil, portrait)
local originalDebuffLevel = debuff:GetFrameLevel()
debuff:SetSize(14, 14)
debuff:SetPoint("TOPLEFT", portrait, "BOTTOMLEFT", 0, 0)
debuff.filter, debuff.isBuff, debuff.auraInstanceID = "RAID", false, 12
debuff.DebuffBorder = debuff:CreateTexture()
portrait.AuraFramePool = {EnumerateActive=function() return next, {[debuff]=true}, nil end}
Mock.dispellable = {party1={{auraInstanceID=12, dispelName="Magic"}}}
Mock.auras.party1 = {{icon=72, auraInstanceID=15, sourceUnit="player"}}

Mock.Event("PLAYER_LOGIN")
check(not vv.db.party.showTargets and not display(portrait), "The target feature is opt-in")
check(vv.Party.SetOption("showTargets", true), "Enable the party target option")
local frame = assert(display(portrait))
check(frame:IsShown() and frame.portrait.textureValue == "wolf" and frame.portrait.mask.atlas == "CircleMask",
    "Portrait layout shows a circular portrait of the member's actual target")
check(frame.chrome.atlas == "UI-HUD-UnitFrame-TargetofTarget-PortraitOn" and frame.chrome.useAtlasSize
    and frame.chrome.parent.localScale == 0.75 and frame.portrait.width == 37,
    "Use Blizzard's native target-of-target artwork and scale it as a single unit")
local healthFill, powerFill = frame.health:GetStatusBarTexture(), frame.power:GetStatusBarTexture()
local healthMask, powerMask = healthFill.mask, powerFill.mask
check(healthFill.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health"
    and powerFill.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage"
    and frame.health.point[2] == frame.chrome.parent and frame.health.point[3] == "TOPLEFT"
    and frame.power.point[2] == frame.chrome.parent and frame.power.point[3] == "TOPLEFT"
    and frame.health.point[4] == 44.5 and frame.health.point[5] - frame.health.height / 2 == -23.5
    and frame.power.point[4] == 44.5 and frame.power.point[5] == -29
    and frame.health.width == 71.25 and frame.power.width == frame.health.width
    and frame.health.height == 14.25 and frame.power.height == 8.5,
    "Grow the health fill around its vertical center while preserving the resource fill")
local maskScaleX, healthMaskScaleY, powerMaskScaleY = 71.25 / 70, 14.25 / 10, 8.5 / 7
check(healthMask and powerMask and healthMask.useAtlasSize and powerMask.useAtlasSize
    and healthMask.atlas == "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Mask"
    and powerMask.atlas == "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Mana-Mask"
    and healthMask.point[2] == frame.health and healthMask.point[4] == -29 * maskScaleX
    and healthMask.point[5] == 3 * healthMaskScaleY and healthMask.height == 32 * healthMaskScaleY
    and powerMask.point[2] == frame.power and powerMask.point[4] == -31 * maskScaleX
    and powerMask.point[5] == 4 * powerMaskScaleY and powerMask.height == 32 * powerMaskScaleY
    and healthMask.width == 128 * maskScaleX and powerMask.width == healthMask.width,
    "Scale each rounded mask with its own bar so the border does not clip the added fill")
check(frame.point[2] == portrait and frame.point[3] == "TOPRIGHT" and frame.point[5] == -24.5
    and frame:GetEffectiveScale() == 1.25, "Attach beside the portrait at the member's scale")
check(frame.health.value == 45 and frame.health.maximum == 100 and frame.power.value == 16
    and frame.health.color[1] == 1 and frame.health.color[2] == 1 and frame.health.color[3] == 1
    and frame.power.color[1] == 1 and frame.power.color[2] == 1 and frame.power.color[3] == 1,
    "Keep the player art's original colors")
local level = frame.levelBadge
check(frame.name.text == "Wolf" and frame.name.point[2] == frame.chrome.parent and frame.name.point[4] == -8
    and level.point[2] == frame.portrait and level.point[3] == "BOTTOMLEFT"
    and level.width == level.height and level.text.text == 23 and level.text.color[2] == difficult.g,
    "Pad the name inside its slot and show the con-colored level on the portrait badge")
check(frame.health.leftText.text == "45%" and frame.health.rightText.text == "45"
    and frame.power.leftText.text == "" and frame.power.rightText.text == "16",
    "Both mode shows percent and current health, and current rage without a percentage")
targets.party1target.powerType = "FOCUS"
Mock.Tick(0.21)
check(powerFill.atlas == "RaidFrame-Hp-Fill" and frame.power.color[2] == 0.5,
    "Use the native resource color when a player atlas is missing")
targets.party1target.powerType = "MANA"
Mock.Tick(0.21)
check(powerFill.atlas == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana"
    and powerFill.mask == powerMask and frame.power.color[2] == 1,
    "Switch to the native blue gradient without changing the rounded mask")
check(frame.power.leftText.text == "16%" and frame.power.rightText.text == "16",
    "Both mode includes a percentage for mana")
statusMode = "NUMERIC"
Mock.Event("CVAR_UPDATE", "statusTextDisplay")
check(frame.health.centerText.text == "45 / 100" and frame.power.centerText.text == "16 / 100"
    and frame.health.leftText.text == "" and frame.health.rightText.text == "",
    "Numeric mode switches to current and maximum and clears the old text")
statusMode = "PERCENT"
Mock.Event("CVAR_UPDATE", "statusTextDisplay")
check(frame.health.centerText.text == "45%" and frame.power.centerText.text == "16%",
    "Percent mode centers the two percentages inside their bars")
statusText, statusMode = "0", "NONE"
Mock.Event("CVAR_UPDATE", "statusTextDisplay")
check(frame.health.centerText.text == "" and frame.power.centerText.text == "", "Hidden status mode clears both bars")
statusText, statusMode = "1", "PERCENT"
check(frame.mouseEnabled == false and frame.health.mouseEnabled == false and frame.power.mouseEnabled == false,
    "The display does not intercept clicks")
local glow = debuff.vvDebuffGlow
check(debuff:IsShown() and glow:IsShown() and Mock.Row(portrait):IsShown()
    and debuff.point[2] == portrait and debuff.point[3] == "TOPRIGHT" and debuff.point[4] == 8
    and debuff:GetFrameLevel() > frame.levelBadge:GetFrameLevel() and frame:GetAlpha() == 0.5,
    "Show debuffs over the dimmed target at the party frame's right edge")
debuff:Hide()
Mock.Tick(0.21)
check(frame:GetAlpha() == 1 and not glow.pulse:IsPlaying() and debuff:GetFrameLevel() == originalDebuffLevel,
    "Removing the last debuff restores target opacity and the pooled icon's layer")
debuff:Show()
Mock.Event("UNIT_AURA", "party1")
check(frame:GetAlpha() == 0.5 and debuff:GetFrameLevel() > frame.levelBadge:GetFrameLevel(),
    "A newly shown debuff immediately dims the same target slot")

local hit = assert(clickFor("party1target"))
check(hit.parent == portrait and hit.point[2] == portrait and hit.attributes["*type1"] == "target"
    and hit.mouseEnabled and hit.registeredClicks[1] == "LeftButtonDown"
    and debuff:GetFrameLevel() > hit:GetFrameLevel(),
    "Keep uncovered targets clickable and layer the native debuff over the hitbox")
check(hit.point[3] == frame.point[3] and hit.point[4] == frame.point[4] and hit.point[5] == frame.point[5]
    and hit.width == frame.width and hit.height == frame.height and hit:GetEffectiveScale() == 1.25,
    "The secure button follows the same native party anchor and scale as the visible frame")
local editing = true
EditModeManagerFrame = {IsEditModeActive=function() return editing end}
Mock.Tick(0.21)
check(not clickFor("party1target") and frame:IsShown(), "Edit Mode suspends clicks while leaving a visual reference")
editing = false
Mock.Tick(0.21)
check(clickFor("party1target") == hit, "Clicks resume on leaving Edit Mode")

local secretHealth = {secret=true}
CurveConstants = {ScaleTo100={}}
function UnitHealthPercent(unit, _, curve)
    assert(curve == CurveConstants.ScaleTo100 and unit == "party1target")
    return 45
end
Mock.combat = true
Mock.Event("PLAYER_REGEN_DISABLED")
check(clickFor("party1target") == hit and frame:IsShown(), "Keep the prepared unit button active during combat")
targets.party1target.health = secretHealth
Mock.Tick(0.21)
check(frame:IsShown() and frame.health.value == secretHealth and frame.health.centerText.text == "45%",
    "Forward restricted health to the status bar and let the client derive the percentage")
local setValue = frame.health.SetValue
function frame.health:SetValue(value)
    if issecretvalue(value) then error("status bar refused restricted health") end
    setValue(self, value)
end
Mock.Tick(0.21)
check(not frame:IsShown() and not clickFor("party1target"),
    "Hide stale health and block its input if the client refuses the value")
frame.health.SetValue = setValue
restrictedExistence = {secret=true, testExists=true}
Mock.Event("UNIT_TARGET", "party1")
check(frame:IsShown() and frame:GetAlpha() == 0.5 and frame.health.value == secretHealth
    and frame.portrait.textureValue == "Interface\\\\Icons\\\\INV_Misc_QuestionMark",
    "Keep the bars and use a neutral portrait when the target exists but portrait access is restricted")
restrictedExistence.testExists = false
nativeUnitWatch()
Mock.Event("UNIT_TARGET", "party1")
check(frame:GetAlpha() == 0 and not clickFor("party1target"),
    "Let the client conceal an absent target and its unit button without reading a restricted boolean")
restrictedExistence = nil
local wolf = targets.party1target
targets.party1target = nil
nativeUnitWatch()
Mock.Event("UNIT_TARGET", "party1")
check(not frame:IsShown() and debuff:IsShown() and debuff.point[4] == 8 and glow.pulse:IsPlaying(),
    "Losing the target leaves the pulsing debuff beside the party member")
targets.party1target = wolf
wolf.health, wolf.guid, wolf.power, wolf.name, wolf.level, wolf.difficulty = 28, "boar", nil, "Boar", 9, nil
nativeUnitWatch()
Mock.Event("UNIT_TARGET", "party1")
check(frame:IsShown() and frame:GetAlpha() == 0.5 and frame.portrait.textureValue == "boar" and frame.health.value == 28
    and frame.power.value == 0 and clickFor("party1target") == hit and frame.name.text == "Boar"
    and frame.levelBadge.text.text == 9 and frame.levelBadge.text.color[2] == easy.g and frame.power.centerText.text == "",
    "Refresh name, level, bars, and unit input on a combat target change even without native con data")
wolf.level = {secret=true}
Mock.Tick(0.21)
check(not level:IsShown() and level.text.text == "", "Hide the badge when the client restricts the new level")
portrait.displayedUnit = "party2"
Mock.Event("GROUP_ROSTER_UPDATE")
check(frame.name.text == "Mage" and hit.cover:IsVisible() and hit.attributes.unit == "party1target",
    "A combat rebind suppresses input until the protected unit can be updated")
portrait.displayedUnit = nil
local lateMember = Mock.Member("party2")
function lateMember:IsProtected() return true, true end
Mock.Event("GROUP_ROSTER_UPDATE")
check(not display(lateMember), "New members defer their display until combat ends")
Mock.combat = false
Mock.Event("PLAYER_REGEN_ENABLED")
check(display(lateMember):IsShown(), "Prepare and show the late member's target after combat")
check(clickFor("party1target") == hit and frame:GetAlpha() == 0.5
    and display(lateMember):GetAlpha() == 1, "Preserve the hitbox and dim only the debuffed member's target")

portrait.displayedUnit = "party2"
Mock.Event("GROUP_ROSTER_UPDATE")
check(frame.portrait.textureValue == "mage" and frame.health.value == 75, "Reuse the pooled frame with its current native unit")
check(hit.attributes.unit == "party2target" and hit:IsShown(), "A reused display's hitbox points at the current target token")
Mock.active = {lateMember}
Mock.Event("GROUP_ROSTER_UPDATE")
check(not frame:IsShown() and not hit:IsShown(), "Hide the display and block input from released portrait members")
check(debuff:GetFrameLevel() == originalDebuffLevel and not glow.pulse:IsPlaying(),
    "Releasing the member restores its debuff layer and stops the pulse")

local function compactMember(unit, left, bottom, scale)
    local member = stockCreateFrame("Button")
    member.native, member.unit, member.scale = true, unit, scale
    function member:IsProtected() return true, true end
    member.left, member.bottom = left, bottom
    member:SetSize(80, 40)
    function member:GetRect() return self.left, self.bottom, self.width, self.height end
    member.healthBar = member:CreateTexture()
    return member
end

local first = compactMember("party1", 100, 400, 1)
local second = compactMember("party2", 50, 145, 2)
local player = compactMember("player", 100, 220, 1)
CompactPartyFrame = {memberUnitFrames={first, second, player}, IsVisible=function() return true end}
Mock.Event("CVAR_UPDATE")
local a, b, c = assert(display(first)), assert(display(second)), assert(display(player))
check(not display(lateMember):IsShown() and a:IsShown() and b:IsShown() and c:IsShown(),
    "Only active raid-style party members display targets, including the player when present")
check(b.name.text == "Mage" and not b.portrait and b.width == 60 and b.height == 36
    and b.health.color[2] > b.health.color[1] and b.levelBadge.text.text == 19
    and c.levelBadge.text.text == "??" and c.levelBadge.text.color[1] == 1,
    "Compact targets match the member's proportions and show green health and difficulty-colored levels")
check(b.background.atlas == "raidframe-hp-bg-white"
    and b.health:GetStatusBarTexture().atlas == "RaidFrame-Hp-Fill"
    and b.power:GetStatusBarTexture().atlas == "_RaidFrame-Resource-Fill",
    "Compact targets use Blizzard's raid-frame background and bars")
check(b.point[1] == "LEFT" and b.point[3] == "RIGHT" and b:GetEffectiveScale() == 2,
    "Vertical raid-style targets use the right side at their member's scale")
second.optionTable = {healthText="losthealth"}
raidMode = "perc"
Mock.Event("CVAR_UPDATE", "raidFramesHealthText")
check(b.health.centerText.text == "-25" and not b.power.centerText and a.health.centerText.text == "28%",
    "Raid-style targets use the native member's health text mode, with the raid CVar as fallback")
second.optionTable.healthText = "health"
Mock.Tick(0.21)
check(b.health.centerText.text == "75", "Raid-style health remaining shows the target's current value")

-- Give the next member the same physical row despite having a different scale.
second.left, second.bottom = 91, 185
Mock.combat = true
Mock.Event("GROUP_ROSTER_UPDATE")
check(not a:IsShown() and a.point[1] == "LEFT" and not clickFor("party1target"),
    "A combat reflow hides a collision and disables its input until layout is safe")
Mock.combat = false
Mock.Event("PLAYER_REGEN_ENABLED")
check(a:IsShown() and a.point[1] == "TOP" and a.point[3] == "BOTTOM" and b.point[1] == "LEFT",
    "A horizontal compact party puts blocked targets below and leaves a clear right-hand slot in use")
second.left, second.bottom = 50, 145
first:SetSize(100, 44)
Mock.Event("EDIT_MODE_LAYOUTS_UPDATED")
check(a:IsShown() and a.point[1] == "LEFT" and a.width == 75 and a.height == 39.6,
    "Switch back to a right-hand slot and recalculate dimensions after Edit Mode")
targets.playertarget = nil
Mock.Event("PLAYER_TARGET_CHANGED")
check(not c:IsShown(), "The compact player row clears on a player target change")
Mock.Event("UNIT_TARGET", {secret=true})
check(a:IsShown() and b:IsShown() and not c:IsShown(), "Restricted event tokens refresh known party units safely")
vv.Party.HandleSlash("targets off")
check(not a:IsShown() and not b:IsShown() and not clickFor("party1target") and not clickFor("party2target"),
    "Turning targets off hides all displays and hitboxes")
vv.Party.HandleSlash("targets on")
check(display(first) == a and a:IsShown(), "Turning targets back on reuses the display")
vv.SetModuleEnabled("party", false)
check(not a:IsShown() and not b:IsShown(), "The party master switch hides all targets")
VV_PARTY_TARGET_CHECKS = checks
