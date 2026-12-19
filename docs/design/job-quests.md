# Job quest lines

Status: proposal (2026-12-19). Jobs grow through a **main quest line**, not job levels or perk points.
Skill trees, skill XP and skill points stay as they are; jobs sit on top of them.

## How it works
- Each job is a quest line of 5 chapters. Chapter 1 unlocks the job; chapter 5 is its goal.
- A chapter opens when the previous one is done and you meet its skill gate.
  Gates use the job's lead skill: early chapters at level 3, mid at 6, the finale at 10.
- Each chapter's reward is an ability, tool or place: what used to be a job perk.
- Each chapter leans on one or two of the four skills, so the whole line uses all four.
- Doing a job's activities still gives XP to the skills involved (cooking gives Farming XP, and so on).
- After the finale, the job keeps a repeatable loop, so it doesn't just stop.

| Job | Lead | Quest line | Goal |
|---|---|---|---|
| Cook | Farming | The town kitchen | Head chef: feed the whole town |
| Delver | Exploration | The Old Mine | Reach the bottom and learn why it closed |
| Smith | Combat | Relight the forge | Master smith: forge pieces for the rebuild |
| Politician | Speech | Mayor of Willowbrook | Win the election |

Skills: F = Farming, E = Exploration, C = Combat, S = Speech.

Full chapter drafts (giver, hook, checkable objectives, rewards, flags): [quests/](quests/)
([cook](quests/cook.md), [delver](quests/delver.md), [smith](quests/smith.md), [politician](quests/politician.md),
blank [TEMPLATE](quests/TEMPLATE.md)). Hidden post-game quests: [../ideas/post-game.md](../ideas/post-game.md).

---

## Cook: The town kitchen
Starts mid-game (Farming 6). Before this, anyone can auto-cook up to silver.

| # | Chapter | Gate | What you do | Skills | Reward |
|---|---|---|---|---|---|
| 1 | Mira's kitchen | Farming 6 | Mira is swamped with orders; cook 3 dishes beside her | F | Cooking minigame, gold dishes |
| 2 | Fresh from the river | Farming 6 | Bram wants a fish dish he remembers; catch it and fillet it | E | Fillet cut, fish recipes |
| 3 | Food for the mine | Farming 8 | Cook a meal, take it into the Old Mine, clear a floor on it | C | Buff meals (quality sets strength) |
| 4 | The festival feast | Farming 8 | Cater the flower festival; guests' hearts rise with dish quality | S | Catering for pay |
| 5 | Head chef | Farming 10 | Cook a feast for the whole town | F, S | Your own kitchen counter; mastered recipes auto-cook at gold |

After: catering requests and festival feasts.

## Delver: The Old Mine
| # | Chapter | Gate | What you do | Skills | Reward |
|---|---|---|---|---|---|
| 1 | Down the ladder | Exploration 3 | Hear the mine's story from Bram; reach floor 3 | E | Ore veins show on your map |
| 2 | Lights out | Exploration 3 | The next floors are dark; press sunflower oil into a lantern | F | Lantern |
| 3 | The locked stairs | Exploration 6 | A guarded floor blocks the way down; clear it | C | Stairs to the deep floors |
| 4 | Maps for sale | Exploration 6 | Sell your first map; a rumor points to a hidden floor | S | Map selling, hidden floors |
| 5 | The deep floor | Exploration 10 | Reach the bottom and find out why the mine closed | E, C | The mine's secret; rare ore for the rebuild |

After: new floors each season, map orders.

## Smith: Relight the forge
The town's forge has gone cold. Mentor: a new smith villager, or Bram (he works metal for his boats).

| # | Chapter | Gate | What you do | Skills | Reward |
|---|---|---|---|---|---|
| 1 | A cold forge | Combat 3 | Find the old forge; bring wood and ore to relight it | C, E | Forge; first weapon upgrade |
| 2 | Bars and blades | Combat 3 | Smelt ore into bars; upgrade your pickaxe and axe | E | Smelting, tool upgrades |
| 3 | Water without the can | Combat 6 | Juniper wants a field watered by itself; build a sprinkler | F | Sprinklers, better hoe and can |
| 4 | The order book | Combat 6 | Fill 3 villager orders on time | S | Order board; regulars pay more |
| 5 | Master smith | Combat 10 | Forge the ironwork for the first rebuild project | C, S | Masterwork upgrades |

After: the order board keeps filling.

## Politician: Mayor of Willowbrook
Mentor: Wren (mail carrier; hears everything).

| # | Chapter | Gate | What you do | Skills | Reward |
|---|---|---|---|---|---|
| 1 | The mail route | Speech 3 | Ride Wren's route for a day; meet everyone where they gather | S, E | See which rumors are going around |
| 2 | Hear them out | Speech 3 | Learn one thing each villager wants | S | Social web: who likes and needs whom |
| 3 | A favor for a favor | Speech 6 | Connect two villagers who can help each other; host a harvest supper | S, F | Brokering favors, hosting |
| 4 | Trouble on the board | Speech 6 | Post a bounty for someone's problem and see it finished; settle a feud | C, S | The town board |
| 5 | Election day | Speech 10 | Campaign, then win a majority of votes | all | Mayor: call rebuild votes, run festivals |

Lose the election and you can run again next year. After: mayor's duties and rebuild votes.

---

## Adding a quest line later
```
JOB: <name>            Lead skill: <...>        Goal: <...>
Ch | Chapter | Gate (lead skill level) | What you do | Skills (F/E/C/S) | Reward
1  | ...     | 3                       | ...         | ...              | ...
...
5  | ...     | 10                      | ...         | ...              | ...
After the finale: <repeatable loop>
```

## Fitting the code
- The story director (`story/beats.json`) already has conditions, choices, flags and effects, so each chapter's
  scenes can be beats gated on flags like `quest.delver >= 2` and skill levels.
- But beats are one-morning events, one per day. Quests need goals that last for days ("reach floor 3").
  That needs a small quest tracker (e.g. `scripts/quests.gd`): chapters as data, goals checked by game code,
  current chapter saved, beats used for the story scenes.
- No change to the skill framework is needed any more.

## Open questions
- Can a player run all four quest lines at once? (Easiest: yes.)
- Smith's mentor: a new villager, or Bram?
- Delver's mine secret: what is it, and does it feed the town rebuild story?
