# Quest line template

Copy this file to `<job>.md` and fill it in. Plain words are fine; whoever builds the quest tracker turns it into data.
Rule: game code checks every objective and applies every reward. The AI may only write the lines in scenes.

```
QUEST LINE: <name>
Job: <job>            Lead skill: <Farming / Exploration / Combat / Speech>
Mentor: <villager>    Goal: <what finishing the line means>
Status: <draft / agreed / built>
```

## Chapter block (one per chapter, 5 per line)

```
### Ch<N>: <title>
id:         <job>_<N>
Skills:     <F / E / C / S, the one or two it leans on>
Giver:      <villager>, <where>, <hours>
Gate:       <lead skill> >= <3 / 6 / 10>, quest.<job> == <N-1>, <any other condition>
Hook:       <1-2 sentence scene that starts it>
Objectives: (all must be met; each one is something game code can check)
  - <objective>
Choice:     <optional; label -> effect>
Rewards:    <ability / tool / place unlocked>, <items, gold, friendship>
Sets:       quest.<job> = <N>, <flags>
Remember:   <fact for a villager's memory, so they bring it up>
Gossip:     <who starts a rumor about it, if anyone>
Done:       <1 sentence closing scene>
```

## Objective types (what the quest tracker needs to check)

| Objective | Example |
|---|---|
| `have(item, n)` | have 3 iron bars |
| `give(villager, item, n)` | give Bram 1 pike |
| `talk(villager)` | talk to Wren |
| `visit(spot, hours)` | be at the fountain 6-8 PM |
| `cook(dish, quality, n)` | cook 2 silver-or-better dishes |
| `catch(fish, n)` | catch 1 trout |
| `craft(item, n)` | craft 1 sprinkler |
| `reach_floor(n)` / `clear_floor(n)` | reach Old Mine floor 3 |
| `ship(item, n)` | ship 5 maps |
| `friendship(villager, >= x)` | Mira at 40 or more |
| `learn_fact(villager, kind)` | learn one thing Juniper wants |
| `host(event)` | host a harvest supper |
| `post_bounty()` / `bounty_done(n)` | post 1 bounty and see it finished |
| `approval(>= x)` | town approval at 60 or more |
| `flag(name)` | a story beat's choice set a flag |

## After the finale
```
Repeatable loop: <small, ongoing thing the job keeps doing>
Unlocks for post-game: <flags the hidden quests check; see ../../ideas/post-game.md>
```
