# TriPlate: project context (for a new chat)

The working notes behind TriPlate (טריפלייט): every decision taken so far, how the parts fit together, and what's still open. Read this before changing anything.

## What it is
- A native iPhone game, built as a SwiftUI Swift Playgrounds package (`TriPlate.swiftpm`).
- You find Israeli licence plates in order, 000 → 999, using the live camera.
- Tal builds it in Xcode on his Mac (`~/code/triplate`, free Apple ID, team `66GRU9Z89Z`).
- **To update:** `git pull`, then press Run. `Package.swift` already matches what Xcode writes (its header, `teamIdentifier`, and no trailing newline), so don't stash or pop it. The old `stash@{0}` can be dropped.
- Interface languages: Hebrew first, plus English. No emoji in app messages.

## Game rules (decided)
- **Which digits count:**
  - 7-digit plate (12-345-67): the middle three.
  - 8-digit plate (123-45-678): the first three or the last three.
  - 6-digit collector plate (750-834): the first three or the last three.
  - 5-digit historic plate (12-345): the three-digit group.
  - Two-row motorcycle plate (top 721-19, bottom 302): read as one 8-digit number, top row then bottom.
- **Proof is the camera only.**
  - Every read is checked against the data.gov.il registry. A plate that isn't in the registry doesn't count. The message is soft: "לא מצאנו את המספר במאגר הממשלתי…".
  - (22 Dec) A rare plate that isn't in the registry gets NO card, just the soft message (Tal's decision after a Google Photos image of 12-345-90 got an unverified card). Old unverified cards stay in the save but are hidden.
- **Skip (on a repeat sighting):**
  - Say the hunt is on 604. A second 603 shows "ברצינות? שוב 603!".
  - A third 603 pauses the camera and asks "לדלג על 604?" ("מזל רע, אבל הרווחתם את זה").
  - Choosing to keep searching (or dismissing the dialog) gives +50 points.
  - The skip is offered only once, and skips can't be stacked.
- **Points:**
  - Find: 100 (5/6/7-digit plates), 75 (8-digit plates).
  - Full lap (999): 500,000, then the hunt restarts at 000.
  - Rare bonus: about 1 point per 10 vehicles in the real registry odds (2 significant figures, minimum 3).
  - A plate scores only its best rare match, but it appears in every album pile it matches.
- **Facts box ("הידעתם?"):**
  - Facts about the current number come first, then general facts in a carousel: every 10 s, or immediately on tap. The carousel resets when the target changes.
  - Spell Mazda "מאזדה".
  - Taxi plates almost always end in 26, rarely in 25.
- **Under the target number:** "קיימות במאגר X לוחיות עם המספר הזה · 1:Y".
- **Number pairs** show left to right inside Hebrew text (wrapped in Unicode isolates).
- **Rare tab:** piles by category. Found piles first, rarest first; locked piles are faded. "×N" badge; tapping opens a detail sheet.
- **Boot screen:** "מעדכן את המידע ממאגר הנתונים…", then "המידע מעודכן", or "לא ניתן לעדכן כרגע…".

## Data
- **Registry tables checked by the app (data.gov.il, CKAN `datastore_search`):**
  - main `053cea08-09bc-40ec-8f7a-156f0677aff3`
  - public `cf29862d-ca25-4691-84f6-1be60dcb4a1e`
  - import `03adc637-b6fe-402b-9937-7c3d3afc9140`
  - heavy `cd3acc5c-03c3-4c89-9c54-d40f93c0d790`
  - motorcycles `bf9df4e2-d90d-4c0a-a400-19e15af8e95f`
- **Registry quirks:**
  - `tozeret_nm` is cut at 15 characters. `MakeName.display` restores country names (תאילנד, קוריאה).
  - The site rate-limits requests (bursts of 403).
- **Monthly statistics:**
  - `tools/update_stats.py` writes `data/stats.json`. The GitHub Action `update-stats.yml` runs it at 02:17 UTC on the 1st of each month, or on demand.
  - The app downloads the file from raw.githubusercontent at boot and saves it when the bytes differ.
  - The file holds: total, per-number counts, top brands, facts, and rare counts/odds/points.
- The rare-pattern rules exist twice, Swift `PlateLogic.matchingKinds` and Python `rare_matches`. **Keep them in sync.**
- 27 rare kinds, including "תאומים דו-ספרתיים", "פלינדרום דו-ספרתי", "לוחית אספנות" (6,032 vehicles, 82 points) and "לוחית היסטורית" (627 vehicles, 780 points).

