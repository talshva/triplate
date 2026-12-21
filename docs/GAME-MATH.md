# TriPlate game math (registry of 21 Dec 2026, 4,918,851 vehicles)

## 1. Chance of a number
Each number n has c(n) vehicles that carry it in a counting position (7-digit: middle three;
8-digit: first or last three; 6-digit: either three; 5-digit: the three). Chance per car = c(n)/T.

| Group | c(n) | 1 in |
|---|---|---|
| x01-x05 (series digits of new plates) | ~75,000 | ~65 |
| regular 100-899 | ~5,700 | ~860 |
| 900-949 (new plates only partly reached 9xx) | ~2,700 | ~1,800 |
| 010-099 and 950-999 (old plates only) | ~2,000 | ~2,450 |

950-999 gets easier over the years as new plate numbers reach 95x; 0xx never does
(new plates never start with 0 and their last three end 01-05).

## 2. Length of a lap (strict order, no skips)
Expected cars to see before finding n = T/c(n). Sum over the lap:

| Reach | Cars | 100 cars/day | 300/day | 1,000/day |
|---|---|---|---|---|
| 100 | 230,566 | 6.3 y | 2.1 y | 0.6 y |
| 310 | 407,833 | 11.2 y | 3.7 y | 1.1 y |
| 500 | 571,074 | 15.6 y | 5.2 y | 1.6 y |
| 1000 (lap) | 1,111,384 | 30.4 y | 10.1 y | 3.0 y |

A team of k players sees k times the cars, so divides the time by k.
010-099 alone is 216,847 cars, 20% of the lap.
(An earlier simulation overstated these times by ~1.6x; it under-counted 8-digit plates.)

## 3. Points (in the app since 21 Dec, after comparing Pokémon GO and Munzee)
Small round steps, rarity rewarded mostly by collecting:
- Number find by difficulty: very easy 50, easy 80, medium 100, hard 150, very hard 200. Lap ~110,000.
- Rare plate, first of its kind / repeat: 1 in 100k+ 1,000/100; 10k+ 500/50; 1k+ 200/20; 200+ 50/5;
  commoner kinds 0 (card only). Veteran car 50/5. All first-of-kind together ~10,000.
- Lap bonus 9,999; the medal is the real prize.
- Expected points per car seen: ~0.1 from numbers + ~0.1 from rare plates. 300 cars/day ~ 20,000 a year.

## 5. Skips
Flat 300, +150 per further skip in a lap. No hard-number discount: skipping a hard number already costs
more in the points it would have paid (200 vs 100), and a skipped number found later still counts.

## 6. Target pace
- Solo, 300 cars/day: 100 in ~2 years, lap ~10 years (the original game took 12 years to 310).
- Team of 4: 100 in ~6 months, lap ~2.5 years.
- Short-term progress comes from rare plates, veteran cars, streaks and the garage.

## 7. Skip cap (21 Dec): at most 3 open holes
Simulation `tools/skip_sim.c` (registry odds, 300 cars/day, 300 runs, 3 laps; skips: 5 at start, +1 per
3 sightings of the previous number, bought at 300+150; rare plates ~0.1 pts/car):

| Strategy | Cap | Reach 100 | Lap 1 | 3 laps | Holes lost at lap end |
|---|---|---|---|---|---|
| No skips | - | 2.1 y | 10.2 y | 30 y | 0 |
| Skip only very hard numbers | none | 1.4 y | 8.2 y | 22 y | 56 |
| Skip only very hard numbers | 3 | 1.4 y | 8.5 y | 24 y | 3 |
| Skip everything, buy whenever possible | 3 | 1.5 y | 8.2 y | 25 y | 0 (but ~14k points left of ~230k) |

No runaway: the best strategy is ~20% faster per lap, and the cap stops mass-skipping the hard numbers.
The earned skip (3 sightings) is the biggest feed, ~1 in 8 hard numbers.
