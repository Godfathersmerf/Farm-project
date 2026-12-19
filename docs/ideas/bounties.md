# Bounties

Status: built (2026-12-19, `scripts/bounties.gd`; see "As built" at the end). A town board where villagers post problems that need a hand, mostly a fighting one.

## Why
- Combat has no structured goals today beyond the mine. Bounties give a Combat player a reason to fight that ends in a person.
- They're the obvious place to fall into "random quest" filler. The rules below keep them written and tied to the town.

## Rules
1. **Every bounty has a who and a why.** Posted by a named villager about something real in the game
   ("crows are at my seedlings", "slimes have come up out of the mine into the forest").
2. **Triggered by events, not dice.** A bounty appears because something happened: crops are planted, a storm
   knocked a tree down, the mine has gone unvisited for a week. Game code checks the facts.
3. **Few at a time.** At most 3 on the board. An empty board is fine.
4. **Anyone can take one.** No job needed.
5. **Cozy.** Pests, monsters and trouble, never people.

## Two kinds

### Town bounties (the ongoing loop)
Small, come back over time, each from a villager with a reason. Pay gold, friendship with the poster, Combat XP.

| Bounty | Posted by | Triggered when | Skills |
|---|---|---|---|
| Crows at the seedlings | Juniper or you | crops planted (the `crows` story beat already exists) | C, F |
| Slimes in the forest | Wren (her route goes through) | forest slimes not cleared for a few days | C, E |
| Something in the river | Bram | fishing with no bites for a while | C, E |
| A floor gone wild | anyone | a mine floor not visited for a week | C |
| Fetch it back | any villager | an item lost in a story beat (the locket chain is a model) | E, S |

### Named bounties (written once, found through rumor)
Unique creatures with a story. Each one is done once and leaves a mark: a trophy by the board,
a villager who stops worrying, a place that opens up. They can use the `boss` flag that `monsters.gd` already has.
Built already: the **Slime King** boss on the Old Mine's bottom floor (Bram remembers when you beat it).
It's the natural first named bounty, or the guardian in the Delver quest line.

| Tier | Unlock | Example |
|---|---|---|
| Mid-game | Combat 6 + a rumor | The big slime that blocks the forest path north |
| Late | Combat 10 + Delver chapter 3 | The guardian of the sealed stairs (shared with the Delver quest line) |
| Post-game | Combat 15 after any job finale | A legend from Bram's stories, deeper than the bottom floor |

Post-game named bounties follow the same rules as the hidden quests in [post-game.md](post-game.md):
hidden, found through villagers, finite.

## How it ties in
- **Politician:** posting a bounty for someone's problem raises approval; seeing it finished raises it more
  (chapter 4 of [their quest line](../design/quests/politician.md)). The mayor runs the board.
- **Combat:** the main source of structured fights outside the mine. Combat-only players get a loop that ends in people.
- **Farming and Exploration:** many bounties protect crops or clear paths, so they come from those players' lives.
- **Speech:** finished bounties start good rumors about you.
- **Smith:** some rewards could be orders or ore instead of gold.

## Open questions
- Who owns the board before anyone is mayor? (Suggest: Wren pins notes up at the post office.)
- Do town bounties expire, or wait? (Suggest: wait, unless the problem goes away on its own, like crows after harvest.)
- Can a villager post a bounty you've already fixed? (Game code should check the fact is still true.)

## As built (`scripts/bounties.gd`)
- The town notice board (areas.gd kind `board`, `"system": "bounties"`) lists bounties: who, why, reward, progress.
  Take one ("I'll handle it"), turn it in at the board or by talking to whoever posted it. Max 3 up, named included.
- Town bounties (game code checks the fact each night; the villager posts after `patience` days):
  crows (Juniper; 3+ seedlings, no scarecrow flag; real Crow monsters appear on the farm; leave after harvest),
  forest slimes (Wren; no forest monster beaten for 3 days), a floor gone wild (Bram; a floor you've visited,
  untouched for 7 days), firewood (Mira; a rainy morning, bring 5 wood), Bram's lucky coin (once; bring an old coin).
  Rewards: gold, friendship with the poster, Combat XP (Exploration XP for fetches). Cooldowns stop repeats.
- Named, once each: the Slime King (Bram's hint when you reach floor 3) and Old Gloop (Wren's rumor at Combat 6;
  a big slime on the forest path). Done: trophy line on the board, a memory for the poster, a good rumor.
- Posting (`town_board`, also `brokering` since Politician ch4 asks you to post one): pin up a villager's current
  trouble before they do. A posted bounty nobody takes is answered by a villager after 3 days (still `bounty_done`).
- Events: `bounty_posted {id, by, for}`, `bounty_done {id, by, for}` (by = "player" or a villager id).
- Debug: `bounties`, `bounty <id>`, `bdone <id>`, `named [id]`. Tests: `tests/bounties_test.gd`.
