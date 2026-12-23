# AzerothRoute

Leveling guides for World of Warcraft: Forever (Interface 16001).

AzerothRoute brings leveling guides, a guide engine, walking routes and its own interface.
AzerothRoute 1's engine is kept at the git tag `v1.0-final`.

## Versioning

Semantic versioning from 0.1.0. The version lives in [VERSION](VERSION) and each release is
listed in [CHANGELOG.md](CHANGELOG.md) and tagged `vX.Y.Z`.

## Install

```bash
bash tools/install.sh
```

It copies every folder of `addon/` into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`
(pass another AddOns path as the first argument), replacing the older copy of each folder. Then quit the
game and start it again: a `/reload` does not load new addon folders.

In game: `/ar` (or `/azerothroute`). AzerothRoute 1's auto-accept, auto-turn-in, target button and
minimap button settings carry over on the first login.

## Appearance

- **Skins change the look, never what is on.** Every module you turn on works the same in every
  skin. The Classic skin draws AzerothRoute in the game's modern art (Blizzard's frames, buttons,
  checkboxes and close boxes).
- **Settings > Look > Unit frames:** opt-in custom unit frames (player, target, pet, target of
  target, focus, party, and player cast bar) with three selectable visual styles (Forever,
  Modern, Addon) that adapt to the active skin, configurable health text display (percentage,
  numeric value, both, or hidden), categorized colour customization (health, class,
  reaction, power, cast/channel), live preview, and `Move frames` integration. Each group starts
  off. Use `/ar options unitframes` to open the page directly.
- **Settings > Look > Chat:** opt-in dark framed chat window with flat tabs, mousewheel scroll,
  timestamps, short channel tags, class icons & colours, hover link tooltips, whisper markers,
  copy-chat dialog, and live preview (`/ar options chat`).
- **Settings > Look > Meters:** opt-in non-destructive skinning for Blizzard's built-in
  `DamageMeterSessionWindow` frames (dark backdrop, clean header, satin bars, bar borders, and
  active skin accents) with live preview (`/ar options meters`).
- **Settings > Game interface > Aura Studio:** opt-in Forever `16001` secret-safe aura tracker
  (`/ar auras`) with 15 triggers (`buff`, `debuff`, `missing`, `cooldown`, `cooldown_aura`, `proc`,
  `usable`, `available`, `item_cd`, `power`, `health`, `swing`, `enchant`, `cast`, `totem`), marks on any bar, 5 displays (Icons, Progress Bars,
  Dynamic Text, Progress Textures, and floating Proc Overlays with stack pips), 9 **Adaptive Class
  Kits** generated from live Forever DB2 data with class-scoped hierarchical groups, Pandemic
  ColorCurves with tenths breakpoints, `AddAuraGroup` native missing-buff clipping, `castSignal`
  stack tracking, resource/health/range gates, 4 animated glow styles, load conditions, dynamic
  collapse/`GRID` groups, `!AR1:` sharing, WeakAuras / EverAuras / ForeverAuras (`!WA:2!` and
  legacy `!`) best-effort import (never executing custom Lua), Movers category filter, 10 locales,
  and a Forever Template Browser covering all 9 classes across general, procs, and all 27 specs,
  plus a set that suits every class.
- **Dungeon panel** (`/ar bosses`) inside dungeons and raids: bosses in order, what is down, loot, upgrades and
  quest progress; and **floor plans** (`/ar dungeonmap`) of 30 of them, drawn from the client's own minimap pictures,
  with zoom, floors, boss spots and the area you and group members who run AzerothRoute are in.
- **Settings > Game interface > Tooltips:** opt-in structured tooltip engine and interactive
  **Tooltip Studio** (`/ar tooltips`) adapted from PrettyTooltip (MIT) across all 12 tooltip types
  (`Item`, `Unit`, `Spell`, `Object`, `UnitAura`, `Quest`, `Imbue`, `Macro`, `PetAction`, `Minimap`,
  `Taxi`, `Mail`), featuring clickable live preview elements, dedicated Pet/Minion layout, visual
  durability bar, dynamic `AzerothRoute Theme` backdrop, 2-column Auction House prices, GearScore &
  Off-Spec comparisons, Codex sources/mounts, Quest objectives, and 10 locales.
- **Settings > Theme > Colour:** edit colors beside the live preview. In a narrow window, the
  preview stays above the settings.
- **Settings > Questing > Buttons > Targeting > Target list style > Target cards:** show larger
  round portraits and guide-goal progress for the existing target list. This does not replace
  World of Warcraft's unit frames.

Both use the active AzerothRoute skin. The target card uses a 2D portrait when the game has
shown the creature, or the existing action icon otherwise.

## Helpers

- **Class trainer.** At your class trainer, AzerothRoute opens a panel next to the trainer's window with the
  spells you can learn now: each one's cost, the total and your money, a *Learn* button per spell and *Learn all*.
  It only trains when you click, learns what your money covers, and names the spells it skipped for lack of money.
  Away from the trainer, when new spells are waiting and a trainer of your class is within about 100 yards, a card
  says so once per level and town, never in combat, with *Show me* to point the arrow at the trainer.
- **Step NPC and step macro.** While your pointer is on the step in the guide window, a 3D model of the NPC or mob
  it sends you to shows beside the window (drag to turn it); its close button hides it until the next step (Options >
  Questing > Buttons > Targeting: "Step NPC model", "Show it in combat", "Always show it"). "Make step macro", in the
  guide window's menu or under Options > Questing > Buttons, makes one macro for this character that does what the
  step key does and puts it on your cursor to drop on an action bar; only on a click, never in combat, and when your
  character macros are full it says so.
- **Party step-sync.** Party members who run AzerothRoute share their guide and step; the guide window's party line
  shows who is ahead, behind or on your step. Turn on *Follow the party leader's step* (Options > Questing > Quests >
  Party steps, or `/ar party follow`) and you jump to the leader's step whenever they move ahead on the guide you have
  open; other guides are ignored and nothing moves you back. With it off, every request asks first. *Wait here* in
  the party panel (or `/ar party wait`) waits for the party at your step and tells you, with a sound, when everyone on
  your guide has reached it. Members without AzerothRoute are not counted.
- **Craft and treasures.** On a profession guide's craft step, a button below the guide window crafts what the step
  still needs, as many as the materials in your bags allow; if the profession window is closed, the first click
  opens it. Only when you click, never in combat (Options: Craft button). Treasure pins on the world map and minimap
  show the treasures this character has already looted, dimmed with when in the tooltip, or hide them (Map > Rares
  and treasures: Mark looted treasures, Hide looted treasures).
- **Gold guide.** A hub page (World > Gold guide) shows what your crafts and gathering routes pay, from the auction
  prices AzerothRoute already has. *Crafting profit* lists the recipes you know (read from each profession window),
  best profit first: the materials' cost (auction, or the merchant price you saw), what the product sells for after
  the 5% cut (or at a merchant when that pays more), the prices' age and how much history there is; recipes missing a
  price are counted as left out. *Gathering gold per hour* measures your own gathering while you follow a Herbalism or
  Mining route (Follow): after 10 minutes it shows gold and nodes per hour. Nothing is bought, crafted or sold.
- **Full auction scan.** It reads the house the way Zygor's full scan does: only listings the game has sent whole;
  when some are missing it waits for the game's next list update, and with fewer than 200 still missing it finishes
  2 seconds later. A chat line gives the listings read, the items priced and how many never arrived; `/ar scan` shows
  the last scan's numbers. Prices are written to disk when you log out or `/reload`.
- **Notice history.** Everything AzerothRoute tells you is kept so you can read it again: toasts, the heads-up
  cards, rare and treasure alerts, level-up spell cards and its own chat notices. Open it from the guide window's menu
  ("Notices", with the number of new ones), with `/ar notices`, or from Options > Quality of Life > Notices: newest
  first by day, filter by kind, Clear asks first; clicking a rare, a place or a class card points the arrow there or
  reopens its guide. Each character keeps its last 100.
- **Re-equip after quest items.** When a quest makes you equip a quest weapon or other quest gear, your previous piece
  (and off-hand, if a two-hander emptied it) is remembered and put back on once the quest no longer needs it or the
  item leaves you (Options > Questing > Rewards & gear > Quest rewards: *Put your gear back on*). Never in combat, and
  cancelled if you equip something else yourself or move the piece out of your bags.
- **Bank items for the guide.** At the bank, a panel beside `BankFrame` lists items your current step, upcoming kept
  steps, or profession guide materials still need that sit in your bank (Options > Quality of Life > Vendors > Bags:
  *Bank items for the guide*), with *Take* and *Take all* buttons. Nothing moves until you click, and never in combat.
- **Off-spec gear tooltip.** Choose a second specialization for your class under Options > Questing > Rewards & gear >
  Gear advice (*Off-spec*). Item tooltips add an *Off-spec (<spec>)* comparison line alongside your main spec (upgrade,
  downgrade, or same as equipped). Adds no bag arrows and uses AzerothRoute's spec weights without Forever Leveling BiS or talent bonuses.
- **Fishing routes.** *Gathering routes* and the *Gold guide* include Fishing pool spawn loops alongside Herbalism and
  Mining, ranked by zone level for your character (Options > Guide > Professions > Materials: *Fishing routes*).
  Skinning routes are left out for lack of creature-level skinning data.

## How the repository is built

`addon/` is the source: edit it directly. `bash tools/install.sh` installs it (see Install).

- `tools/art/` draws AzerothRoute's own art: `luajit tools/art/make_art.lua` (emblem, logo, wordmark,
  watermark, header band), `make_icons.lua` (guide step and map icons), `make_skin_art.lua` (the skins'
  marble and scanlines) and `make_arcade_art.lua` (Sky Patrol's sprites) write into
  `tools/art/assets/`, laid out like `addon/`; copy a regenerated file into `addon/` by the same path. (`make_proc_art.lua` writes 20 procedural Proc Overlay and Stack Pip textures directly into `addon/AzerothRoute/Media/Procs/`.)
  `Tests/load_check.lua` fails when a shipped texture differs from the drawn one. AzerothRoute's look is
  WoW Forever's blue and gold: night blue #0A1A33 grounds, gold #F2C14E accent, Forever blue #4DB4FF for
  quests and the route, warm white #F5EFE0 text, jade for what is done (the "Azeroth" scheme, the default).
- The game shows no credits or community links but AzerothRoute's own (no Discord, Recorder, founder
  alert, thanks line or GitHub issues): reports go to AzerothRoute's developer with `/ar report`. The
  legal notices are in LICENSE, THIRD_PARTY.md and each addon folder's NOTICE.txt.
- Talent plans come from Icy Veins' WoW Forever leveling guides. `tools/icyveins/leveling.txt`
  holds each spec's point for every level from 10 to 60 and `tools/icyveins/trees.txt` each
  class's current tree, both read from the guides' level slider and calculator.
  `luajit tools/icyveins/icyveins.lua` turns them into `addon/AzerothRoute/Talents/IcyVeins.lua`: it
  corrects snapshot talents whose ranks or name changed in Forever, adds the ones the snapshot lacks,
  and fails on a plan that skips a level, overspends a talent or names one outside the tree.
  To refresh, read the guides again into those two files and run it again.
- The class talent trees come from the installed game. `tools/gamedata` (.NET 10) reads the WoW
  Forever client's own tables from the install folder (TACTSharp for the game's storage, DBCD and
  WoWDBDefs for its tables) and writes `addon/AzerothRoute/Talents/GameTree.lua`.
  In the game, `T.UseGameTree` (`Talents/Sources.lua`) puts
  those trees over the snapshot's and moves every plan's talents onto them by spell (the game reuses
  talent ids from build to build). After a game update, run it and rerun the checks:

  ```bash
  dotnet run --project tools/gamedata -- talents
  dotnet run --project tools/gamedata -- auras
  dotnet run --project tools/gamedata -- professions
  dotnet run --project tools/gamedata -- items
  dotnet run --project tools/gamedata -- floors                          # dungeon floor plans
  dotnet run --project tools/gamedata -- dump TraitNode trait_nodes.csv   # any table, to look at
  ```

  Options: `--wow <install folder>` (default `C:/Program Files (x86)/World of Warcraft`) and
  `--product <product>` (default `wowf`). It downloads the definitions of the tables it reads once,
  into `tools/gamedata/cache/`. It applies the hotfixes the server sent the client (the product's
  `_<flavor>_/Cache/ADB/enUS/DBCache.bin`; `--hotfix <file>` or `--hotfix none` to choose).

  `professions` lists every place where the addon's profession data and the game differ: a guide
  craft goal's reagents and yellow/grey ranks (`AzerothRoute_Guides`) against the game's
  `SpellReagents` and `SkillLineAbility`, and a Codex recipe's required skill and rank against
  `ItemSparse`. It writes the safe fixes to `AzerothRoute/Core/GameCrafts.lua`:
  the Codex takes the game's recipe ranks (`decodeItem`) and a guide's craft goal the game's reagents
  (`Own.packedGoals`). A different yellow or grey rank changes which recipe a guide uses for a stretch
  of skill, so it is only reported, for a person to decide.

  `items` writes `AzerothRoute_ItemDB/Game.lua`,
  loaded after `Items.lua` (Classic Era) and `Forever.lua` (ForeverLevelingBiS): every item whose level,
  required level, quality, slot, primary stats, armor or weapon damage the game has otherwise. The
  client keeps stats as shares of an item-level budget (`RandPropPoints`, `ItemArmor*`, `ItemDamage*`);
  the tool fits which slot group and damage table each kind of item uses on the items both sides
  agree on, and leaves a kind whose fit is unclear (trinkets, caster weapons) as it was, along with
  ratings, spell power and resistances.

  `auras` extracts Forever's class, specialization, rune/talent, cooldown, duration, stack, dispel,
  and proc-triggered spell tables into `addon/AzerothRoute/UI/AuraGameData.lua` (2,714 entries across
  all 9 classes on `wowf 1.60.1.71346`), hydrating `AuraSpellIndex` multi-rank lookup and class search.

  Flights (`Nav/TravelData.lua`) already match the client's taxi tables. Class spells
  (`QoL/ClassSpells.lua`) come from the server's trainer lists; `QoL/Spells.lua` leaves out, in the
  game, a spell the client does not have (Forever dropped Blessing of Light and Salvation).
- The Talents panel puts the class's talent trees first: the plan's steps sit in a sidebar that
  collapses to a rail (remembered per account), and a fixed header holds where you stand, the
  progress and every action.
- Players can import their own plan: the + (Import a plan) button in a plan's header opens a card
  that takes an Icy Veins talent calculator link, whose `#tc-` part holds one letter per point in pick order. `tools/icyveins/calculator.txt`
  maps each class's letters to talents; `Talents/Import.lua` decodes a link and saves it per character.
