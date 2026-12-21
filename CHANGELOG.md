# Changelog

## 1.0.36.28

### Party frames

- **Party member targets:** See what each member is targeting at a glance! Miniature frames show a portrait (in portrait style), name, difficulty-colored level, and health and resource bars. They follow your party's frame style and status-text settings, disappear when there is no target, and support clicking to target and mouseover bindings. Enable **Show party member targets** in Party frames settings.
- **Party member levels:** Add player-style circular level badges to portrait party frames with **Show party member levels**. The badges stay legible without exposing the faded portrait behind them.
- Debuffs stay immediately beside the party member, even when they have no target. They pulse over a dimmed target frame so you can spot a debuff without losing track of the target. Dispels retain their larger icons and type-colored glow, including in combat when the game provides the needed information.
- bugfix: Portrait party frames have smoother borders, especially at fractional UI scales.
- bugfix: Party buff borders no longer get clipped at the top of their rows.

### Nameplates and tooltips

- **PvP faction icons:** See the Horde or Alliance emblem immediately to the left of PvP-flagged units' nameplate health bars. The visible badge scales with the bar. Toggle it under Nameplates settings.
- bugfix: Enemy player names and class labels in tooltips use their usual class colors when readable information is available.

New party and nameplate options are saved in profiles and presets.

## 1.0.36.27

- Portrait-style party target health bars fill more of their slot and stay vertically centered.

## 1.0.36.26

- Portrait-style party target fills cover more of their health and resource slots.

## 1.0.36.25

- Portrait-style party target bars use the player frame's colors and gradients and fit more closely inside their borders.

## 1.0.36.24

- bugfix: Portrait-style party target bars follow the rounded corners of their frames.

## 1.0.36.23

- bugfix: Portrait-style party target fills line up with the health and resource slots.

## 1.0.36.22

- bugfix: Party target names and bars fit inside their frames. Targets have circular level badges, and their bar numbers follow the party frame display settings.

## 1.0.36.21

- bugfix: Party level badges keep their background opaque when an out-of-range portrait fades.

## 1.0.36.20

- Show each party member's target with green health, its name, and a difficulty-colored level. Click to target it or cast using your mouseover bindings. Turn it on in Party frames settings.

## 1.0.36.19

- bugfix: Portrait-style party borders use the same smoothing as the player frame, reducing jagged edges at fractional UI scales.

## 1.0.36.18

- Show party member levels adds a circular level badge to portrait-style party frames, just like the player frame.

## 1.0.36.17

- bugfix: Party buffs no longer cover debuffs. Debuffs now sit to the right of each party frame, lined up with the portrait.
- Debuffs you can dispel stand out with larger icons and a soft, pulsing glow colored by debuff type. A little less clutter, a little more cure.

## 1.0.36.16

- Hide player buffs and debuffs you don't need, like Boosted Rest. Pick an active aura, look up a spell by name or ID, or find its ID on Wowhead. The remaining icons close up to fill the space.
- The compact combo point preset puts your combo dots to the left of a narrower swing timer row.

## 1.0.36.15

- The compact combo point preset places combo dots to the left of a narrower swing timer row.

## 1.0.36.14

- Find and select active buffs and debuffs in Player auras settings. Look up other spells by exact name or ID, or use the Wowhead link.

## 1.0.36.13

- Hide individual player buffs and debuffs by spell ID. The other icons close up to fill the space.

## 1.0.36.12

- Find your cursor in busy fights with an optional hollow ring. Choose its color, radius, and stroke width in Cursor ring settings.

## 1.0.36.11

- bugfix: Party members' portrait frames no longer jump when a pet dies or is dismissed, even with extra party buffs turned off.

## 1.0.36.10

- bugfix: Portrait party frames stay where you placed them after you save and close Edit Mode.
- bugfix: Portrait party frames stay steadier when entering or leaving combat, whether your party grows up or down.

## 1.0.36.9

- bugfix: Reduce blocked-action popups when clicking quest items in the tracker. Zone grouping, folding, and Compact view stay available while tracking those quests.
- bugfix: Fix a recurring Lua error when party frames show buffs such as Strength of Earth.
- bugfix: Keep the tank and healer in separate raid-style party slots when the group layout refreshes.

## 1.0.36.8

- bugfix: Fix a recurring Lua error when party frames show buffs such as Strength of Earth.

## 1.0.36.7

- bugfix: Keep zone grouping and Compact view available for quests with usable items. Blizzard handles item-button updates to help prevent blocked-action popups.

## 1.0.36.6

