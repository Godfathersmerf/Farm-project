# Shared economy and schedule (all four classes)

Owner: Matt. Every skill-tree chat checks its design against this sheet. Draft 2026-12-18.

## Rules

1. **Classes need each other.** Each one makes something only it can make, and needs something from the others.
2. **Gold comes from every class, at about the same rate per stage.** Farming is steady, Exploration is risky
   (bad days and jackpot days), Speech multiplies, Combat protects and unlocks.
3. **Automation removes chores, not decisions.** Late farming is planning, quality, breeding and supplying runs.
4. **The day is the budget.** Mornings pull you to the farm, caves take whole days, so you're always choosing.
   Winter (quiet farm) is cave season.
5. **No percentage perks.** Concrete effects ("every 3rd cast is free", "trees fall in 2 swings").
6. **One shared late goal** (e.g. rebuilding the town) needs items from all four classes.

## What each class makes and needs

| Class | Makes | Needs from others |
|---|---|---|
| Farming | Crops, gold-star crops, cooked meals, lantern oil, seeds, new crop varieties | Sprinkler ore, cave fertilizer, rare seeds (Exploration); festival orders (Speech) |
| Exploration | Finds (fossils, scrap, coins), ore, cave maps, treasure, rare seeds | Meals and lantern oil (Farming); crew and rumors (Speech); safety in deep caves (Combat) |
| Speech | Friendship, errands, better prices, rumors, crew members, festival orders | Gifts (Farming crops, Exploration finds); stories to tell (everything) |
| Combat | Safe cave floors, monster drops (crafting, fertilizer), protecting the crew | Meals (Farming); gear made from ore (Exploration) |

## Cross-links to build (the glue)

| From | To | Link |
|---|---|---|
| Farming | Exploration | Meals restore energy in caves; lantern oil made from sunflowers/corn |
| Exploration | Farming | Ore -> sprinklers (each covers a small patch); cave fertilizer; treasure seeds (crops that need hand care) |
| Speech | Exploration | Rumors point to treasure; better crew; spotting spies |
| Speech | Farming | Villager orders and festival contests ask for gold-star crops |
| Combat | Exploration | Deeper floors need fights won; crew members can be hurt |
| Exploration | Combat | Ore for better weapons |
| All | Town | Shared late goal: town rebuild projects each need items from several classes |

## Stages (by skill level) and a typical day

| Stage | Levels | Typical day | Rough gold/day target |
|---|---|---|---|
| Early | 1-5 | Morning: water and harvest. Midday: dig spots, errands in town. Evening: fish or chat. | 300-500g |
| Mid | 6-12 | Morning: farm (partly sprinklered). Some days a cave run with packed meals; rest days farm + town. | 800-1,200g |
| Late | 13-20 | Plan crops for orders and expeditions; tend rare crops by hand; 1-2 expedition days a week with a crew. | 2,000g+ (spiky for Exploration) |

## Late-game farming stays hands-on

- Rare crops from treasure: hand pollination, timed harvests, special fertilizer; sprinklers can't do them.
- Quality stars from soil care and fertilizer; villagers and festivals ask for gold-star crops.
- Breeding: two different ripe crops side by side for 3 nights make a new seed (fixed rule, no chance roll).
- The farm is the expedition kitchen: meals, lantern oil, crew rations.
- Sprinklers cost cave ore and cover small patches, so automating everything is a goal, not a given.

## Build order (all classes together)

| Phase | Farming | Exploration | Speech | Combat |
|---|---|---|---|---|
| 1 Early | Quality stars, cooking basic meals | Dig spots + finds, collector, shortcuts/vines | Daily errands, villager orders | Training + first forest slimes |
| 2 Mid | Sprinklers (ore), fertilizer, lantern oil | Forest + first cave, mapping, map sales | Rumors from gossip | Cave monsters, ore gear |
| 3 Late | Rare/treasure crops, breeding, festivals | Treasure maps, deep caves, crew + spies | Crew recruiting, spy hints | Protecting the crew, bosses |

## Shared item ids (agree before building)

| Id | Made by | Used by |
|---|---|---|
| `ore` | Exploration (caves) | Farming (sprinklers), Combat (gear) |
| `cave_fertilizer` | Exploration (caves), Combat (monster drops) | Farming |
| `meal` (several kinds) | Farming (cooking) | Exploration and Combat (energy in caves), crew rations |
| `lantern_oil` | Farming (sunflower/corn) | Exploration (caves) |
| `treasure_seed_*` | Exploration (treasure chests) | Farming (rare hand-tended crops) |
| `find_*` (fossil, scrap, coin, junk) | Exploration (dig spots) | Speech (gifts), selling to the collector |

Ownership: villager errands are Exploration's early loop (Matt's design: "town people errands"); villager
orders, prices and festival requests are Speech's. Farming has no errand or price perks.
