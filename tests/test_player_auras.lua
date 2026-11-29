local VV = VV_TEST_NS
local secret = {}
local locked = false
local eventHandler
local lookups = 0
local spells = {[11] = 101, [12] = 1229451, [13] = 102, [21] = 1126, [22] = 103, [23] = secret}

PlayerFrame = {unit = "player"}
function issecretvalue(value) return value == secret end
function InCombatLockdown() return locked end
function CreateFrame()
    return {RegisterEvent = function() end, SetScript = function(_, _, fn) eventHandler = fn end}
end
function hooksecurefunc(frame, method, callback)
    local original = frame[method]
    frame[method] = function(self, ...)
        original(self, ...)
        callback(self, ...)
    end
end
C_UnitAuras = {
    GetAuraDataByAuraInstanceID = function(unit, id)
        assert(unit == "player")
        lookups = lookups + 1
        if id == 13 and locked then error("Aura lookup refused") end
        return {spellId = spells[id]}
    end,
}

local function populate(frame, ids, collapsed)
    frame.auraInfo = {}
    frame.numHideableBuffs = 0
    for index, id in ipairs(ids) do
        local hideUnlessExpanded = id == collapsed
        frame.auraInfo[index] = {auraInstanceID = id, index = index, hideUnlessExpanded = hideUnlessExpanded}
        if hideUnlessExpanded then frame.numHideableBuffs = frame.numHideableBuffs + 1 end
    end
end

-- Model Forever's update order. Each native button consumes the next entry
-- from auraInfo, and unused buttons are hidden.
local function draw(frame)
    for slot = 1, 3 do frame.buttons[slot] = frame.auraInfo[slot] end
end
BuffFrame = {
    buttons = {},
    UpdatePlayerBuffs = function(self) populate(self, {21, 22, 23}, 21) end,
    Update = function(self)
        self:UpdatePlayerBuffs()
        self.consolidatedCount = self.numHideableBuffs
        draw(self)
    end,
}
DebuffFrame = {
    buttons = {},
    UpdateAuras = function(self) populate(self, {11, 12, 13}) end,
    Update = function(self)
        self:UpdateAuras()
        draw(self)
    end,
}

function VV.CheckPlayerAuras()
    VV.db = {hiddenAuraSpellIDs = "1229451"}
    eventHandler(nil, "PLAYER_LOGIN")
    assert(DebuffFrame.buttons[1].auraInstanceID == 11)
    assert(DebuffFrame.buttons[2].auraInstanceID == 13, "Debuff after Boosted Rest should move into its slot")
    assert(DebuffFrame.buttons[2].index == 3, "Native aura index should survive compaction")
    assert(DebuffFrame.buttons[3] == nil)
    assert(BuffFrame.buttons[1].auraInstanceID == 21)

    assert(VV.PlayerAuras.SetHiddenIDs(" 1229451, 01126, 1229451 ") == "1229451, 1126")
    assert(BuffFrame.buttons[1].auraInstanceID == 22 and BuffFrame.buttons[2].auraInstanceID == 23)
    assert(BuffFrame.buttons[3] == nil and BuffFrame.consolidatedCount == 0)
    assert(not VV.PlayerAuras.SetHiddenIDs("1126,"))
    assert(not VV.PlayerAuras.SetHiddenIDs("1126,,1229451"))
    assert(not VV.PlayerAuras.SetHiddenIDs("1126, bad"))
    assert(VV.db.hiddenAuraSpellIDs == "1229451, 1126")

    locked = true
    DebuffFrame:Update()
    assert(DebuffFrame.buttons[2].auraInstanceID == 13, "Unavailable lookup should leave the aura visible")
    assert(VV.PlayerAuras.SetHiddenIDs("") == "")
    assert(DebuffFrame.buttons[2].auraInstanceID == 13, "Settings refresh should wait out combat")
    locked = false
    local before = lookups
    eventHandler(nil, "PLAYER_REGEN_ENABLED")
    assert(DebuffFrame.buttons[2].auraInstanceID == 12 and BuffFrame.buttons[1].auraInstanceID == 21)
    assert(lookups == before, "Empty filters should do no aura lookups")

    assert(VV.PlayerAuras.SetHiddenIDs("1229451"))
    PlayerFrame.unit = "vehicle"
    DebuffFrame:Update()
    assert(DebuffFrame.buttons[2].auraInstanceID == 12)

    local helpful = {{spellId = 5234, name = "Mark of the Wild"}, secret}
    local harmful = {{spellId = 1229451, name = "Boosted Rest"}, {spellId = secret, name = "Restricted"}}
    C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
        assert(unit == "player")
        return (filter == "HELPFUL" and helpful or harmful)[index]
    end
    C_Spell = {GetSpellInfo = function(query)
        if query == "Rejuvenation" then return {spellID = 774, name = "Rejuvenation"} end
    end}
    local results = VV.PlayerAuras.FindSpells("")
    assert(#results == 2 and results[1].kind == "Debuff" and results[2].kind == "Buff")
    results = VV.PlayerAuras.FindSpells("  WILD ")
    assert(#results == 1 and results[1].id == 5234)
    results = VV.PlayerAuras.FindSpells("1229451")
    assert(#results == 1 and results[1].id == 1229451)
    results = VV.PlayerAuras.FindSpells("Rejuvenation")
    assert(#results == 1 and results[1].id == 774 and results[1].kind == nil)
    assert(#VV.PlayerAuras.FindSpells("missing") == 0)
    assert(VV.PlayerAuras.AddSpellID("1229451", 5234) == "1229451, 5234")
    assert(VV.PlayerAuras.AddSpellID("1229451, 5234", 5234) == "1229451, 5234")
    assert(not VV.PlayerAuras.AddSpellID("invalid", 5234))
end
