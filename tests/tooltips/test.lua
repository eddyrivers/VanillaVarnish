local vv, tip = VV_TEST_NS, GameTooltip
Mock.Event("ADDON_LOADED", "VanillaVarnish")
Mock.Event("PLAYER_LOGIN")
local addon = vv.Tooltips
local owner = Mock.New(UIParent)
assert(addon.db.followMouse and addon.db.unitColors and not addon.db.pauseInCombat and addon.db.instantHide == nil)

-- Explicit anchors for bag items, spells, auras, controls and world units all
-- yield to the cursor. Never pass their owner back through addon SetOwner.
owner.forbidden = true
for _, tooltip in ipairs({tip, BuffFrameTooltip, GameSmallHeaderTooltip, GameNoHeaderTooltip}) do
    for _, kind in ipairs({"Bag item", "Spell", "Player", "Mob", "Aura", "Control"}) do
        local before = tooltip.ownerCalls or 0
        Mock.Hover(tooltip, owner, "ANCHOR_RIGHT", kind)
        assert(tooltip.anchor == "ANCHOR_CURSOR_RIGHT" and tooltip.ownerCalls == before + 1)
        assert(tooltip.offsetX == 34 and tooltip.offsetY == -6 and tooltip:GetOwner() == owner)
    end
end
GameTooltip_SetDefaultAnchor(tip, owner)
Mock.Flush()
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT")
addon.SetOption("offsetX", -25); addon.SetOption("offsetY", 40)
assert(tip.offsetX == -25 and tip.offsetY == 40)
local calls = tip.anchorCalls
-- Auctionator's SetText can invoke OnShow before it assigns explicit points.
tip:Hide()
tip:SetOwner(owner, "ANCHOR_NONE")
tip:SetText("Shopping search")
tip.shown = true
tip.scripts.OnShow(tip)
assert(tip.anchor == "ANCHOR_NONE", "implicit text show must preserve the owner's anchor family")
tip:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT")
tip:Show()
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT", "explicit Show finishes Auctionator placement")
calls = tip.anchorCalls
Mock.Tick(1); Mock.Tick(1)
assert(tip.anchorCalls == calls, "Do not interfere with native fades by moving the tooltip every frame")
tip:SetAnchorType("ANCHOR_LEFT")
Mock.Tick(0)
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT")
Mock.Hover(ShoppingTooltip1, owner, "ANCHOR_LEFT")
Mock.Hover(ItemRefTooltip, owner, "ANCHOR_LEFT")
assert(ShoppingTooltip1.anchor == "ANCHOR_LEFT" and ItemRefTooltip.anchor == "ANCHOR_LEFT")

-- Pause takes effect on the current tooltip and all new hover targets, using
-- the native container corner even for center/edge Edit Mode placements.
Mock.lockdown = true
Mock.Event("PLAYER_REGEN_DISABLED")
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT", "Combat pause defaults off")
addon.SetOption("pauseInCombat", true)
assert(tip.anchor == "ANCHOR_NONE" and tip:GetPoint(1) == "BOTTOMRIGHT")
assert(select(2, tip:GetPoint(1)) == GameTooltipDefaultContainer)
for _, spec in ipairs({{"CENTER", 20, 40, "TOPRIGHT"}, {"TOP", -20, 10, "TOPLEFT"},
    {"LEFT", 0, -20, "BOTTOMLEFT"}, {"BOTTOMLEFT", 0, 0, "BOTTOMLEFT"}}) do
    GameTooltipDefaultContainer:ClearAllPoints()
    GameTooltipDefaultContainer:SetPoint(spec[1], UIParent, spec[1], spec[2], spec[3])
    Mock.Hover(tip, owner, "ANCHOR_RIGHT")
    assert(tip.anchor == "ANCHOR_NONE" and tip:GetPoint(1) == spec[4])
end
Mock.lockdown = false
Mock.Event("PLAYER_REGEN_ENABLED")
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT" and tip.offsetX == -25)
addon.SetOption("pauseInCombat", false)

-- Always hide on native FadeOut; only disabling the module restores fading.
for _, tooltip in ipairs({tip, BuffFrameTooltip, GameSmallHeaderTooltip, GameNoHeaderTooltip}) do
    tooltip:FadeOut(); assert(not tooltip:IsShown())