- Gathering routes (`Core/Routes.lua`, `UI/Routes.lua`) are built in the game from the node spawn
  data (`Core/GatherData.lua`, read through `Gather.Spots`): no route is copied from a guide.
- The hub keeps seven sections on its top bar (Guides, Lookup, Dungeons, Talents, Characters, World,
  Options). A section that declares `group = "<key>"` in `UI.RegisterSection` lives inside another one:
  it is an entry in that section's sidebar and the top bar marks that section while it is open. Leveling
  pace sits in Characters, Gathering routes in World (with Rares), Import in Guides.
- Skins (`Theme/Skin*.lua`) own every look decision. The surfaces a module draws itself (chat,
  meters, unit frames, cast bar, guide progress bar, options header, target list) read the active
  skin's values with `Theme.ChromeLook("<surface>")`, which a skin declares in the `look` table it
  passes to `Theme.RegisterChrome`; a skin without a value gets the module's default. No module
  compares the skin with a skin's name, so a new skin is one file. `Tests/skin_branches_check.lua`
  fails on any module that does.

## Checks

```bash
luajit Tests/load_check.lua
luajit Tests/appearance_check.lua
luajit Tests/unit_frames_check.lua
luajit Tests/chat_meters_check.lua
luajit Tests/skin_branches_check.lua
```

