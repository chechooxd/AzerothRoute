# Changelog

AzerothRoute follows [Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH.
The current version lives in the `VERSION` file; every addon folder and the in-game
"What's new" card carry it.

To release: bump `VERSION`, add its entry here, commit, and tag `vX.Y.Z`.

- PATCH (0.1.x): fixes only.
- MINOR (0.x.0): new features or guides.
- MAJOR: reserved for 1.0.0, the first stable release.

## [Unreleased]

## [1.2.0] - 2026-12-23

### Added
- Aura Studio: a cooldown aura shows always, only while the spell is on cooldown or only when it is ready.
- Aura Studio: switches for the timer, the sweep, the stacks and the name; icons lower than wide; bars that fill up or stand upright; the power and the weapon to follow; a stack limit; the length of a multi-aura strip; and, for Cooldown + Aura, which aura to watch and on whom.
- Aura Studio: the space between the auras of a group.
- Aura Studio: three triggers for any class. *Weapon enchant* follows the oil, stone, poison or imbue of a weapon, or warns when it is missing or about to end; *Cast* shows what you, your target, your focus or your pet is casting, all of it or only what can be interrupted; *Totem* follows each of the four totems.
- Aura Studio: marks on any bar, at the points you write (`0.4, 1.5, 30%`): seconds left on a timer, an amount on a power bar, a percentage on a health bar.
- Aura Studio: a search box over your auras, arrows that move an aura inside its group (or steppers for its place in a free group), and a button that deletes the groups without auras.
- Aura Studio: ready-made auras for *All classes* (casts of your target, focus and yourself, health bars, swing, missing weapon enchants) and more for each class: rage and energy marked at what your abilities cost, health marked at 20% for those who finish off, poisons, the four totems, pet health.
- WeakAuras and EverAuras imports bring weapon enchants, casts, totems and the ticks of a bar.

### Changed
- Aura Studio: the group of an aura is picked from a list, with each group's auras counted, the class kit's groups together and the empty ones last.
- Aura Studio: each trigger shows only the options it uses, and an item cooldown takes its name and icon from the item.
- Aura Studio: what you type in a box is kept when you leave it without pressing Enter; Escape discards it.
- Aura Studio: a new aura joins the group of the selected one, never another class's; a ready-made aura brings its group back if you had deleted it.

### Fixed
- Aura Studio: an aura that follows a cooldown shows its sweep, its seconds and the gray icon during a fight, and lights up again when the spell is ready. The global cooldown no longer counts as the spell's.
- Aura Studio: auras that appear or hide with a cooldown, a proc or a swing do so in the middle of a fight and take their place in their group.
- Aura Studio: sound alerts play, item cooldowns say how long is left, and long times read in minutes, hours and days (30m, not 1800).
- Aura Studio: a rank you have not learned yet no longer counts as a spell you know.
- Cast bars say the time left while the game hides it (in a fight).
- Aura Studio: a cooldown that began in a fight goes on counting after it; its numbers could stop at the moment the fight ended.
- Aura Studio: a swing bar can fill up as time passes, and a power or health bar of the target or focus hides when there is none.
- WeakAuras import keeps whether a cooldown shows always, while it runs or once it is ready.

## [1.1.0] - 2026-12-22

### Added
- Floor plans of 30 dungeons and raids (all but The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace, which the game has no pictures of) with zoom, their floors or wings apart, their entrances and bosses, and the part where you and the group members who run AzerothRoute are, from the dungeon panel, the Map tab of its page or `/ar dungeonmap`.
- A dungeon panel: inside a dungeon or raid it lists the bosses in order, which ones are down, what they drop, the upgrades for you, and your quests there with their progress. `/ar bosses` shows or hides it.
- A large search box over the results in Lookup; every other section keeps it in the top bar.
- Aura Studio: a switch to turn your auras on or off, actions grouped in the toolbar, and help on hover.

### Changed
- The target list names only creatures in your zone, and for an item the ones near the place the step leads to, instead of every creature in the world that drops it.
- Horde 30-40: eleven more quests that lie on the route, from Thousand Needles to the Riverglades.
- Flight games: a click starts a game or goes on, Rune Fall shows the level and the next piece beside the well, the keys take a line each, and the window opens where you left it.
- The guide menu names every section in every language (icons, then the addon's name, make room), and Characters has its own icon.
- Deleting auras, replacing an edited class kit and resetting tooltip styles take a second click.
- A fresh install shows no *New* badges in the settings; existing players still see what is new.
- Guides > Home no longer suggests a guide that is already open.
- Setup says that choices apply at once and that skipping keeps what you have picked.
- Chat settings that need the styled chat window are dimmed and say which switch to turn on.
- The *Default* unit frame style says that it uses the game's own frames, and the style cards show your character.

### Fixed
- The arrow no longer points the wrong way when the game does not tell which way you face, and it looks for a new path when you leave a point of the old one behind.
- Auras on screen, visible or not, no longer block the mouse from turning the camera.
- Aura Studio labels, aura names, the Tooltips page and its samples follow the client's language.
- The Spain client shows the Latin American translation of the guide texts it has none of, instead of English.
- Guide steps, Lookup, the XP bar, the target list settings and a few tooltip labels no longer show English texts in Spanish clients.
- The interface, the settings and the tooltips are fully translated in every client language.
- The guide texts are translated in every client language: Spanish, Portuguese, Russian, Korean and both Chinese no longer fall back to English. A few new names without an official translation stay in English.
- The flight games are translated into every client language.
- Rares, treasures and a guide's steps show the same count everywhere.
- Two tooltip samples had another item's or spell's ID, and samples showed their ID twice.
- The guide window counts one done goal in the singular, and an auction price just read says so in every language.
- Flight games: a fight closes the game window even when you are not flying, the keys that play no longer skip the result, and the gems of a paused board cannot be clicked.
- Removed the pale wash over Aura Studio's panels.

## [1.0.0] - 2026-12-10

### Added
- **Pretty Tooltips & interactive Tooltip Studio (`/ar tooltips`, Options > Game interface > Tooltips):** structured panels for all 12 game tooltip types (`Item`, `Unit`, `Spell`, `Object`, `UnitAura`, `Quest`, `Imbue`, `Macro`, `PetAction`, `MinimapMouseover`, `Taxi`, and `Mail`) with dynamic theme backdrop (`AzerothRoute Theme`), dedicated **Pet & Minion** layout (happiness, loyalty, diet, owner, teal accent), visual **Durability Bar** (`Bar` / `Text` / `Icon`), 2-column **Auction House** pricing table, **GearScore / Off-Spec / Marks** badges, Codex sources & unit mounts, QuestDB objectives with `GatherData` fallback, live ID preview lookup, clickable element restyling, and 10 languages.
- **Aura Studio v2 (`/ar auras`):** 9 **Adaptive Class Kits** generated from live WoW Forever DB2 spell/proc data with class-scoped hierarchical groups (coexisting across alts), 11 triggers (including `PLAYER_SWING` swing timer and `cooldown_aura`), 5 display modes with procedural floating **Proc Overlays & Stack Pips**, 5-tab inspector, Forever Template Browser, `!WA:2!` WeakAuras/EverAuras and `!AR1:` import/export (never executing custom Lua), one-click group + auras deletion, and **Movers category filtering** (Auras, Questing, Unit Frames, etc.).

### Changed
- **First stable release (`1.0.0`):** graduated AzerothRoute from Beta (`ns.stage = nil`) across all four built-in skins (`AzerothRoute`, `Classic`, `Marble`, `Terminal`) and ten client languages.

### Fixed
- Replaced removed `LEARNED_SPELL_IN_TAB` event with `LEARNED_SPELL_IN_SKILL_LINE`.
- Prevented untrusted reparenting taint inside `DisableUntrustedLayoutScriptsTemplate` frames and guarded `AE.SetPreview` when AuraEngine is disabled.
- Aligned WoW Forever `16001` `AuraContainer` slot contracts, native filters, and batched bulk aura imports with fonts initialized before `SetText`.

## [0.9.0] - 2026-12-09

### Added
- Auction House tools: full auction house scans with 15-day price history, auction prices, trend and data age on item tooltips (with Options toggle), market-history pricing when no listings are active, a *What to sell* tab comparing auction vs. merchant value, guided selling and step-by-step buying side panels, dynamic undercut suggestions, and won-buy tracking.
- Gold Guide hub page with crafting profit estimates and measured gold per hour on gathering routes, plus coin icons on every price across the UI and tooltips.
- Fishing pool gathering routes ranked by zone level alongside Herbalism and Mining.
- Class trainer panel to learn new spells and nearby trainer reminders (with settings switches), step NPC 3D model preview on hover beside the guide window, and an action-bar step macro.
- One-click step crafting button for profession steps and looted treasure markers on the map.
- Party sync to follow the party leader's guide step and wait for party members at yours.
- Notice history (`/ar notices` and guide menu): keeps the last 100 character notices, toasts, cards and alerts by day with search filtering and click-to-reopen or set a waypoint.
- Automatic re-equip of previous gear (including off-hand) out of combat when a quest item is no longer needed.
- Bank withdrawal panel beside `BankFrame` listing guide-needed step items and materials with *Take* and *Take all* buttons (never in combat).
- Off-spec gear comparison line (`Off-spec (<spec>)`) on item tooltips alongside the main spec (upgrades, downgrades, same as equipped and empty slots; no bag arrows).
- Dungeon upgrades ranking for your level, Dungeon Journal-style Bosses tab with rotatable, zoomable 3D boss models, quest log cleanup *Abandon all* button, and a damage meter toggle on the Meters options page.
- Live WoW Forever game data reader for talent trees, item levels/stats/armor/damage, and profession recipe ranks/reagents.

### Changed
- Classic skin redrawn with modern Blizzard atlases, slate/metal chat and unit frame palette, white option labels, modern Copy Chat art, and skin-token styling across modules.
- Trees-first Talents panel with a collapsible steps sidebar, grouped Hub sections, and tidied Options where every setting lives on one page.
- Standalone addon layout (`addon/` as source) with automatic migration for legacy stored IDs.

### Fixed
- Restored world-object sparkles without sparkling quest givers, defaulted world-object glow to off with explanation, and prompted to restart after disabling loot sparkles.
- Fixed WoW Forever talent tree layout across all nine classes, excluded unavailable trainer spells, grouped dungeon rares and events under *Others* (merging a misspelt boss), and framed 3D boss models with wheel zoom.
- Fixed Copy Chat text display and selection, skinned whisper edit boxes and tabs, stacked milestone and talent cards without overlap, aligned Spanish *Abandon* buttons, and preserved Classic hover art and Clean meter headers.
- Improved full auction scan completeness, unseen-item loading, stalled scan row retention, and off-spec tooltips when worn gear scores `0` for the off-spec.

## [0.8.0] - 2026-12-05

### Added
- Aura Studio (`/ar auras`): design icons, bars, and groups for buffs, debuffs, cooldowns, and procs, with a spellbook picker, live previews, and share strings.
- Combat HUD presets for player auras, class resources, and the Blizzard Cooldown Manager style.
- Custom boss and raid frames, with improved cast bars, threat indicators, and native aura support for unit frames.

### Changed
- The Game Interface section brings unit frames, chat, combat meters, and the Combat HUD together. Aura Studio has its own top-level tab.
- Move and preview supported AzerothRoute frames from Blizzard Edit Mode, with positions saved per layout.

### Fixed
- Copy Chat reads the active tab and keeps the text unselected until you choose what to copy.
- Turning off replacements restores Blizzard's boss and raid frames and player auras. The threat border stays visible behind portraits.
- Deferred text refresh skips inaccessible UI objects without stopping the rest of the window from updating.
- Stop enabling WoW Forever's global quest sparkle, which also marked quest givers. The addon still highlights nearby objects needed for active quests. Restart the game if the old sparkles persist.
- Restore the finished-quest hand-in guide after reloading or logging back in.

## [0.7.0] - 2026-12-02

### Added
- Unit frames in combat: with the custom target and focus frames, Blizzard's own buffs, debuffs and cast bars are hosted under them (only the frame chrome is hidden), so they stay visible in combat on WoW Forever. Target and focus cast bars, raid, leader and state icons, elite and rare tags, and ally debuffs on party and pet frames. Auras you cast are drawn larger (25 px against 21 px). `/ar ufdebug` prints what the frames read.
- Installer: a new Interface page (unit frames, chat, meters), plus switches for object glow, loot sparkles and flight games, and the built-in skins grouped.

- Games on long flights: with a minute or more of flight left, a card under the flight timer offers two light
  games of AzerothRoute's own, Rune Fall (a falling runestones puzzle) and Sky Patrol (a gryphon rider shooting
  bats and harpies), once per flight, then a row to play. 10 seconds before landing, on landing and in a fight the
  game is paused and closed; it goes on where it was. Best scores are kept. Esc closes, P pauses; /ar arcade and the
  guide window's menu open them any time; off in Options > Integrations > Flight games. Doom is not included.
  The games have sound (the game's own effects: turns, landings, cleared rows, level ups, throws, hits, waves,
  game over and a new best), on the effects volume; the speaker in the window's bar mutes them. The window keeps a wide column (the tabs, sound and close in its
  bar, the score on a line of its own under it, the keys under the game) and Rune Fall has larger stones (22 px).
  A third game, Gem Bazaar: swap neighbouring gems on an 8 x 8 board to line up three or more of a kind; they
  shatter, the gems above fall and every cascade counts more. Four in a line leave a flare gem (it clears its row
  and column), five or more a prism (swapped with a gem, every gem of that kind shatters). Each level has a target
  score and 20 moves; a hint pulses after 7 seconds without a move, and a board with no move is dealt again.
  Mouse (click two gems) or keyboard (arrows or WASD, Space picks, an arrow swaps).
