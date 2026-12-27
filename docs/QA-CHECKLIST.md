# TriPlate QA checklist

Everything here is done from **developer mode** (Settings → About → tap the opened text 7 times).
In Settings → "בדיקה" (the test lab) you can force the registry's answer, add finds, replay the
opening screen and show any new-car animation. Under the camera there is a **fake read** row:
type a plate and it goes through the full path as if the camera had read it.

Tip: set the registry answer to **נמצא** (found) for most tests, so made-up plates count.

## 1. First launch
| Check | How |
|---|---|
| Opening screen: car drives, 999 grows into the logo, TriPlate appears | Test lab → "הצגת מסך הפתיחה" |
| Status line: updating / updated / failed | Pick each in "מסך הפתיחה", then play it |
| Each car's speed on the opening screen | Add finds to unlock cars (below), then play the opening |
| Nickname screen | Test lab → "כינוי" |
| Terms screen, including the fair-play line | Test lab → "תנאים" |
| Walkthrough | Settings → "איך משחקים?" |

## 2. Reading plates (fake read, registry = found)
| Plate to type | Expect |
|---|---|
| Old plate with the target in the middle, e.g. target 000 → `12-000-34` | Find card, +100 |
| New plate, target in front or back, e.g. `000-45-678` | Find card, +75 |
| Collector plate `750-000` | Counts for 750 and 000 |
| Historic plate `12-000` | Counts for 000 |
| Motorcycle `12345678` read as two rows | Same as a new plate |
| A plate without the target | Message, no card |
| The same car again (same plate) | "already counted" message |
| Something that isn't a plate, e.g. `12-34` | "זו לא נראית כמו לוחית" |

## 3. Registry answers
| Registry mode | Plate | Expect |
|---|---|---|
| לא נמצא | Normal plate | Soft "not in the registry" message, doesn't count |
| לא נמצא | Rare 7/8-digit plate, e.g. `12-345-67` (full run) | Same soft message, no card and no celebration |
| לא נמצא | 5- or 6-digit plate | Not counted (needs the registry) |
| אין רשת | Any plate | "אין חיבור למאגר" message |
| אמיתי | A real plate you know | Real make/model/colour on the card |

## 4. Rare plates (registry = found)
Each should show its card and points and land in the right pile (Collection → נדירות).
Checked against the game's own rules:

| Plate | Kinds it matches |
|---|---|
| `12-345-67` | רצף מלא, סולם, רצף של 6, רצף של 5, כולן שונות |
| `31-032-33`, `50-040-30`, `33-022-11` | מדרגות |
| `31-415-92` | פאי |
| `77-777-77` | כל הספרות זהות (+ 6/5/4/3 זהות, קבוצות אחידות, פלינדרום…) |
| `12-121-21` | זיגזג מלא, פלינדרום דו-ספרתי, רק שתי ספרות, פלינדרום, זיגזג |
| `55-777-66` | קבוצות אחידות, פול האוס, זוגות בקצוות, 3 זהות, שני זוגות |
| `135-79-135` | קפיצות של 2, תאומים |
| `750-834` | לוחית אספנות |
| `12-345` | לוחית היסטורית |

Veteran car: set the registry answer to **ותיק** (a 1993 car) and fake-read any plain plate,
e.g. `12-345-89`. Expect the "רכב ותיק" card and pile. With **נמצא** (a 2021 car) the same plate is not rare.

Every read with a registry answer also shows the car's make, model, year and colour under the message.

A plate matching several kinds shows in every one of those piles but scores only its best kind.
Note: plates with 000 in them (e.g. `12-000-34`) also match "3 זהות", so they get a small rare bonus.

## 5. Skip
| Check | How |
|---|---|
| A new game shows 3 skips | Clear progress; the button under the target shows "דילוג · 3" |
| Using a skip | Tap it → "לדלג על X?" → "דלגו": the target moves on, "דילוג · 2" |
| Back of the plate | After the first skip of a cleared game the target plate turns over by itself with "המספרים שדילגתם עליהם בגב הלוחית" above it, and turns back after 2 s. After that, tap the plate to turn it; it returns by itself after 5 s; 1 to 3 numbers, one below the other |
| Window full | After 3 skips the button is grey; tapping it says "השלימו מספר שדילגתם עליו כדי לדלג שוב" |
| Filling a skipped number | Skip 002, then fake-read `12-002-34`: "השלמתם את 002!" in green, its points, 002 turns green on the wall, and the button shows one more skip |
| New lap | Open holes from the old lap are dropped; back to 3 |

## 6. Laps and the rocket
1. Set the target to 999.
2. Fake-read `12-999-34`.
3. Expect the full-lap card (+500,000), the hunt back at 000, then the new-car animation for the rocket.

