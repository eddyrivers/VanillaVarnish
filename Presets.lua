local _, VV = ...

-- Built-in designs are separate from the account's editable profile library.
local presets = {
    ["Default"] = {
        ["groupBrowser"] = {compressed=false, sort="default"},
        ["modules"] = {
            ["nameplates"] = true,
            ["party"] = true,
            ["questTracker"] = true,
            ["tooltips"] = true,
        },
        ["nameplates"] = {
            ["comboPoints"] = {
                ["gap"] = 4,
                ["size"] = 12,
                ["x"] = 17,
                ["y"] = 24,
            },
            ["comboPointsEnabled"] = true,
            ["markers"] = true,
            ["questieFallback"] = false,
            ["groupQuestMarkers"] = false,
            ["rangeEnabled"] = true,
            ["ignoreMinRange"] = false,
            ["rangeOpacity"] = 0.5,
            ["swingTimers"] = {
                ["appearanceVersion"] = 9,
                ["bars"] = {
                    ["main"] = {
                        ["alpha"] = 1,
                        ["color"] = "red",
                        ["effect"] = "pulse",
                        ["enabled"] = true,
                        ["labelAlign"] = "RIGHT",
                        ["labelColor"] = "white",
                        ["labelEnabled"] = false,
                        ["labelFont"] = "arial",
                        ["labelSize"] = 14,
                    },
                    ["offhand"] = {
                        ["alpha"] = 1,
                        ["color"] = "red",
                        ["effect"] = "pulse",
                        ["enabled"] = true,
                        ["labelAlign"] = "RIGHT",
                        ["labelColor"] = "white",
                        ["labelEnabled"] = false,
                        ["labelFont"] = "arial",
                        ["labelSize"] = 14,
                    },
                    ["ranged"] = {
                        ["alpha"] = 1,
                        ["color"] = "warmyellow",
                        ["effect"] = "pulse",
                        ["enabled"] = true,
                        ["labelAlign"] = "RIGHT",
                        ["labelColor"] = "white",
                        ["labelEnabled"] = false,
                        ["labelFont"] = "arial",
                        ["labelSize"] = 14,
                    },
                },
                ["borderAlpha"] = 0.3,
                ["borderColor"] = "white",
                ["borderRadius"] = 5,
                ["effectAlpha"] = 0.35,
                ["gap"] = 2,
                ["gradientLeft"] = 0.4,
                ["gradientRight"] = 0.85,
                ["height"] = 10,
                ["layout"] = "stack",
                ["spark"] = true,
                ["sparkAlpha"] = 1,
                ["sparkSize"] = 12,
                ["visibility"] = "swing",
                ["width"] = 200,
                ["x"] = 20,
                ["y"] = 37,
            },
            ["swingsEnabled"] = true,
            ["threatColorsEnabled"] = true,
            ["focusEnabled"] = false,
            ["factionIcons"] = true,
            ["focusMode"] = "tank",
            ["focusScale"] = 0.75,
            ["focusOpacity"] = 0.5,
        },
        ["party"] = {
            ["buffs"] = true,
            ["classColors"] = true,
            ["rangeFade"] = true,
            ["spacing"] = 4,
            ["growUp"] = false,
            ["showLevels"] = false,
            ["showTargets"] = false,
            ["rolePin"] = "off",
        },
        ["questTracker"] = {
            ["compact"] = false,
            ["compactLog"] = false,
            ["completedSort"] = "bottom",
            ["enabled"] = true,
            ["hideCollapsedBackground"] = false,
        },
        ["tooltips"] = {
            ["followMouse"] = true,
            ["offsetX"] = 34,
            ["offsetY"] = -6,
            ["pauseInCombat"] = false,
            ["unitColors"] = true,
        },
    },
}

presets["Default (tight)"] = VV.Copy(presets["Default"])
presets["Default (tight)"].nameplates.swingTimers.y = 5
presets["Default (tight)"].nameplates.comboPoints.y = 14

presets["Swing timer row"] = VV.Copy(presets["Default (tight)"])
presets["Swing timer row"].nameplates.swingTimers.layout = "row"
presets["Swing timer row"].nameplates.swingTimers.y = 37
presets["Swing timer row"].nameplates.comboPoints.y = 23

local compact = VV.Copy(presets["Default"])
compact.nameplates.comboPoints = {size=12, x=-25, y=22, gap=4}
local swings = compact.nameplates.swingTimers
swings.layout, swings.visibility = "row", "swing"
swings.width, swings.height = 124, 10
swings.x, swings.y, swings.gap = 87, 22, 2
presets["Combo point class (compact)"] = compact

function VV.PresetNames()
    return {"Default", "Default (tight)", "Swing timer row", "Combo point class (compact)"}
end

function VV.GetPreset(name)
    if presets[name] then return VV.Copy(presets[name]) end
end
