# TestFlight

Uploading does not publish the app. Only people invited here can install it.

## Once
1. https://appstoreconnect.apple.com/apps → + → New App. Platform iOS, name TriPlate, language Hebrew,
   bundle ID com.talshva.triplate, SKU triplate, Full Access.
2. Users and Access → + → add each internal tester by the email of their Apple account, with a small role
   (Marketing or Customer Support). They must accept the email invitation.
3. The app → TestFlight → Internal Testing → + → make a group and add them. Leave automatic distribution on.

## Every version
1. In Xcode choose "Any iOS Device (arm64)" as the device.
2. Product → Archive. An archive uses the Release settings: the real TriPlate, the real database.
3. Distribute App → TestFlight Internal Only (it can never reach outside testers or the App Store) → Distribute.
4. Each upload needs a new build number (CURRENT_PROJECT_VERSION in the Release settings).

## A link for friends (external testing)
1. Archive as above, but Distribute App → **App Store Connect** (not "TestFlight Internal Only"). This still doesn't publish the app.
2. TestFlight → Test Information: the beta description below, a feedback email, contact details, "Sign-in required" off, and the review notes below.
3. External Testing → + → a group → Builds → + → choose the build → paste "What to test" → Submit for Review.
4. Once approved: the group → Testers → Create Public Link, open to anyone, with a tester limit. The link can be turned off at any time.

**Review notes (English)**
TriPlate is a game about spotting Israeli licence plates on the street, in order from 000 to 999. No account is needed: on the first screen tap "Continue without an account" (EN at the top switches to English). Signing in with Apple is optional; it adds cloud backup, the leaderboard and friends. The account can be deleted in Settings.
The camera reads plates on the phone and checks the number in the Israeli Transport Ministry's open vehicle registry (data.gov.il), which has no owner details. Only plates of real registered Israeli vehicles count, and plates shown on a screen may be ignored on purpose, so outside Israel the camera will usually not accept a plate. All other screens can be reviewed without scanning. Photos of rare plates are cropped to the plate and shown to signed-in players without date or location. Location is optional and asked for only when the player opens the private map in the Collection; places stay on the phone. Players and plates can be reported from a player's page, which also hides them.

## Texts to paste

**Beta app description (Hebrew)**
TriPlate הוא משחק ציד לוחיות רישוי: מוצאים לוחיות ברחוב לפי הסדר, מ-000 עד 999, בעזרת המצלמה. בדרך אוספים לוחיות נדירות, מטפסים בטבלת השיאים ושולחים מספרים לחברים.

**What to test (Hebrew)**
1. צלמו כמה שיותר רכבים אמיתיים: ביום, בלילה, מזווית, מרחוק ובגשם. רכב אמיתי שלא נקרא או נקרא לא נכון? שלחו צילום מסך.
2. התחברו עם אפל, הוסיפו חבר עם קוד ושלחו לו מספר שחסר לו.
3. דלגו על מספר, ומצאו אותו אחר כך.
4. חדש: התחלה קלה (עד 099 גם זוג ספרות נחשב), סיור במסכים, הקפאת תמונה בלחיצה על כפתור המצלמה, משחק גם בלי אינטרנט, מד התקדמות והסבר לכל הישג, ואביזרים חדשים לרכב. משהו נתקע או נראה מוזר? שלחו משוב עם תמונה מההגדרות.
לא לצלם בזמן נהיגה.

**Beta app description (English)**
TriPlate is a licence plate hunt: find plates on the street in order, from 000 to 999, with the camera. Collect rare plates, climb the leaderboard and send numbers to friends.

**What to test (English)**
1. Scan as many real cars as you can: day, night, at an angle, from afar, in the rain. If a real car isn't read or is read wrong, send a screenshot.
2. Sign in with Apple, add a friend by code and send them a number they need.
3. Skip a number, then find it later.
4. New: an easy start (up to 099 a pair of digits counts too), a tour of the screens, freezing the picture with the camera button, playing without internet, progress and an explanation for every badge, and new car accessories. Something stuck or odd? Send feedback with a picture from Settings.
Never scan while driving.