## 7. Cars and badges
| Check | How |
|---|---|
| New car after a find | Bring finds to 9, 49, 99, 249 or 499 with "+1"/"+10", then fake-read the target |
| Each new-car animation | Test lab → each car button |
| Garage: earned cars in colour, current one framed, locked ones show what's needed | טבלה → הפרופיל שלי → "עיצוב הרכב" (or tap the car): cars and accessories in one window; the x closes it; tapping a car only chooses it |
| Badges at 1, 5, 10, 25, 50, 100… finds | Add finds, then find one more; check the badge line on the card and the badges screen |
| Streak badge and streak count | Test lab → "רצף 7 ימים" |

## 8. Capture screen
| Check | How |
|---|---|
| "קיימות במאגר X לוחיות · 1:Y" and the difficulty meter | Set different targets: a rare one (e.g. 056) and a common one (e.g. 601) |
| Number facts first, then general facts every 10 s; tap advances | Watch the "הידעתם?" box; change the target and see it restart |
| Taxi hint (ends in 26 / 25) | Fake-read `12-345-26` |
| Zoom slider, pinch, tap to focus, flash | On the live camera |
| Driving lock | "הדמיית נסיעה ברכב" toggle |

## 9. Screen check (silent)
| Check | How |
|---|---|
| A phone/monitor plate close up at 1× is ignored without a message | Point at a plate on a screen; the dev line shows `[ignored]` |
| A real car is never held back | Real cars should always be accepted; watch for `[ignored]` on real cars and report it |

## 10. Other
| Check | How |
|---|---|
| Hebrew / English | Settings → "שפה"; the EN button is only on the opening screens |
| Light / dark | Settings → the sun and the moon; until one is tapped the app follows the phone |
| Rules | Settings → "חוקים" (no longer on the main bar) |
| Dark / light appearance | Settings → מראה |
| Share text | Settings → שיתוף |
| Leaving developer mode hides everything and stops the sample collector | Tap the About text 7 times again |
| Clear progress | Settings → מחיקת ההתקדמות |

## 11. Cloud save (signed in)
| Check | How |
|---|---|
| Backup time | Settings → "גיבוי בחשבון" shows a time a few seconds after a find |
| New phone | Delete the app, install, sign in with the same Apple ID: number, points, skips, album and rare photos come back, and the board row stays |
| First screen | After a new install the app is signed out and opens on the welcome screen. Signing in with an account that has a game skips the nickname, the terms and the guide; without an account → nickname |
| Sign out | Settings → sign out: the welcome screen comes back, with sign-in or "המשך בלי חשבון". After continuing without, Settings has "התחברות" |
| Two games | Delete the app, install, find or skip something BEFORE signing in, then sign in: the choice screen appears; each answer keeps that game |
| Offline | Airplane mode, find a number, go back online, open the app: the backup time updates |
| Clear progress | Clears the backup too; signing in on another phone starts from 000 |

## 12. Friends (signed in)
| Check | How |
|---|---|
| Sending, one phone | Test lab → "חבר שמחפש 345", registry = נמצא, fake-read `12-345-90`: the rare card, then the offer below the camera → send → about 4 s later "345 התקבל" and points |
| Receiving, one phone | Test lab → "מספר מחבר" → accept: "קיבלתם את…", the target moves on, no points, light blue on the wall |
| Same car twice | Read the sent car again: no offer |
| Two phones | Phone A shares its code, phone B types it: both see each other. A reads B's target → send → B accepts → A gets the points |
| Decline | B taps "לא תודה": A gets no points and can use the car again |
| Remove | A removes B: gone on both. B can't add A back; A can add B |
| Invite link | Friends → invite → open the link on another phone → "פתיחה ב-TriPlate" → "להוסיף את…?" → added on both |
| Pasting | Paste the whole invite message in "קוד של חבר": it finds the code |

## 13. First-run permissions
The guide has two pages, then the tour starts by itself: capture, collection, board. The camera page shows for a moment, darkens, and lights one part at a time; dim blinking arrows halfway down ("הבא", "הקודם", at the end "בואו נשחק"); no waiting, quick taps always go on; the next tab's button lights up before the tour opens it; the last stop is friends with the travelling number, then a tap anywhere goes on. "דלג על הסיור" (bottom corner) ends it, and it finishes on the camera. Settings → "איך משחקים?" plays both again.

New install: after the terms one screen explains camera and motion; one tap brings up both iOS questions, then the guide.

## 14. Profiles, requests, badges, accessories
| Check | How |
|---|---|
| Long lists | Test lab → "הרבה שחקנים": scroll the board and the friends list, search a friend, open a player, switch the four tiers. Fake-read `12-345-90` → "בחירת חבר". Restart the app to clear |
| Request | On a player who isn't a friend: "שליחת בקשת חברות" → the other phone gets a red dot on the board tab → accept → friends on both |
| Accessories | הפרופיל שלי → "עיצוב הרכב": put on a duck; it shows on the opening screen, on your page and, on another phone, on your public page |

