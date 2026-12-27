# TriPlate

A game of spotting Israeli licence plates in order, from 000 to 999.

This repository holds the iPhone app. It is an early version: progress is kept on the phone and there is no online leaderboard yet.

## What the app does

- **Opening:** a full-screen loading animation: a car drives left to right while the plate counts from 000 to 999. Then a nickname and, the first time, a walkthrough that has you tap each tab.
- **Top bar:** rules and scoring, settings (appearance, nickname, share, help, about, clear progress) and language.
- **Capture (main tab):** the next number to find, the camera with pinch and slider zoom, points, day streak and skips. Plates are read on the phone; pictures are not saved or uploaded.
- **Which digits count:** the middle three of an old plate (12-345-67), the first or last three of a new plate (123-45-678).
- **Celebration:** finding the number, or catching a rare plate, plays confetti and shows the car card, which then drops into the collection.
- **Skip:** the number before your target on three different cars earns one skip, to use now or keep.
- **Collection:** a progress tab of found numbers and a rare tab with the rare-plate points table. Car details come from the Transport Ministry's open registry on data.gov.il.
- **Leaderboard:** your nickname, points and weekly race. The global board is not connected yet.
- **Privacy:** the full plate number is sent to the registry for the lookup and kept only in the player's own album (rare plates are shown to others). To tell cars apart the phone keeps only a one-way fingerprint.

## Run it on your iPhone

1. Clone this repository on a Mac with Xcode 15 or later.
2. Open the `TriPlate.swiftpm` folder with Xcode.
3. Connect the iPhone by cable and choose it as the run destination.
4. If Xcode asks for a team, pick your Apple ID under Signing. A free Apple ID works for testing on your own phone.
5. Press Run. On first launch, iOS may ask you to turn on Developer Mode (Settings > Privacy & Security) and to trust the developer (Settings > General > VPN & Device Management).

With a free Apple ID the installed app stops opening after seven days; run it again from Xcode to renew it.
