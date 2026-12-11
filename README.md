# TriPlate

A game of spotting Israeli licence plates in order, from 000 to 999.

This repository holds the iPhone app. It is an early version: progress is kept on the phone and there is no online leaderboard yet.

## What the app does

- **Hunt:** shows the next target number on a yellow plate, your progress out of 1000, points, finds this week and your day streak.
- **Scan:** opens the back camera with pinch and slider zoom and reads a plate inside the yellow frame, on the phone. The picture is not saved or uploaded.
- **Which digits count:** the middle three of an old plate (12-345-67), the first or last three of a new plate (123-45-678).
- **Skip:** seeing the number just before your target on three different cars earns one skip, to use now or keep.
- **Rare plates:** all digits the same, a perfect run, a palindrome and so on score extra points, once per car.
- **Album:** every find and every rare plate adds a sticker with the car's make, model, year and colour from the Transport Ministry's open registry on data.gov.il.
- **Privacy:** the full plate number is sent to the registry for the lookup and is not kept. To tell cars apart the phone keeps only a one-way fingerprint.

## Run it on your iPhone

1. Clone this repository on a Mac with Xcode 15 or later.
2. Open the `TriPlate.swiftpm` folder with Xcode.
3. Connect the iPhone by cable and choose it as the run destination.
4. If Xcode asks for a team, pick your Apple ID under Signing. A free Apple ID works for testing on your own phone.
5. Press Run. On first launch, iOS may ask you to turn on Developer Mode (Settings > Privacy & Security) and to trust the developer (Settings > General > VPN & Device Management).

With a free Apple ID the installed app stops opening after seven days; run it again from Xcode to renew it.