- bugfix: Keep Blizzard's quest tracker layout while you're tracking a quest with a usable item to help prevent blocked-action popups. Zone grouping returns when you stop tracking the item quest.

## 1.0.36.5

- Removed the separate **Watched quests** window and its `/vv tracker scroll` command.

## 1.0.36.4

- Turn on **Hide background when collapsed** in `/vv tracker` to leave just the **All Objectives** bar visible when you collapse the tracker. Expanding it restores your chosen background opacity.
- Open **Watched quests** with `/vv tracker scroll` to see every tracked quest and its progress in a movable, scrollable window.
- bugfix: Prevent a Lua error when accepting a party invite.
- bugfix: Keep upward-growing portrait party frames in place during combat refreshes.

## 1.0.36.3

- Added **Hide background when collapsed** to the Quest tracker settings so you can leave just the **All Objectives** bar visible.

## 1.0.36.2

- bugfix: Prevent a Lua error when accepting a party invite.

## 1.0.36.1

- bugfix: Keep upward-growing portrait party frames in place when the game refreshes the party during combat.

## 1.0.36

- Open **Watched quests** with `/vv tracker scroll` to scroll through every tracked quest and its progress in a movable window. Quest item buttons and other quest actions stay in Blizzard's UI.

## 1.0.35.13

- bugfix: Remove custom quest tracker scrolling to help prevent blocked-action popups when using quest items like the Master's Glaive phial.
- The tracker now fits quests within Blizzard's usual height limit. You can resize it in Edit Mode, and zone grouping and Compact view are still available.

## 1.0.35.12

- bugfix: Keep overflow scrolling available when a tracked quest has a usable item.

## 1.0.35.11

- bugfix: Keep quest tracker items like the Master's Glaive phial usable. Overflow scrolling pauses while a quest with a usable item is tracked.

## 1.0.35.10

- **Keep close enemies bright.** Enable **Keep enemies bright inside minimum range** under **Nameplates → Range check**, just below **Damage spell**. Enemies that step too close for Throw or Auto Shot can stay bright, while enemies beyond your spell's reach still fade.

## 1.0.35.9

- bugfix: Guard against quest tracker errors when leveling up, including with scrolling turned off.
- bugfix: Avoid an extra quest tracker refresh when leveling up changes the UI layout.
- bugfix: Keep tanks and healers pinned in raid-style party frames when a level-up refreshes the party during combat.
- Nameplate combo points now spin when they fill, matching the personal resource display.
- bugfix: Prevent tooltip positioning errors when hovering over Auctionator shopping list searches.

## 1.0.35.8

- bugfix: Guard against restricted-aura errors interrupting quest tracker refreshes when leveling up.

## 1.0.35.7

- bugfix: Keep tanks and healers pinned in raid-style party frames when a level-up refreshes the party during combat.

## 1.0.35.6

- Nameplate combo points play the personal resource display's spin when they fill.

## 1.0.35.5

- bugfix: Avoid an extra quest tracker refresh when leveling up triggers an Edit Mode layout update.

## 1.0.35.4

- Expand or collapse all zones in the Quest Log from the gear menu or by right-clicking any zone heading.
- Right-click a zone heading in the Quest Tracker to expand or collapse all tracked zones at once.

## 1.0.35.3

- bugfix: Keep tanks ahead of healers when a party member dies far away or zones back into a dungeon. If the game resets the layout during combat, role order returns when combat ends.

## 1.0.35.2

- See more groups and players at a glance. Type `/vv groupbrowser` and turn on **Compressed view** for shorter rows with level, class, activity, roles, playstyle, and zone where available.
- Right-click **Players** to sort by level, class, or role. Role puts tanks first, then healers, then DPS.
- bugfix: Make quest levels in creature tooltips match the tracker and show dungeon labels separately.
- bugfix: Reduce Edit Mode errors when using upward-growing party frames or quest tracker scrolling. Scrolling resumes when the game's restrictions lift.

## 1.0.35.1

- bugfix: Give text a little room inside compressed Group Browser rows.
- Sort solo players by role to put tanks and healers ahead of DPS.

## 1.0.35

- Add **Group Browser** settings (`/vv groupbrowser`). Turn on **Compressed view** to fit more listings in the Looking For Group window. The shorter rows show level, class, activity, and roles up top, with playstyle and current zone below when available.
- Sort solo players by level or class, or keep Blizzard's default order. Group listings keep their usual order.

## 1.0.34.30

- bugfix: Match quest levels in creature tooltips to the tracker. Dungeon quests now show the Dungeon label separately from the level.
- bugfix: Avoid tracker refreshes that can trigger aura errors while the game restricts aura access. Quest tracker scrolling resumes automatically when the restriction lifts.

