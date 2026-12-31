# Experience Plus

A small add-on for WoW: Forever and TBC Anniversary that adds to the experience bar you already have.

On TBC Anniversary the game doesn't tell addons how much XP a quest gives, so the quest segment uses Questie's quest XP when Questie is installed. Without it, completed quests show as "XP unknown". Where Questie has no XP for a quest, the XP you got from an earlier turn-in on any of your characters is used instead, adjusted to your level and marked * in the tooltip.

**Quest segment.** XP from every quest in your log that's ready to turn in is drawn as a coloured segment (pastel mint by default) right after your current XP. Pick a preset or any colour in the options. Where it overlaps your rested XP, that part gets its own colour (soft teal by default) so rested stays visible. A spark marks where you'll land. If turning everything in would level you, the segment fills to the end and the glow quickens. Turn on "Only count tracked quests" to leave out quests you aren't tracking, or "Group quests by zone" to list them in the tooltip under their zone, with each zone's total.

**Quest log and tracker (WoW: Forever).** Each quest's XP shows beside its name in the quest log and the quest tracker, in your quest segment colour once it's ready to hand in. The yellow ? next to the quest log's settings button (also in that settings menu) filters the log to quests that are ready to hand in. Turn each part on or off under Options > AddOns > Experience Plus > Tooltip and quest log.

**Hand-in alert.** When your completed quests become enough to level up, a message and a soft ping tell you it's time to hand them in.

**Bar colours.** Change the colour of the XP bar itself and of rested XP. Until you do, Blizzard's own bar art is left untouched. Turn on "Hide bar dividers" to remove the lines that split the bar into 20 segments.

**Bar text.** Under Options > AddOns > Experience Plus, pick a ready-made layout on the main page, or choose what the text shows on the Bar Text page (current / max XP, percent, XP to level, time to level, XP/hr, completed quest XP, rested XP) and put each part on the left, in the centre or on the right. Parts in the same spot are joined with a |. The text shows when Blizzard's would: on hover, or always if the game's option to always show XP text is on. The default is Blizzard's own text, untouched.

**Tooltip, XP/hr and time to level.** Hover the bar for the XP you need, where your turn-ins land you (like "Level 54 + 30%"), time to level and your biggest completed quests. Hold Shift for everything: every quest, session XP/hr, time to level after turn-ins, and kills to level (an estimate at first, then the average of your last 15 kills, counting rested XP). Quests count towards XP/hr when you finish them, not when you hand them in, so a big hand-in doesn't throw off time to level.

**Outlevel warning (WoW: Forever).** Quests give full XP until you're more than 5 levels above them, then 80%, 60% and 50%. A quest that will drop when you next level up shows its XP in orange; hover it in the quest log to see what it drops to. The bar's tooltip adds up what your completed quests would lose.

**Questing stats.** `/xpp stats` opens a window with quests completed, gold from quests, XP earned, time played and XP per hour (session, level or all time), a time-per-level chart, where your XP came from, top zones, highlights and recent turn-ins, plus Levels, Zones and Quests tabs. Switch to any of your characters, or see all of them added together.

**Level-up summary.** When you level up, a message in your chat window (only you can see it) shows time played, kills, quests and XP per hour for the level you just finished.

**Dungeon run card.** When you leave a dungeon, a card pops up with the XP you got, a mini XP bar of where you went in and came out, your time, XP per hour, kills, quests and deaths, how the run compares with the rest of your session, and a new best when you beat your XP/hr there. Dying and running back, a /reload or a quick relog don't end the run. `/xpp dungeon` shows your last run again. Choose pop-up, chat, both or off under Options > AddOns > Experience Plus > Dungeon summary.

**Data broker feed.** Experience Plus shows up on Titan Panel, ElvUI's data texts, Bazooka, ChocolateBar and any other data broker display. Choose what it shows under Options > AddOns > Experience Plus > Other (percent and time to level by default). Hover it for the full tooltip, click for your questing stats, right-click for options.

The session survives /reload and short logouts (under 15 minutes). Shift-Right-Click the bar to reset it.

## Languages

English, German, French, Spanish (Spain and Latin America), Russian and Brazilian Portuguese, picked automatically from your game's language. Translations live in the `Locales` folder; anything missing shows in English.

## Install

Copy the `ExperiencePlus` folder into your game's `Interface/AddOns` folder: `_forever_` (or `_classic_beta_` for the Forever beta), or `_anniversary_` for TBC Anniversary.

## Commands

- `/xpp` - options (also under Options > AddOns > Experience Plus)
- `/xpp stats` - open your questing stats
- `/xpp dungeon` - show your last dungeon run again
- `/xpp report` - print XP to level, quest XP, XP/hr, ETA and kills to level to chat
- `/xpp reset` - reset the XP/hr session
- `/xpp color` - pick the quest segment colour
- `/xpp color overlap` - pick the rested overlap colour
- `/xpp color xp` / `/xpp color restedxp` - pick the XP bar / rested XP colour
- `/xpp color blizzard` - put the bar colours back to Blizzard's
- `/xpp standalone` - use Experience Plus's own bar (for UI replacements that hide Blizzard's; not needed for Bartender4 or Dominos, which are supported directly)
- `/xpp lock` / `/xpp unlock` - move the standalone bar (Alt-drag always works)
