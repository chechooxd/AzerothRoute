# AzerothRoute

Leveling guides for World of Warcraft: Forever (Interface 16001).

AzerothRoute is a modified version of [Polestar](https://github.com/fitzforge/polestar)
(Copyright (c) 2026 The Polestar authors, GPL-3.0-only): Polestar's guides, guide engine, walking
routes and interface under AzerothRoute's name, with AzerothRoute's own changes on top.
The earlier engine (its own code) is kept at the git tag `v1.0-final`.

## Versioning

Semantic versioning from 0.1.0. The version lives in [VERSION](VERSION) and each release is
listed in [CHANGELOG.md](CHANGELOG.md) and tagged `vX.Y.Z`.

## Install

```bash
bash tools/install.sh
```

It copies every folder of `addon/` into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`
(pass another AddOns path as the first argument), replacing the older copy of each folder. Then quit the
game and start it again: a `/reload` does not load new addon folders. Run AzerothRoute or Polestar, not
both: turn one off in the AddOns list on the character screen.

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
- **Settings > Theme > Colour:** edit colors beside the live preview. In a narrow window, the
  preview stays above the settings.
- **Settings > Questing > Buttons > Targeting > Target list style > Target cards:** show larger
  round portraits and guide-goal progress for the existing target list. This does not replace
  World of Warcraft's unit frames.

Both use the active AzerothRoute skin. The target card uses a 2D portrait when the game has
shown the creature, or the existing action icon otherwise.

## How the repository is built

`addon/` is generated; do not edit it by hand.

- `tools/fork_polestar.lua <Polestar addons folder>` copies the Polestar folders AzerothRoute ships,
  renames the brand (folders, globals, saved variables, slash commands, bindings, visible text; never
  comments, licence files, URLs or the phrases about Polestar as a project) and applies
  `tools/fork/patches.lua`. Rerunning it on the same Polestar release reproduces `addon/` exactly.
- `tools/fork/patches.lua` lists AzerothRoute's changes: text replacements in Polestar's files and whole
  files of its own (`tools/fork/files/`). A patch that no longer applies fails the run, which is how a
  new Polestar release shows what needs a look.
- Nothing in the game names Polestar except one legal line on the Options page ("Based on Polestar by
  The Polestar authors (GPL-3.0-only)"): Polestar's community features (Discord, Recorder, founder alert,
  thanks line, GitHub issues) are turned off, reports go to AzerothRoute's developer with `/ar report`, and
  `Tests/load_check.lua` fails on any other string naming Polestar. Comments and the LICENSE, NOTICE and
  CREDITS files keep Polestar's copyright, as the GPL requires.
- `tools/fork/assets/` holds AzerothRoute's own art (emblem, logo, wordmark, watermark, header band),
  drawn by `luajit tools/fork/make_art.lua` and copied over Polestar's. AzerothRoute's look is WoW
  Forever's blue and gold: night blue #0A1A33 grounds, gold #F2C14E accent, Forever blue #4DB4FF for
  quests and the route, warm white #F5EFE0 text, jade for what is done (the "Azeroth" scheme, the default).
- Talent plans come from Icy Veins' WoW Forever leveling guides. `tools/fork/icyveins/leveling.txt`
  holds each spec's point for every level from 10 to 60 and `tools/fork/icyveins/trees.txt` each
  class's current tree, both read from the guides' level slider and calculator.
  `tools/fork/icyveins.lua` turns them into `AzerothRoute/Talents/IcyVeins.lua` during the fork: it
  corrects snapshot talents whose ranks or name changed in Forever, adds the ones the snapshot lacks,
  and fails the run on a plan that skips a level, overspends a talent or names one outside the tree.
  To refresh, read the guides again into those two files and rerun the fork.
- The class talent trees come from the installed game. `tools/gamedata` (.NET 10) reads the WoW
  Forever client's own tables from the install folder (TACTSharp for the game's storage, DBCD and
  WoWDBDefs for its tables) and writes `AzerothRoute/Talents/GameTree.lua` and its fork copy
  `tools/fork/files/Talents/GameTree.lua`. In the game, `T.UseGameTree` (`Talents/Sources.lua`) puts
  those trees over the snapshot's and moves every plan's talents onto them by spell (the game reuses
  talent ids from build to build). After a game update, run it and rerun the checks:

  ```bash
  dotnet run --project tools/gamedata -- talents
  dotnet run --project tools/gamedata -- professions
  dotnet run --project tools/gamedata -- items
  dotnet run --project tools/gamedata -- dump TraitNode trait_nodes.csv   # any table, to look at
  ```

  Options: `--wow <install folder>` (default `C:/Program Files (x86)/World of Warcraft`) and
  `--product <product>` (default `wowf`). It downloads the definitions of the tables it reads once,
  into `tools/gamedata/cache/`. It applies the hotfixes the server sent the client (the product's
  `_<flavor>_/Cache/ADB/enUS/DBCache.bin`; `--hotfix <file>` or `--hotfix none` to choose).

  `professions` lists every place where the addon's profession data and the game differ: a guide
  craft goal's reagents and yellow/grey ranks (`AzerothRoute_Guides`) against the game's
  `SpellReagents` and `SkillLineAbility`, and a Codex recipe's required skill and rank against
  `ItemSparse`. It writes the safe fixes to `AzerothRoute/Core/GameCrafts.lua` (and its fork copy):
  the Codex takes the game's recipe ranks (`decodeItem`) and a guide's craft goal the game's reagents
  (`Own.packedGoals`). A different yellow or grey rank changes which recipe a guide uses for a stretch
  of skill, so it is only reported, for a person to decide.

  `items` writes `AzerothRoute_ItemDB/Game.lua` (and its fork copy `tools/fork/files/ItemDB/Game.lua`),
  loaded after `Items.lua` (Classic Era) and `Forever.lua` (ForeverLevelingBiS): every item whose level,
  required level, quality, slot, primary stats, armor or weapon damage the game has otherwise. The
  client keeps stats as shares of an item-level budget (`RandPropPoints`, `ItemArmor*`, `ItemDamage*`);
  the tool fits which slot group and damage table each kind of item uses on the items both sides
  agree on, and leaves a kind whose fit is unclear (trinkets, caster weapons) as it was, along with
  ratings, spell power and resistances.

  Flights (`Nav/TravelData.lua`) already match the client's taxi tables. Class spells
  (`QoL/ClassSpells.lua`) come from the server's trainer lists; `QoL/Spells.lua` leaves out, in the
  game, a spell the client does not have (Forever dropped Blessing of Light and Salvation).
- The Talents panel puts the class's talent trees first: the plan's steps sit in a sidebar that
  collapses to a rail (remembered per account), and a fixed header holds where you stand, the
  progress and every action.
- Players can import their own plan: the + (Import a plan) button in a plan's header opens a card
  that takes an Icy Veins talent calculator link, whose `#tc-` part holds one letter per point in pick order. `tools/fork/icyveins/calculator.txt`
  maps each class's letters to talents; `Talents/Import.lua` decodes a link and saves it per character.
- Gathering routes (`Core/Routes.lua`, `UI/Routes.lua`) are built in the game from Polestar's node spawn
  data (`Core/GatherData.lua`, read through `Gather.Spots`): no route is copied from a guide.
- The hub keeps seven sections on its top bar (Guides, Lookup, Dungeons, Talents, Characters, World,
  Options). A section that declares `group = "<key>"` in `UI.RegisterSection` lives inside another one:
  it is an entry in that section's sidebar and the top bar marks that section while it is open. Leveling
  pace sits in Characters, Gathering routes in World (with Rares), Import in Guides.
- `tools/fork/patches.lua` can also replace a whole file (`overwrite = true`): AzerothRoute owns
  `Talents/View.lua` that way (`tools/fork/files/Talents/View.lua`).
- Skins (`Theme/Skin*.lua`) own every look decision. The surfaces a module draws itself (chat,
  meters, unit frames, cast bar, guide progress bar, options header, target list) read the active
  skin's values with `Theme.ChromeLook("<surface>")`, which a skin declares in the `look` table it
  passes to `Theme.RegisterChrome`; a skin without a value gets the module's default. No module
  compares the skin with a skin's name, so a new skin is one file. `Tests/skin_branches_check.lua`
  fails on any module that does.
- Longer patch lists live beside it and are appended to it: `colour_workspace.lua`, `target_card.lua`,
  `skin_chrome.lua` (the hooks that let a registered skin paint its own chrome), `hub_groups.lua`
  (grouped hub sections), `settings_homes.lua` (the options window's layout: each setting a row on one page
  only, the page of what it is for, Questing, then Guide, Map, Discovery, Quality of Life; no Essentials
  tab, a look page's presets first on its first tab; Quality of Life's Experience & instances tab) and `boss_journal.lua` (a dungeon's Bosses tab laid out like the game's
  Dungeon Journal: the bosses listed on the left, the selected one on the right as a model to turn, with
  its quests and drops; a boss the client has not met is drawn once the server has told it about the boss;
  rares, events and optional ones are listed after the bosses under "Others"), `abandon_all.lua` (the
  quest log cleanup's Abandon all) and `dungeon_upgrades.lua` (the Dungeons hub's Upgrades for you: the
  dungeons of your level ranked by the gear upgrades their bosses drop for you, each item with its slot,
  boss, drop chance and gain) and `sell_advice.lua` (the Auction House side panel, docked outside the house on
  its right as Zygor's Auction Tools' is, following the game's own views: on a Sell view, What to sell, the
  bags' items worth more at auction than at a merchant, priced from the listings seen, the full scan or
  Auctionator's, the unpriced ones searched one at a time with Price my bags, each with the price's status
  against the 15-day history; an item nobody sells now (the newest full scan did not see it) but with a
  15-day history is priced at that history's high × 1.2 and judged against the merchant with it, marked as
  without competition; a click puts an item in the game's sell window with its count and price
  filled in (the lowest listing undercut, or the price you last posted it at, remembered per auction house),
  you press Post and the next item follows; right-click hides an item, per character, "Hidden (N)" shows
  them again; on a Buy view, the auction house buys list, a click searching the house; the footer runs the
  Full scan, with its progress and Stop scan, and says when the last one ran; its close button leaves a
  Side panel button on the house's edge) and
  `auction_buys.lua` (the auction house buys list, `/ar ah`: a won auction lowers what is left to buy of its
  item, counted once with the house's purchase event, and at 0 it leaves the list; an Add box takes items of
  your own, a Shift-clicked item, an item id or name with an optional count before it, "20 Silk Cloth", saved
  per character, listed after the guide's items as "Added by hand" with a button to remove them) and
  `auction_tooltip.lua` (auction prices on item tooltips: the lowest listing, the suggested price, the
  15-day low / typical / high with the price's status, cheap, normal, rising or expensive, how reliable that
  history is by the days kept, "History: N days" low (under 5, yellow), fair (under 10) or good (green), and
  how old the data is, yellow after 10 minutes and red after 2 hours; for an item nobody sells now, the
  suggested price from its history's high × 1.2 and "No competition"; nothing for bound items or items never priced), `auction_options.lua` (its switch in the settings),
  `coin_money.lua` (every price on screen, `ns.MoneyText`, written the game's way with its gold, silver and
  copper icons, `GetMoneyString`; the coin letters only where the client has none) and
  `auction_gaps_buy.lua` (the buy list moves on: the item searched, bought to the last of it, the next item
  left is searched at the open house, in the side panel's Buy mode or the list window; each row starts with
  its buy status against the 15-day history, Good price, Fair price, Rising or Better wait, in green, white,
  orange or red; the materials window and the list refresh once when a full scan ends).
- `luajit Tests/fork_patches_check.lua` checks every patch's text is in `addon/`; given the Polestar
  addons folder it also regenerates `addon/` into a temporary folder and fails on any file that differs,
  which catches an edit made straight in `addon/` with no patch behind it.

Left out of `addon/` (see THIRD_PARTY.md): Polestar's Doom arcade and the race guide parts (only
`Legs.lua`, made with Leffe's navigation maps under a permission given to Polestar's author). The
QuestDB, Codex and Experimental packs ship as Polestar ships them, QuestieDB-derived facts included
(decision D2); `--without-questie` leaves them out.

To update to a new Polestar release:

```bash
luajit Tests/fork_patches_check.lua "<path to the current Polestar addons folder>"
luajit tools/fork_polestar.lua "<path to the Polestar addons folder>"
luajit Tests/load_check.lua
```

The first line, against the Polestar release `addon/` was built from, confirms nothing was edited in
`addon/` without a patch before the update overwrites it.

## Checks

```bash
luajit Tests/fork_patches_check.lua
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

`odd/tasks/azerothroute-2-polestar-base.md` lists every user story (setup wizard, guide window,
navigation, Guide Center sections, quests, targeting, gear, themes, options, languages, AzerothRoute's
own additions) and the open decisions.

## License

AzerothRoute is free software under the GNU General Public License, version 3 only (LICENSE).
THIRD_PARTY.md lists Polestar and every other component and data source with its licence.
