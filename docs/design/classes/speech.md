# Class: Speech (speechcraft)

Role: a full path where you live as a townsperson and make a life through talking, and a multiplier for the other classes.
Code: `scripts/skills/speech.gd`. Hint: "Rises when you greet, chat with and gift villagers, finish their favors, and haggle at the stall."
Raw idea: [../../ideas/speechcraft-path.md](../../ideas/speechcraft-path.md)

## Systems
- Friendship 0-100 per villager, shown as hearts (built). Trust tiers in the idea doc map onto this.
- Talk once a day, one gift a day, loved gifts (built)
- Villager memory of facts about you (built, `VillagerMemory`)
- Gossip: rumors spread between villagers (built, `gossip.gd`)
- Favors from villagers that pay gold (built: Juniper's quest; Deal Maker boosts favor pay)
- Debt: favors owed both ways, callable later (proposal)
- Secrets: things villagers tell you; keep, trade or spread (proposal; can build on memory and gossip)
- Topics and tone: 3-5 topics per villager, warm / blunt / playful (proposal; scripted fallback needed when AI is off)
- Moods from season, weather and events (proposal)
- Trust decay when you ignore someone; rival loyalties (proposal)
- Social jobs: innkeeper, matchmaker, mediator, town crier, notary (proposal)
- Hosting events: weddings, festivals, feuds (proposal; story beats like Mira's festival pie are a start)
- Home you furnish and host visitors in (proposal)

## Tree
| Row | Level | Now (built) |
|---|---|---|
| 0 | 1 | Warm Greeting, Gift Sense, Haggler |
| 1 | 4 | Thoughtful Giver, Confidant, Market Charm |
| 2 | 8 | Good Word, Generous Heart, Deal Maker |
| 3 | 12 | Beloved |

Columns: friendship / insight / trade. Target: rows 3 / 6 / 10 to match the others (proposal).

## Capstones (target: three)
- Beloved (built): everyone gains friendship each morning
- Conversation Ledger: see every villager's social web, who likes and owes whom (proposal)
- Public Hearing: rally the town behind a shared project; ties to the rebuild votes (proposal)
- Quiet Word: settle a town crisis without spending resources (proposal)
Four candidates for three slots: pick which one goes, or fold Beloved into Conversation Ledger.

## Progression feel (target)
- Acquaintance (rows 0-1): learn topics, first trust, host one small event
- Local figure (row 2): a social job, brokering, call in favors, recruit one trusted crew member
- Town voice (row 3): council seat, rebuild vote, full crew

## Gives
- Farming: higher crop prices (Market Charm built; trust-tier prices proposal)
- Exploration: rumors of unmapped places, trusted crew
- Combat: notary favor opens top bounties, smith trust lowers gear prices, mediator defuses disputes

## Needs
- Farming: gifts and catering
- Exploration: finds, fish and secrets to trade
- Combat: bounty results that raise standing

## Risks
- Writing cost: build topics as data; hand-write only the main villagers (4 now: Juniper, Mira, Bram, Wren).
- Gaming trust: decay and rival loyalties stop players spamming the best option.
- AI rule: game code decides friendship, debts and secrets; the AI only writes the lines.
