# Class: Combat

Role: the key and the shield. Opens the deeper mine and keeps the crew alive.
Code: `scripts/skills/combat.gd`, `scripts/combat.gd`, `scripts/monsters.gd`.
Hint: "Rises when you fight. For now, practise on the straw dummy by the farmhouse (up to 40 XP a day)."

## Systems
- Straw dummy practice (built)
- Mine monsters: spawning, hitting, dodging, blacking out (built, `mine.gd`, `monsters.gd`)
- Dodge roll with perfect dodges (built)
- Floor clearing: stairs down stay locked until a floor is cleared (proposal)
- Monster drops become fertilizer and crafting materials (proposal)
- Boss guardians (proposal)
- Blacksmith upgrades for weapons and armor (proposal)
- Bounty board (proposal)

## Tree
| Row | Level | Now (built) |
|---|---|---|
| 0 | 1 | Sturdy Swing, Light Feet, Patched Overalls |
| 1 | 3 | Combo Plus, Perfect Timing, Hearty Lunch |
| 2 | 5 | Lucky Bonk, Counter Roll, Second Wind |
| 3 | 8 | Finishing Flourish, Quick Recovery, Second Chance |

Columns: attack / dodge / toughness. Target: move rows to 3 / 6 / 10 to match the other trees (proposal).

## Capstones (target)
- Keep the three built ones.
- Proposal to add later as the content exists: a crew-protection perk (Bodyguard) and a boss perk (Bossbreaker).
  With 12 slots, these replace or rework existing row-3 perks.

## Town protection
Combat handles threats from outside the town (mine, monsters). Trouble between townsfolk belongs to Speech (mediator).

## Gives
- Farming: monster drops for fertilizer
- Exploration: cleared floors, safe camps
- Speech: bounty results raise town standing

## Needs
- Farming: healing and buff meals (Hearty Lunch hints at this)
- Exploration: maps of mine floors
- Speech: notary favor for top bounties, smith trust for cheaper gear

## Open questions
- How big is the gap between solo Combat and Combat with a crew?