## Reading pipeline
- Vision text recognition, with pieces on the same line joined and stacked rows joined for motorcycles.
- Fallback: rectangle detection plus perspective correction.
- The yellow share must be at least 0.22.
- `PlateLogic.digits(from:)` checks that the digit groups match a real plate layout, and allows one lookalike-character swap.

## Screen-photo detection
1. Registry check: enforced.
2. Flat/move parallax ratio, judged only below 1.5× zoom with the phone moving: "real r…" or "SCREEN?". Otherwise unknown ("zoom", "? still", "flat ?").
3. Create ML image classifier (Feature Print V2, labels real/screen):
   - Embedded as base64 in `ScreenCheckModel.swift`; the original is `models/TriPlateScreenCheck.mlmodel`. After retraining, save over that file and run `python3 tools/embed_model.py`.
   - Test accuracy 88%, with 3 of 31 real samples called screen. Shown as "AI screen X%".
- **Field results:**
  - Screens held zoomed → AI 100%. A screen at 1× was caught by the flat check only.
  - 4 real cars at night (flash, blur, angle) → AI 0%, flat check said real.
  - Morning, 15 Dec: Mitsubishi 36-402-76 and Nissan 25-455-84 at 2.1× → AI 0%. **Red Skoda Fabia 41-428-54 at 2.5× (soft, wet) → AI 100% in two frames**: a real car the model calls a screen, likely because it learned "soft and zoomed = screen".
