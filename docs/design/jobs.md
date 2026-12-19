# Jobs: hybrid paths that mix all four skills

Status: proposal. Start with four jobs; add more (and more job levels) as we go.

## The rule
Every job takes **one element from each of the four skills**, and is **led by one** of them.
Each skill leads exactly one job. Jobs own the systems the skill trees have no room for
(the "4th column" problem in [../ideas/subclasses.md](../ideas/subclasses.md)).

| Job | Lead skill | Owns |
|---|---|---|
| Cook | Farming | cooking, meals, buffs, catering |
| Delver | Exploration | Old Mine perks, pickaxe and ore, floor maps, camping, digging fossils and coins |
| Smith | Combat | blacksmith, weapons and armor, tool upgrades, sprinklers |
| Politician | Speech | town gossip, approval, the town board, the election; as mayor, the town rebuild |

## The four jobs

### Cook (lead: Farming)
Timing: mid-to-late game (tentative). Before that, anyone can auto-cook at up to silver quality;
the Cook job adds the minigame and gold dishes.
- Farming: crops are ingredients; better crops make better dishes
- Exploration: fish and foraged finds go in recipes
- Combat: meals heal and buff you in the mine
- Speech: cater events; dishes make strong gifts
- Job XP from: cooking a dish, a new recipe, catering an event
- Possible mentor: Mira (baker)
- Top perk idea: Crew Kitchen (meals buff the whole crew)
- Cooking minigame idea (rhythm cutting, heat on/off): [../ideas/cooking-minigame.md](../ideas/cooking-minigame.md)

### Delver (lead: Exploration)
- Farming: lantern oil from sunflowers lights dark floors
- Exploration: map floors, see ore veins, dig fossils and coins
- Combat: clearing a floor opens the stairs down
- Speech: sell maps; hear rumors of hidden floors
- Job XP from: breaking ore rock, reaching a new floor, finishing a map, digging a find
- Top perk idea: Deep Delver (reach floors no one else can)

### Smith (lead: Combat)
- Farming: better hoe and can, sprinklers
- Exploration: smelt mine ore into bars; better pickaxe and axe
- Combat: weapons and armor
- Speech: take orders from villagers; regulars pay more
- Job XP from: smelting, forging, upgrading, filling an order
- Possible mentor: Bram (boatwright), or a new villager
- Top perk idea: Masterwork (a chance for an upgrade to roll a bonus)

### Politician (lead: Speech)
Replaces Captain (2026-12-19). Built on what's already in the game: talking, friendship and `gossip.gd`.
- Speech: work the town through talk; start, steer and squash rumors
- Farming: host a harvest supper or hand out produce to win people over
- Exploration: canvass; learn where people gather and when, and be there
- Combat: post bounties on the town board; when they're done, the town credits you
- Job XP from: a rumor of yours reaching a new villager, quashing a bad rumor, hosting, a bounty you posted being finished
- Possible mentor: Wren (mail carrier; hears everything)
- Goal: **become mayor**. Top perk: Mayor (call town votes on rebuild projects, run the town board and festivals)

Arc:
| Stage | Job level | What you do | Skills it leans on |
|---|---|---|---|
| Early: get to know folk | 1-2 | hear gossip, learn each villager's likes, schedule and who they're close to | Speech, Exploration |
| Mid: use your connections | 3-9 | broker favors between villagers, settle small feuds, post bounties for people's problems, host suppers | Speech, Farming, Combat |
| Late: run for mayor | 10 | campaign, then election day; win and you're mayor | all four |

The election (proposal):
- Every villager casts a vote, decided in game code by their friendship with you and the tone of rumors about you.
- **You need a majority, not everyone.** Unanimity would make rivals and rival loyalties a dead end, and with only
  4 villagers today one bad relationship would block the goal.
- Lose, and you can run again next year. An opposing candidate (a new villager) is optional.

New pieces it needs:
- **Approval**: one town-wide number for how the town sees you, built from friendship and the tone of rumors about you.
- **Rumor tone**: each rumor is good or bad for someone. Today `gossip.gd` spreads facts with no tone.
- **Working rumors**: start one about something true (a gift, a finished favor, a big harvest); talk to a villager
  carrying a bad one to blunt it; see who has heard what.
- **Spin, not lies**: rumors come from real events, so game code still owns the facts. Pushing too hard (spreading the
  same rumor to everyone, or about a friend) can backfire and cost approval.

## How jobs work (proposal)
- **Unlock:** level 3 in the job's lead skill, then meet its mentor (a story beat or favor). Hidden until then.
  Exception (tentative): Cook unlocks mid-game, at Farming 6.
- **Any path stays playable alone:** a one-skill player can always take the job their skill leads.
  The other three elements are bonuses, not requirements.
- **Job levels:** 1 to 10 for now; raise the cap later as content grows. Same curve as skills (20 x L XP).
  Job XP also counts toward player level, and each job level gives 1 point for that job.
- **Perks:** same 12-slot grid and data format as the skill trees ([../SKILLS.md](../SKILLS.md)).
  Rows unlock at job level 1 / 3 / 6 / 10. Aim for at least two perks drawing on each of the four skills.
- **How many at once:** all jobs can be leveled (simplest with the framework). Open question below.

## Adding a job later
```
JOB: <name>
Lead skill: <Farming / Exploration / Combat / Speech>
Owns: <the systems it takes over>
Farming element: <...>
Exploration element: <...>
Combat element: <...>
Speech element: <...>
Job XP from: <actions, 1-5 XP ordinary, 10-25 big>
Mentor / unlock: <villager or event>
Top perk idea: <...>
```
Then write perks with the template in [../SKILL_TREE_TEMPLATE.md](../SKILL_TREE_TEMPLATE.md).

Future job ideas (not designed):
- Builder: building the rebuild projects the Politician's council votes for
- Captain: crew, expeditions, spies (parked, see [../ideas/crew-and-expeditions.md](../ideas/crew-and-expeditions.md))
- Rancher: animals, if they're added
- Merchant: running a stall or shop

## Fitting the code (notes for whoever builds it)
- Jobs could be extra entries in `Skills.SKILLS`, `NAMES` and `TREE_FILES` (`scripts/jobs/<job>.gd`), with ids prefixed `job_`.
- Needs a small framework change: a per-skill max (jobs 10, skills 20) and a locked/hidden state.
- The skills screen has one tab per skill; eight tabs may crowd it. A separate Jobs tab is likely better.

## Open questions
- Level all jobs at once, or one active job at a time (switched at a board or guild)?
- Do top-row job perks need a level in the skill they draw on?
- Who owns fertilizer and the social town jobs (mediator, notary)? Current guess: Farming tree and Speech tree.
