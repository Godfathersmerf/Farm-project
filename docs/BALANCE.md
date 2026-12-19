# Balance: the "mana" of the game (draft for Matt)

Magic prices every card in mana. We price every action in **Energy (E)**, the one thing every class spends,
and convert everything else into it. Draft 2026-12-18, based on the game's real numbers today.

## 1. The exchange rate

| Resource | Worth |
|---|---|
| 1 Energy | the base unit (you get 100 a day) |
| 1 game hour | 5 E (a day is 20 hours and 100 energy, so time and energy are worth the same) |
| 1 day | 100 E (energy) or 20 hours: whichever runs out first |
| Gold | **Early: 1 E = 5g.  Mid: 1 E = 10g.  Late: 1 E = 20g.** |
| Risk | A risky action (can fail, random loot) should pay about 1.5x on average, with a low floor and a high ceiling |
| Waiting | Money locked up for days (seeds growing) earns a little extra: +1g per E per day of waiting |

So the early-game target of 300-500g a day is 100 E x 5g, plus a little for time left over.

## 1b. Travel: distance is time, time is energy

Walking costs no energy but it costs hours, and hours are worth 5 E each.
Today the player walks about 160 tiles per game hour, so **every 32 tiles walked costs about 1 E**.

- Price a trip **door to door, both ways**: the walk out, the work, and the walk home before curfew.
  A cave 200 tiles from home costs about 12 E of travel round trip before you swing a pickaxe.
- Deeper floors add the climb back out. Far-away loot must pay for its walk.
- Anything that cuts travel is worth the E it saves: shortcuts, ropes, a horse later, camping (below).
- The 2 AM curfew stays: be in bed by 2 AM (at home, or at a camp with the camping perk) or pass out and lose gold.

## 2. Today's actions, priced

| Action | Cost | Pays | g per E | Verdict (early target 5) |
|---|---|---|---|---|
| Radish (till 2 + water 3 days) | 5 E + 15g seed | 40g | 5 | On target |
| Kale (winter) | 5 E + 20g | 55g | 7 | On target |
| Strawberry | 7 E + 40g | 120g | 11 | Mid-game rate (fine: spring-only) |
| Pumpkin | 8 E + 80g | 260g | 22 | Too strong for early (late-game rate) |
| Melon | 8 E + 70g | 230g | 20 | Too strong for early |
| Chop a tree (3 swings x 3 E) | 9 E | 4 wood = 32g | 3.6 | Too weak |
| Cast a line (3 E), common fish | 3 E | ~35g, lands ~3 in 4 | 9 | A bit strong; fine with the minigame skill |
| Rare fish (koi, pike) | 3 E + waiting for the right hour | 220-260g | 70+ | Jackpot: fine because it's rare |
| Training dummy | 1 E | XP only | – | Fine (XP, not money) |

Fixes this suggests: wood sells for 12g (or a tree gives 6 wood); pumpkin and melon either cost more seed
money or unlock mid-game (a shop upgrade or Farming level 4).

## 3. Pricing a perk (the "mana cost" of a perk)

A perk is worth the energy it saves or the gold it adds **on a normal day for someone who uses that skill**.

| Row | Points | Should be worth per day | Example |
|---|---|---|---|
| 0 | 1 | about 5-10 E | Steady Axe: 1 E less per swing x ~10 swings = 10 E |
| 1 | 2 | about 10-20 E, or a new option | Lumberjack: 1 fewer swing per tree x 3 trees = 9 E, plus faster |
| 2 | 2 | about 20-30 E, or a new place/system | Spelunker: deeper caves (a new option) |
| 3 (capstone) | 3 | changes how you play, not just more numbers | Expedition Leader: crew of 3 |

Rule of thumb: if a perk is worth more than its row's budget, raise its level or cost; if less, add a small bonus.

## 4. Keeping the classes even

- At each stage, a full day spent mostly in one class should land in the same gold band
  (early 300-500g, mid 800-1,200g, late 2,000g+).
- Farming: steady, low risk, money tied up while crops grow.
- Exploration: risky, high ceiling (treasure), pays in finds/maps/ore as well as gold.
- Combat: low direct gold; pays in safety, depth and drops (fertilizer, gear materials) that the others need.
- Speech: multiplies the others (better prices, orders, crew); its own direct gold is small.
- Anything that saves time (sprinklers, shortcuts, ropes) is priced in E too: a sprinkler that waters 8 tiles saves 8 E a day.

## 5. How to price something new

1. Write down its cost in E (energy + hours x 5 + any gold spent / the stage rate).
2. Write down what it pays on average (gold, or the E it saves).
3. Pay / cost should hit the stage rate (5 / 10 / 20 g per E). Risky things: 1.5x on average.
4. If it's off, change one number (price, cost, or the level it unlocks at).
