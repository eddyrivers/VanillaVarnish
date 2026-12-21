local vv = VV_TEST_NS
local member = Mock.Member("party1")
local function border(snap, bias)
    return {
        snap=snap, bias=bias,
        IsSnappingToPixelGrid=function(self) return self.snap end,
        GetTexelSnappingBias=function(self) return self.bias end,
        SetSnapToPixelGrid=function(self, value) self.snap = value end,
        SetTexelSnappingBias=function(self, value) self.bias = value end,
    }
end
member.Texture, member.Flash = border(true, 0.5), border(true, 0.25)
PartyMemberBuffTooltip = CreateFrame("Frame")
HIDE_PARTY_MEMBER_BUFF_TOOLTIP = false
local buffs = {}
for index = 1, 12 do buffs[index] = {icon=index, auraInstanceID=index, sourceUnit="party2"} end
buffs[3].sourceUnit, buffs[10].sourceUnit = "player", "player"
Mock.auras.party1 = buffs
Mock.Event("PLAYER_LOGIN")
assert(not member.Texture.snap and member.Texture.bias == 0 and not member.Flash.snap and member.Flash.bias == 0,
    "The party border and its combat flash use the player frame's texture sampling")
local row = assert(Mock.Row(member))
local icons = Mock.Icons(row)
assert(HIDE_PARTY_MEMBER_BUFF_TOOLTIP and not PartyMemberBuffTooltip:IsShown(), "The native portrait-hover buff popup is suppressed")
assert(icons[1].border.color[1] == 1 and icons[2].border.color[1] == 1 and icons[3].border.color[1] ~= 1,
    "Only buffs cast by the player have a solid gold border")
assert(icons[1].texture.textureValue == 3 and icons[2].texture.textureValue == 10,
    "Player buffs must precede others, including buffs beyond the first eight")
assert(icons[1].width == 19 and icons[2].height == 19 and icons[3].width == 14)
assert(icons[2].point[4] == 21 and icons[3].point[4] == 42 and icons[4].point[4] == 58)
assert(icons[3].texture.textureValue == 1 and icons[4].texture.textureValue == 2, "Partition retains native order")
PixelUtil = {GetPixelToUIUnitFactor = function() return 0.8 end}
member.scale = 2
Mock.Event("UNIT_AURA", "party1")
assert(icons[1].texture.point[2] == -0.4 and icons[3].texture.point[2] == -1,
    "The gold border is one screen pixel at a different party frame scale")
-- Indexed tooltips retain the original index after sorting.
C_UnitAuras.GetUnitAuras = nil
C_UnitAuras.GetAuraDataByIndex = function(_, index) return buffs[index] end
Mock.Event("UNIT_AURA", "party1")
icons[2].auraID = nil
icons[2].scripts.OnEnter(icons[2])
assert(GameTooltip.index == 10, "Sorted tooltips use the source aura index")
C_UnitAuras.GetUnitAuras = function(unit, filter)
    if filter == "HARMFUL|RAID" then return Mock.dispellable[unit] or {} end
    return Mock.auras[unit] or {}
end
Mock.dispellable = {party1={}}
-- Secret ownership is neither compared nor sorted to the front.
buffs[3].sourceUnit = {secret=true}
buffs[10].sourceUnit = "party2"
Mock.Event("UNIT_AURA", "party1")
assert(icons[1].width == 14 and icons[3].texture.textureValue == 3)
for _, icon in ipairs(icons) do assert(icon.border.color[1] ~= 1, "Reused icons cannot keep another aura's gold border") end
-- A readable alias can return a secret result from UnitIsUnit. Fall back
-- to the caster GUID, and keep another player's identical spell ordinary.
function UnitIsUnit(unit, other)
    assert(other == "player")
    if unit == "targettarget" then return {secret=true} end
    return false
end
function UnitGUID(unit) return unit == "player" and "Player-1-100" end
function C_UnitAuras.GetAuraCasterGUID(unit, id)
    assert(unit == "party1")
    if id == 3 then return "Player-1-100" end
    if id == 10 then return "Player-1-200" end
end
buffs[3].sourceUnit, buffs[10].sourceUnit = "targettarget", "targettarget"
buffs[3].spellId, buffs[10].spellId = 8076, 8076
buffs[3].isFromPlayerOrPlayerPet, buffs[10].isFromPlayerOrPlayerPet = true, true
Mock.Event("UNIT_AURA", "party1")
assert(icons[1].texture.textureValue == 3 and icons[1].width == 19 and icons[1].border.color[1] == 1)
assert(icons[10].texture.textureValue == 10 and icons[10].width == 14 and icons[10].border.color[1] ~= 1)
C_UnitAuras.GetAuraCasterGUID = function() return {secret=true} end
Mock.Event("UNIT_AURA", "party1")
assert(icons[3].width == 14 and icons[3].border.color[1] ~= 1, "An unreadable caster never gets the player's styling")
C_UnitAuras.GetAuraCasterGUID = nil
UnitIsUnit = nil
vv.Party.SetOption("buffs", false)
assert(HIDE_PARTY_MEMBER_BUFF_TOOLTIP == false, "Disabling extra buffs restores the previous native popup setting")
HIDE_PARTY_MEMBER_BUFF_TOOLTIP = true
vv.Party.SetOption("buffs", true)
vv.SetModuleEnabled("party", false)
assert(member.Texture.snap and member.Texture.bias == 0.5 and member.Flash.snap and member.Flash.bias == 0.25,
    "Disabling the party module restores native border sampling")
