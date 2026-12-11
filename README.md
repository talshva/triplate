# TriPlate

A game of spotting Israeli licence plates in order, from 000 to 999.

This repository currently holds the **plate reader test app** for iPhone. It checks whether a phone can read plates on real cars well enough to make camera-only proof practical.

## What the test app does

- Shows the back camera with pinch and slider zoom.
- Reads a plate inside the yellow frame, on the phone. The picture is not saved or uploaded.
- Shows which digits count for the game: the middle three of an old plate (12-345-67), the first and last three of a new plate (123-45-678).
- Flags rare patterns (all digits the same, a perfect run, a palindrome and so on).
- Looks the car up in the Transport Ministry's open registry on data.gov.il (make, model, year, colour). Only the plate number is sent.

## Run it on your iPhone

1. Clone this repository on a Mac with Xcode 15 or later.
2. Open the `TriPlate.swiftpm` folder with Xcode.
3. Connect the iPhone by cable and choose it as the run destination.
4. If Xcode asks for a team, pick your Apple ID under Signing. A free Apple ID works for testing on your own phone.
5. Press Run. On first launch, iOS may ask you to turn on Developer Mode (Settings > Privacy & Security) and to trust the developer (Settings > General > VPN & Device Management).

With a free Apple ID the installed app stops opening after seven days; run it again from Xcode to renew it.