- Three skins for the new look, in Options > Theme and on the welcome looks next to AzerothRoute's own: Classic (the
  game's red buttons, its gold-trimmed dialog border on windows and tooltip border on menus, gold titles, dark
  grounds, square corners), Marble (white marble with beige veins and gold threads, gold edges, an antique gold
  accent and dark ink) and Terminal (a neon code terminal: phosphor green text on black under scanlines, cyan edges
  and HUD brackets on the corners). All keep the top bar and tabs. They ship inside the main folder: no skin folder to install.
- World objects that glow: the object in front of you that the game's interact targeting picks glows gold with a
  quest icon, its name, the quest and your progress when an open quest still needs it (wood, crates, scattered
  parts...), green for a herb and copper for an ore vein. The glow sits on the object's nameplate, or on a small card
  under the middle of the screen. The game only tells addons about that one object, so only the nearest object in
  front of you glows. Options > Questing > Quests > World objects: on or off, quest objects, herbs and ore, and the
  detection range. While on, AzerothRoute sets the game's interact targeting for objects and puts your own settings
  back when you turn it off.

### Changed
- The in-game notes and the installer no longer link to an external site.
- New AzerothRoute logo: the gold compass "A" with a blue route and map pins, on the minimap button, the floating
  launcher, the update card and the AddOns list. The same emblem in colour replaces the gold glyph wherever the brand
  stands: the guide center and options header (and the Battle.net bar), setup, What's new, the guide end, the route
  choice, milestones, the talents preview and the empty guide window.