assert(HIDE_PARTY_MEMBER_BUFF_TOOLTIP == true, "Disabling the module preserves an already suppressed native popup")
vv.SetModuleEnabled("party", true)

local native = {}
member.AuraFramePool = {EnumerateActive=function()
    local index = 0
    return function() index=index+1; return native[index] end
end}
for index, kind in ipairs({"Curse", "Poison", "Magic", "Disease"}) do
    local icon = CreateFrame("Frame", nil, member)
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", member, "TOPRIGHT", (index-1)*16, 0)
    icon.auraInstanceID, icon.isBuff, icon.layoutIndex = 100+index, false, index
    icon.DebuffBorder = icon:CreateTexture()
    native[index] = icon
    Mock.dispellable.party1[index] = {auraInstanceID=100+index, dispelName=kind}
end
native[1].isBuff = nil -- Native Setup forwards a nil showBuffs flag for debuffs.
member.top, member.Portrait.top = 200, 194
member.Portrait:SetSize(37, 37)
member.AuraFrameContainer = {Layout=function()
    for index, icon in ipairs(native) do
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", member, "BOTTOMLEFT", (index-1)*16, 0)
    end
end}
Mock.Event("UNIT_AURA", "party1")
local expected = {{0.6, 0, 1}, {0, 0.6, 0}, {0.2, 0.6, 1}, {0.6, 0.4, 0}}
for index, icon in ipairs(native) do
    assert(icon.width == 28 and icon.height == 28, "Player-dispellable native debuffs are doubled")
    for channel = 1, 3 do assert(icon.DebuffBorder.color[channel] == expected[index][channel]) end
    if index > 1 then
        assert(icon.point[1] == "LEFT" and icon.point[2] == native[index-1] and icon.point[4] == 8,
            "Debuffs are centered in a separate row with clearance for their glow")
    else
        assert(icon.point[1] == "LEFT" and icon.point[2] == member and icon.point[3] == "TOPRIGHT"
            and icon.point[4] == 8 and icon.point[5] == -24.5,
            "The debuff row sits beyond the bars at portrait height, clear of buffs")
    end
    local glow = assert(icon.vvDebuffGlow)
    assert(glow:IsShown() and glow.pulse:IsPlaying() and glow.pulse.looping == "BOUNCE")
    assert(glow.pulse.animation.from == 0.35 and glow.pulse.animation.to == 1
        and glow.pulse.animation.duration == 0.6, "Dispellable debuffs have a repeating soft pulse")
    for channel = 1, 3 do assert(glow.color[channel] == expected[index][channel]) end
end
local pulse = native[1].vvDebuffGlow.pulse
local plays = pulse.plays
Mock.Event("UNIT_AURA", "party1")
assert(pulse.plays == plays, "Aura refreshes must not restart the pulse")
Mock.dispellable.party1[2] = nil
Mock.Event("UNIT_AURA", "party1")
assert(native[2].width == 14 and native[1].width == 28, "Only currently dispellable auras are enlarged")
local ordinaryGlow = native[2].vvDebuffGlow
assert(ordinaryGlow:IsShown() and ordinaryGlow.pulse:IsPlaying() and ordinaryGlow.color[1] > ordinaryGlow.color[2],
    "An ordinary debuff keeps a warm pulse after losing its dispel treatment")
Mock.dispellable.party1 = {}
Mock.Event("UNIT_AURA", "party1")
assert(native[1].point[3] == "TOPRIGHT" and native[1].point[5] == -24.5,
    "Ordinary debuffs also stay clear of the buff rows")
Mock.dispellable.party1 = {{auraInstanceID=101, dispelName="Curse"}}
Mock.Event("UNIT_AURA", "party1")
native[1]:Hide()
assert(native[1].width == 14 and not pulse:IsPlaying() and not native[1].vvDebuffGlow:IsShown(),
    "Pool release removes the glow and enlarged sizing immediately")
native[1]:Show()
Mock.Event("UNIT_AURA", "party1")
-- Native Setup passes the RAID capability filter and type color to the icon.
-- This display state stays usable without addon aura queries during combat.
native[1].filter = "RAID"
local auraReader = C_UnitAuras.GetUnitAuras
local combatReads = 0
C_UnitAuras.GetUnitAuras = function(unit, filter, ...)
    if filter == "HARMFUL|RAID" then
        combatReads = combatReads + 1
        error("Combat addon debuff reads are forbidden")
    end
    return auraReader(unit, filter, ...)
