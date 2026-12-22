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

## Texts to paste

**Beta app description (Hebrew)**
TriPlate הוא משחק ציד לוחיות רישוי: מוצאים לוחיות ברחוב לפי הסדר, מ-000 עד 999, בעזרת המצלמה. בדרך אוספים לוחיות נדירות, מטפסים בטבלת השיאים ושולחים מספרים לחברים.

**What to test (Hebrew)**
1. צלמו כמה שיותר רכבים אמיתיים: ביום, בלילה, מזווית, מרחוק ובגשם. רכב אמיתי שלא נקרא או נקרא לא נכון? שלחו צילום מסך.
2. התחברו עם אפל, הוסיפו חבר עם קוד ושלחו לו מספר שחסר לו.
3. דלגו על מספר, ומצאו אותו אחר כך.
לא לצלם בזמן נהיגה.

**Beta app description (English)**
TriPlate is a licence plate hunt: find plates on the street in order, from 000 to 999, with the camera. Collect rare plates, climb the leaderboard and send numbers to friends.

**What to test (English)**
1. Scan as many real cars as you can: day, night, at an angle, from afar, in the rain. If a real car isn't read or is read wrong, send a screenshot.
2. Sign in with Apple, add a friend by code and send them a number they need.
3. Skip a number, then find it later.
Never scan while driving.
