# Experience Plus

**See how close your turn-ins get you.**

**[Download Experience Plus on CurseForge](https://www.curseforge.com/wow/addons/experience-plus)**

Experience Plus is a World of Warcraft: Forever addon that adds the XP waiting in your completed quests to the experience bar you already have, so you can see where you'll land before you hand anything in. It also works on TBC Anniversary.

![Completed quest XP on the experience bar](media/1-experience-plus.png)

## Features

- **Quest XP on the bar:** a coloured segment for everything your finished quests will give you, with rested XP still visible
- **Where you'll land:** if your quests are enough to level, it tells you how far past, like "Level 54 + 30%"
- **A tooltip that gets to the point:** XP needed, time to level and your biggest quests. Hold Shift for the rest
- **Steady XP per hour:** quests count when you finish them, so a big hand-in doesn't throw off time to level
- **Quest log and tracker:** each quest's XP beside its name, and a button that shows only the quests ready to hand in (Forever)
- **Dungeon card:** your time, XP, XP per hour and deaths when you leave, compared with the rest of your session
- **Outlevel warning:** quests that will give less XP after your next level show in orange (Forever)
- **Questing stats:** time per level, where your XP came from, XP per hour by zone, gold and recent turn-ins, for every character
- **Bar text and colours:** ready-made layouts, or place each part yourself
- **Languages:** English, German, French, Spanish, Russian and Brazilian Portuguese

Works with Bartender4, Dominos, Titan Panel, ElvUI data texts and other data broker displays.

![Quest XP in the quest log](media/3-quest-log.png)

![The dungeon card](media/4-dungeon-card.png)

## Installing

1. Install [Experience Plus from CurseForge](https://www.curseforge.com/wow/addons/experience-plus). The CurseForge app keeps it up to date for you. If you download the zip there instead, copy its `ExperiencePlus` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Fully restart the game. `/reload` doesn't pick up new files.
3. Hover your experience bar, or type `/xpp` for the options.

## Commands

| Command | What it does |
| --- | --- |
| `/xpp` | open the options |
| `/xpp stats` | open your questing stats |
| `/xpp dungeon` | show your last dungeon run again |
| `/xpp report` | print XP to level, quest XP, XP per hour and kills to level in chat |
| `/xpp reset` | start a fresh XP per hour session |
| `/xpp color` | pick the quest segment's colour |
| `/xpp standalone` | turn Experience Plus's own bar on or off |
| `/xpp help` | list the commands |

## Game versions

Built for World of Warcraft: Forever, where quest XP comes straight from the game. TBC Anniversary doesn't tell addons how much XP a quest gives, so the quest segment needs [Questie](https://www.curseforge.com/wow/addons/questie) there. The TOC also lists current retail, but it gets much less testing.

## Reporting a bug

Open an issue and say what went wrong, which game you're playing, and which bar or quest addons you use.

## The code

The addon is in `ExperiencePlus/`:

| File | What's in it |
| --- | --- |
| `Core.lua` | completed quests, XP per hour, kills to level and level-ups |
| `Bar.lua`, `BarText.lua` | the quest segment, tooltip, colours, bar text, and Bartender4 and Dominos support |
| `QuestLog.lua` | quest XP in the quest log and tracker, and the completed quests button |
| `Dungeon.lua`, `RunCard.lua` | dungeon runs and their card |
| `Stats.lua`, `StatsUI.lua` | the questing stats and their window |
| `Options.lua`, `Broker.lua` | the options, commands and data broker feed |
| `Locales/` | translations, written by `tools/translate.py` from `tools/translations/` |
| `Libs/` | LibStub, CallbackHandler and LibDataBroker, by their own authors |

The tests run the addon's real code against a small stand-in for the game, in every language:

```
pip install lupa
python3 test/run.py
```

[Changelog](CHANGELOG.md)