- The guide step icons and the map icons are AzerothRoute's own drawings in place of the old ones; flight is a
  winged boot, the inn a tankard, mail a sealed envelope, a corpse a ghost, a rare a gem, selling a price tag
  and using an item a potion. The map medallion is a rounded square badge, sapphire with a gold rim; the guide's places on the map
  are a compass needle (in a ring for the arrow's target), stops and spots a diamond, and the marker of a point
  on the map and minimap is a ring with a compass needle instead of a star.

### Removed
- The old looks, skin checks and skin folders (AzerothRoute_Looks, AzerothRoute_SkinAPI, AzerothRoute_Skin_*)
  are no longer shipped: only AzerothRoute's own look is offered. install.sh deletes old copies.

### Fixed
- The Copy chat window keeps long text inside its frame and scrolls.
- The guide's level mark ("Guide: 14 (2 levels)") and completed quest XP now show on a classic-style XP bar
  (MainMenuExpBar) and on a UI addon's own XP bar, not only on the game's tracking bars.
- The instance tracker no longer draws the wait over the count ("1/5 esta hora" under "la más antigua expira en
  44:05"): where both do not fit on one line, the wait takes a line of its own under the count.
- "ObjectGlow.lua:103: attempt to index local 'guid' (a secret string value)": in combat the game hides the object's
  id; the world object glow now reads it as no object instead of an error. The gathering routes read a hidden level
  the same way.
- Kill targets wait for the quest: before you take a quest, its mobs are no longer on the target button, its list
  or the step key, and its kill areas and goal pins are no longer drawn on the map and minimap (the arrow already
  led to the quest giver first). Mobs killed then count for nothing.
- The guide menu's favourite star sits in the picture's corner on a dark ground of its own; the ground no longer
  stretches over the empty spot of the old close button, which is in the top bar now.

## [0.6.0] - 2026-11-21

### Changed
- A Battle.net style look for the hub and the settings: rounded windows, panels, buttons, tiles, fields and
  menus; flat headers without the night band, haze or gold rim; rounded selection blocks in the side list
  and the icon rail; primary buttons, switches and tab lines in the theme's accent, so the scheme and accent
  the player picks colour all of it; the theme's band and gold rim on the top bar.
- The hub has a big blue "Continue guide" button at the foot of its side column that opens the guide window.
- New layout: the hub's sections are tabs in a bar across the top with the logo, the name, Import, Options
  and the search (icons alone when they do not fit); its side column lists the section's categories from the
  top. The settings have the same top bar with their groups (Guided, Look, Settings, About) as tabs, and the
  side list shows the open group's pages only. Headers are shorter (80px); the hub's search sits above its
  side list and its tabs use short names (Pace, Routes) so they keep their labels. The settings' tools (Install,
  the search, Peek and Fold, the menu scale, close) sit in the top bar, over everything; the header keeps the title.
  Folded, the settings keep their top bar only. The hub's top bar has its search, the menu scale and a close
  button at the right; where not every tab fits, the open one keeps its name and the others show their icon.
  The hub's search is global and always there: typed in a section without its own search it opens Lookup
  (guides, items, mounts, NPCs, quests, places); the Lookup tab left the bar.
- The target button and its list draw common mobs in the accent gold instead of red; elites, rares and
  bosses stay Forever blue, NPCs green, and an item out of range still turns red.
- Only AzerothRoute's own design is offered and drawn: the other looks (Halo, Hearth, the game looks
  and skin addons) are hidden; a saved choice is kept.

