# Loot Vacuum (REDscript)

Vacuum up the loot around V without opening every crate and searching every body. Vacuum once with a hotkey, let the robot vacuum pick things up while you walk, or have bodies looted right after a kill. Written from scratch in [REDscript](https://github.com/jac3km4/redscript) and configured in the game's [Mod Settings](https://github.com/jackhumbert/mod_settings) menu.

---

## Features

- One hotkey vacuums up everything in range once.
- The robot vacuum picks up loot in range while you move and pauses in the situations you choose.
- Every body the game credits to V, also through quickhacks, grenades or damage over time, is looted right after the kill or non-lethal takedown, together with the weapon it dropped, even without the robot vacuum. Range, walls and view and pause situations don't apply, and a kill is never dropped while it waits.
- Each source type, each item group, every protection for quests, side activities and special containers, walls and view, height, carry capacity and more can be set on their own.
- Only kills, the hotkey and containers entering or leaving the world start any work. Apart from the optional info panel, the robot vacuum is the only part that repeats, and it stops in menus and loading screens.
- Gear up to a chosen quality can be sold or disassembled right when it is vacuumed up, and junk can be sold the same way.
- Gear can be kept as one copy of each item, the best one, counting the inventory and the stash. Weapons that can be dual wielded are kept twice once V has the perk.
- Food, drinks and alcohol can be turned into one stack of your choice, for example water, as long as they have exactly the same effect.
- Optional inventory tools apply the vacuuming rules to items already in the inventory, take the quest flag off items whose quest is done, so they can be sold or stored, clean up empty stacks left by older versions and reroll the skin of the drawn weapon. Each has its own key and only runs when turned on.
- By default, quest containers, sources with quest markers and sources near objectives and side activities stay untouched, iconic items are left where they are, nothing is taken from other floors or from behind walls, and V never becomes overencumbered.

## HUD

**Widget**
- A small label shows whether the robot vacuum is **ON**, **PAUSED** because a situation holds it back, or **OFF**.
- After vacuuming, the number of items vacuumed up appears next to it for a moment.
- Visibility (always, only with robot vacuum, only when vacuuming, or following another HUD element), position, size, opacity and colors can be set.
- When following an element, the widget only shows while that element is visible. This works with the minimap, health bar, stamina bar, quest tracker, weapon and ammo, action buttons and crouch indicator, and helps with HUD mods such as **LHUD** that hide some elements depending on the situation.
- Fades in over 0.4 seconds.

**Info panel**
- Status shows the robot vacuum and what pauses it, waiting bodies, the tracked quest, nearby map markers and objectives, range and height, the carry weight and how much of the stash is known.
- Target appears while the crosshair rests on a source and lists the source type and distance, every check with its result, and for each item whether it would be kept, sold, disassembled, upgraded, converted or left behind and why.
- Totals since loading that only count up, for items vacuumed, sold, disassembled, converted, upgraded and left behind, skipped sources with their reasons and the farthest distances. Reset Counters sets them back to zero.
- A history of recent runs. The newest is shown by default, Previous Run and Next Run browse through the stored ones, and the panel stays on the chosen run while new ones come in. Runs without any result are not stored.
- It can stay on all the time or be opened with its own key only when needed.
- Meant for testing and troubleshooting. It costs noticeably more performance, because it updates ten times per second and keeps checking the source under the crosshair, so it is best left off during normal play.

## Usage

- Press **Home** to vacuum once.
- Press **Insert** to turn the robot vacuum on or off.
- Bodies are looted after a kill without pressing anything.

### Hotkeys

| Action | Default |
| --- | --- |
| Vacuum Once | Home |
| Toggle Robot Vacuum | Insert |
| Clean Up Key | Num Del |
| Remove Key | Num 0 |
| Apply Key | Num 1 |
| Reroll Key | Num 2 |
| Info Panel Key | Num / |
| Previous Run | Num - |
| Next Run | Num + |
| Reset Counters | Num * |

Keys can be changed in the Mod Settings. Vacuum Once and Toggle Robot Vacuum are under **General**, the Clean Up Key, the Remove Key, the Apply Key and the Reroll Key under **Inventory Tools** and the keys for opening the info panel, browsing runs and resetting counters under **Info Panel**. The Clean Up Key only works while Clean Up Empty Stacks is on, the Remove Key only while Remove Quest Flags is on, the Apply Key only while Apply Rules To Inventory is on, the Reroll Key only while Reroll Weapon Skin is on and the Info Panel Key only while Open With Key is on.

### Settings

All settings are found in the game under **Mod Settings > Loot Vacuum**.

| General | Default |
| --- | --- |
| Enabled | on |
| Vacuum Once | Home |
| Toggle Robot Vacuum | Insert |
| Delay After Menus | 2 seconds |

| Suction Range | Default |
| --- | --- |
| Range | 20 meters |
| Limit Height | on |
| &nbsp;&nbsp;&nbsp;&nbsp;Height | 3 meters |
| Walls And View | Not Through Walls |
| &nbsp;&nbsp;&nbsp;&nbsp;Check Walls From | 1 meter |
| Nearest First | on |
| Respect Carry Capacity | on |

| Vacuum After Kill | Default |
| --- | --- |
| Vacuum After Kill | on |
| Vacuum After Takedown | on |
| Only Own Kills | on |
| Delay After Kill | 0.5 seconds |
| Vacuum Drops Near The Body | on |

| Robot Vacuum | Default |
| --- | --- |
| Robot Vacuum After Loading | Off |
| Interval | 0.3 seconds |
| Sources Per Run | 10 |
| Recheck After | 2 seconds |
| Turn Off Robot Vacuum In Menus | off |

| Robot Vacuum Pause | Default |
| --- | --- |
| Vacuum Once Follows Situations | off |
| Pause In Combat | on |
| Pause In Vehicles | on |
| Pause In Scenes | on |
| Pause During Dialog Choices | on |
| Pause While Using Devices | on |
| Pause While Seated Or Leaning | on |
| Pause In Cover | off |
| Pause While Carrying A Body | off |
| Pause With Weapon Drawn | off |
| Pause While Crouching | off |
| Pause While Hacking | off |
| Pause As Johnny | on |

| Sources | Default |
| --- | --- |
| Items On The Ground | on |
| Loot Bags | on |
| Containers | on |
| Shard Cases And Single Containers | on |
| Dead Bodies | on |
| Knocked Out Bodies | on |
| Crowd Bodies | off |

| Source Protection | Default |
| --- | --- |
| Protect Quest Containers | on |
| Protect Sources With Quest Items | on |
| Protect Next To Quest Items | 1 meter |
| Protect Sources With Quest Markers | on |
| Protect Near Quest Markers | 1.5 meters |
| Protect Active Objectives | 1.5 meters |
| Protect Side Activities | 1.5 meters |
| Protect Airdrops | on |
| Protect Illegal Containers | off |
| Protect Locked Containers | on |
| Protect Disabled Containers | on |

| Items: Gear | Default |
| --- | --- |
| Weapons | on |
| Weapon Mods | on |
| Clothing | on |
| Cyberware | on |
| Quickhacks | on |

| Items: Combat And Consumables | Default |
| --- | --- |
| Ammo | on |
| Grenades | on |
| Healing Items | on |
| Food And Drinks | on |
| Alcohol | on |

| Items: Crafting And Other | Default |
| --- | --- |
| Crafting Components | on |
| Recipes | on |
| Skill Books | on |
| Keycards | on |
| Junk | on |
| Money | on |
| Other Items | on |

| Items: Shards | Default |
| --- | --- |
| Shards And Readables | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Read Shards Right Away | off |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Show Shard Text | on |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Skip Read Shards | on |

| Item Rules | Default |
| --- | --- |
| Quest Items | off |
| Vacuum Iconic | Never |
| Illegal Items | on |
| Skip Hidden Items | on |
| Include Equipped Items | off |

| Minimum Quality | Default |
| --- | --- |
| Weapons | Any |
| Weapon Mods | Any |
| Clothing | Any |
| Cyberware | Any |
| Quickhacks | Any |
| Crafting Components | Any |

| Upgrades | Default |
| --- | --- |
| Weapons | Off |
| Weapon Mods | Off |
| Clothing | Off |
| Cyberware | Off |
| Quickhacks | Off |

| Convert | Default |
| --- | --- |
| Drinks | Off |
| Food | Off |
| Alcohol | Off |

| Keep | Default |
| --- | --- |
| Weapons | Never |
| &nbsp;&nbsp;&nbsp;&nbsp;Only One Of Each | off |
| Weapon Mods | Never |
| &nbsp;&nbsp;&nbsp;&nbsp;Only One Of Each | off |
| Clothing | Never |
| &nbsp;&nbsp;&nbsp;&nbsp;Only One Of Each | off |
| Cyberware | Never |
| &nbsp;&nbsp;&nbsp;&nbsp;Only One Of Each | off |
| Quickhacks | Never |
| &nbsp;&nbsp;&nbsp;&nbsp;Only One Of Each | off |
| Food And Drinks | off |
| Alcohol | off |
| Junk | off |

| Disassemble | Default |
| --- | --- |
| Weapons | Never |
| Weapon Mods | Never |
| Clothing | Never |
| Cyberware | Never |
| Quickhacks | Never |
| Junk | off |

| Sell | Default |
| --- | --- |
| Weapons | Never |
| Weapon Mods | Never |
| Clothing | Never |
| Cyberware | Never |
| Quickhacks | Never |
| Food And Drinks | off |
| Alcohol | off |
| Junk | off |

| Rule Order | Default |
| --- | --- |
| Weapons | Keep > Disassemble > Sell |
| Weapon Mods | Keep > Disassemble > Sell |
| Clothing | Keep > Disassemble > Sell |
| Cyberware | Keep > Disassemble > Sell |
| Quickhacks | Keep > Disassemble > Sell |
| Food And Drinks | Keep > Sell |
| Alcohol | Keep > Sell |
| Junk | Keep > Disassemble > Sell |

| Mark As Seen | Default |
| --- | --- |
| Weapons | Never |
| Weapon Mods | Never |
| Clothing | Never |
| Cyberware | Never |
| Quickhacks | Never |
| Ammo | off |
| Grenades | off |
| Healing Items | off |
| Food And Drinks | off |
| Alcohol | off |
| Recipes | off |
| Skill Books | off |
| Keycards | off |
| Junk | off |
| Other Items | off |
| Iconic Items | off |
| Quest Items | off |

| After Vacuuming | Default |
| --- | --- |
| Open Containers | on |
| Loot Sound | on |
| Fewer Autosaves | off |

| Inventory Tools | Default |
| --- | --- |
| Clean Up Empty Stacks | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Clean Up Key | Num Del |
| Remove Quest Flags | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Applies To | Weapons And Clothing |
| &nbsp;&nbsp;&nbsp;&nbsp;Keep Important Items Flagged | on |
| &nbsp;&nbsp;&nbsp;&nbsp;Remove Key | Num 0 |
| Apply Rules To Inventory | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Apply Key | Num 1 |
| Reroll Weapon Skin | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Reroll Key | Num 2 |

| Widget | Default |
| --- | --- |
| Show Widget | on |
| Visibility | Only With Robot Vacuum |
| &nbsp;&nbsp;&nbsp;&nbsp;Followed HUD Element | Action Buttons |
| Position | Bottom Left |
| Horizontal Distance | 92 pixels |
| Vertical Distance | 132 pixels |
| Size | 60 percent |
| Opacity | 80 percent |
| Color Robot Vacuum On | Cyan |
| Color Paused | Yellow |
| Color Robot Vacuum Off | Gray |
| Color Items Vacuumed | Green |

| Notifications | Default |
| --- | --- |
| After Vacuum Once | off |
| After Robot Vacuum And Kills | off |
| Robot Vacuum On And Off | on |
| Carry Capacity Reached | on |
| Show Error Messages | on |

| Info Panel | Default |
| --- | --- |
| Always Show Info Panel | off |
| Open With Key | off |
| &nbsp;&nbsp;&nbsp;&nbsp;Info Panel Key | Num / |
| Previous Run | Num - |
| Next Run | Num + |
| Reset Counters | Num * |
| Position | Center Left |
| Horizontal Distance | 76 pixels |
| Vertical Distance | 0 pixels |
| Size | 100 percent |
| Opacity | 90 percent |
| Stored Runs | 20 |

Pause situations only apply to the robot vacuum. Vacuum after kill never pauses. Upgrades never change iconic or quest items and never downgrade anything. Items are upgraded and converted first, then Rule Order decides between keeping, disassembling and selling, based on the quality after the upgrade. Selling pays the price shown in the inventory without a vendor, and iconic and quest items are never sold or disassembled. Shards that were read before are always marked as seen. Menus, photo mode, braindances and cyberspace always pause looting.

## Requirements

- [REDscript](https://github.com/jac3km4/redscript)
- [ArchiveXL](https://github.com/psiberx/cp2077-archive-xl)
- [Codeware](https://github.com/psiberx/cp2077-codeware)
- [Input Loader](https://github.com/jackhumbert/cyberpunk2077-input-loader)
- [Mod Settings](https://github.com/jackhumbert/mod_settings)

## Installation

1. Install all requirements listed above.
2. Extract the `archive` and `r6` folders into your game directory.
3. Launch the game.

## Translations

In German the mod is called Loot-Sauger, and the vacuum wordplay is carried over into every language. The texts follow the game language. Each language has its own file in [`localization/`](localization/), and every game language has one. Apart from English and German, the translations were made with Claude AI and have not been checked by native speakers yet. Missing texts fall back to English.

| Language | File | Translated by |
| --- | --- | --- |
| English | `en-us` | Author |
| Arabic | `ar-ar` | Claude AI, not checked by native speakers yet |
| Chinese (Simplified) | `zh-cn` | Claude AI, not checked by native speakers yet |
| Chinese (Traditional) | `zh-tw` | Claude AI, not checked by native speakers yet |
| Czech | `cz-cz` | Claude AI, not checked by native speakers yet |
| French | `fr-fr` | Claude AI, not checked by native speakers yet |
| German | `de-de` | Author |
| Hungarian | `hu-hu` | Claude AI, not checked by native speakers yet |
| Italian | `it-it` | Claude AI, not checked by native speakers yet |
| Japanese | `jp-jp` | Claude AI, not checked by native speakers yet |
| Korean | `kr-kr` | Claude AI, not checked by native speakers yet |
| Polish | `pl-pl` | Claude AI, not checked by native speakers yet |
| Portuguese (Brazil) | `pt-br` | Claude AI, not checked by native speakers yet |
| Russian | `ru-ru` | Claude AI, not checked by native speakers yet |
| Spanish (Latin America) | `es-mx` | Claude AI, not checked by native speakers yet |
| Spanish (Spain) | `es-es` | Claude AI, not checked by native speakers yet |
| Thai | `th-th` | Claude AI, not checked by native speakers yet |
| Turkish | `tr-tr` | Claude AI, not checked by native speakers yet |
| Ukrainian | `ua-ua` | Claude AI, not checked by native speakers yet |

**Contributing**

Every translation can be improved. Open the file of your language in [`localization/`](localization/), fix the texts and keep the keys. Keep `{count}` as it is, it is replaced by a number. You can test it in game after building the archive as described in [Building](#building). Feel free to send me the file or open a pull request.

The game languages are `ar-ar`, `cz-cz`, `de-de`, `en-us`, `es-es`, `es-mx`, `fr-fr`, `hu-hu`, `it-it`, `jp-jp`, `kr-kr`, `pl-pl`, `pt-br`, `ru-ru`, `th-th`, `tr-tr`, `ua-ua`, `zh-cn`, `zh-tw`.

## Building

The repository holds everything needed to rebuild the mod. Only the archive is generated. The scripts are used as they are.

### Repository layout

| Path | Content |
| --- | --- |
| `src/r6/scripts/LootVacuum/` | [REDscript](https://github.com/jac3km4/redscript) sources, installed as they are. |
| `src/r6/input/LootVacuum.xml` | [Input Loader](https://github.com/jackhumbert/cyberpunk2077-input-loader) hotkey definitions, installed as it is. |
| `src/archive/pc/mod/LootVacuum.archive` | Texts, generated by the build script. |
| `src/archive/pc/mod/LootVacuum.archive.xl` | Generated by the build script, registers the texts with [ArchiveXL](https://github.com/psiberx/cp2077-archive-xl). |
| `localization/*.json` | All texts, one file per language. |
| `tools/build_archive.py` | Generates the archive and the `.xl` file. |

### Prerequisites

1. Python 3.10 or newer. Check with `python3 --version` (Windows: `py --version`).
2. WolvenKit console, the command line edition of [WolvenKit](https://github.com/WolvenKit/WolvenKit). Tested with 9.1.1.
   - In the [WolvenKit releases](https://github.com/WolvenKit/WolvenKit/releases), pick the download whose name starts with `WolvenKit.Console`, not the WolvenKit app. Unpack it into any folder, for example `C:\Tools\WolvenKit.Console` or `~/Tools/WolvenKit.Console`.
   - The folder contains `WolvenKit.CLI.exe` (Windows), `WolvenKit.CLI.dll` (any system, started through `dotnet`) and, depending on the release, `WolvenKit.CLI` (Linux).
   - It needs the **.NET runtime** the release was built for (9.1.1: .NET 10). Check with `dotnet --list-runtimes`, which must list a line `Microsoft.NETCore.App 10.x`. Otherwise install it from [dot.net](https://dotnet.microsoft.com/download).
   - The game itself is not needed for building.

### Telling the script where WolvenKit is

`tools/build_archive.py` accepts each of these, either as its argument or in the environment variable `WOLVENKIT_CLI`.

- the WolvenKit console **folder**, from which the script picks `WolvenKit.CLI.exe` on Windows, `WolvenKit.CLI` elsewhere, and falls back to `WolvenKit.CLI.dll`,
- `WolvenKit.CLI.exe` or `WolvenKit.CLI` directly,
- `WolvenKit.CLI.dll`, which runs through the `dotnet` command (useful on Linux and macOS when no native executable is included or it does not start).

On Linux, the native executable may lose its executable flag when unpacked. The script then tells you to run `chmod +x <path>/WolvenKit.CLI`.

### Building the archive

Run the script from anywhere. All paths are resolved relative to the repository.

On Linux and macOS
```
python3 tools/build_archive.py ~/Tools/WolvenKit.Console
```

On Windows, in PowerShell or the Command Prompt
```
py tools\build_archive.py C:\Tools\WolvenKit.Console
```

With the environment variable set once, the argument can be left out.
```
export WOLVENKIT_CLI=~/Tools/WolvenKit.Console      # Linux and macOS
setx WOLVENKIT_CLI C:\Tools\WolvenKit.Console       # Windows, takes effect in new terminals
python3 tools/build_archive.py
```

The script then works in three steps.

1. It reads `localization/*.json`, checks that every text key used in `src/r6/scripts` exists in `en-us.json` and stops otherwise, and warns about unused keys.
2. It converts the texts into game resources with WolvenKit and packs them into `src/archive/pc/mod/LootVacuum.archive`.
3. It writes `src/archive/pc/mod/LootVacuum.archive.xl` with one line per language file.

A successful run ends with `written .../LootVacuum.archive and .../LootVacuum.archive.xl`. WolvenKit prints a warning `Oodle couldn't be loaded` for each conversion. It can be ignored, because archives built with it work in game. `python3 tools/build_archive.py --help` lists the options.

### Testing in game

Copy the contents of `src` into the game directory, so that `src/archive` and `src/r6` merge with the game's `archive` and `r6` folders. After deleting or renaming a script, remove the old file from `<GameDir>\r6\scripts\LootVacuum` as well. Compile errors are listed in `<GameDir>\r6\logs\redscript_rCURRENT.log`.

Turn on the info panel while testing. It shows for every run how many sources were skipped and why, and aiming at a source shows each check and the decision for every item before anything is vacuumed.

### Making changes

- To change texts, edit `localization/en-us.json` and rebuild. Scripts reference texts only by key, through `GetLocalizedTextByKey(n"LootVacuum-...")` and the `@runtimeProperty` attributes in `Config.reds`. A new key needs an entry in `en-us.json`, or the build stops.
- Each setting is a field with `@runtimeProperty` attributes in `Config.reds`, with its name and description under `LootVacuum-Setting-<field>` and `LootVacuum-Setting-<field>-Description`.
- For item groups, `LootVacuumLooter.GetGroup` in `Looter.reds` sorts items by tag and by the prefix of their item type, so item types added by game patches still land in a group. A new group needs a value in `LootVacuumItemGroup`, a case in `IsGroupEnabled` and a setting.
- A key binding property in `Config.reds` must have the same name as the `overridableUI` attribute of its button in `src/r6/input/LootVacuum.xml`.

## Troubleshooting

When reporting an issue, please include the following.

- Game version and mod version.
- What you tried to loot and what happened. A screenshot with the info panel on helps a lot.
- These log files
  ```
  <GameDir>\r6\logs\redscript_rCURRENT.log
  <GameDir>\red4ext\logs\input_loader.log
  ```

## Notes

- Items are moved straight into the inventory, without the pick-up animation.
- Heavy weapons that V can only carry in the hands, such as the HMG, are never vacuumed up.
- Shards and readables are off by default. When turned on, they can be read right away, so their text is added to the journal as if you had read them yourself.
- Upgrades are experimental. A raised quality alone doesn't make an item better, even when it shows as legendary, so the mod first looks for the game's own version of the item in the target quality and swaps it in. Only without one is the quality raised, one step lower if a value would get lost. Some items still stay below what they could reach, so this needs more work.
- Quest items and quest containers are left alone by default, since some quests only move on when you pick things up yourself.
- Do not use it together with other mods that loot automatically. Both would take the same items.
- [Mod Settings](https://github.com/jackhumbert/mod_settings) only saves values you changed, in `<GameDir>\red4ext\plugins\mod_settings\user.ini`. Those stay even when a new version changes a default. If something doesn't match this description, reset the settings page to its defaults.