## 15. The private map
| What | How to see it |
|---|---|
| Explanation, then iOS's question | Collection → map button, first time only. One "המשך" button |
| Refused | The map opens with "המיקום כבוי" and a button to the phone's settings; scanning works as before |
| Empty map | Allowed, before any find: "המציאה הבאה שלכם תופיע כאן" |
| A real find | Allow, find a plate: it is on the map within a few seconds. Tap it: the car's card |
| Many finds | Test lab → +100, then "פיזור כל הכרטיסים על המפה": yellow pins with counts; tapping zooms in, and opens the cards when they can't be parted |
| Town badges | After scattering: "3 ערים", "10 ערים", "מצפון לדרום" are announced once the town names arrive |
| Delete | The trash button deletes the places, not the cards. "מחיקת ההתקדמות" deletes them too |
| Private | Nothing about places in Firestore: the save, the player row and the rare plates have no lat/lon |

## 16. New rare plates
| What | How to see it |
|---|---|
| Tiers closed | Collection → נדירות: every tier is closed at first |
| Green dot | Find a rare plate: a dot on "נדירות", on its tier and on its kind. Open the kind: all three go |
| No false news | After updating, or signing in on a new phone, older plates have no dots |

## 17. Feedback and rating
| What | How to see it |
|---|---|
| Feedback | Settings → משוב: the questions change with the kind; empty can't be sent; signed out shows the Apple button. Sent ones appear in Firestore → feedback. With an image: click the pencil on `photo`, copy the whole text (the list shows only its start), Cancel, and paste it into a browser's address bar |
| Offline | Airplane mode, send: after 8 seconds "תישלח כשיהיה אינטרנט", and it arrives once online |
| Rating | TriPlate Dev only: set the next number to 009 and find it. Apple's window opens after the new-car animation, once. Nothing shows in TestFlight |

## 18. Build 7
| What | How to see it |
|---|---|
| On and off | 28-252-32: a card "כן ולא", bronze |
| Opening | Sentences change while the car drives, then "הכול מעודכן" with the number of vehicles. Airplane mode: "לא ניתן לעדכן" |
| Removed friend | Remove, then "שליחת בקשת חברות" on their page: "הבקשה נשלחה", and they must approve |
| My profile | Leaderboard → "הפרופיל שלי", or tap your own row: car, figures, activity, rare plates. No finish date |
| Send a used car | A friend needs a number from a car that already counted for you: the offer appears (after the celebration) and says it earns no points. Send it: they get the number, your points don't change. The same car again: a line says it was already sent |
| Two cars, one number | Send 002 to a friend, then read another car with 002 while they haven't answered: it is offered to another friend who needs it, with a line that the first was already sent. If nobody else needs it, only the line |
| Gift | Friend sends a number while your app is closed. Open it: after the opening screen a wrapped box drops in, shakes and opens, the number jumps out with confetti; "קבלה" or "התעלמות" (the friend can then use the car again). Test lab → "מספר מחבר" shows it with one phone |
| Two gifts | Accept the first: the second box drops in at once, with nothing said about it before |
| New accessory | Test lab → "אביזר חדש" shows each one. For real: the first rare plate gives the duck: after the card, "הישג חדש: נדירה ראשונה" and the duck hops onto the roof of your car. It is on the car from then on; take it off in "עיצוב הרכב" |
| Remove a friend | On a friend's page, beside "חברים": "הסרת חברות" asks first, then the page offers a friend request again |
| First hundred | While hunting 000-099 the target shows "015 או 15". A pair between the dashes counts: 15-482-37, 48-237-15, 123-15-801. 12-154-67 does not. On a friend's number too |
| Guide, first page | The middle panel slides to "להתחלה קלה" after 3 seconds or by a swipe inside it; "הבא" before that slides it first |
| Freeze | On the capture screen the camera button is yellow: press it on a passing car. The picture freezes with a blink, "קוראים את התמונה…", then the answer; it goes live again by itself, or at once with another press. No plate: a line says so. On other tabs the button is grey and only goes back |
| No internet | Airplane mode, find the next number: it counts at once, the card says "הפרטים יגיעו כשיהיה חיבור", several in a row work. Back online: make, model, colour and bonuses fill in by themselves. A made-up plate: a line says it was saved for later, and it never counts |
| Badge progress | Collection → הישגים: "כמעט שם" shows the three closest with what is missing; every unearned badge has a meter (boxes up to 10). Streaks show the current run, "in a day" shows today. Tap a badge: a short explanation |
| Classic badges | "הדרך הקלאסית": 10 numbers up to 099 found as three digits; "שומרי המסורת": 51; "המאה הקלאסית": all 100, gives the gold plate. Pairs and gifts don't count |
| Passing 099 | Test lab → target 99, then read 123-99-801: card, then "המאה הראשונה מאחוריכם!" with the pairs fading, then the racing flag joins the car. From 100 a pair no longer counts, except for a skipped number up to 099 |
| Yellow car | Test lab → "ותיק צהוב", find a number: the card says "מכונית צהובה · +50" |
| Rare car | Test lab → "נדיר", then read 45-182-36: "רכב נדיר!", a card with "פרארי · רק N בישראל", +50. Collection → נדירות → ארד → רכב נדיר: the card and the list of makes with their numbers |
