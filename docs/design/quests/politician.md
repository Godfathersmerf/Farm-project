# Quest line: Mayor of Willowbrook

```
Job: Politician      Lead skill: Speech
Mentor: Wren (mail carrier; hears everything)
Goal: win the election and become mayor
Status: draft (2026-12-19)
```
Needs two new systems: approval (town-wide) and rumor tone. See ../jobs.md.

### Ch1: The mail route
id:         politician_1
Skills:     S, E
Giver:      Wren, outside the post office, mornings
Gate:       speech >= 3
Hook:       Wren's knee is sore. "Ride the route with me? You'll meet everybody."
Objectives:
  - visit each stop on Wren's route in one day
  - talk to every villager that day
Rewards:    see which rumors are going around and who has heard them
Sets:       quest.politician = 1
Remember:   wren: "{player} rode the mail route with me."
Done:       "Now you know where everyone is and when. That's half of it."

### Ch2: Hear them out
id:         politician_2
Skills:     S
Giver:      Wren
Gate:       speech >= 3, quest.politician == 1
Hook:       "Everyone wants something. Most never say it."
Objectives:
  - learn_fact(each villager, want)
Rewards:    the social web: who likes, owes and needs whom
Sets:       quest.politician = 2
Done:       You could draw the whole town on a napkin now.

### Ch3: A favor for a favor
id:         politician_3
Skills:     S, F
Giver:      any villager whose want you learned
Gate:       speech >= 6, quest.politician == 2
Hook:       Two villagers each want what the other can give, and neither knows it.
Objectives:
  - introduce the two (flag favor_brokered)
  - host(harvest supper) with at least 3 villagers
Rewards:    brokering favors; hosting
Sets:       quest.politician = 3
Gossip:     both villagers start "{player} got us talking"
Done:       Two people who didn't speak last month are sharing a table.

### Ch4: Trouble on the board
id:         politician_4
Skills:     C, S
Giver:      a villager with a problem (crows in the field, something in the mine)
Gate:       speech >= 6, quest.politician == 3
Hook:       Someone needs help nobody's offered.
Objectives:
  - post_bounty() for their problem, and bounty_done(1) (you or anyone may finish it)
  - settle a feud between two villagers (choice in a story beat)
Choice:     "Side with one" -> +friendship with them, -with the other | "Find a middle way" -> smaller gains for both
Rewards:    the town board
Sets:       quest.politician = 4
Done:       People start bringing problems to you first.

### Ch5: Election day
id:         politician_5
Skills:     all
Giver:      Wren ("Someone ought to run. Why not you?")
Gate:       speech >= 10, quest.politician == 4, approval >= 50
Hook:       The town will vote at the end of the season.
Objectives:
  - campaign: talk to every villager during the campaign week
  - win a majority of votes (each villager votes on friendship + rumor tone)
Rewards:    Mayor: call rebuild votes, run the town board and festivals
Sets:       quest.politician = 5, flag mayor
Lose:       no penalty beyond the loss; run again next year
Remember:   all villagers: "{player} is the mayor."
Done:       Wren delivers the result herself, grinning.

## After the finale
Repeatable loop: mayor's duties; calling rebuild votes; one festival decision a season.
Unlocks for post-game: mayor.
Open: an opposing candidate (a new villager) or not.