end
Mock.combat = true
-- The client restricts this native flag during combat, and its aura refresh
-- can restore the icon's default size. The readable RAID filter still marks
-- the debuff for the same dispel styling.
native[1].isBuff = {secret=true}
native[1]:SetSize(14, 14)
member.AuraFrameContainer:Layout()
Mock.Event("UNIT_AURA", "target") -- Flush only the native layout post-hook.
assert(native[1].point[3] == "TOPRIGHT" and native[1].width == 28 and pulse:IsPlaying(),
    "Combat retains the dispel size and glow when the native buff flag is restricted")
native[1]:Hide()
native[1].auraInstanceID = 500
native[1].DebuffBorder:SetVertexColor(0, 0.6, 0, 1)
native[1]:Show()
Mock.Event("UNIT_AURA", "party1")
assert(native[1].width == 28 and native[1].vvDebuffGlow.color[2] == 0.6 and pulse:IsPlaying(),
    "A newly pooled combat dispel uses the native capability filter and color")
native[1].filter = {secret=true}
native[1].isBuff = false
Mock.Event("UNIT_AURA", "party1")
assert(native[1].width == 14 and pulse:IsPlaying() and native[1].vvDebuffGlow.color[1] > native[1].vvDebuffGlow.color[2],
    "An unreadable dispel capability keeps the ordinary pulse and size")
native[1].filter = "RAID"
Mock.Event("UNIT_AURA", "party1")
vv.Party.SetOption("buffs", false)
assert(combatReads == 0, "Combat debuff decoration never calls the restricted debuff reader")
for index, icon in ipairs(native) do
    assert(icon.width == 14 and icon.point[2] == member and icon.point[4] == (index-1)*16,
        "Disabling restores native aura geometry")
    assert(not icon.vvDebuffGlow:IsShown() and not icon.vvDebuffGlow.pulse:IsPlaying(),
        "Disabling restores native debuffs without a lingering glow")
end
Mock.combat = false
C_UnitAuras.GetUnitAuras = auraReader
native[1].filter = nil
vv.Party.SetOption("buffs", true)

local compact = CreateFrame("Frame")
CompactPartyFrame = compact
local raidMember = Mock.Member("party2")
Mock.active[#Mock.active] = nil
raidMember.healthBar = raidMember.HealthBarContainer.HealthBar
raidMember.HealthBarContainer = nil
compact.memberUnitFrames = {raidMember}
EditModeManagerFrame = {UseRaidStylePartyFrames=function() return Mock.raidStyle end}
Mock.raidStyle = true
Mock.Event("EDIT_MODE_LAYOUTS_UPDATED")
assert(not row:IsShown() and member:GetHeight() == 53, "Raid-style selection hides the extra row and restores portrait spacing")
assert(Mock.Row(raidMember) == nil and raidMember:GetHeight() == 53, "Compact frames never get addon aura rows or extra height")
assert(raidMember.healthBar.color[1] == RAID_CLASS_COLORS.MAGE.r, "Raid-style party bars use class colors")
raidMember.healthBar:SetStatusBarColor(0, 1, 0)
assert(raidMember.healthBar.color[1] == RAID_CLASS_COLORS.MAGE.r,
    "Raid-style native health colors must be corrected before the setter returns")
Mock.combat = true
raidMember.healthBar:SetStatusBarColor(0, 1, 0)
assert(raidMember.healthBar.color[1] == RAID_CLASS_COLORS.MAGE.r,
    "Combat health updates cannot show an intermediate green frame")
raidMember.healthBar.barTexture:SetDesaturated(false)
assert(raidMember.healthBar.barTexture.desaturated,
    "Native texture changes must retain readable class colors immediately")
Mock.Tick(0.2)
assert(raidMember.healthBar.color[1] == RAID_CLASS_COLORS.MAGE.r, "Native compact resets are recolored during combat")
vv.Party.SetOption("classColors", false)
Mock.combat = false
Mock.Event("PLAYER_REGEN_ENABLED")
assert(raidMember.healthBar.color[1] == 0 and raidMember.healthBar.color[2] == 1, "Compact colors restore when disabled")
Mock.raidStyle = false
compact:Hide()
Mock.Event("EDIT_MODE_LAYOUTS_UPDATED")
assert(row:IsShown() and member:GetHeight() == 95, "Switching back restores portrait buffs")
-- Frame discovery in combat needs no aura widgets or secure unit mutations.
local newcomer = Mock.Member("party3")
Mock.active[#Mock.active] = nil
newcomer.healthBar = newcomer.HealthBarContainer.HealthBar
newcomer.HealthBarContainer = nil
compact.memberUnitFrames[2] = newcomer
Mock.raidStyle, Mock.combat = true, true
vv.Party.SetOption("classColors", true)
assert(newcomer.healthBar.color[1] == RAID_CLASS_COLORS.MAGE.r and Mock.Row(newcomer) == nil)
assert(not row:IsShown() and member:GetHeight() == 95, "Combat switch hides rows immediately while protected spacing waits")
Mock.combat = false
Mock.Event("PLAYER_REGEN_ENABLED")
assert(member:GetHeight() == 53)
