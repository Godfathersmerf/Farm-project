# Quest line: The town kitchen

```
Job: Cook            Lead skill: Farming
Mentor: Mira (baker) Goal: Head chef, feeding the whole town
Status: draft (2026-12-19)
```
Starts mid-game. Before chapter 1, anyone can auto-cook dishes up to silver.

### Ch1: Mira's kitchen
id:         cook_1
Skills:     F
Giver:      Mira, the bakery, 8-11 AM
Gate:       farming >= 6
Hook:       Mira has more orders than hands. "You grow the best carrots in town. Ever cooked them?"
Objectives:
  - cook(any, any, 3) at Mira's oven
  - give(mira, any dish, 1)
Rewards:    cooking minigame; gold-quality dishes; friendship mira +5
Sets:       quest.cook = 1
Remember:   mira: "{player} helped in the kitchen and has a knack for it."
Gossip:     mira starts "{player} cooked at the bakery"
Done:       Mira hands you a spare apron. "Keep it. You'll be back."

### Ch2: Fresh from the river
id:         cook_2
Skills:     E
Giver:      Bram, the river dock, mornings
Gate:       farming >= 6, quest.cook == 1
Hook:       Bram talks about a fish stew from his younger days that nobody makes any more.
Objectives:
  - catch(any river fish, 2)
  - cook(fish stew, any, 1) using the fillet cut
  - give(bram, fish stew, 1)
Rewards:    fillet cut; fish recipes; friendship bram +5
Sets:       quest.cook = 2
Remember:   bram: "{player} made the fish stew just like it used to be."
Done:       Bram is quiet for a while, then asks for seconds.

### Ch3: Food for the mine
id:         cook_3
Skills:     C
Giver:      Juniper, her stall, 8 AM-6 PM
Gate:       farming >= 8, quest.cook == 2
Hook:       Juniper heard the Old Mine gets cold and long. "Nobody fights well hungry."
Objectives:
  - cook(packed lunch, silver+, 1)
  - eat it, then clear_floor(any) in the Old Mine the same day
Rewards:    buff meals (dish quality sets buff strength and length)
Sets:       quest.cook = 3
Done:       You come home tired but not starving. That's new.

### Ch4: The festival feast
id:         cook_4
Skills:     S
Giver:      Mira, during the week before the flower festival
Gate:       farming >= 8, quest.cook == 3, season == spring
Hook:       The usual festival cook can't do it this year. Mira asks you.
Objectives:
  - cook(any, silver+, 4) different dishes
  - host(flower festival table)
Choice:     "Cook everyone's favorite" -> more friendship | "Cook something new" -> a new recipe unlocks
Rewards:    catering for pay; friendship +3 with every guest (more for gold dishes)
Sets:       quest.cook = 4
Gossip:     wren starts "{player}'s festival food was the best in years"
Done:       People are still talking about it the next morning.

### Ch5: Head chef
id:         cook_5
Skills:     F, S
Giver:      Mira, the bakery
Gate:       farming >= 10, quest.cook == 4
Hook:       "The whole town, one table. Think you can do it?"
Objectives:
  - cook(any, gold, 6) different dishes
  - host(town feast) with every villager attending
Rewards:    your own kitchen counter at home; mastered recipes auto-cook at gold
Sets:       quest.cook = 5, flag cook_done
Remember:   all villagers: "{player} fed the whole town."
Done:       Mira raises a cup to you. "Head chef."

## After the finale
Repeatable loop: catering requests from villagers; a feast each festival.
Unlocks for post-game: cook_done (see ../../ideas/post-game.md).