end
tip:Show(); vv.SetModuleEnabled("tooltips", false)
Mock.Hover(tip, owner, "ANCHOR_TOP")
tip:FadeOut(); assert(tip:IsShown() and tip.anchor == "ANCHOR_TOP")
vv.SetModuleEnabled("tooltips", true)
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT")
addon.SetOption("followMouse", false)
assert(tip.anchor == "ANCHOR_NONE")
Mock.Hover(tip, owner, "ANCHOR_LEFT")
assert(tip.anchor == "ANCHOR_LEFT")
tip:FadeOut(); assert(not tip:IsShown(), "Immediate hiding also applies with mouse following off")
Mock.Hover(tip, owner, "ANCHOR_LEFT")
addon.SetOption("followMouse", true)

-- Native bag refresh must complete both anchor calls without VV switching
-- families between them, even while the previous tooltip is already shown.
local bag = Mock.New(UIParent)
local setPoint = tip.SetPoint
tip.SetPoint = function(self, ...)
    if Mock.bagSetup then
        assert(self.anchor == "ANCHOR_LEFT" or self.anchor == "ANCHOR_RIGHT",
            "VV must not switch to cursor/Edit Mode anchors inside native bag setup")
    end
    return setPoint(self, ...)
end
for _, pause in ipairs({false, true}) do
    Mock.lockdown = pause
    addon.SetOption("pauseInCombat", pause)
    for _, right in ipairs({200, 1820.778320}) do
        bag.right = right
        tip:SetOwner(bag, "ANCHOR_NONE")
        ContainerFrameItemButton_CalculateItemTooltipAnchors(bag, tip)
        assert(tip.anchor == (pause and "ANCHOR_NONE" or "ANCHOR_CURSOR_RIGHT"))
        if not pause then assert(#tip.points == 0, "Clear explicit bag anchors before native cursor tracking") end
    end
end
tip.SetPoint = setPoint
Mock.lockdown = false
addon.SetOption("pauseInCombat", false)

-- Refreshing an already shown tooltip must end in VV's position within the
-- same call/frame, even when timers have run before the native refresh.
for _, pause in ipairs({false, true}) do
    Mock.lockdown = pause
    addon.SetOption("pauseInCombat", pause)
    bag.UpdateTooltip = function(self)
        tip:SetOwner(self, "ANCHOR_NONE")
        ContainerFrameItemButton_CalculateItemTooltipAnchors(self, tip)
        tip:Show()
    end
    Mock.Hover(tip, bag, "ANCHOR_RIGHT")
    for frame = 1, 25 do
        Mock.Flush()
        tip.scripts.OnUpdate(tip, 0.1)
        assert(tip.anchor == (pause and "ANCHOR_NONE" or "ANCHOR_CURSOR_RIGHT"), "No rendered frame at the native bag position")
        GameTooltip_SetDefaultAnchor(tip, bag)
        assert(tip.anchor == (pause and "ANCHOR_NONE" or "ANCHOR_CURSOR_RIGHT"), "No timer delay after default anchoring")
        tip:SetOwner(bag, "ANCHOR_RIGHT")
        tip:SetPoint("LEFT", bag, "RIGHT")
        tip:Show()
        assert(tip.anchor == (pause and "ANCHOR_NONE" or "ANCHOR_CURSOR_RIGHT"), "Repeated Show must finalize explicit spell/item placement")
    end
    -- Other owners can update multiple explicit points without Show/helper
    -- calls. Finish after native OnUpdate, not between individual SetPoints.
    bag.UpdateTooltip = function(self)
        tip:SetOwner(self, "ANCHOR_NONE")
        tip:SetAnchorType("ANCHOR_LEFT")
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", self, "TOPRIGHT")
        assert(tip.anchor == "ANCHOR_LEFT")
        tip:SetPoint("BOTTOMLEFT", self, "BOTTOMRIGHT")
        assert(tip.anchor == "ANCHOR_LEFT")
    end
    tip.scripts.OnUpdate(tip, 0.21)
    assert(tip.anchor == (pause and "ANCHOR_NONE" or "ANCHOR_CURSOR_RIGHT"), "Finish custom owner updates before rendering")
end
bag.UpdateTooltip = nil
Mock.lockdown = false
addon.SetOption("pauseInCombat", false)
if GameTooltipDataMixin then
    Mock.worldCursorData = {}
    for refresh = 1, 25 do
        Mock.Flush()
        tip:SetWorldCursor(Enum.WorldCursorAnchorType.Default)
        assert(tip.anchor == "ANCHOR_CURSOR_RIGHT", "World refresh must stay beside the mouse within the same call")
    end
end

-- World departure and UI owner departure need no Lua FadeOut call at all.
Mock.WorldHover(tip, "mouseover")
Mock.units.mouseover = true
Mock.Tick(0); assert(tip:IsShown())
Mock.worldCursorData = nil
Mock.Tick(0); assert(not tip:IsShown() and not tip.fading)
Mock.WorldHover(tip, "mouseover")
Mock.units.mouseover = false
Mock.Event("UPDATE_MOUSEOVER_UNIT")
assert(not tip:IsShown())
for _, tooltip in ipairs({tip, BuffFrameTooltip, GameSmallHeaderTooltip, GameNoHeaderTooltip}) do
    bag.hovered = true
    Mock.Hover(tooltip, bag, "ANCHOR_RIGHT")
    Mock.Tick(0); assert(tooltip:IsShown())
    bag.hovered = false
    Mock.Tick(0); assert(not tooltip:IsShown() and not tooltip.fading)
end
bag.hovered = true
Mock.Hover(tip, bag, "ANCHOR_RIGHT")
Mock.editing, bag.hovered = true, false
Mock.Tick(0); assert(tip:IsShown(), "Preserve Blizzard's Edit Mode tooltip preview")
Mock.editing = false
Mock.Tick(0); assert(not tip:IsShown())
bag.hovered = true
-- An engine-only alpha fade is stopped, while stable custom opacity is kept.
Mock.Hover(tip, bag, "ANCHOR_RIGHT")
tip:Hide(); tip:SetAlpha(0.6); tip:Show(); Mock.Flush()
Mock.Tick(0); assert(tip:IsShown())
tip:SetAlpha(0.5); Mock.Tick(0); assert(not tip:IsShown())
Mock.Hover(tip, owner, "ANCHOR_RIGHT")

-- Names cover Forever surnames while guild/quest text remains intact. Colors
-- apply only to completed unit text, so item/spell contents stay untouched.
tip.unit = "mouseover"
Mock.Lines(tip, {"Ada Lovelace", "<Mage Society>", "Level 33 Human Mage", "Help the Mage: 0/1"})
Mock.colorCallback(tip)
local class = "|cff40c7eb"
assert(Mock.Text(1) == class .. "Ada Lovelace|r")
assert(Mock.Text(2) == "<Mage Society>" and Mock.Text(4) == "Help the Mage: 0/1")
assert(Mock.Text(3) == "|cffff8040Level 33|r Human " .. class .. "Mage|r")
local colored = Mock.Text(3)
Mock.colorCallback(tip); assert(Mock.Text(3) == colored, "Repeated refresh must not nest color codes")
addon.SetOption("unitColors", false)
assert(Mock.Text(1) == "Ada Lovelace" and Mock.Text(3) == "Level 33 Human Mage")
addon.SetOption("unitColors", true)
assert(Mock.Text(1) == class .. "Ada Lovelace|r")
Mock.unitInfo.mouseover.name = "Ada Lovelace"
Mock.Lines(tip, {"Ada Lovelace", "Level 33 Mage"})
Mock.colorCallback(tip); assert(Mock.Text(1) == class .. "Ada Lovelace|r")

local data = Mock.unitInfo.mouseover
data.player, data.hostile = false, true
for _, spec in ipairs({{35, "ff1a1a"}, {33, "ff8040"}, {32, "ffff00"}, {28, "ffff00"}, {27, "40bf40"}, {22, "808080"}}) do
    data.level = spec[1]
    Mock.Lines(tip, {"Wolf", "Level " .. spec[1] .. " Beast"})
    Mock.colorCallback(tip)
    assert(Mock.Text(1) == "Wolf")
    assert(Mock.Text(2) == "|cff" .. spec[2] .. "Level " .. spec[1] .. "|r Beast")
end
data.hostile = false
Mock.Lines(tip, {"Friendly", "Level 22 Beast"})
Mock.colorCallback(tip); assert(Mock.Text(2) == "Level 22 Beast")

-- Dungeon level lines need native formatting and target-frame difficulty.
Mock.unitInfo.player.level, data.level, data.hostile = 19, 19, true
local nativeDifficultyCalls = 0
C_PlayerInfo = {GetContentDifficultyCreatureForPlayer=function(unit)
    assert(unit == "mouseover")
    nativeDifficultyCalls = nativeDifficultyCalls + 1
    return 7
end}
GetDifficultyColor = function(difficulty)
    assert(difficulty == 7)
    return {r=1,g=0.82,b=0}
end
local levelData = {lines={{type=Enum.TooltipDataLineType.UnitLevel, lineIndex=2}}}
for _, spec in ipairs({
    {"Level 19 (Elite) Humanoid", "|cffffd100Level 19|r (Elite) Humanoid"},
    {"19 (Elite) Humanoid", "|cffffd10019|r (Elite) Humanoid"},
    {"Level |cffffffff19|r (Elite) Humanoid", "Level |cffffffff|cffffd10019|r|r (Elite) Humanoid"},
    {"|cffff19ff19|r (Elite) Humanoid", "|cffff19ff|cffffd10019|r|r (Elite) Humanoid"},
}) do
    Mock.Lines(tip, {"Dungeon enemy", spec[1], "Defeat 19 enemies: 0/19"})
    Mock.colorCallback(tip, levelData)
    assert(Mock.Text(2) == spec[2], "Same-level dungeon enemies must use the target frame's yellow and preserve other text")
    assert(Mock.Text(3) == "Defeat 19 enemies: 0/19", "Only the native level line gets numeric matching")
    local result = Mock.Text(2)
    Mock.colorCallback(tip, levelData)
    assert(Mock.Text(2) == result, "Native level-line coloring must not nest on refresh")
end
assert(nativeDifficultyCalls > 0)
Mock.unitInfo.player.level = nil
Mock.Lines(tip, {"Dungeon enemy", "Level 19 (Elite) Humanoid"})
Mock.colorCallback(tip, levelData)
assert(Mock.Text(2):find("|cffffd100", 1, true), "Native difficulty does not require a separate player-level query")
Mock.Lines(tip, {"Dungeon enemy", "19 (Elite) Humanoid"})
tip.primaryData = levelData
Mock.colorCallback(tip)
assert(Mock.Text(2) == "|cffffd10019|r (Elite) Humanoid", "Refreshes can read primary level-line metadata")
addon.SetOption("unitColors", false)
assert(Mock.Text(2) == "19 (Elite) Humanoid")
addon.SetOption("unitColors", true)
assert(Mock.Text(2) == "|cffffd10019|r (Elite) Humanoid", "Re-enabling colors reapplies native level formatting")
tip.primaryData = nil
C_PlayerInfo, GetDifficultyColor = nil, nil
Mock.unitInfo.player.level = 19
Mock.Lines(tip, {"Dungeon enemy", "19 (Elite) Humanoid"})
Mock.colorCallback(tip, levelData)
assert(Mock.Text(2) == "|cffffff0019|r (Elite) Humanoid", "Keep Classic fallback colors without native helpers")
Mock.Lines(tip, {"Dungeon enemy", "190 (Elite) Humanoid"})
Mock.colorCallback(tip, levelData)
assert(Mock.Text(2) == "190 (Elite) Humanoid", "Do not match a level inside a different number")
local restrictedDifficulty = {secret=true}
local restrictedDifficultyCalls = 0
C_PlayerInfo = {GetContentDifficultyCreatureForPlayer=function() return restrictedDifficulty end}
GetDifficultyColor = function() restrictedDifficultyCalls = restrictedDifficultyCalls + 1 end
Mock.Lines(tip, {"Dungeon enemy", "19 (Elite) Humanoid"})
Mock.colorCallback(tip, levelData)
assert(Mock.Text(2) == "|cffffff0019|r (Elite) Humanoid", "Restricted native difficulty can use readable fallback levels")
assert(restrictedDifficultyCalls == 0, "Do not pass restricted difficulty to native helpers")
C_PlayerInfo.GetContentDifficultyCreatureForPlayer = function() error("restricted difficulty getter") end
Mock.Lines(tip, {"Dungeon enemy", "19 (Elite) Humanoid"})
Mock.colorCallback(tip, {lines=restrictedDifficulty})
assert(Mock.Text(2) == "19 (Elite) Humanoid", "Restricted metadata must not enable numeric text matching")
C_PlayerInfo, GetDifficultyColor = nil, nil
Mock.unitInfo.player.level = 30

data.player, data.hostile, data.name, data.level = true, true, "Ada", 33
UNIT_LEVEL_TEMPLATE = "Niveau %d"
Mock.Lines(tip, {"Ada", "Niveau 33 Mage"})
Mock.colorCallback(tip); assert(Mock.Text(2):find("|cffff8040Niveau 33|r", 1, true))
UNIT_LEVEL_TEMPLATE = "Level %d"
Mock.Lines(tip, {"Ada", "Human Mage"})
Mock.colorCallback(tip); assert(Mock.Text(2) == "Human " .. class .. "Mage|r")
tip.unit = nil
Mock.Lines(tip, {"Ada", "Level 33 Mage"})
Mock.colorCallback(tip, {guid=UnitGUID("mouseover")})
assert(Mock.Text(1) == class .. "Ada|r", "Matching GUID permits transient world mouseover coloring")
Mock.Lines(tip, {"Ada", "Level 33 Mage"})
Mock.colorCallback(tip, {guid="different-unit"})
assert(Mock.Text(1) == "Ada", "Do not color a different tooltip from the current mouseover")
tip.unit = "mouseover"

-- Hostile PvP tooltips may expose a readable class row but no unit token
-- (or class API result). The native player-level row identifies the class.
LOCALIZED_CLASS_NAMES_MALE = {ROGUE="Rogue", MAGE="Mage"}
LOCALIZED_CLASS_NAMES_FEMALE = {ROGUE="Rogue", MAGE="Mage"}
RAID_CLASS_COLORS.ROGUE = {r=1,g=0.96,b=0.41}
local pvpLines = {"Grunt Test Player", "Guild", "Level 54 Orc (Player)", "Rogue", "Horde", "PvP"}
local pvpData = {lines={{type=Enum.TooltipDataLineType.UnitLevel, lineIndex=3}}}
local rogue = "|cfffff569"
tip.unit = nil
tip.primaryData = pvpData
Mock.Lines(tip, pvpLines)
Mock.colorCallback(tip, pvpData)
assert(Mock.Text(1) == rogue .. pvpLines[1] .. "|r" and Mock.Text(4) == rogue .. "Rogue|r",
    "Color visible PvP name/class rows even when the unit token is unavailable")
assert(Mock.Text(2) == "Guild" and Mock.Text(5) == "Horde" and Mock.Text(6) == "PvP")
Mock.colorCallback(tip, pvpData)
assert(Mock.Text(4) == rogue .. "Rogue|r", "PvP color is not nested on refresh")
addon.SetOption("unitColors", false)
assert(Mock.Text(1) == pvpLines[1] and Mock.Text(4) == "Rogue")
addon.SetOption("unitColors", true)
assert(Mock.Text(4) == rogue .. "Rogue|r", "Re-enabling colors handles tokenless player tooltips")
Mock.Lines(tip, {"Enemy NPC", "Guild", "Level 54 Orc", "Rogue"})
Mock.colorCallback(tip, pvpData)
assert(Mock.Text(1) == "Enemy NPC" and Mock.Text(4) == "Rogue", "No inference from NPC or arbitrary text")
Mock.Lines(tip, pvpLines)
GameTooltipTextLeft4.GetText = function() return {secret=true} end
Mock.colorCallback(tip, pvpData)
assert(Mock.Text(1) == pvpLines[1], "Never infer class from restricted tooltip text")
-- Player details may contain no typed level/class metadata at all. Use the
-- same class palette as the ordinary friendly-unit path, including when
-- Blizzard wraps the class word in white markup.
local untyped = {type=Enum.TooltipDataType.Unit, lines={}}
tip.primaryData = untyped
Mock.Lines(tip, pvpLines)
Mock.colorCallback(tip, untyped)
assert(Mock.Text(4) == rogue .. "Rogue|r", "Untyped hostile class row uses the ordinary class palette")
addon.SetOption("unitColors", false)
assert(Mock.Text(4) == "Rogue")
addon.SetOption("unitColors", true)
assert(Mock.Text(4) == rogue .. "Rogue|r")
Mock.Lines(tip, {"Grunt Test Player", "Guild", "Level 54 Orc (Player)", "|cffffffffRogue|r", "Horde", "PvP"})
Mock.colorCallback(tip, untyped)
assert(Mock.Text(4):find(rogue .. "Rogue|r", 1, true), "White native class markup is recolored")
Mock.Lines(tip, {"Enemy NPC", "Level 54 Orc", "Rogue"})
Mock.colorCallback(tip, untyped)
assert(Mock.Text(3) == "Rogue", "Unlabelled NPC rows are not guessed")
Mock.Lines(tip, pvpLines)
tip.primaryData = {type=999, lines={}}
addon.RefreshModule()
assert(Mock.Text(4) == "Rogue", "Refreshing a non-unit tooltip does not style arbitrary text")
-- Use the same class lookup for enemy and friendly players even if the
-- localized class is public but the class token is unavailable.
tip.unit = "mouseover"
data.localizedClass, data.class = "Rogue", {secret=true}
Mock.Lines(tip, pvpLines)
Mock.colorCallback(tip, untyped)
assert(Mock.Text(4) == rogue .. "Rogue|r", "Readable class name can select the standard class color")
data.localizedClass, data.class = nil, "MAGE"
tip.primaryData = nil
tip.unit = "mouseover"

-- Secret and unavailable API values are cosmetic no-ops; one refused getter
-- must not prevent subsequent hover tooltips from working.
local secret = {secret=true}
data.level, data.class, data.name = secret, secret, secret
Mock.Lines(tip, {"Restricted", "Level 33 Mage"})
Mock.colorCallback(tip)
assert(Mock.Text(1) == "Restricted" and Mock.Text(2) == "Level 33 Mage")
Mock.displayedUnit, tip.unit = secret, secret
Mock.colorCallback(tip)
Mock.displayedUnit, tip.unit = nil, "mouseover"
data.level, data.class, data.name = 33, "MAGE", "Ada"
local savedGetText = GameTooltipTextLeft1.GetText
GameTooltipTextLeft1.GetText = function() error("restricted text") end
Mock.colorCallback(tip)
GameTooltipTextLeft1.GetText = savedGetText
GameTooltipTextLeft1.GetText = function() return secret end
Mock.colorCallback(tip)
GameTooltipTextLeft1.GetText = savedGetText
local savedNumLines = tip.NumLines
tip.NumLines = function() return secret end
Mock.colorCallback(tip)
tip.NumLines = savedNumLines
tip.forbidden = true
tip:SetAnchorType("ANCHOR_LEFT"); tip:FadeOut()
assert(tip.anchor == "ANCHOR_LEFT" and tip:IsShown())
Mock.colorCallback(tip)
tip.forbidden = false
Mock.Hover(tip, owner, "ANCHOR_RIGHT")
assert(tip.anchor == "ANCHOR_CURSOR_RIGHT")
assert(not addon.SetOption("offsetX", 501) and not addon.SetOption("offsetY", 0/0))
assert(not addon.SetOption("instantHide", true) and not addon.SetOption("unknown", true))
vv.InitDB(); addon.InitDB()
assert(addon.db.offsetX == -25 and addon.db.offsetY == 40 and addon.db.instantHide == nil)
for _, value in ipairs({false, true}) do
    addon.db.instantHide = value
    addon.InitDB()
    assert(addon.db.instantHide == nil)
    Mock.Hover(tip, owner, "ANCHOR_RIGHT")
    tip:FadeOut(); assert(not tip:IsShown())
end

-- Restricted live-world queries do not dismiss readable hover information.
Mock.WorldHover(tip)
local getWorldCursor = C_TooltipInfo.GetWorldCursor
C_TooltipInfo.GetWorldCursor = function() return secret end
Mock.Tick(0); assert(tip:IsShown())
C_TooltipInfo.GetWorldCursor = function() error("restricted hover") end
Mock.Tick(0); assert(tip:IsShown())
C_TooltipInfo.GetWorldCursor = getWorldCursor

-- Exercise the native Forever world-hover departure path when sources exist.
if GameTooltipDataMixin then
    local getPrimary = tip.GetPrimaryTooltipInfo
    tip.GetPrimaryTooltipInfo = function() return {getterName="GetWorldCursor", fadeOut=true} end
    tip.ClearHandlerInfo = function(self) self.cleared = true end
    C_TooltipInfo.GetWorldCursor = function() return nil end
    tip:SetWorldCursor(Enum.WorldCursorAnchorType.Default, owner)
    assert(tip.cleared and not tip:IsShown())
    vv.SetModuleEnabled("tooltips", false); tip:Show()
    tip:SetWorldCursor(Enum.WorldCursorAnchorType.Default, owner)
    assert(tip:IsShown() and tip.fading)
    tip.GetPrimaryTooltipInfo = getPrimary
    vv.SetModuleEnabled("tooltips", true)
end

-- Native quest title rows use the same level and dungeon label as the tracker.
Enum.TooltipDataLineType.QuestTitle = 17
Enum.TooltipDataLineType.QuestObjective = 18
DUNGEON = "Dungeon"
C_QuestLog = {GetQuestDifficultyLevel = function(id)
    if id == 1486 then return 17 end
    if id == 900 then return 21 end
end}
local questData = {lines = {
    {lineIndex=2, type=17, questID=1486},
    {lineIndex=3, type=18},
    {lineIndex=4, type=17, questID=900},
    {lineIndex=5, type=17},
}}
tip.primaryData = questData
Mock.Lines(tip, {"Verdan", "|cffaaaaaa[13D] Deviate Hides|r", "[13D] 7/20 Deviate Hide", "[19+] An Elite Quest", "[17D] Another Quest"})
addon.SetOption("unitColors", false)
Mock.colorCallback(tip, questData)
assert(Mock.Text(2) == "|cffaaaaaa[17] Deviate Hides (Dungeon)|r", "Quest difficulty and tag match the native tracker")
assert(Mock.Text(3) == "[13D] 7/20 Deviate Hide", "Only native quest titles are edited")
assert(Mock.Text(4) == "[21+] An Elite Quest", "Elite marker survives the level correction")
assert(Mock.Text(5) == "[17] Another Quest (Dungeon)", "Party-only quests retain their displayed numeric level")
Mock.colorCallback(tip, questData)
assert(Mock.Text(2) == "|cffaaaaaa[17] Deviate Hides (Dungeon)|r", "Tooltip refresh keeps exactly one dungeon label")
vv.SetModuleEnabled("tooltips", false)
assert(Mock.Text(2) == "|cffaaaaaa[13D] Deviate Hides|r", "Disabling tooltips restores the native quest title")
tip.primaryData = nil
vv.SetModuleEnabled("tooltips", true)
addon.SetOption("unitColors", true)

-- A loaded standalone addon blocks VV's tooltip effects without importing its
-- settings. Controls and VV preferences stay available for the next reload.
C_AddOns = {IsAddOnLoaded=function(name) return name == "ForeverMouseTooltip" end}
ForeverMouseTooltipDB = {offsetX=222, enabled=false}
vv.InitDB(); addon.InitDB()
assert(vv.conflicts.tooltips == "ForeverMouseTooltip" and not vv.IsModuleEnabled("tooltips"))
Mock.Hover(tip, owner, "ANCHOR_TOP")
Mock.colorCallback(tip)
assert(tip.anchor == "ANCHOR_TOP" and addon.db.offsetX == -25 and ForeverMouseTooltipDB.offsetX == 222)

local function ConflictNotices(first)
    local count = 0
    for index = first + 1, #Mock.messages do
        local text = Mock.messages[index]
        if text:find("ForeverMouseTooltip", 1, true) then
            assert(not text:lower():find("import", 1, true), "Tooltip conflict notice must not claim settings were imported")
            count = count + 1
        end
    end
    return count
end
local first = #Mock.messages
Mock.Event("PLAYER_LOGIN")
assert(ConflictNotices(first) == 1, "Warn when a loaded addon blocks the enabled Tooltips module")
vv.SetModuleEnabled("tooltips", false)
first = #Mock.messages
Mock.Event("PLAYER_LOGIN")
assert(ConflictNotices(first) == 0, "A disabled Tooltips module needs no reload conflict notice")
