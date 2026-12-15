local _, VV = ...
local controls = {}

function VV.AddGroupBrowserSortOptions(menu)
    for _, choice in ipairs({{"default", "Default order"}, {"level", "Level (highest first)"},
        {"class", "Class (A–Z)"}, {"role", "Role (tank, healer, DPS)"}}) do
        local value = choice[1]
        menu:CreateRadio(choice[2], function() return VV.db.groupBrowser.sort == value end,
            function() VV.GroupBrowser.SetOption("sort", value) end)
    end
end

function VV.RefreshProfileStatus()
    local profile = VV.profileControls
    if not profile or not VV.db then return end
    local name = VV.db.profileName
    local preset = VV.db.presetName
    profile.status:SetText(preset and ("Current preset: " .. preset .. (VV.PresetModified() and " (modified locally)" or ""))
        or name and ("Current profile: " .. name .. (VV.ProfileModified() and " (modified locally)" or ""))
        or "Current settings have not been saved as a profile.")
end

function VV.RefreshOptions()
    if not VV.db then return end
    VV.Nameplates.UI.RefreshControls(controls)
    local profile = VV.profileControls
    if profile then
        profile.dropdown:GenerateMenu()
        profile.load:SetEnabled(not InCombatLockdown() and VV.FindProfile(VV.selectedProfile) ~= nil)
        profile.save:SetEnabled(VV.ProfileName(profile.name:GetText()) ~= nil)
        profile.save:SetText(VV.FindProfile(profile.name:GetText()) and "Update profile" or "Save profile")
        VV.RefreshProfileStatus()
    end
    local preset = VV.presetControls
    if preset then
        preset.dropdown:GenerateMenu()
        preset.apply:SetEnabled(not InCombatLockdown() and VV.GetPreset(VV.selectedPreset) ~= nil)
    end
end

