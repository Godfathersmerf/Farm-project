# Pacing findings from the simulator

Run: 2026-12-19, `tests/sim.gd -- 28 all 1`, seed 1, perks on and off. How to run it: [../DEBUG.md](../DEBUG.md).
The fight and catch numbers in the sim are estimates, so treat these as direction, not exact values.

## Results (seed 1, 28 days)
Gold at day 14 (peak by day 14 in brackets) and day 28; the day each skill reached level 3 / 6 / 10 ("-" = not in 28 days).

Perks on:

| Strategy | Gold d14 | Gold d28 | Farming | Exploration | Combat | Speech |
|---|---|---|---|---|---|---|
| farmer | 3,170 (5,218) | 20,430 | d1/d8/d14 | - | - | d8/-/- |
| explorer | 43,526 | 105,868 | - | d1/d2/d3 | - | - |
| fighter | 9,039 | 23,512 | - | d1/d4/d9 | d1/d3/d6 | - |
| talker | 35,615 | 89,882 | d1/d13/- | d1/d2/d4 | - | d2/d6/d15 |
| mixed | 35,271 | 104,654 | d1/d4/d13 | d1/d3/d6 | d4/d20/- | d2/d7/d19 |

Perks off:

| Strategy | Gold d14 | Gold d28 | Farming | Exploration | Combat | Speech |
|---|---|---|---|---|---|---|
| farmer | 310 (2,870) | 11,935 | d1/d8/d18 | - | - | d8/-/- |
| explorer | 8,580 | 17,585 | - | d1/d2/d6 | - | - |
| fighter | 2,224 | 3,493 | - | d1/d4/d16 | d1/d3/d6 | - |
| talker | 10,520 | 22,635 | d1/d11/d28 | d1/d3/d7 | - | d2/d6/d15 |
| mixed | 8,886 | 23,544 | d1/d4/d13 | d1/d5/d13 | d4/d19/- | d2/d7/d18 |

## Problems
1. **The 1,500 g goal is trivial.** Fishing alone passes it around day 3, even without perks.
2. **Light Cast breaks fishing.** A 1-point row-0 perk takes a cast from 3 energy to 1, so fishing becomes limited by
   time, not energy: about 60 casts and 2,500-4,000 g a day from day 2. Exploration earns ~350 XP a day against the
   ~100 a day budget, hitting level 10 on day 3 and 20 on day 10.
3. **The field caps farming.** 35 tiles uses only 10-20 of a pure farmer's 100 energy a day. Income comes in lumps
   from pumpkins and melons (5,200 g on day 13), matching BALANCE.md's note that those crops are too strong.
4. **Classes are far apart.** By day 28 fighter and farmer have ~20k, the others 90-106k. ECONOMY.md asks for one band.
5. **Combat overshoots.** Combat reaches 20 by day 20. Hearty Lunch ("practice swings cost no energy") also makes
   swings at monsters free, because `monsters.try_hit` uses the same `swing_energy()`. Probably a bug.
6. **Friendship maxes fast.** The talker has every villager at 5 hearts by day 9 (day 14 without perks).
   Any "everyone likes you" gate for the Politician's election would open in two weeks. Approval needs its own,
   slower measure, or the election waits for a later season.
7. **Speech is slow outside the talker.** A farmer who greets Juniper daily only reaches Speech 5 by day 28.
8. **Row unlock levels differ per tree** (Speech 4/8/12, Combat 3/5/8, others 3/6/10), as already noted in the open decisions.

## Suggested next steps
- Fix Hearty Lunch so it only covers the practice dummy.
- Make Light Cast a smaller cut (3 to 2 energy) or move it down a row; then re-run the sim.
- Re-run the sim after any balance change and compare the tables.
