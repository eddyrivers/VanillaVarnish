local vv = VV_TEST_NS
local levels = {party1=47, party2=42}
function UnitLevel(unit) return levels[unit] end

local atlasReads = 0
local playerContent = {LevelBackgroundCircle = {GetAtlas = function()
    atlasReads = atlasReads + 1
    return "native-player-level-circle"
end}}
PlayerLevelText = {GetParent = function() return playerContent end}
local member = Mock.Member("party1")
local function findBadge(frame)
    for _, child in ipairs(Mock.frames) do
        if child.parent == frame and child.text and child.width == 21 then return child end
    end
end

Mock.Event("PLAYER_LOGIN")
assert(vv.db.party.showLevels == false and not findBadge(member), "Level badges are off by default")
Mock.combat = true
assert(vv.Party.SetOption("showLevels", true))
assert(not findBadge(member), "Enabling in combat defers badge creation")
Mock.combat = false
Mock.Event("PLAYER_REGEN_ENABLED")
local badge = assert(findBadge(member))
assert(badge.point[2] == member.Portrait and badge.point[3] == "BOTTOMLEFT")
assert(badge:IsShown() and badge.text.text == 47)
assert(atlasReads == 1, "The badge uses the player frame artwork")

Mock.combat = true
levels.party1 = 48
Mock.Event("UNIT_LEVEL", "party1")
assert(badge.text.text == 48, "A level-up updates the existing badge during combat")
levels.party1 = {secret=true}
Mock.Event("UNIT_LEVEL", "party1")
assert(not badge:IsShown(), "Restricted data hides the badge")
Mock.combat = false

Mock.active = {}
Mock.Event("GROUP_ROSTER_UPDATE")
assert(not badge:IsShown(), "Released frames hide the badge")
Mock.active = {member}
member.unit = "party2"
Mock.Event("GROUP_ROSTER_UPDATE")
assert(badge:IsShown() and badge.text.text == 42, "Reused frames read the new unit's level")

local compact = Mock.Member("party3")
Mock.active[2] = nil
levels.party3 = 30
CompactPartyFrame = {memberUnitFrames={compact}, IsVisible=function() return true end}
Mock.Event("EDIT_MODE_LAYOUTS_UPDATED")
assert(not badge:IsShown() and not findBadge(compact), "Raid style has no level badges")
CompactPartyFrame = nil
Mock.Event("EDIT_MODE_LAYOUTS_UPDATED")
assert(badge:IsShown())
vv.Party.SetOption("showLevels", false)
assert(not badge:IsShown(), "Turning off the setting hides the badge immediately")
