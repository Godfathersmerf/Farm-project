# Design: status and where things stand

Read this page to pick the design back up. It says what's decided, what's still a draft, and what's next.
The code is the source of truth for anything built (`scripts/`, `../SYSTEMS.md`); these pages are the targets.

Last updated: 2026-12-19

## Start here
1. [PHILOSOPHY.md](PHILOSOPHY.md): what we're making and the rules every idea is checked against
2. [systems-overview.md](systems-overview.md): how the four skills feed each other, who owns what
3. [jobs.md](jobs.md) and [job-quests.md](job-quests.md): the four jobs and their quest lines
4. [quests/](quests/): full chapter drafts for each quest line

## Status key
- **Built**: in the game now
- **Decided**: agreed, not built
- **Draft**: written up, not agreed in detail
- **Idea**: worth keeping, not committed
- **Parked**: set aside on purpose

## Status at a glance

| Area | Status | Page |
|---|---|---|
| Skill framework (XP, levels 1-20, perk grid) | Built | [../SKILLS.md](../SKILLS.md) |
| Four skill trees: Farming, Exploration, Combat, Speech | Built (perks in code) | [classes/](classes/) |
| Friendship, villager memory, gossip, story beats | Built | [../SYSTEMS.md](../SYSTEMS.md) |
| Old Mine, monsters, fishing, wood | Built | [../SYSTEMS.md](../SYSTEMS.md) |
| Class targets (what each skill should grow into) | Draft | [classes/](classes/) |
| Speech as a full path (town life through talking) | Idea, partly folded into Politician | [../ideas/speechcraft-path.md](../ideas/speechcraft-path.md) |
| Four jobs: Cook, Delver, Smith, Politician | Decided | [jobs.md](jobs.md) |
| Jobs grow by quest line, not levels or perks | Decided | [job-quests.md](job-quests.md) |
| Quest line chapters (5 per job) | Draft | [quests/](quests/) |
| Politician's goal: become mayor (majority vote) | Decided | [quests/politician.md](quests/politician.md) |
| Anyone can auto-cook up to silver | Decided | [../ideas/cooking-minigame.md](../ideas/cooking-minigame.md) |
| Cook job starts mid-to-late game (Farming 6) | Decided, tentative | [jobs.md](jobs.md) |
| Cooking minigame (rhythm cuts, heat on/off) | Idea | [../ideas/cooking-minigame.md](../ideas/cooking-minigame.md) |
| Approval and rumor tone (new systems for Politician) | Draft | [jobs.md](jobs.md) |
| Quest tracker (`scripts/quests.gd`) | Not started | [job-quests.md](job-quests.md) |
| Debug console and debug room | Built (debug builds only) | [../DEBUG.md](../DEBUG.md) |
| Pacing simulator (`tests/sim.gd`) | Built | [pacing-findings.md](pacing-findings.md) |
| Town rebuild goal | Idea: projects voted on by the mayor | [systems-overview.md](systems-overview.md) |
| Hidden post-game quests | Idea | [../ideas/post-game.md](../ideas/post-game.md) |
| Bounties: event-triggered town bounties + named bounties | Idea | [../ideas/bounties.md](../ideas/bounties.md) |
| Subclasses within skills | Idea | [../ideas/subclasses.md](../ideas/subclasses.md) |
| Crew, expeditions, spies (old Captain job) | Parked | [../ideas/crew-and-expeditions.md](../ideas/crew-and-expeditions.md) |

## Decisions log
| Date | Decision |
|---|---|
| 2026-12-18 | Four skills; Speech should be a full path, not just a multiplier |
| 2026-12-18 | Design docs fitted to the skill framework already in code |
| 2026-12-19 | Four hybrid jobs, each mixing all four skills and led by one |
| 2026-12-19 | Captain becomes Politician; crew and expeditions parked |
| 2026-12-19 | Politician's goal is becoming mayor, by majority vote |
| 2026-12-19 | Everyone can auto-cook up to silver; the Cook job comes mid-to-late game |
| 2026-12-19 | Jobs grow through 5-chapter quest lines, not job levels or perks |
| 2026-12-19 | Post-game is hidden, written quests (mastery, pairs, a last one), not random tasks |
| 2026-12-19 | Bounties added as an idea: triggered by real events, named bounties written once |
| 2026-12-19 | Debug console, debug room and pacing simulator built (branch `debug-room`) |

## Open decisions
- Skill tree capstones unlock at different levels (Combat 8, Farming and Exploration 10, Speech 12). Align them?
- Farming and Speech have one capstone; the others have three.
- Speech's Public Hearing capstone overlaps with being mayor. Cut or change one.
- Smith's mentor: a new villager, or Bram?
- What is the Old Mine's secret?
- An opposing candidate in the election, or not?
- Can a player run all four quest lines at once? (Easiest: yes.)
- Smith's finale needs rare bars from the Delver's deep floor; a Smith-only player needs another source.
- Combat's Bodyguard idea depends on the parked crew.
- The Cook job needs something only it can do beyond gold dishes.
- Balance from the simulator: the 1,500 g goal is trivial, Light Cast breaks fishing, classes earn very different amounts,
  and friendship maxes by day 9, too fast for an election gate. See [pacing-findings.md](pacing-findings.md).

## Next steps
1. Build the quest tracker: chapters as data, objectives checked by game code, saved progress, a quest log screen.
2. Prototype one quest line end to end. Suggest Delver chapters 1-3: the mine, monsters and sunflowers already exist.
3. Add approval and rumor tone to `gossip.gd` (needed by Politician).
4. Write the Old Mine's secret (Delver finale and two post-game quests depend on it).
5. Settle the open decisions above, then move quest lines from Draft to Decided.

## All design pages
| Page | What |
|---|---|
| [PHILOSOPHY.md](PHILOSOPHY.md) | Pillars, the three layers, the checklist for new ideas |
| [systems-overview.md](systems-overview.md) | How the four skills tie together, who owns which system |
| [classes/farming.md](classes/farming.md) | Farming: the kitchen |
| [classes/exploration.md](classes/exploration.md) | Exploration: the finder |
| [classes/combat.md](classes/combat.md) | Combat: the key and the shield |
| [classes/speech.md](classes/speech.md) | Speech: town life, and the multiplier |
| [jobs.md](jobs.md) | The four jobs and what each takes from each skill |
| [job-quests.md](job-quests.md) | Quest line summary: chapters, gates, rewards |
| [quests/](quests/) | Full chapter drafts and a blank template |
| [../ideas/](../ideas/) | Ideas: speechcraft, subclasses, cooking minigame, post-game, bounties, crew (parked) |
