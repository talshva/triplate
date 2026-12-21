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

## 3. Points for numbers (in the app since 21 Dec)
points(n) = K / c(n), with K chosen so the lap sums to exactly 1,000,000 (largest-remainder rounding,
computed in the app from the monthly stats). Finishing a lap adds 999,999, so a lap is worth 1,999,999.
K/T = 0.90, so points ~= 0.9 x "1 in N": x01 ~56, regular ~780, 0xx ~2,100.
Expected points per car seen while hunting = 0.9, whatever the target.

## 4. Rare plates (proposal)
Under the same proportional rule every rare kind would pay 0.9 per car seen, so 20 kinds would pay
~18 points per car and drown the numbers. Instead:
- rare points = oneIn / 20, only for kinds rarer than 1 in 500 (collectible); commoner kinds pay 0.
- Expected rare points per car ~= 20 kinds x 0.05 = ~1.0, about the same as numbers (50/50 split).
- Full straight (1 in 2.46M) ~123,000; palindrome (1 in 1,963) ~100.

## 5. Skips
Earning ~1.9 points per car (numbers + rare). A skip on a very hard number saves ~2,450 cars
= ~4,650 points of earning. Price: 4,000 + 2,000 per further skip in a lap, half on very hard numbers
(2,000, 3,000, 4,000, ...). So the first 3 bought skips on hard numbers are worth it, then not:
skips trim the hard stretch without replacing the hunt.

## 6. Target pace
- Solo, 300 cars/day: 100 in ~2 years, lap ~10 years (the original game took 12 years to 310).
- Team of 4: 100 in ~6 months, lap ~2.5 years.
- Short-term progress comes from rare plates, veteran cars, streaks and the garage.
