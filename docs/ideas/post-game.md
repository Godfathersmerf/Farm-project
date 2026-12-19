# Post-game: hidden quests

Status: idea (2026-12-19).

## The problem
After the main quest lines end, many games fill time with random, repeatable tasks ("Skyrim radiant quests").
We don't want that. There should still be things to do, but each one should be written, mean something, and change the town.

## Rules
1. **Authored, never random.** Every post-game quest is written once, with a person, a place and an ending.
2. **Hidden.** No quest log entry and no marker until you find it.
3. **Found through people.** When a quest's conditions are met, a villager gets a fact in their memory and hints at it
   when you talk (the AI says it in its own words when on; a scripted line when off). Uses the existing memory and gossip systems.
4. **Earned by what you've done.** Unlocks come from finished quest lines, skill mastery, and friendships, never from time alone.
5. **Leaves a mark.** Each one changes the town for good: a new place, a new tradition, someone acting differently.
6. **Finite.** The only repeatable things are the small loops each job keeps after its finale (catering, map orders,
   the order board, mayor's duties).

## Three tiers

### 1. Mastery quests (one per job)
Unlock: that job's finale + its lead skill at 15.

| Job | Quest | Idea |
|---|---|---|
| Cook | The lost recipe | Mira's old teacher left a recipe book with one dish nobody could make |
| Delver | Below the bottom | The mine's secret points further down |
| Smith | The masterpiece | Forge one great tool of your choosing; the town names it |
| Politician | A hard choice | A town decision where someone loses no matter what; how you handle it is the quest |

A one-path player always has their mastery quest waiting.

### 2. Pair quests (one per pair of jobs)
Unlock: both jobs' finales. These reward mixing paths.

| Jobs | Quest | Idea |
|---|---|---|
| Cook + Delver | The miners' supper | Find the old miners' recipe on the deep floor; cook it for Bram |
| Cook + Smith | A proper oven | Forge Mira a new oven; the bakery changes |
| Cook + Politician | The first feast | The mayor's feast becomes a yearly tradition |
| Delver + Smith | Star iron | Rare ore from the bottom becomes the best tool in the game |
| Delver + Politician | The mine reopens | Put reopening the Old Mine to a town vote |
| Smith + Politician | The town bell | Cast a bell for the rebuilt square |

### 3. The last one
Unlock: all four finales + every rebuild project done.
**Willowbrook's day**: a festival the whole town throws for you. The closest thing to an ending; you can keep playing after.

## Named bounties
Late and post-game named bounties follow these same rules. See [bounties.md](bounties.md).

## Maybe later
- Skill secrets: one hidden quest per skill at level 20 (e.g. Farming 20: "the oldest seed").
- Friendship quests: a villager at max friendship asks you for something personal.

## Open questions
- Should the Politician's rumor tracking also reveal hints for hidden quests? (A nice reward for the Speech path.)
- Does a hint fade if you ignore it, or wait forever? (Suggest: it waits; this is a cozy game.)