- **Proposed fused rule (not built; display only, nothing blocks):**
  - Earlier idea: block when AI ≥ 90% AND the flat check says screen (or can't judge because of zoom). The Skoda shows the "can't judge because of zoom" half would block real cars.
  - Tal does not want player-facing prompts such as "go back to 1×" or "this looks like a screen photo". Any future behaviour must be agreed with him first.
- **Next:** retrain with the new samples (zoomed, soft real cars are the most useful), then recheck the Skoda case.

## TEMP testing tools (keep until Tal says to remove them)
Grey test line, the "בדיקה: המספר הבא" field, the driving simulation, the sample collector (off / real / screen, AirDrop zip), and the AI screen display.

## Later / not now
- Server: leaderboard, how many players found each number, optional city-only location for "cars near you", Sign in with Apple, App Attest.
- TestFlight.
- Special plate colours (police, military, etc.).

## Working setup
- The repo is public: `talshva/triplate`. `gh` works for Actions.
- The Mac bridge (when online) reaches `~/Downloads` and `~/code/triplate`. The Mac's built-in browser can query data.gov.il; the Mac shell is blocked by a proxy.
- None of the Swift is compiled in the cloud. Tal builds it and sends screenshots.

## Plan after the $99 Apple account + Firebase (decided Dec 2026)
- Infra: move from .swiftpm to a regular Xcode project on the new Team ID; Dev app (`com.talshva.triplate.dev`, DEV icon, test tools under `#if DEBUG`) beside the real app; two Firebase projects (dev/prod); App Check + App Attest; TestFlight.
- Opt-in online board: sign in with Apple/Google + terms; intro step inviting players to join.
- Public profile (ProfileView) with the rare-plate photo wall. Photos: plate crop only, no location or exact time; report/remove button. Confirmed cheating resets points.
- Optional GPS: coarse area, 3-digit numbers only, delayed ("003 found within 1 km"); "how many players found this number".
- Team hunt: invite pop-up after the intro and in settings, shared by link (WhatsApp). Up to 4 players. A new team starts at 000. Any member's find moves the shared target; points and rare plates stay personal; one car counts once per team; the team wall shows who found what. Board has Players and Teams tabs. Each player's solo hunt is kept: joining a team pauses it, leaving returns to it; switching teams = leave + join.
- Anti-cheat stays silent: screen filter, registry, community reports. Train only on Tal's labelled samples.
- Later: App Store, Android, bigger profile/gallery, remove TEMP tools when Tal says.
- (22 Dec) Board rank = lap medals, then the number being hunted. Points are a currency to spend (shop to come: garage cars/colours, plate frames, titles, card backgrounds, streak saver). Skips are a window of 3 open holes, nothing to buy.
- (22 Dec) Paid Apple Developer account, same team 66GRU9Z89Z. New `TriPlate.xcodeproj` at the repo root uses the same sources (synchronized folder TriPlate.swiftpm, Package.swift excluded). Debug = "TriPlate Dev" (com.talshva.triplate.dev, DEV icon, its own progress); Release = "TriPlate" (com.talshva.triplate). Run = Dev; Archive = the real app for TestFlight/App Store.
- (22 Dec) Firebase live. Prod project triplate-307f6 (Blaze, ₪20 budget alert, Storage bucket triplate-307f6.firebasestorage.app in US-EAST1), Dev project triplate-dev (Spark). Both: Firestore (default) in me-west1, Apple + Google sign-in enabled, rules from `firestore.rules` published in the console. Config files in TriPlate.swiftpm/Firebase (Dev/Prod chosen by #if DEBUG in Online.swift). The Xcode project pulls firebase-ios-sdk 13.x (Auth, Firestore, Storage, AppCheck) and has the Sign in with Apple entitlement. Board: players/{uid} {nickname, car, target, laps, rank = laps*1000+target, tiers, updatedAt}, top 100 by rank.
- (22 Dec) FRIENDS REPLACE THE TEAM HUNT (decided). Add a friend once, by a short code on the profile or a WhatsApp invite. The app knows friends' targets and open skipped numbers; when the camera reads a real, registry-checked car a friend needs, it offers to send it. The friend must accept. Everyone keeps their own hunt. The sender gets the points (a car pays once), the receiver only the number; received numbers have their own wall color and the board shows how many were received. No weekly limit (Tal: hunting for friends is real work); no visible friend limit (Tal, 22 Dec); a hidden cap of 100 protects the database. Build after public profiles + photos.
- (22 Dec) Friends, sharing to one person (Tal's request): each found car's number goes to ONE person. If several friends need it, the sender picks who. After a find there is also "send to someone" by WhatsApp: a single-use link, first to open it gets it, accepting also makes the two friends. If the receiver doesn't need that number now, they only become friends (no banking of numbers for later).
- (22 Dec) Public profiles: players/{uid}/rares/{cardID} holds each verified rare plate with a ~30 KB JPEG INSIDE the Firestore document (no Firebase Storage, so no Blaze plan needed in either project). Readable by signed-in players only; no date or location. PublicProfileView opens from the board; reporting (reports/{by_player_card}, read in the console) also hides locally.
- (22 Dec) Cloud save (CloudSave.swift): players/{uid}/private/save holds the whole GameStore.Saved (zlib JSON), owner only. `rev` must grow by exactly 1 (rules). Syncs 5 s after a change, on return to the app and on leaving it. Nothing is published to the board until the first check of the account succeeds (`ready`). A fresh or unchanged phone takes the account's game (rare photos come back from the public wall, 480 px); if both moved on, CloudChoiceView asks which to keep. New fields in GameStore.Saved must stay optional.
- (22 Dec) Firebase production project moved back to the free Spark plan; billing account closed.
- (22 Dec) First run: WelcomeView (sign in with Apple, or continue without) → nickname → terms → guide. A new install signs out first (iOS keeps Firebase's sign-in in the keychain). Nothing is published before the terms are accepted.
- (22 Dec) Friends, part 1 built (Friends.swift, FriendsView.swift): codes/{code}, friends/{a_b}, gifts/{id}. Add by code or by sharing the code as text; entering a code makes both friends at once. After a read that didn't move your own hunt, OfferBox replaces the facts box for 15 s. The car is used up on sending (findCars) and freed if declined; points are paid on acceptance. Received cards have `from`, 0 points, don't count as finds, streak or car unlocks. A gift that is no longer needed is declined by itself. Part 2, not built: single-use WhatsApp link to someone who isn't a friend yet (needs a web page for the link), push notifications (needs a server).
- (22 Dec) The test lab opens only in TriPlate Dev (DEBUG). PrivacyInfo.xcprivacy added. TestFlight steps and texts: docs/TESTFLIGHT.md. Nothing is uploaded until Tal does it; he doesn't want the app public yet.
- (23 Dec) No push notifications for now (Tal): friends' numbers and answers show when the app opens. If wanted later: Cloudflare Worker (free) with an APNs key, not Blaze.
- (23 Dec) First two-phone test worked (friend added, number sent). After it: the board tab always opens on the leaderboard; camera notes moved to the top; album cards are in number order with open skipped numbers as empty places, and wall cells open their card; PermissionsView asks camera + motion together after the terms; invite links. Invite page: docs/invite/index.html on GitHub Pages (main, /docs), which Tal must switch on; it opens triplate://friend/CODE (triplate-dev:// for TriPlate Dev). Scheme set in TriPlate-Info.plist + URL_SCHEME.
- (23 Dec) Two real players: 001 and 002 sent by Tal, accepted by Tav, paid. Friend news moved to the bottom; Latin names in Hebrew lines isolated (String.afterPrefix). Build 4 not uploaded.
- (24 Dec) Profiles: ProfileHeader + RareTierWall (ProfileParts.swift) are shared by your own and other players' pages; the four symbols choose the tier, photos under them by kind. Board rows also carry points, finds, streak, badges, gear. "Numbers from friends" is no longer shown anywhere but the wall colour.
- (24 Dec) Friend requests: requests/{from_to}; accepted with a friends doc whose code is ''. Declining only hides it on this phone. A player who was removed can't ask again.
- (24 Dec) Badges in six groups; earned ids are kept in Saved.badges, so a badge is never lost. Accessories (Gear in Cars.swift) come from badges, cars from finds. All platinum is close to impossible (11 kinds, 2-45 cars each). Numbers sent before this version don't count for the sharing badges.
- (24 Dec) Several friends need a car: OfferBox opens OfferPicker; with one friend it sends directly. Test lab "Crowd" fills the board and friends list.
- (24 Dec) Accessories approved by Tal: duck (rare1), neon strips (streak7), balloons (friends5), spoiler (points10000), crown (gold1; sits on the duck's head when both are on), and wheels: donuts (day5), neon (night), gold (shared10). The rocket has no wheels, so they change its flame. The guide has a fourth page about friends, with an invite button when signed in.
- (24 Dec) Top bar has only the settings gear. Rules, language (a row) and light/dark (sun and moon; since 27 Dec flat icons in the app's colours, no emoji) are in settings; About opens on tap. Accessories open in a window over settings (like the guide, with an x) from a "עיצוב הרכב" / "Customize" button beside the garage title (tapping a car only chooses it) ; ones not earned yet are question marks with the badge that gives them (the badges screen also says only "car accessory" until earned).
- (24 Dec) Location plan: Tal likes a PRIVATE personal map (where each number was found, on the phone only) and city badges. Asked for when the map is first opened, never at the start; no effect on points or counting; terms, About and App Store privacy must be updated. Suggested place: a map button in the Collection's top bar. Hints from other players' locations: not now. Not built yet; planned after version 4 is verified.
- (24 Dec) Private map built (Places.swift): map button in the Collection's top bar; first tap explains, then iOS asks. Location read once per find (100 m accuracy), kept in Documents/places.json, NOT in the cloud save (deleting the app deletes it) and never on the board. Town names from Apple's geocoder with the location rounded to about 1 km. Badges: towns3, towns10, towns25, northsouth. Finds made before turning it on have no place. Test lab: "פיזור כל הכרטיסים על המפה".
- (24 Dec) firestore.rules (gear, points, finds, streak, badges, friend requests) published in triplate-dev and triplate-307f6.
- (24 Dec) Build 4 uploaded to TestFlight; code is now build 5. Rare plates: tiers start closed; a green dot on the "נדירות" tab, the tier and the kind marks a plate not looked at yet, and goes once the kind is opened (RareSeen, on this phone only; older cards count as seen).
- (24 Dec) Settings order: display, garage, nickname, how to play, rules, share, about, feedback. Feedback (FeedbackView.swift): four kinds with two questions each, signed-in only, written to feedback/{uid_n} and read in the Firebase console; rules must be published before build 5 is used. Rating: Apple's own window once, after the hunt reaches 010; Apple shows nothing in TestFlight and forbids home-made rating windows.
- (24 Dec) Feedback can carry one image (1280 px, JPEG up to 600 KB, no location) as a data: address in the `photo` field: copied into a browser it shows the picture. No Storage, so it stays on the free plan.
- (24 Dec) firestore.rules with feedback (and its photo) published in triplate-dev and triplate-307f6.
- (24 Dec) Builds 5 and 6 are uploaded (Xcode raised the number itself); 6 should be the one with feedback. The next build is 7.
- (24 Dec) Build 6 has the feedback form; Tal's first message with an image arrived in triplate-307f6.
- (24 Dec) Rarity is ALWAYS counted in the registry, never estimated (Tal). The scan now runs every night (it was monthly). New kind "כן ולא" / "On and off": the same digit in every other place across the whole plate; 5,093 vehicles, 1 in 966, bronze. 8-digit plates end in 01-05, so there only places 2,4,6,8 can match.
- (24 Dec) The opening screen runs through sentences (points first, then a changing order) and ends with the registry's total.
- (24 Dec) Re-adding a friend you removed sends a new request (it used to bring the friendship back at once). A friend code still adds at once.
- (24 Dec) "My stats" and the own profile page are one section, "הפרופיל שלי". The "you'll reach 999 in 2029" line is gone: it was discouraging.
- (24 Dec) When a friend needs the number but the car already counted (or it was already sent), the camera says so. A car still counts once.
- (25 Dec) Automatic tests (.github/workflows/tests.yml, scheme TriPlateTests): every push to main builds Dev and Release on GitHub's Mac, checks the rules (3,000 plates against the registry script, 40 players of 500 random moves), reads 60 drawn plates, goes through every screen in English and Hebrew and taps at random. Pictures and logs land on the test-pictures branch. "The job was not acquired" means no Mac was free: run again. TRIPLATE_TEST starts Dev in a known state. Not covered: the real camera, signing in, friends between two phones.
- (25 Dec) Reading speed: optical flow, depth and brightness measurements run only with the Dev tools open; the screen model is compiled in the background at camera start; the registry is asked at the first reading. No change to when a plate counts.
- (25 Dec) Facts: swipe or tap a side. Board: ties by points, points shown under the number. Yellow words use Theme.accent, which is dark amber in the light appearance.
- (25 Dec) Rare cars (Tal's yes): kinds "רכב נדיר" (500 or fewer in Israel, 50 pts) and "רכב נדיר מאוד" (50 or fewer, 200 pts); the first of EACH make or model pays in full, a repeat a tenth. tools/rare_cars.py lists which registry entries belong together, because the names are typed by hand (a raw count calls a typo "the only one in Israel"); the numbers are always counted, every night, into stats.json `rareCars`. The app only looks up "make|model" there. Tundra, Viper and Audi RS4 were left out: many are entered by code only and can't be counted. To see the registry's real fields and names: Actions → "Look at the registry" (answer on the registry-report branch).
- (25 Dec) A car that already counted for you can also be sent to ONE friend, with no points for you (Saved.given, SentNumber.free). Any car goes to one friend only per lap.
- (25 Dec) A number from a friend arrives as a wrapped gift (GiftView): drops, shakes, opens, confetti, then "קבלה" / "התעלמות". Ignoring is a decline, so the sender gets the car back. Another car with the same number can go to another friend; the offer names who already got one.
- (25 Dec) Several gifts: nothing says more are waiting; accepting one brings the next at once (Tal: surprise). A badge that gives an accessory no longer names it: GearUnlockView shows it joining the car, each in its own way, and it is put on automatically (replacing what was in that place). Test lab can play each one.
- (25 Dec) New kind "מדרגות"/"Stairs": the three groups go up or down by 1, 10 or 11 (31-032-33, 50-040-30, 11-022-33). Counted first: steps of 1: 38 vehicles, 10: 35, 11: 38; only 7-digit plates can have it. Tal chose the name; the kind that had it (every digit higher or lower than the one before, 16 vehicles) is now "סולם"/"Ladder". To count an idea before building it: tools/count_idea.py, Actions -> "Count an idea".
- (26 Dec, Tal) The garage (cars and accessories) moved from settings to "הפרופיל שלי", in one window opened by "עיצוב הרכב" or by tapping the car. A friend's page can remove the friendship.
- (26 Dec) Difficulty, from the registry: 001-004 are 1 in ~67 vehicles, 005-099 about 1 in 2,350 (8-digit plates hardly ever have them), 100-899 about 1 in 1,000 outside the x01-x04 numbers. With 3 skips the first 10 finds take about 3,300 vehicles (median of a simulation).
- (27 Dec, Tal's idea) Easy start: up to 099 the middle pair of an 8-digit plate counts too (123-07-801 is 007). Registry: 005-099 go from 1 in ~2,400 to 1 in 160; the first 100 finds from ~56,000 vehicles to ~3,900 (simulation). The rule goes by the number, not by where the hunt is, so a skipped 098 and a friend's 098 keep it. stats.json: `cars` keeps the old rule for older builds, `early` has 000-099 with the new one. More skips were rejected (Tal: the order loses its meaning). Passing 099 shows HundredView once, then the badge "המאה הראשונה" gives a racing flag. A number on a yellow car pays 50 more. Colour is only in the main and public tables.
- (27 Dec, Tal) The easy start widened: up to 099 ANY pair between the dashes counts (15-482-37, 48-237-15, 123-15-801 are 015): 005-099 now 1 in 38 to 157, about 75 on average. Shown as "015 או 15" beside the target, nothing else. The guide's first panel slides to the easy start. Badges for the old way: classic10 and classic51 (CarCard.pair marks the easy finds). The 100-finds badge is now "מאה מציאות", since "המאה הראשונה" is reaching 100. Tal approved drawings before this was built: he wants that for screen changes.
- (27 Dec, Tal) Badges show progress: "כמעט שם" on top, a meter in every cell, a tap opens a short explanation (BadgeDetail.swift, texts by id). Streak and per-day badges count the current run and today; earned stays earned. New badge "המאה הקלאסית" (all 000-099 as three digits) gives a gold plate on the car's side. No setting for three digits only (Tal, 27 Dec): whoever wants the original game just doesn't capture pairs.
- (27 Dec, Tal) Album cards: every card shows the whole plate with a box around the digits that counted (cards from before have only the number, or the pair with the number below). Kept in CarCard.full for the player only (and their private backup), never on the board; `plate` stays for rare cards. Privacy texts updated.
- (27 Dec, Tal) The guide is two pages (which digits count with the easy start; what is worth more), then a tour of the real tabs (Tour.swift, 7 steps): the camera page shows as it is for a moment, then all goes dark except the part explained, dim blinking arrows halfway down ("הבא", "הקודם", at the end "בואו נשחק"); no waiting, quick taps always go on; the next tab's button lights up before the tour opens it; the last stop is friends with the travelling number and a tap anywhere goes on; "דלג על הסיור" in the bottom corner ends it. Runs right after the opening screens and from Settings → איך משחקים?.
- (27 Dec, Tal) The camera button is lit (big, yellow) on the capture screen and quiet elsewhere. On the capture screen it is a shutter: freezes the next frame, reads it from several crops and a sharpened copy (CameraModel.readStill, two readings must agree), shows the answer over the still, then goes live again; pressed while frozen (play icon) it goes live at once. Live reading continues as before. The driver lock still applies.
- (27 Dec, Tal) Without internet: the app carries a list of all registered plates (tools/plate_list.py, made by the nightly scan, published on branch `plates`, 0.6 MB, a copy bundled as plates.dat; refreshed after 7 days, Wi-Fi only). A plate on the list counts at once when the registry doesn't answer within 2 s (CarState.listed); the card says "הפרטים יגיעו כשיהיה חיבור" and CatchUp (Offline.swift) fills the details and their bonuses later. A plate not on the list is kept (KeptPlate) and counts later only for numbers needed when it was seen. Refresh the bundled copy before each release.
- (27 Dec, Tal) A new accessory tries itself on the car, then the player chooses "להרכיב על הרכב" or "לא עכשיו" (it waits in the garage); nothing is worn by itself any more. An earned accessory named in a badge's explanation opens "עיצוב הרכב". Our own question box (QuestionView.swift) replaces every system alert and dialog: text follows the language, a tap outside cancels.
- (27 Dec, Tal) The classic badges can be completed later: any number up to 099 that is already behind the player counts once a real plate shows it as three digits (Saved.classic, no points, no card; a line says so). The explanation of "המאה הקלאסית" lists what is missing.
- (27 Dec, Tal) Skipped numbers of others are on the back of their plate, on the board and in the friends list (SkipPlate): a small turning sign marks a plate that has them, a tap turns it over for 4 seconds.
- (27 Dec, Tal) The switch for everyone (Control.swift, docs/CONTROL.md): reset, undo a reset, count points again, or require an update, from data/control.json. Games know when they began (Saved.started), so a reset never touches a newer game. The first use: build 11 resets everybody.
