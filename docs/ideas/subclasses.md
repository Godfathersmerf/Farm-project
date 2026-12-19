# Subclasses within skills

Status: idea only. Park it if it makes things too complicated.

## The idea
Each skill splits into a few subclasses, so a player can lean into one style inside a skill
(a Speech player who's a trader, not a friend-maker).

## The cheap version already exists
Every tree has 3 columns, and in the built trees each column is already a theme.
Naming the columns gives subclasses for almost no code.

| Skill | Column 0 | Column 1 | Column 2 | Wanted, no room yet |
|---|---|---|---|---|
| Farming | Hand (tilling, labor) | Grower (water, soil) | Seedkeeper (seeds, market) | Cook |
| Exploration | Wanderer (walking) | Woodsman (wood) | Angler (fishing) | Delver (mine, maps) |
| Combat | Striker (attack) | Dancer (dodge) | Brawler (toughness) | Guardian (crew, bosses) |
| Speech | Friend (friendship) | Confidant (insight, secrets) | Trader (prices, favors) | Mediator / Notary (town roles) |

Names are placeholders. Column themes are read from the perks in `scripts/skills/*.gd`.

## Three levels of commitment
1. **Labels (cheapest):** show the subclass name over each column on the skills screen. No rule changes.
2. **Specialization (medium):** at a skill level (say 6) the player picks one subclass. Its perks cost 1 less,
   or it gets one bonus perk. Other columns stay open. Needs a small framework change (a saved choice per skill).
3. **Separate trees (expensive):** each subclass gets its own grid. Solves the room problem, but triples or
   quadruples the perks to design, balance and test.

Recommendation if picked up: start at 1, try 2 once the trees settle, avoid 3 unless one skill clearly outgrows its grid.

Update: the right-hand column (Delver, Cook, Guardian/Smith, Mediator/Politician) became the four jobs in
[../design/jobs.md](../design/jobs.md), so subclasses only need to cover the three built columns.

## What it might fix
- **Room for new systems:** the right column is where Delver, Cook, Guardian and Mediator would go. With 12 slots,
  adding one means a 4th column or splitting a skill (e.g. Exploration into Outdoors and Delving).
- **Identity:** "I'm an Angler" is easier to feel than "I'm Exploration level 9".
- **Town life:** Speech subclasses map onto the social jobs in [speechcraft-path.md](speechcraft-path.md).

## Risks
- A 4th column breaks the 3-column grid the framework and skills screen assume.
- Exclusive picks fight the framework's "buy any perk you can afford" rule (same issue as pick-1-of-3 capstones).
- More names for players to learn in a cozy game.
