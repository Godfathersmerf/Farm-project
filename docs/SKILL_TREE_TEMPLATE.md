# Skill tree template (all four trees)

One template for Farming, Combat, Speech and Exploration. Fill one PERK block per perk and send it back;
plain words are fine, the tree's thread turns it into code.

## The grid

- 12 slots per tree: 3 columns (think of them as 3 paths) x 4 rows.
- Rows go down as the skill grows. Usual unlock levels: row 0 = level 1, row 1 = 3, row 2 = 6, row 3 = 10
  (any level 1-20 is allowed).
- A perk can need one or more perks above it (or "any one of" them).
- Points: every level in a skill gives 1 point for that tree (19 by level 20). Every player level gives 1 SP
  that works in any tree. A perk's cost is taken from tree points first, then SP.

## Perk block

```
PERK: <name>
Tree: <Farming / Combat / Speech / Exploration>
Slot: row <0-3>, column <0-2>
Needs: <perk(s) above it, "any one of ...", or "nothing">
Skill level needed: <number>
Cost: <points per rank>        Ranks: <1, or how many times it can be taken>
Does: <the concrete change in play, e.g. "every 3rd cast is free", "trees fall in 2 swings">
```

## XP block (how the skill levels by use)

```
TREE: <name>
<action>: <XP>        e.g.  Walk 12 tiles: 1
<action>: <XP>              Land a fish: 4 (x difficulty 1-3)
```
Scale: an ordinary action is 1-5 XP, a big moment 10-25; heavy use is about 100 XP a day.
Skill level L -> L+1 needs 20 x L XP (level 3 = 60 XP total, level 10 = 900).

## Filled-in example

Exploration's current tree in this format: `demo/features/skill-exploration/TEMPLATE.md`.