### Added
- Quest icons on enemy nameplates, on by default: a sword when a quest needs the mob killed, a bag when it
  needs an item the mob drops (the sword when both), in the theme's accent. Off in Options > Quests.
- Lookup previews: a mount as the mount collection shows it, gear tried on your character as the
  appearances collection does, and NPCs and rares as themselves, under the result's title; drag to turn them.
- Gathering routes page in the menu: for Herbalism and Mining, the three zones with most spots of the
  herbs or ores that still teach your skill (up to 100 points below it, zones up to 5 levels above
  yours), each as one closed loop through every spot (nearest neighbour, then 2-opt). Start holds the
  arrow on the nearest spot and moves on within 25 yards; Skip spot and Stop. Built from the
  node spawn data, so a spot is where a node can spawn, not a promise one is up.
- Race your best character: every character's level times are kept for the account, and the Leveling
  pace page compares each fully measured level with your fastest other character's (a mark on the bar,
  "4m faster than Jaina") and sums it up ("12m faster over 8 levels"). Partly measured levels never count.
- Milestone card: at levels 20, 30, 40, 50 and 60 a card sums up the last ten levels (time, kills,
  quests, deaths) against your best other character's same ten, and at 60 the whole measured run.
  View pace opens the Leveling pace page. Setting under Options > Quality of Life > Trackers & map.
