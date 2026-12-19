# Cooking minigame

Status: idea. Belongs to the Cook job ([../design/jobs.md](../design/jobs.md)).

## Decided (2026-12-19)
- **Anyone can cook from early game, with no minigame.** Auto-cook, quality capped at silver.
- **The minigame is the Cook job's thing, and the Cook job comes mid-to-late game** (tentative).
  Playing it is how you get gold dishes. It's never required.

## Flow
Pick a recipe -> **prep** each ingredient -> **cook** -> dish comes out with a quality (normal / silver / gold).

One button, like fishing (`fishing_minigame.gd`): Space / E / click, and the touch Use button.
Same split as fishing: the minigame only reports how well you did; game code decides the dish, quality and buffs.

## Prep: cutting on rhythm
The recipe asks for a cut. Each cut is a beat pattern; tap on the beat.

| Cut | Beat | Taps | Feel |
|---|---|---|---|
| Chop | slow, even | 4 | easy, forgiving window |
| Dice | fast | 8 | speed |
| Thin slice | medium | 6 | tight window, precision |
| Fillet (later, for fish) | hold, release on the beat | 3 | ties fish from Exploration in |

Each tap: perfect / good / miss. Every tap is one "check".

## Cook: heat on, heat off
A heat needle drifts down on its own. Hold to raise the heat, release to let it fall.
Keep the needle in the target band until the timer runs out.

| Method | Band | Time | Feel |
|---|---|---|---|
| Simmer | low, wide | long | patience |
| Sear | high, narrow | short | quick hands |
| Bake | middle, narrow | medium | steady |

- Over the band for more than a moment: scorched (quality drops a step).
- Under the band at the end: underdone (quality drops a step).

## Scoring
- Prep and cook scores combine into dish quality.
- Ingredient quality sets the ceiling: gold-star crops can make a gold dish; plain crops top out at silver.
- Cozy rule: a bad run lowers quality, it never ruins the dish. (Burnt Toast as a joke gift is optional.)
- Job XP: per dish, more for a new recipe and for gold quality.

## Perks that change the minigame
Update: jobs no longer have perks (they use quest lines). These could become Cook quest rewards,
or Farming tree perks.
Fewer checks and more forgiveness, plus a few cross-skill hooks.

| Perk idea | Does |
|---|---|
| Sharp Knife | 1 fewer tap per cut per rank (fewer checks) |
| Steady Hands | wider timing window on cuts |
| Even Heat | needle drifts slower |
| Thermometer | warning flash before you scorch |
| Rescue | once per dish, a scorch counts as a miss instead |
| Batch Cooking | cook 2-3 portions in one run |
| Muscle Memory | auto-cook comes out gold for a recipe you've made gold 3 times |
| Mise en Place | a perfect prep streak widens the heat band |

Cross-skill hooks:
- Farming: gold-star crops raise the quality ceiling.
- Exploration: fish need the fillet cut; foraged items add bonus effects.
- Combat: dish quality sets buff strength and duration in the mine.
- Speech: villager requests name a cut or method; matching it gives extra hearts.

## Risks
- Repetition: a minigame you do 10 times a day gets old (why many farm games skip it). Fixed by silver-capped
  auto-cook for everyone (decided above). Muscle Memory now only lifts that cap to gold for mastered recipes.
- Touch timing: rhythm on phones has input lag. Windows need to be wider on touch, or calibrated.
- Fit with the Cook map: the job (and the minigame) unlocks mid-game; these perks fill the other grid slots.