## 1.0.34.29

- bugfix: Prevent upward-growing party frames from interfering with Edit Mode when opening, saving, or closing a layout.
- After updating, type `/reload` once to clear any errors left over from the previous version.

## 1.0.34.28

- bugfix: Keep watched quests in view after accepting or turning in quests. If the tracker goes blank, it can now refresh without a reload.
- bugfix: Prevent tracker-related Lua errors when someone joins your group, you level up, or the tracker changes size.
- After updating, type `/reload` once to load the fixes and clear any errors left over from the previous version.

## 1.0.34.27

- bugfix: Fade out-of-range nameplates even with Combat focus enabled, including your selected target and casting enemies. Already fainter background plates keep their lower opacity.

## 1.0.34.26

- bugfix: Match quest circles to the zone +/− button size in normal and compact tracker views. Keep the circles aligned and consistently sized as quests change or become ready to turn in.

## 1.0.34.25

- bugfix: Keep the space above Quests small after reloading and automatic tracker updates, in both normal and compact views. No need to toggle quest log settings to close the gap.

## 1.0.34.24

- bugfix: Keep Quests close below All Objectives in compact and normal views, including after tracker updates.
- Make both compact views easier to read: text is now just 1.5 points smaller, with gentler spacing and button reductions.
- Give **Quest log** its own settings page under VanillaVarnish, also opened with `/vv questlog`. Each quest page now restores only its own defaults.

## 1.0.34.23

- bugfix: Remove the extra empty space between All Objectives and Quests when scrolling the tracker.
- Add optional **Compact view** for the tracker: 75% quest text, smaller zone buttons, and tighter spacing to fit more quests. Off by default.
- Add a separate **Compact quest log** option with smaller titles, objectives, and zone headings. Find it in the quest log's settings menu or under `/vv tracker`. Off by default; both choices save with profiles.

## 1.0.34.22

- bugfix: Reach all tracked quests by scrolling the existing tracker, without untracking another zone. Keep the familiar quest rows and item buttons, with a scrollbar that appears only when needed.

## 1.0.34.21

- Reduce empty space between portrait party members while keeping all 16 buff slots. Extra room returns only when larger buffs need it, and party positions stay fixed during combat.

## 1.0.34.20

- Enlarge drinking buffs to match your own buffs and give them a light cyan, one-pixel border outside combat.

## 1.0.34.19

- bugfix: Keep tanks and healers pinned when party members zone or change form.

## 1.0.34.18

- bugfix: Raid-style party frames now respect tank and healer pinning, including your own frame.
- bugfix: Switching to raid-style party frames no longer causes repeated addon warnings or error sounds.
- After updating, type `/reload` once to load the fix.

## 1.0.34.17

- Apply **Pin tanks, then healers** to raid-style party frames, including the player. Keep native member and pet layouts, preserve the game's order within each role, and defer sorting changes until combat ends. Turning pinning off restores native sorting.

## 1.0.34.16

- Keep enemy health bars gray when another group owns the tag, even if your group gains aggro or the Threat colors option is off.

## 1.0.34.15

- Pause Polite UI. Character settings and existing profiles retain their beta rules for later.
- Add optional **Combat focus** for enemy nameplates, with Tank and Damage / Healer modes and adjustable background size and opacity. Protected plates defer resizing until combat ends.
- Let quest tracker zones expand and collapse during combat while keeping quests tracked. Protected tracker layouts apply folds after combat.
- Keep upward-growing party frames at their saved Edit Mode position. Use standard-size buffs in combat and a thin gold border on your own buffs outside combat.

## 1.0.34.14

- Expand and collapse quest tracker zones during combat with the zone headings or `/vv tracker` commands. Folds stay in place as objectives update. If the tracker contains a protected frame, the fold applies when combat ends.

## 1.0.34.13

- Add optional **Combat focus** for enemy nameplates. Keep your target and active casts prominent in either mode. Tank mode also prioritizes shaky and lost threat.
- Shrink lower-priority combat plates to 75% size and fade them to 50% opacity by default. Adjust both values under **Nameplates > Combat focus**.

## 1.0.34.12

- Keep upward-growing party frames at their saved position when Edit Mode rounds the saved coordinates, including when the frame is scaled or the group size changes on reload.

## 1.0.34.11

- Pause portrait party layout updates while dragging the frame in Edit Mode. Apply pending changes after release so they cannot shift the frame under the cursor.

## 1.0.34.10

- Mark your buffs on portrait party frames with a solid one-pixel gold border.
- Preserve the bottom position saved in Edit Mode when upward-growing party frames reload with a different roster size. Let Edit Mode control the frame's position while you move it.

