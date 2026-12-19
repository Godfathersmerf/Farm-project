# Design philosophy

What we're making: a cozy farming and town-life game where you choose who to become, and the town changes because of you.
Use this page to check any new idea: if it fights these, change the idea or change this page on purpose.

## Pillars
1. **The town is the heart.** Every system should end in a person. Crops become gifts and feasts, ore becomes the
   forge, finds become gossip, and votes decide what the town becomes.
2. **Every path stands alone; mixing makes each better.** A player who only farms, only explores, only fights or
   only talks can finish their path. Mixing opens more (pair quests, better prices, better gear).
3. **Authored, not random.** No filler quests. Post-game is hidden, written quests, found through people.
4. **Cozy.** Failure costs a little, never everything. A bad cook lowers quality; losing the election means running again.
5. **Respect the player's time.** Anything done every day gets a skip or automation (auto-cook, sprinklers).
6. **Game code owns facts; the AI only writes words.** Money, items, friendship, quests, votes and rumors are decided
   in GDScript. The AI writes villager lines. The game works fully with the AI off.
7. **Build on what exists.** Talking, friendship, memory, gossip and story beats come first. Big new systems
   (crews, expeditions) get parked until they earn their place.
8. **Discovery over checklists.** Hints come from villagers, not markers.

## How it fits together: three layers

| Layer | What it is | How it grows | Pages |
|---|---|---|---|
| Skills | How you play: Farming, Exploration, Combat, Speech | By use: XP, levels 1-20, perk points | [../SKILLS.md](../SKILLS.md), [classes/](classes/) |
| Jobs | Who you become: Cook, Delver, Smith, Politician | By story: a 5-chapter quest line each | [jobs.md](jobs.md), [job-quests.md](job-quests.md), [quests/](quests/) |
| Town | What the town becomes: rebuild, mayor, traditions | By your choices: votes, finales, hidden quests | [systems-overview.md](systems-overview.md), [../ideas/post-game.md](../ideas/post-game.md) |

Skills gate jobs (lead skill 3 / 6 / 10). Jobs change the town (forge relit, mine reopened, mayor elected).
The town opens hidden quests that send you back into the skills.

Every job uses all four skills, led by one:

| Job | Farming | Exploration | Combat | Speech |
|---|---|---|---|---|
| Cook (Farming) | **ingredients** | fish, forage | mine meals | feasts, catering |
| Delver (Exploration) | lantern oil | **maps, ore** | clearing floors | selling maps, rumors |
| Smith (Combat) | sprinklers, tools | smelting ore | **weapons, armor** | orders |
| Politician (Speech) | harvest suppers | the mail route | the town board | **gossip, votes** |

## One thread through everything
A sunflower you grow (Farming) is pressed into lantern oil, which lights the dark floors of the Old Mine (Delver).
Clearing a guarded floor (Combat) opens the deep floors, where rare ore waits. The Smith forges it into ironwork for
the rebuild, the mayor puts the project to a vote (Speech), and the town talks about you for a week (gossip).

## Checklist for a new idea
- Which person does it end in?
- Does it touch at least two of the four skills?
- Can a one-path player still finish their path without it?
- Does it build on a system we already have?
- Is it written (authored), not random?
- If players do it every day, is there a skip?
- Does game code decide every fact, with the AI only writing words?