- Deaths are counted at each level and shown on the Leveling pace page.

### Fixed
- Self-found characters no longer get auction house buys (the guide's card, the town reminder and the
  list): they cannot use the auction house.

### Not possible in Forever
- An in-combat rotation helper: Forever keeps cooldowns, auras, health and power secret from addons
  in combat, and Blizzard's combat assistant is off (checked in game, 2026-11-21).
- Hardcore death alerts with a place and level: Forever's HARDCORE_DEATHS gives only a name.

## [0.5.2] - 2026-11-21

### Fixed
- Resizing the Options window raised "Options.lua:4260: attempt to call a nil value": it still
  called the special-thanks line's placer, which no longer exists.

## [0.5.1] - 2026-11-21

### Changed
- The Azeroth colours are WoW Forever's blue and gold: night blue #0A1A33 grounds, gold #F2C14E
  accent, Forever blue #4DB4FF for quests and the route, warm white #F5EFE0 text; the logo too.

## [0.5.0] - 2026-11-21

### Added
- Leveling pace page in the menu: XP per hour, time to the next level and to level 60 at your pace,
  and every level played with the XP tracker on as a bar of its play time with its kills and quests.
  The time to 60 adds this level's XP left to every later level's at the tracker's rate, or at the
  rate of the levels already played before there is one. Uses the XP tracker (`/ar xp`); with
  the tracker off the page offers to turn it on.