function VV.RegisterOptions()
    if VV.rootCategory then return end
    local UI = VV.Nameplates.UI
    local function Heading(panel, title, description)
        UI.Label(panel, title, 16, -16, "GameFontNormalLarge")
        local text = UI.Label(panel, description, 16, -44, "GameFontHighlightSmall")
        text:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -44)
        text:SetJustifyH("LEFT")
    end
    local function Check(panel, id, title, y, get, set, tip)
        local holder = CreateFrame("Frame", nil, panel)
        holder:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
        holder:SetSize(480, 28)
        controls[id] = UI.Check(holder, "vv." .. id, title, 0, get, set, tip)
    end
    local root = CreateFrame("Frame", nil, UIParent)
    root:Hide()
    Heading(root, "VanillaVarnish", "A few finishing touches for your UI. Choose what to enable, then explore each settings page.")
    VV.rootCategory = Settings.RegisterCanvasLayoutCategory(root, "VanillaVarnish")
    VV.rootCategory:SetShouldSortAlphabetically(true)
    Settings.RegisterAddOnCategory(VV.rootCategory)
    for index, moduleKey in ipairs(VV.moduleOrder) do
        local key = moduleKey
        Check(root, key, "Enable " .. VV.moduleLabels[key], -90 - (index - 1) * 44,
            function() return VV.db.modules[key] end,
            function(value) VV.SetModuleEnabled(key, value) end,
            "Turn this section on or off. Your settings are kept either way.")
    end
    local profilesLink = UI.Button(root, "Profiles & Presets", 180, function() VV.OpenOptions("profiles") end)
    profilesLink:SetPoint("TOPLEFT", root, "TOPLEFT", 16, -276)
    VV.profilesLink = profilesLink
    local profiles = CreateFrame("Frame", nil, UIParent)
    profiles:Hide()
    Heading(profiles, "Profiles & Presets", "Start with a built-in design or save your own settings to share across characters.")
    VV.profilesCategory = Settings.RegisterCanvasLayoutSubcategory(VV.rootCategory, profiles, "Profiles & Presets")
    Settings.RegisterAddOnCategory(VV.profilesCategory)
    VV.profilesPanel = profiles
    UI.Label(profiles, "Presets", 16, -86, "GameFontNormalLarge")
    UI.Label(profiles, "Choose preset", 16, -128)
    VV.selectedPreset = VV.db.presetName or "Default"
    local presets = CreateFrame("DropdownButton", nil, profiles, "WowStyle1DropdownTemplate")
    presets:SetSize(240, 24)
    presets:SetPoint("TOPLEFT", profiles, "TOPLEFT", 136, -122)
    presets:SetDefaultText("Select a preset")
    presets:SetupMenu(function(_, menu)
        for _, presetName in ipairs(VV.PresetNames()) do
            local name = presetName
            menu:CreateRadio(name, function() return VV.selectedPreset == name end, function()
                VV.selectedPreset = name
                VV.RefreshOptions()
            end)
        end
    end)
    local applyPreset = UI.Button(profiles, "Apply preset", 116, function()
        local ok, result = VV.LoadPreset(VV.selectedPreset)
        if not ok then VV.Print(result) end
    end)
    applyPreset:SetPoint("LEFT", presets, "RIGHT", 12, 0)
    VV.presetControls = {dropdown=presets, apply=applyPreset}
    local presetHint = UI.Label(profiles, "Applying replaces this character's settings. Save a profile first to keep your current design.\nBuilt-in presets stay available; your saved profiles are kept separately.", 16, -164, "GameFontHighlightSmall")
    presetHint:SetPoint("TOPRIGHT", profiles, "TOPRIGHT", -16, -164)
    presetHint:SetJustifyH("LEFT")
    UI.Label(profiles, "Profiles", 16, -226, "GameFontNormalLarge")
    VV.selectedProfile = VV.selectedProfile or VV.FindProfile(VV.db.profileName)
    UI.Label(profiles, "Load profile", 16, -268)
    local dropdown = CreateFrame("DropdownButton", nil, profiles, "WowStyle1DropdownTemplate")
    dropdown:SetSize(240, 24)
    dropdown:SetPoint("TOPLEFT", profiles, "TOPLEFT", 136, -262)
    dropdown:SetDefaultText("Select a profile")
    local nameBox = CreateFrame("EditBox", nil, profiles, "InputBoxTemplate")
    nameBox:SetSize(240, 28)
    nameBox:SetPoint("TOPLEFT", profiles, "TOPLEFT", 136, -304)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(48)
    nameBox:SetText(VV.selectedProfile or VV.db.profileName or "")
    dropdown:SetupMenu(function(_, menu)
        for _, savedName in ipairs(VV.ProfileNames()) do
            local name = savedName
            menu:CreateRadio(name, function() return VV.selectedProfile == name end, function()
                VV.selectedProfile = name
                nameBox:SetText(name)
                VV.RefreshOptions()
            end)
        end
    end)
    UI.Label(profiles, "Save as", 16, -312)
    local function save()
        local ok, result = VV.SaveProfile(nameBox:GetText())
        if ok then nameBox:SetText(result); nameBox:ClearFocus() else VV.Print(result) end
        VV.RefreshOptions()
    end
    local load = UI.Button(profiles, "Load", 116, function()
        local ok, result = VV.LoadProfile(VV.selectedProfile)
        if not ok then VV.Print(result) end
    end)
    load:SetPoint("LEFT", dropdown, "RIGHT", 12, 0)
    local saveButton = UI.Button(profiles, "Save profile", 116, save)
    saveButton:SetPoint("LEFT", nameBox, "RIGHT", 12, 0)
    nameBox:SetScript("OnTextChanged", VV.RefreshOptions)
    nameBox:SetScript("OnEnterPressed", save)
    nameBox:SetScript("OnEscapePressed", function() nameBox:ClearFocus() end)
    local status = UI.Label(profiles, "", 16, -352, "GameFontHighlightSmall")
    status:SetPoint("TOPRIGHT", profiles, "TOPRIGHT", -16, -352)
    status:SetJustifyH("LEFT")
    local hint = UI.Label(profiles, "Profiles are shared across characters on this account. Loading replaces this character's settings.\nSave under a name to keep your design; saving an existing name updates that profile. Load after combat.",
        16, -392, "GameFontHighlightSmall")
    hint:SetPoint("TOPRIGHT", profiles, "TOPRIGHT", -16, -392)
    hint:SetJustifyH("LEFT")
    VV.profileControls = {dropdown=dropdown, name=nameBox, load=load, save=saveButton, status=status}
    profiles:SetScript("OnShow", VV.RefreshOptions)
    local conflictText = {}
    for _, key in ipairs(VV.moduleOrder) do
        if VV.conflicts[key] then conflictText[#conflictText + 1] = "Disable " .. VV.conflicts[key] .. " and /reload to activate " .. VV.moduleLabels[key] .. "." end
    end
    if VV.swingConflict then conflictText[#conflictText + 1] = "Disable NameplateSwingTimers and /reload to activate bundled swing timers." end
    UI.Label(root, table.concat(conflictText, "\n"), 16, -326, "GameFontHighlightSmall")
    root:SetScript("OnShow", VV.RefreshOptions)
    VV.optionsPanel = root

    local party = CreateFrame("Frame", nil, UIParent)
    party:Hide()
    Heading(party, "Party frames", "Keep helpful buffs in view and make party members easier to recognize.")
    Check(party, "party.buffs", "Show party buffs", -90,
        function() return VV.db.party.buffs end,
        function(value) VV.Party.SetOption("buffs", value) end,
        "Show up to 16 buffs beneath mana. Outside combat, eating and drinking come first, followed by your larger gold-bordered buffs. In combat, buffs use the standard size and a plain border. Also enlarge dispellable debuffs. Requires portrait-style party frames.")
    Check(party, "party.classColors", "Class-colored health bars", -134,
        function() return VV.db.party.classColors end,
        function(value) VV.Party.SetOption("classColors", value) end,
        "Use each party member's class color for their health bar. Works with both party-frame styles.")
    Check(party, "party.rangeFade", "Fade out-of-range portraits and buffs", -178,
        function() return VV.db.party.rangeFade end,
        function(value) VV.Party.SetOption("rangeFade", value) end,
        "Use the friendly spell and opacity from Nameplates > Range check. No spell or unavailable range leaves portraits and buffs unchanged. Requires portrait-style party frames.")
    Check(party, "party.growUp", "Grow upward from the bottom", -222,
        function() return VV.db.party.growUp end,
        function(value) VV.Party.SetOption("growUp", value) end,
        "Place the first party member at the bottom and add members above. Keep the bottom edge in place as members join or leave. Requires portrait-style party frames; changes apply after combat.")
    Check(party, "party.showTargets", "Show party member targets", -266,
        function() return VV.db.party.showTargets end,
        function(value) VV.Party.SetOption("showTargets", value) end,
        "Show each party member's current target, with its name and difficulty-colored level. Click to select it or hover to cast with your mouseover bindings. In horizontal raid-style layouts, targets can appear below when the right side is occupied.")
    Check(party, "party.showLevels", "Show party member levels", -310,
        function() return VV.db.party.showLevels end,
        function(value) VV.Party.SetOption("showLevels", value) end,
        "Display each member's level in a circular badge on their portrait. Requires portrait-style party frames.")
    local spacing = CreateFrame("Frame", nil, party)
    spacing:SetPoint("TOPLEFT", party, "TOPLEFT", 16, -358)
    spacing:SetPoint("TOPRIGHT", party, "TOPRIGHT", -16, -358)
    spacing:SetHeight(30)
    controls["party.spacing"] = UI.Slider(spacing, "vv.party.spacing", "Space between members", 0, 0, 40, 1, false,
        function() return VV.db.party.spacing end, function(value) VV.Party.SetOption("spacing", value) end,
        "Extra space between portrait-style party members in UI units. Buff rows fit their icons while keeping room for 16 combat buffs. Visible pets keep enough room. Changes apply after combat.")
    UI.Label(party, "Pin tanks, then healers", 16, -408)
    local roles = CreateFrame("DropdownButton", nil, party, "WowStyle1DropdownTemplate")
    roles:SetPoint("TOPLEFT", party, "TOPLEFT", 208, -402)
    roles:SetWidth(140)
    roles:SetupMenu(function(_, menu)
        for _, choice in ipairs({{"off", "Off"}, {"top", "Top"}, {"bottom", "Bottom"}}) do
            local value, label = choice[1], choice[2]
            menu:CreateRadio(label, function() return VV.db.party.rolePin == value end,
                function() VV.Party.SetOption("rolePin", value) end)
        end
    end)
    controls["party.rolePin"] = {dropdown=roles, Refresh=function() roles:GenerateMenu() end}
    local range = UI.Button(party, "Choose friendly range spell", 210, function() VV.Nameplates.OpenOptions("rangeEnabled") end)
    range:SetPoint("TOPLEFT", party, "TOPLEFT", 16, -454)
    UI.Label(party, "Buffs and range fading need 'Use raid-style party frames' turned off.\nHealth and mana bars keep their native opacity. Some layout changes apply after combat.",
        16, -498, "GameFontHighlightSmall")
    VV.partyCategory = Settings.RegisterCanvasLayoutSubcategory(VV.rootCategory, party, "Party frames")
    Settings.RegisterAddOnCategory(VV.partyCategory)
    party:SetScript("OnShow", VV.RefreshOptions)
    VV.partyPanel, VV.optionControls = party, controls

    local browser = CreateFrame("Frame", nil, UIParent)
    browser:Hide()
    Heading(browser, "Group Browser", "Fit more listings in the Looking For Group window.")
    Check(browser, "groupBrowser.compressed", "Compressed view", -90,
        function() return VV.db.groupBrowser.compressed end,
        function(value) VV.GroupBrowser.SetOption("compressed", value) end,
        "Use shorter rows with smaller text. Playstyle and current zone appear below the listing when available.")
    UI.Label(browser, "Sort players by", 16, -140)
    local sort = CreateFrame("DropdownButton", nil, browser, "WowStyle1DropdownTemplate")
    sort:SetPoint("TOPLEFT", browser, "TOPLEFT", 152, -134)
    sort:SetWidth(190)
    sort:SetupMenu(function(_, menu) VV.AddGroupBrowserSortOptions(menu) end)
    controls["groupBrowser.sort"] = {dropdown=sort, Refresh=function() sort:GenerateMenu() end}
    VV.groupBrowserCategory = Settings.RegisterCanvasLayoutSubcategory(VV.rootCategory, browser, "Group Browser")
    Settings.RegisterAddOnCategory(VV.groupBrowserCategory)
    browser:SetScript("OnShow", VV.RefreshOptions)

    if VV.CursorRing then
        local cursor = CreateFrame("Frame", nil, UIParent)
        cursor:Hide()
        Heading(cursor, "Cursor ring", "Find your cursor amid combat effects and nameplates.")
        VV.CursorRing.AddOptions(cursor, controls)
        VV.cursorRingCategory = Settings.RegisterCanvasLayoutSubcategory(VV.rootCategory, cursor, "Cursor ring")
        Settings.RegisterAddOnCategory(VV.cursorRingCategory)
        cursor:SetScript("OnShow", VV.RefreshOptions)
    end
    if VV.PlayerAuras then
        local auras = CreateFrame("Frame", nil, UIParent)
        auras:Hide()
        Heading(auras, "Player auras", "Hide selected icons from your player buff and debuff rows.")
        UI.Label(auras, "Hidden aura spell IDs", 16, -86)
        local ids = CreateFrame("EditBox", nil, auras, "InputBoxTemplate")
        ids:SetSize(280, 28)
        ids:SetPoint("TOPLEFT", auras, "TOPLEFT", 22, -110)
        ids:SetAutoFocus(false)
        UI.Label(auras, "Separate IDs with commas. Clear the field to show all auras.", 16, -150, "GameFontHighlightSmall")
        local status = UI.Label(auras, "", 16, -172, "GameFontHighlightSmall")
        local function apply()
            local saved, err = VV.PlayerAuras.SetHiddenIDs(ids:GetText())
            status:SetText(err or "Saved.")
            if saved then
                ids:SetText(saved)
                ids:ClearFocus()
            end
        end
        local button = UI.Button(auras, "Apply", 80, apply)
        button:SetPoint("LEFT", ids, "RIGHT", 12, 0)
        ids:SetScript("OnEnterPressed", apply)
        ids:SetScript("OnEscapePressed", function(self)
            self:SetText(VV.db.hiddenAuraSpellIDs)
            status:SetText("")
            self:ClearFocus()
        end)
        UI.Label(auras, "Find a spell", 16, -214)
        local search = CreateFrame("EditBox", nil, auras, "InputBoxTemplate")
        search:SetSize(210, 28)
        search:SetPoint("TOPLEFT", auras, "TOPLEFT", 22, -238)
        search:SetAutoFocus(false)
        search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local picker = CreateFrame("DropdownButton", nil, auras, "WowStyle1DropdownTemplate")
        picker:SetSize(155, 28)
        picker:SetPoint("LEFT", search, "RIGHT", 12, 0)
        picker:SetDefaultText("Choose a spell")
        picker:SetupMenu(function(_, menu)
            menu:SetScrollMode(240)
            local results = VV.PlayerAuras.FindSpells(search:GetText())
            if #results == 0 then menu:CreateTitle("No matching spells") end
            for _, spell in ipairs(results) do
                local id = spell.id
                local label = spell.name .. " (" .. id .. ")" .. (spell.kind and " - " .. spell.kind or "")
                menu:CreateButton(label, function()
                    local text, err = VV.PlayerAuras.AddSpellID(ids:GetText(), id)
                    if text then ids:SetText(text) end
                    status:SetText(err or "Click Apply to save your changes.")
                end)
            end
        end)
        search:SetScript("OnEnterPressed", function(self)
            self:ClearFocus()
            picker:OpenMenu()
        end)
        UI.Label(auras, "Search active auras by name, or enter an exact spell name or ID.", 16, -278, "GameFontHighlightSmall")
        UI.Label(auras, "For ranked spells, select the active aura or look up the rank on Wowhead.", 16, -298, "GameFontHighlightSmall")
        UI.Label(auras, "Copy the Wowhead link into your browser.", 16, -332, "GameFontHighlightSmall")
        local lookupURL = "https://www.wowhead.com/forever/spells"
        local lookup = CreateFrame("EditBox", nil, auras, "InputBoxTemplate")
        lookup:SetSize(330, 28)
        lookup:SetPoint("TOPLEFT", auras, "TOPLEFT", 22, -352)
        lookup:SetAutoFocus(false)
        lookup:SetText(lookupURL)
        lookup:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        lookup:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
        lookup:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        lookup:SetScript("OnTextChanged", function(self)
            if self:GetText() == lookupURL then return end
            self:SetText(lookupURL)
            self:HighlightText()
        end)
        local exampleHint = UI.Label(auras, "When you find your chosen spell on Wowhead, the ID is displayed in the spell page's URL, eg:",
            16, -394, "GameFontHighlightSmall")
        exampleHint:SetPoint("TOPRIGHT", auras, "TOPRIGHT", -16, -394)
        exampleHint:SetJustifyH("LEFT")
        local exampleURL = auras:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        exampleURL:SetPoint("TOPLEFT", exampleHint, "BOTTOMLEFT", 0, -12)
        exampleURL:SetText("https://www.wowhead.com/forever/spell=")
        local exampleID = auras:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        exampleID:SetPoint("LEFT", exampleURL, "RIGHT")
        exampleID:SetText("5234")
        local exampleSuffix = auras:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        exampleSuffix:SetPoint("LEFT", exampleID, "RIGHT")
        exampleSuffix:SetText("/mark-of-the-wild")
        local exampleRank = auras:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        exampleRank:SetPoint("TOPLEFT", exampleURL, "BOTTOMLEFT", 0, -12)
        exampleRank:SetText("5234 is the ID for Mark of the Wild rank 4.")
        auras:SetScript("OnShow", function()
            ids:SetText(VV.db.hiddenAuraSpellIDs)
            status:SetText("")
        end)
        VV.playerAurasCategory = Settings.RegisterCanvasLayoutSubcategory(VV.rootCategory, auras, "Player auras")
        Settings.RegisterAddOnCategory(VV.playerAurasCategory)
    end
    VV.RefreshOptions()
end
