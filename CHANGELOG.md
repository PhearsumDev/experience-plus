# Experience Plus changelog

## 1.22.0

- **Outlevel warning (WoW: Forever).** Quests give less XP once you're more than 5 levels above them. Any quest that will drop when you next level up now shows its XP in orange in the quest log and tracker, and hovering it in the log shows what it drops to. The bar's tooltip adds up how much your completed quests would lose, so you know what to hand in before you level. You can turn it off under Tooltip and quest log
- **XP per hour by zone.** The Zones tab in your questing stats now shows how fast you earned XP in each zone. Quests count in the zone you finished them in, not where you handed them in. It starts counting from this version, and a zone shows its rate after 10 minutes there

## 1.21.1

- **A shorter tooltip.** XP needed, where your turn-ins land you, time to level, and your five biggest completed quests. Hold Shift to see everything, or turn on "Always full tooltip" to keep it the way it was
- **See past the level.** When your completed quests are enough to level, the tooltip shows where you'll end up, like "Level 54 + 30%". The Completed quest XP bar text shows it too
- **Steadier time to level.** A quest now counts towards XP per hour when you finish it, not when you hand it in, so handing in a pile of quests no longer makes time to level far too short for the next 15 minutes. Quests you finished before logging in aren't counted
- **Simpler options.** The main page now has six options, with the rest on their own pages: Bar and colours, Bar Text, Tooltip and quest log, and Other. Your settings are kept
- **Bar text layouts.** Pick a ready-made layout (Blizzard's, Percent, Leveling, Quests or Everything), or place each part yourself as before
- **Fairer dungeon card.** Quests you finish inside a dungeon now count towards that run's XP per hour, even though you hand them in later, and the card shows how much XP is still waiting in them. "The rest of your session" is measured the same way and leaves out your other dungeon runs. Your best XP/hr for each dungeon carries over
- Fixed completed quest XP disappearing from the bar when you had three or more completed quests that all gave the same XP. On WoW: Forever this could also show a message asking you to install Questie, which Forever doesn't need
- Rested kills in a group or raid are now read properly, so they no longer push up your XP per kill. In Russian, some group kills weren't counted at all
- Tidied up the questing stats window: long quest names no longer run over their labels, large amounts of gold stay in their box, times on the chart aren't cut off, and the character list fits long realm names
- The completed quests filter in the quest log now uses the same check as the bar, so both agree on which quests are ready to hand in
- Experience Plus no longer changes any of Polestar's settings. If you use Polestar and its quest XP went missing from the XP bar, turn it back on under Polestar options > Quality of Life > Leveling > Completed quest XP
- Fixed a few pieces of text that stayed in English in other languages

## 1.20.0

- New: **dungeon run card**. When you leave a dungeon, a card pops up with the dungeon's name, the XP you got counting up, a mini XP bar showing where you went in and came out, and your time, XP per hour, kills, quests and deaths. It also tells you how the run compares with the rest of your session ("1.8x faster") and when you've set a new best XP/hr for that dungeon. Drag it anywhere, and it fades by itself after 30 seconds
- Dying and running back, a /reload or a quick relog don't end the run
- Type `/xpp dungeon` to see your last run again. Under Options > AddOns > Experience Plus > Dungeon summary you can have it as a pop-up (the default), a line in chat, both, or off
- New: **data broker feed** for Titan Panel, ElvUI data texts, Bazooka, ChocolateBar and other data broker displays. Choose what it shows under Options > AddOns > Experience Plus > Other: percent and time to level (the default), percent, current / max XP, XP to level, time to level, XP per hour or completed quest XP. Hover it for the full tooltip, click for your questing stats, right-click for options

## 1.19.0

- New bar text options: **Time to level** (like "1h 23m to level") and **XP per hour** (like "12,000 XP/hr"). Both are off by default. Find them under Options > AddOns > Experience Plus > Bar Text, and put them left, centre or right like the others
- Both use the same XP/hr as the tooltip and keep ticking between kills. They stay hidden until you've earned some XP this session

## 1.18.0

- New: **translations**. Experience Plus now speaks German, French, Spanish (Spain and Latin America), Russian and Brazilian Portuguese, picked automatically from your game's language. Everything is translated: the tooltip, bar text, options, chat messages, the quest log and the stats window
- Game terms follow each language's own client (EP, EXP, PE, опыт) so they match what the game shows you
- Times, dates, percentages and gold amounts use your language's own format
- Fixed kills, rested bonus, quest XP and exploration XP not being recognised in some languages, most noticeably Russian, where the game's messages are worded and ordered differently
- Translation corrections are welcome in the comments

## 1.17.1

- Fixed clicking a quest in the quest log's search results doing nothing. While a search was active, the quest log was being rebuilt every frame, so clicks never landed. The quest names also crept down the list if you kept clicking
- The completed quests button now gets its room from the "Quests: 12/40" box instead of the search box

## 1.17.0

- New option: **Group quests by zone**. Off by default. Turn it on and the tooltip lists your completed quests under the zone they belong to, with each zone's quest count and total XP, biggest first, so you can plan where to hand them in
- The "Alert when quests will level you" option is now called **Hand-in alert**, so its name fits in the options

## 1.16.0

- New: **quest XP in the quest log**. Each quest shows how much XP it gives beside its name, so you can see which ones are worth doing. Quests that are ready to hand in are shown in your quest segment colour
- New: **quest XP in the quest tracker**, beside the name of each tracked quest when there's room for it on the line
- New: **completed quests filter**. Click the yellow ? next to the quest log's settings button to show only quests that are ready to hand in. Click it again to show everything. It's also in the settings button's menu, and it remembers your choice
- All three are for WoW: Forever, and each can be turned off under Options > AddOns > Experience Plus > Quest Log
- The quest log's search box is a little narrower, to make room for the new button

## 1.15.0

- New: **Bartender4 support**. Bartender hides Blizzard's experience bar and builds its own, so Experience Plus now finds Bartender's XP bar too. The completed quest segment, tooltip, bar text options, bar colours and Hide bar dividers all work on it
- Bartender has its own "Show Completed Quest XP" option (off by default). If it's on, you get a one-time chat message saying your quest XP shows twice and where to turn Bartender's off
- No change without Bartender

## 1.14.2

- New: **Bar text options**. Choose what the experience bar's text shows: current / max XP, percent through the level, XP to level, completed quest XP and rested XP
- Put each one on the left, in the centre or on the right of the bar, or turn it off. Parts in the same spot are joined with a |
- The text shows when Blizzard's would: on hover, or all the time if the game's option to always show XP text is on
- The default is Blizzard's own text, untouched, so nothing changes until you pick something
- The standalone bar now has text too, on hover, using the same choices
- Dominos' bar keeps its own text settings
- Bar text on the left and right now sits further in from the ends, so Blizzard's end caps no longer cover it
- Bar text now sits 1 pixel lower, centred in the bar

## 1.13.0

- New: **XP to level** in the tooltip. A "To Level" section shows the XP you still need as a number and a percentage of the level (for example 9,000 (90%)), and what's left after you hand in your completed quests
- `/xpp report` now starts with the same line

## 1.12.0

- New: **Dominos support**. If you use Dominos' experience bar, the completed quest segment, rested overlap and glow now show on it, and its tooltip includes the Experience Plus breakdown (completed quests, XP per hour, time and kills to level)
- With Dominos' tooltip turned off, hovering the bar shows the Experience Plus tooltip on its own
- When you switch Dominos' bar to reputation or gold, the segment hides until you switch back to XP
- Dominos' own XP and rested colours, segments and spacing are left to Dominos' settings. To get rid of the dividers there, set the bar to 1 segment in Dominos
- No change without Dominos

## 1.11.0

- New option: **Hide bar dividers**. Off by default. Turn it on to remove the vertical lines that split the experience bar into 20 segments, for one smooth bar
- A reputation bar shown in the same place loses its lines too, since the game draws them for both
- The standalone bar follows the same option
- The "Experience Bar Colours" section of the options is now just "Experience Bar"

## 1.10.1

- Forever: quest XP now comes straight from the game, so Forever's own new quests show their XP
- Safety check: if the game ever reports the same XP for every quest, Experience Plus ignores those numbers and uses what you got from earlier turn-ins instead
- Forever: the tooltip no longer shows your XP twice
- Completed quests with no known XP are now always listed as "XP unknown", never left out

## 1.10.0

- New: **learned quest XP**. Every quest you hand in is remembered, with the XP it gave, across all your characters. When a quest's XP isn't otherwise known, Experience Plus uses what you got for it before
- If you're now a different level, the learned XP is adjusted the same way the game scales quest XP (it drops once the quest turns grey for you)
- Learned values are marked with * in the tooltip
- Turn-ins already recorded by the stats window (1.8 and later) count straight away

## 1.9.1

- The character switch in the stats window now shows a proper arrow instead of a box

## 1.9.0

- New: **character switch** in the stats window. See any of your characters' stats, or **All characters** added together
- All characters: the chart shows time played per character, and highlights, recent turn-ins and the tabs show whose each entry is
- Stats are now saved for your whole account, so every character can see the others. Stats recorded with 1.8 move across automatically
- An alt's stats are as of when you last played them. "This level" is the level they were on, and "Session" is only for the character you're logged in on

## 1.8.1

- The note at the bottom of the stats window no longer gets cut off

## 1.8.0

- New: **questing stats window**. Type `/xpp stats` to open it
- **Overview**: quests completed (every quest the character has ever finished), gold from quests, XP earned, time played and average XP per hour, for this session, this level or all time
- **Time per level** chart, with your fastest level highlighted
- **Where your XP came from**: quests, kills and exploration, plus kills and rested bonus XP
- **Top zones**, **highlights** (most valuable quest, richest quest, fastest and slowest level, most quests in a day) and **recent turn-ins**
- **Levels**, **Zones** and **Quests** tabs with the full lists (your last 100 turn-ins)
- Stats are recorded per character from when you install this version. "Quests completed" is the exception: it comes from the game, so it covers everything the character has ever done

## 1.7.2

- The tooltip note under quests with unknown XP now says "this quest" when there's only one

## 1.7.1

- TBC Anniversary: quest XP now comes from Questie only. The game's own quest XP turned out to be unreliable there, giving wrong amounts for some quests
- TBC Anniversary: the tooltip no longer suggests installing Questie when it's already installed

## 1.7.0

- New: **"time to hand them in" alert**. When finishing a quest (or a kill) means your completed quests are enough to level up, you get a message at the top of the screen and in chat, with a soft ping. It only fires once, and again only after you've handed them in or levelled. Turn it off with **Alert when quests will level you** in the options

## 1.6.2

- Fixed every completed quest showing the same XP on TBC Anniversary. The game there only gives the XP of the quest selected in your quest log, so Experience Plus now reads each quest in turn and puts your selection back afterwards. Questie is used if the game gives nothing
- TBC Anniversary: the Questie message now only appears if a completed quest's XP really can't be found

## 1.6.1

- On TBC Anniversary without Questie, a one-time message explains that quest XP on the bar needs Questie. It only appears once per account

## 1.6.0

- Now works on **TBC Anniversary** as well as WoW: Forever. The same download works on both
- TBC Anniversary doesn't tell addons how much XP a quest gives. If you have Questie installed, Experience Plus uses Questie's quest XP for the quest segment instead
- TBC Anniversary: without Questie, completed quests still show in the tooltip, marked "XP unknown"
- Quests with nothing to do (like "Report to ...") count as ready to hand in on TBC Anniversary
- The tooltip on TBC Anniversary shows your level, XP and rested XP, which the game's own tooltip leaves out there
- Kills to level estimates mobs in Outland at their higher XP value until you've killed something
- Completed quests are no longer briefly miscounted during loading screens

## 1.5.0

- New: **level-up summary**. When you level up, a message in your chat window says how long the level took in time played, plus your kills, quests and XP per hour. Only you can see it. You can turn it off in the options
- New "This level" row in the tooltip: time played, kills and quests since your last level-up
- The tooltip now says "Type /xpp for options"

## 1.4.0

- New option: **Only count tracked quests**. Off by default, so every completed quest counts as before
- When it's on, only completed quests you're tracking count towards the quest segment, the "will level you up" check, and time and kills to level after turn-ins
- Completed quests you aren't tracking still show in the tooltip, greyed out and marked "not tracked"
- Tracking or untracking a quest updates the bar straight away

## 1.3.1

- Kills to level now shows right away, before you've killed anything. Until then it's estimated from what a mob your level is worth
- The tooltip says what the estimate is based on: mobs your level, your last kill, or the average of your last few kills (up to 15)
- Your recent kill XP is remembered per character, so the estimate is ready as soon as you log in. Resetting the session no longer clears it

## 1.3.0

- New: **kills to level** in the experience bar tooltip. It averages the XP from your last 15 kills and counts your rested XP, which doubles kill XP until it runs out
- Also shows kills to level after handing in your completed quests, your average XP per kill (and while rested), and kills this session
- `/xpp report` now includes kills to level

## 1.2.5

- Fixed a custom XP or rested XP colour showing as uneven stripes of different brightness. The recoloured bar is now one smooth fill, the same as Blizzard's default

## 1.2.4

- While you're rested, the whole bar now uses your **Rested XP colour**, the same way Blizzard turns it blue. When you're not rested it uses your **XP colour**
- The rested XP past your current XP is shown in the rested colour, see-through, so it reads as lighter than the bar

## 1.2.3

- **Use Blizzard's colours** now also resets the XP colour and rested XP colour squares in the options, not just the bar
- The colour squares also update when you pick a colour with `/xpp color`

## 1.2.2

- A custom rested XP colour is now clearly visible. Blizzard draws rested XP underneath the bar's dark background, which made a recoloured one very faint, so Experience Plus now draws it on the bar itself
- The standalone bar shows a custom rested XP colour at the same strength

## 1.2.1

- **XP colour** now colours your experience all the time, including while you're rested. Before, the bar switched to the rested XP colour while you were rested
- **Rested XP colour** now only colours your rested XP, the stretch past your current XP
- Left at their defaults, both still use Blizzard's own bar, which turns blue while you're rested

## 1.2.0

- New option: **XP colour**, for your experience when you're not rested
- New option: **Rested XP colour**, for your experience while you're rested and for the rested XP beyond it. This follows Blizzard's own rule of turning the bar blue while you're rested
- Both start as Blizzard's colours, and Blizzard's own bar art is left untouched until you change them
- **Use Blizzard's colours** button puts both back in one click
- The standalone bar uses the same XP and rested XP colours
- New commands: `/xpp color xp`, `/xpp color restedxp`, `/xpp color blizzard`. The rested overlap colour is now `/xpp color overlap` (`/xpp color rested` still works)

## 1.1.0

- The quest segment no longer hides your rested XP. Where the two overlap, that part of the segment is drawn in its own colour (soft teal by default)
- New option: **Colour the rested overlap**, on by default. Turn it off for a single-colour segment as before
- New option: **Rested overlap colour**, with a colour picker. Also available with `/xpp color rested`

## 1.0.0 — First release

- Shows the XP from quests that are ready to hand in as a coloured segment on the experience bar, starting where your current XP ends
- A spark marks where you'll land after turning in. If your turn-ins would level you, the segment fills to the end of the bar
- Optional soft glow on the segment that speeds up when your turn-ins would level you
- Colour presets (Mint, Gold, Sky, Lavender, Rose and Peach), plus a colour picker for any colour. Mint is the default
- Hover the experience bar for each completed quest and its XP, the total and how much of the level it covers, XP per hour, time to level, time to level after turn-ins, and session length and XP gained
- XP per hour is averaged over your recent play (15 minutes by default, adjustable from 5 to 60) and over the whole session
- The session carries over through a /reload, and through a relog within 15 minutes. Shift-Right-Click the bar to reset it
- Works on Blizzard's own experience bar wherever it sits in Edit Mode, and hides at max level
- Optional standalone bar for UI addons that hide Blizzard's bar. It can be moved and resized
- Options under Options → AddOns → Experience Plus
- Slash commands: `/xpp`, `/xpp report`, `/xpp color`, `/xpp reset`, `/xpp standalone`, `/xpp lock`, `/xpp unlock`
- Supports WoW: Forever (16001)
