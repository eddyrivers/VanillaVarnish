local vv, ns = VV_TEST_NS, VV_TEST_NS.Nameplates
Mock.Event("ADDON_LOADED", "VanillaVarnish")
Mock.Event("PLAYER_LOGIN")
local failures, checks = {}, 0
local function check(value, message)
    checks = checks + 1
    if not value then failures[#failures + 1] = message end
end
local function marker(plate, kind)
    for _, frame in ipairs(Mock.frames) do
        if frame.parent == plate.UnitFrame and frame.kind == kind then return frame end
    end
end
local first = Mock.Plate("nameplate1")
Mock.units.nameplate1, Mock.rangeResult = true, false
ns.SetRangeSpell("damage", "Moonfire")
Mock.Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
Mock.Tick(0.2)
check(marker(first, "loot"):IsShown(), "Normal quest objectives still produce markers")
local function factionIcon(plate)
    for _, frame in ipairs(Mock.frames) do
        if frame.parent == plate.UnitFrame and frame.kind == "pvpFaction" then return frame end
    end
end
local icon = factionIcon(first)
check(icon and not icon:IsShown(), "Unflagged units do not show a faction icon")
Mock.pvp, Mock.factions = {nameplate1 = true}, {nameplate1 = "Alliance"}
Mock.Event("UNIT_FACTION", "nameplate1")
check(icon:IsShown() and icon.texture.texture == "Interface\\TargetingFrame\\UI-PVP-Alliance",
    "PvP-flagged Alliance players show the Alliance icon")
local healthBar = first.UnitFrame.HealthBarsContainer.healthBar
check(icon.height == healthBar.height * 1.5, "The faction icon is at least 50% taller than its health bar")
check(icon.texture.texCoord and icon.texture.texCoord[1] == 3 / 64
    and icon.texture.texCoord[2] == 35 / 64 and icon.texture.texCoord[3] == 5 / 64
    and icon.texture.texCoord[4] == 37 / 64, "The faction artwork is cropped to fill its 1.5x frame")
local iconPoint = icon.points[#icon.points]
check(iconPoint[1] == "RIGHT" and iconPoint[2] == healthBar and iconPoint[3] == "LEFT"
    and iconPoint[4] > 0 and iconPoint[4] < 2, "The icon covers only the health bar's left border by about one screen pixel")
healthBar:SetHeight(14)
Mock.Tick(0.2)
check(icon.height == 14 * 1.5, "The faction icon follows changes to health bar height")
Mock.factions.nameplate1 = "Horde"
Mock.Event("UNIT_FACTION", "nameplate1")
check(icon.texture.texture == "Interface\\TargetingFrame\\UI-PVP-Horde", "Faction changes update the icon")
ns.SetFeature("factionIcons", false)
check(not icon:IsShown(), "The PvP faction icon setting disables icons immediately")
ns.SetFeature("factionIcons", true)
check(icon:IsShown(), "Re-enabling PvP faction icons refreshes active plates")

-- A pooled frame can be reassigned before an old removal notification arrives.
Mock.plates.nameplate2, Mock.units.nameplate2 = first, true
Mock.Event("NAME_PLATE_UNIT_ADDED", "nameplate2")
Mock.Event("NAME_PLATE_UNIT_REMOVED", "nameplate1")
check(first.UnitFrame:GetAlpha() == 0.5, "An old removal must not restore a recycled plate's range alpha")
Mock.Tick(0.2)
check(marker(first, "loot"):IsShown(), "An old removal must not clear a recycled plate's markers")

local forbidden = Mock.Plate("nameplate3")
forbidden.UnitFrame.forbidden = true
Mock.units.nameplate3 = true
Mock.Event("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(marker(forbidden, "loot") == nil, "Forbidden unit frames must not receive addon children or hooks")

local nativeTooltip = C_TooltipInfo.GetUnit
local refused = setmetatable({secret=false}, {__index=function() error("restricted tooltip record") end})
C_TooltipInfo.GetUnit = function() return refused end
check(pcall(Mock.Tick, 1), "Restricted nested tooltip data must not break nameplate updates")
C_TooltipInfo.GetUnit = nativeTooltip

local nativeInfo = C_QuestLog.GetInfo
C_QuestLog.GetInfo = function() return refused end
Mock.Event("QUEST_LOG_UPDATE")
check(pcall(Mock.Tick, 0.2), "Restricted quest records must not break nameplate updates")
C_QuestLog.GetInfo = nativeInfo
Mock.Event("PLAYER_REGEN_ENABLED")
Mock.Tick(0.2)
check(marker(first, "loot"):IsShown(), "Quest markers recover after combat without another quest-log event")
local nativeObjectives = C_QuestLog.GetQuestObjectives
C_QuestLog.GetQuestObjectives = function()
    return {{text="Wolf Pelt: 0/5", type="item", finished={secret=true}}}
end
Mock.Event("QUEST_LOG_UPDATE")
Mock.Tick(0.2)
check(not marker(first, "loot"):IsShown(), "Restricted completion flags cannot imply an unfinished objective")
C_QuestLog.GetQuestObjectives = nativeObjectives
Mock.Event("QUEST_LOG_UPDATE")
Mock.Tick(0.2)

ns.SetFeature("markers", false)
local scans = 0
local nativeEntries = C_QuestLog.GetNumQuestLogEntries
C_QuestLog.GetNumQuestLogEntries = function() scans=scans+1; return nativeEntries() end
Mock.Event("QUEST_LOG_UPDATE")
Mock.Tick(2)
check(scans == 0, "Disabled quest markers must not scan the quest log")
ns.SetFeature("markers", true)
Mock.Tick(0.2)
check(scans > 0 and marker(first, "loot"):IsShown(), "Re-enabling markers refreshes quest data")

-- Always-visible idle timers should not rebuild unchanged gradients every frame.
Mock.plates.target, Mock.units.target = first, true
ns.SetValue("visibility", "always")
Mock.Event("PLAYER_TARGET_CHANGED")
Mock.Tick(1)
local colors = 0
for _, row in ipairs(Mock.Stack(first).bars.main.fillRows) do
    hooksecurefunc(row[1], "SetGradient", function() colors=colors+1 end)
end
for _=1, 20 do Mock.Tick(0.01) end
check(colors == 0, "Idle timers must reuse their unchanged artwork")
local stack = Mock.Stack(first)
stack:Hide()
ns.Refresh()
check(colors > 0 and stack:IsShown(), "Showing a hidden timer stack invalidates cached rendering")
colors = 0
ns.SetBarValue("main", "color", "coral", 1)
check(colors > 0, "Appearance edits redraw idle timers")
colors = 0
Mock.Event("PLAYER_SWING", 2, Enum.PlayerSwingType.MainHand)
Mock.Tick(0.2)
check(colors > 0 and Mock.Stack(first).bars.main.sparkAnim:IsPlaying(), "Active swings still redraw and animate")

assert(#failures == 0, table.concat(failures, "\n"))
VV_REVIEW_NAMEPLATE_CHECKS = checks