## 1.0.34.9

- Keep portrait party buff icons at their standard size in combat. The larger icons and gold borders for your buffs return after combat, when Forever exposes the caster.

## 1.0.34.8

- Draw portrait party buffs once in combat at the larger icon size. Use plain borders in combat because Forever restricts caster identity. Outside combat, use the caster's identity to highlight your buffs even when the caster unit token is missing.

## 1.0.34.7

- Hide Blizzard's portrait-hover buff popup while party buffs are enabled, keeping individual buff tooltips. Add a subtle gold glow to your buffs, including native combat buffs, within the existing two-row display.
- Add **Pin tanks, then healers** to portrait Party frames settings with **Off**, **Top**, and **Bottom** choices. Keep tanks above healers at either edge, preserve native targeting, and apply protected layout changes after combat.
- Add **Include your group's quest objectives** under **Nameplates > Quest icons**. Optionally show loot and kill needs from current party or raid members' native tooltip progress, even for quests you do not have. Save both new options in profiles.

## 1.0.34.6

- Use Blizzard's native aura container for portrait party buffs in combat, avoiding addon aura reads that Forever blocks while auras are secret. Prepare containers before combat, including hidden party slots, and keep native buff updates, counts, cooldowns, and tooltips active.
- Restore normal recovery priority and larger player buffs after combat. Combat icons use a uniform size and the client's sorting. Report native renderer readiness in `/vv party status` and skip restricted debuff reads while protected geometry cannot change.

## 1.0.34.5

- Read portrait-style party buffs through public aura instance IDs before using bulk or indexed lookups. Keep live buff icons, cooldowns, and tooltips available when combat restricts those older readers; remove expired buffs from the current instance list without changing protected frame layout.

## 1.0.34.4

- Keep party health bars in their class colors during native health and texture updates, removing the brief green flash in raid-style party frames. Apply the correction immediately in combat while preserving native health handling and color restoration when disabled.

## 1.0.34.3

- Tighten portrait-style party frames by measuring the buff area against the native bars and reducing the default gap between members to four UI units. Keep room for both buff rows and native pets.
- Add **Space between members** and **Grow upward from the bottom** to Party frames settings. Upward growth keeps the bottom edge fixed as members join or leave. Save both preferences in profiles and defer protected layout changes until combat ends.

## 1.0.34.2

- Recognize the player's full name, including their surname, in native quest tooltips. Restore missing loot and kill icons when the tooltip displays a full name while continuing to exclude other players' objectives.

## 1.0.34.1

- Keep quest titles in their grouped rows when native tracker animations reposition the first quest. Prevent quests from overlapping zone headings during updates unrelated to quest progress or folding zones.

## 1.0.34

- Added a small built-in quest database to help show loot icons without Questie.
- Loot icons follow your quest progress and the items in your bags, disappearing when you have enough. The addon still uses the game’s tooltips to find quest objectives.

## 1.0.32

This archive has been withdrawn; use 1.0.34 or later.

- Show quest loot icons from a compact bundled pfQuest baseline without requiring Questie or QuestieDB. Native objectives and tooltips still control progress and completion.
- Review Forever's Zul'Gurub enchant requirements and add My First Real Potion. Match each item objective separately, wait for localized item names when necessary, and exclude vendor and object sources from hostile loot markers.
- Include the pfQuest license and reproducible data-generation tools with pinned source checksums. New Forever drop sources still require verification.

## 1.0.31

- Tighten the gap between dagger and loot quest icons to six screen pixels, accounting for transparent artwork padding and nameplate scaling.

## 1.0.30

- Keep quest icons and range fading attached to the correct unit when nameplate frames are recycled. Skip forbidden frames and safely handle restricted quest and tooltip records.
- Stop scanning quest data when quest icons are disabled or no nameplates are active. Reuse unchanged swing-bar artwork while timers are idle.
- Restore the latest native party health colors when class colors are disabled, and clear debuff sizing and placement before aura frames are reused.
- Coalesce party refresh requests and ignore aura events for unrelated units while keeping party buff updates immediate.
- Reject malformed profile sections before loading, keep profile status usable with damaged records, and clear invalid saved range spells.

## 1.0.29