## [0.4.0] - 2026-11-21

### Added
- Talent point card: after a level-up with a point waiting, a card at the top of the screen names the
  followed plan's next talent, with Apply talents and View plan. It closes on its own after 25 seconds
  (not while the cursor is on it) or once no point waits. Setting under Options > Questing > Talents,
  "Show a card with Apply when a point is waiting" (on by default, with the chat reminder).

## [0.3.0] - 2026-11-21

### Added
- Import a talent plan in the game: paste an Icy Veins WoW Forever talent calculator link under
  Talents > Import a plan. The plan keeps the link's pick order, gets its own tab and name, works with
  Follow this plan, Apply talents and the talent trees, is saved per character and can be removed.
- Links for another class, with an unknown talent, more points than a talent has ranks or more than
  51 points are refused with the reason; nothing is saved.

### Changed
- Talent tabs are one per plan instead of one per spec.

## [0.2.0] - 2026-11-21

### Changed
- Talent plans now follow Icy Veins' WoW Forever leveling guides: all 27 specs, one point a level
  from 10 to 60, with each spec's guide linked and dated in the plan's Source line.
- The talent tree data matches today's Forever trees: 30 talents with new rank counts or names are
  corrected and 16 new talents (Shieldsworn, Boot Knife, Bloom, Reckless Swings and more) are added,
  so plans, Apply talents and the tree view find them in the game.

### Removed
- The previous talent plans and their notes.

## [0.1.0] - 2026-11-20

First release of AzerothRoute 2, on the new base code (GPL-3.0-only).

### Added
- Leveling 1 to 60 for every race, class quests, professions, reputations, dungeons and rares.
- Waypoint arrow along real roads, journey list with flights and boats, and the route on the map.
- Talent plans for every spec, an "Apply talents" button, talent icons with tooltips, and the
  class's talent trees drawn from the live game tree.
- AzerothRoute 1 settings migration (auto accept, auto turn-in, target button, marking, minimap button).
- AzerothRoute identity: compass-and-route mark, wordmark, and the "Azeroth" scheme in
  sapphire #13285A, pearl white #ECE6DC and ember orange #FF5A12.

### Removed
- The previous branding, community links, thanks page, release history and the Arcade mini-game.
