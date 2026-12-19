# Quest line: Relight the forge

```
Job: Smith           Lead skill: Combat
Mentor: a new smith villager, or Bram (works metal for his boats). Undecided.
Goal: Master smith, forging the ironwork for the rebuild
Status: draft (2026-12-19)
```

### Ch1: A cold forge
id:         smith_1
Skills:     C, E
Giver:      the mentor, the old forge behind the square
Gate:       combat >= 3
Hook:       The town forge has been cold for years. "A forge wants fire and someone stubborn."
Objectives:
  - have(wood, 10), have(ore, 5)
  - give(mentor, wood, 10), give(mentor, ore, 5)
Rewards:    the forge; first weapon upgrade
Sets:       quest.smith = 1
Gossip:     mentor starts "the forge is lit again"
Done:       Smoke from the forge chimney. Half the town comes to look.

### Ch2: Bars and blades
id:         smith_2
Skills:     E
Giver:      the mentor
Gate:       combat >= 3, quest.smith == 1
Hook:       Raw ore is no use. You need bars.
Objectives:
  - craft(iron bar, 5)
  - upgrade pickaxe or axe once
Rewards:    smelting; tool upgrades
Sets:       quest.smith = 2
Done:       The new axe bites deeper. You feel it in your arms.

### Ch3: Water without the can
id:         smith_3
Skills:     F
Giver:      Juniper
Gate:       combat >= 6, quest.smith == 2
Hook:       "Could you make something that waters a field by itself? I'd sell every seed I have."
Objectives:
  - craft(sprinkler, 1)
  - place it on your farm and let it water overnight
Rewards:    sprinklers; better hoe and can
Sets:       quest.smith = 3
Done:       You wake to a field already watered.

### Ch4: The order book
id:         smith_4
Skills:     S
Giver:      the mentor
Gate:       combat >= 6, quest.smith == 3
Hook:       Villagers keep asking for things. Time for a proper order book.
Objectives:
  - fill 3 villager orders before their due day
Rewards:    the order board; regulars pay more
Sets:       quest.smith = 4
Done:       Your name is on a little sign by the forge door.

### Ch5: Master smith
id:         smith_5
Skills:     C, S
Giver:      the town council (or you, if you're mayor)
Gate:       combat >= 10, quest.smith == 4
Hook:       The first rebuild project needs ironwork nobody in town can make.
Objectives:
  - craft(rebuild ironwork, 1) from rare bars
  - deliver it to the project
Rewards:    Masterwork upgrades (a chance of a bonus on any upgrade)
Sets:       quest.smith = 5, flag smith_done
Remember:   all villagers: "{player} forged the ironwork for the rebuild."
Done:       The mentor runs a hand over the work. "Better than mine."

## After the finale
Repeatable loop: the order board keeps filling.
Unlocks for post-game: smith_done.
Open: who the mentor is.
Open: rare bars come from the Delver's deep floor. A Smith-only player needs another source (buy them, or a
single guarded floor the Smith can reach), or this breaks "every path stands alone".