- Add a dedicated **Profiles & Presets** page, linked from the main menu and available through `/vv profiles` or `/vv presets`. Save your own designs and load account-wide profiles from one place.
- Add four built-in presets:
  - **Default:** the new starting design, with stacked swing timers at Y 37, combo points at Y 24, and completed quests sorted last.
  - **Default (tight):** bring stacked swing timers to Y 5 and combo points to Y 14.
  - **Swing timer row:** three timers share a 200-unit row, with swing timers at Y 37 and combo points at Y 23.
  - **Combo point class (compact):** 10-unit combo dots at X 67 / Y 25 with gap 4; a 161-by-10 swing-timer row at X 1 / Y 21 with gap 2, shown while swinging.
- Add **Stacked** and **Row** layouts to swing timer settings. Visible timers collapse upward or pack to the left in weapon order. Row width is the full three-timer span; individual timer widths stay steady when another timer disappears.
- Expand the shared swing-timer and combo-point previews to use native nameplate artwork and the game's Nameplates display options, including buffs, debuffs, crowd control, aura size and spacing, health text, and cast details. After viewing the game's preview, both addon pages retain its sample type and icons for the session.
- Match preview scale and horizontal alignment to the live target while keeping swing timers at their normal UI size. Without a visible target, previews use the configured target enlargement.
- Simplify swing timer settings by removing the in-game test-preview checkbox. Embedded menu previews remain available and update as you adjust settings.
- Add a [GitHub bug-report template](https://github.com/eddyrivers/VanillaVarnish/issues/new/choose), with blank reports available too.

## 1.0.28

- Remove the in-game test-preview checkbox from settings and close the gap in the swing timer controls. Embedded menu previews remain available.

## 1.0.27

- Add Combo point class (compact): 10-unit combo dots at X 67 / Y 25 with gap 4, and a 161-by-10 swing-timer row at X 1 / Y 21 with gap 2, shown while swinging.

## 1.0.26

- Set Swing timer row's combo-point vertical offset to 23 and swing-timer vertical offset to 37.

## 1.0.25

- Move Default's combo points to vertical offset 24. Keep the tighter presets at 14 and use 24 when restoring combo-point defaults.

## 1.0.24

- Match preview nameplate scale to the live target so swing timers and combo points keep their in-game size and horizontal alignment. Use configured target enlargement when no readable target is visible; preserve native aura and display options.
- Add a GitHub bug-report template and keep blank reports available.

## 1.0.23

- Make swing timer and combo-point previews follow the game's Nameplates options, including native buffs, debuffs, crowd control, aura scale and spacing, health text, and cast display choices.
- Carry over the last sample type and icons displayed in the game's Nameplates menu. Keep independent preview frames so switching pages never replaces Blizzard's preview or binds live units.
- Use the game options preview scale, expand the preview area, and refresh display changes when reopening either feature page.

## 1.0.22

- Give Profiles & Presets its own settings page, with a link from the main menu and `/vv profiles` or `/vv presets` shortcuts.
- Add Default, Default (tight), and Swing timer row presets. New characters start with the new Default design; existing settings and saved profiles stay yours.
- Add Stacked and Row layouts to swing timer settings. Row shares the full width between three timers and packs visible timers to the left, with matching live previews.

## 1.0.21

- Fix completed quest sorting so ready-for-turn-in quests stay together at the top or bottom of each zone. Delivery and talk-to quests with remaining instructions no longer split that group, even when the game gives them a question-mark icon.
- Keep lower-level quests first within each group, and clarify the completion rule in the quest tracker options.

## 1.0.20

- Add account-wide named profiles to the main VanillaVarnish menu. Save a design, select and load it on another character, or update its saved snapshot. Module switches and settings are included; quest folds stay personal.
- Expand portrait-style party buffs to 16 icons in two rows of eight. Keep the row width compact and reserve enough space for both rows during combat.
- Prioritize active eating and drinking effects, then your buffs, then other buffs in native order. Preserve larger player buffs, cooldowns, and correct tooltips after reordering.

## 1.0.19

- Fade party portraits and buffs when members are outside the configured friendly spell's range. Uses the shared range opacity; no spell or unavailable range leaves them unchanged. Portrait-style frames only, with an independent party toggle.

## 1.0.18

- Bring every command under `/vv`, with matching help and examples.
- Add role-aware blue threat colors for fighting enemy nameplates, with a feature toggle and restoration of native colors.
- Publish version tags to CurseForge after Lua 5.1 tests and package validation pass.
- Streamline the public guide, add contributor instructions and the MIT license, and keep maintainer tooling out of release packages.

## 1.0.17

- Improve hostile tooltip level colors using native creature difficulty and recognize formatted level lines.

## Earlier releases

Introduced modular nameplates, swing timers, combo points, quest grouping and completion sorting, party buffs and class colors, and cursor-following tooltips. Older release archives remain in `dist`; detailed development history is available in Git.