Compiles every Lua file, checks every file a `.toc` or `.xml` names, loads the main addon in `.toc`
order with a permissive WoW API (`Tests/mock_wow.lua`), runs its start-up events, checks the slash
commands and bindings carry AzerothRoute's names, loads the load-on-demand packs (guides, QuestDB,
Codex, Experimental, ItemDB, Options, Nav, esMX), and checks AzerothRoute 1's settings carry over once.
Drawing, game data and protected actions are only checked in game.

## Releases

Build release ZIPs from committed addon files with PowerShell 7 and Git. Start with a clean
tracked working tree so the archive and its tag both identify the same commit.

1. Run `pwsh -File tools/release.ps1 -Bump Patch` for a bugfix (for example, `0.8.0` → `0.8.1`).
   Use `Minor` for a compatible feature release or `Major` for a breaking release.
2. Update `CHANGELOG.md` and the in-game release notes as needed, run the checks, and commit the
   release changes. The bump updates `VERSION`, the TOCs, and the guide pack versions; it does not commit.
3. Run `pwsh -File tools/release.ps1 -Tag` to create `output/releases/AzerothRoute-<version>.zip`
   and an annotated local `v<version>` tag. Omit `-Tag` to package without tagging.

The ZIP contains only the committed addon folders, at the archive root for direct extraction into
`Interface/AddOns`. The script never overwrites an existing archive or tag, pushes anything, or creates
a GitHub release. When ready to publish, push the release commit and its exact tag (for example,
`git push origin refs/tags/v0.8.1`), then attach the ZIP to the release for that tag on GitHub.

To test the release workflow without touching the checkout's version or tags:
`pwsh -File Tests/release_check.ps1`.

## Plan

`odd/tasks/azerothroute-2-base.md` lists every user story (setup wizard, guide window,
navigation, Guide Center sections, quests, targeting, gear, themes, options, languages, AzerothRoute's
own additions) and the open decisions.

## License

AzerothRoute is free software under the GNU General Public License, version 3 only (LICENSE).
THIRD_PARTY.md lists every component and data source AzerothRoute contains, with its licence.
