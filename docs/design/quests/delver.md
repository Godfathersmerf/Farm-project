# Quest line: The Old Mine

```
Job: Delver          Lead skill: Exploration
Mentor: Bram (knows the mine's history)
Goal: reach the bottom of the Old Mine and learn why it closed
Status: draft (2026-12-19)
```

### Ch1: Down the ladder
id:         delver_1
Skills:     E
Giver:      Bram, the river dock
Gate:       exploration >= 3
Hook:       Bram sees you with a pickaxe. "The Old Mine? Nobody's been past the third floor in years."
Objectives:
  - reach_floor(3)
  - talk(bram) about what you saw
Rewards:    ore veins show on your map
Sets:       quest.delver = 1
Remember:   bram: "{player} has been down to floor 3 of the Old Mine."
Done:       "Floor three. Huh. Then you've seen the old lamps."

### Ch2: Lights out
id:         delver_2
Skills:     F
Giver:      Bram
Gate:       exploration >= 3, quest.delver == 1
Hook:       Below floor 3 it's pitch dark. Bram says the old miners burned sunflower oil.
Objectives:
  - have(sunflower, 5)
  - craft(lantern oil, 1), then craft(lantern, 1)
  - reach_floor(5)
Rewards:    lantern (dark floors become playable)
Sets:       quest.delver = 2
Done:       The lantern catches old tool marks on the walls.

### Ch3: The locked stairs
id:         delver_3
Skills:     C
Giver:      none (found in the mine)
Gate:       exploration >= 6, quest.delver == 2
Hook:       A floor with a sealed stairway and something guarding it.
Objectives:
  - clear_floor(guarded floor)
Rewards:    stairs to the deep floors
Sets:       quest.delver = 3
Gossip:     bram starts "{player} got past the sealed stairs"
Done:       The stairs groan open. Cold air comes up from below.

### Ch4: Maps for sale
id:         delver_4
Skills:     S
Giver:      Juniper ("Maps sell. People are curious.")
Gate:       exploration >= 6, quest.delver == 3
Hook:       Juniper offers to sell your mine maps at her stall.
Objectives:
  - craft(floor map, 3)
  - ship(floor map, 1) or give(juniper, floor map, 1)
  - hear the rumor about a hidden floor from any villager (flag rumor_hidden_floor)
Rewards:    map selling; hidden floors appear
Sets:       quest.delver = 4
Done:       Someone remembers their grandfather talking about a floor that isn't on any map.

### Ch5: The deep floor
id:         delver_5
Skills:     E, C
Giver:      none
Gate:       exploration >= 10, quest.delver == 4
Hook:       The hidden floor leads to the bottom.
Objectives:
  - reach_floor(bottom)
  - flag(mine_secret_found)
Rewards:    the mine's secret (to be written); rare ore for the town rebuild
Sets:       quest.delver = 5, flag delver_done
Remember:   bram: "{player} found out why the Old Mine closed."
Done:       You climb out with the answer, and something worth bringing to town.

## After the finale
Repeatable loop: new floors each season; map orders at Juniper's stall.
Unlocks for post-game: delver_done.
Open: what the mine's secret is.
Note: a Slime King boss already sits on the bottom floor in code. Decide whether it's the chapter 3 guardian,
the chapter 5 bottom, or a named bounty, and adjust floor numbers to match the built mine.
