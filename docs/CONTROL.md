# The switch for everyone

`data/control.json` (TriPlate) and `data/control-dev.json` (TriPlate Dev). The app reads it at every opening and on coming back,
from build 11 on. A change reaches players within minutes, and those offline when they connect. Edit it on GitHub and commit to main.
Try every change in control-dev.json first.

| Field | What it does |
|---|---|
| `reset` | A moment in UTC, such as `"2027-01-15T18:00:00Z"`. Games started before it start over, once. Players keep friends, nickname and account. Use the time now, not the future. The game from before stays on each phone. |
| `restore` | The same text as `reset`: the reset was a mistake. Whoever was reset gets the game from before it back (finds made since are lost); whoever wasn't is left alone. Only on the same phone. |
| `points` | Raise by one: points are counted again from the cards, by the rules of the player's version. Points from numbers sent to friends don't change. |
| `minBuild` | Builds below it show only "there's a new version". Raise it only after the new build is available to everyone. |
| `link` | Where "Update" leads. Empty: the TestFlight link. After the App Store: the store page. |
| `he`, `en` | Why, in the players' words. Shown with a reset or a recount. |

A bug that gave points: fix it, release, `minBuild` to the fixed build, then `points` + 1. Reset only when the finds themselves are wrong.
