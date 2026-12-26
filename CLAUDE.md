# GlanceETA

iPhone app showing live drive time on the Lock Screen, Dynamic Island and Home Screen.

## Commits
- Author and committer: `Vince Pagaddut <90726439+VinceInts@users.noreply.github.com>`. Set `git config user.name` and `user.email` to this before committing.
- Don't add co-author, session or "generated with" lines to commits or pull requests.

## Layout
- `scriptable/`: standalone widget for the Scriptable app, using TomTom for traffic. One file, because people paste it into Scriptable. This is the version the owner uses, as they have no Mac.
- `GlanceCore/`: Swift package shared by the app and widget (models, trip maths, storage, ETA lookup). Unit tests live here.
- `GlanceETA/`: the app. `TripSession` runs a trip.
- `GlanceETAWidget/`: Home Screen widget and Live Activity.
- `Config/`: Info.plist and entitlement files.

The app and widget folders are synchronized with Xcode, so new files in them join their target without project edits.

## Checks
- `node --test scriptable/*.test.js` (runs anywhere)
- `swift test --package-path GlanceCore`
- `xcodebuild build -project GlanceETA.xcodeproj -scheme GlanceETA -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`

The Swift ones need a Mac. CI runs everything on every push.
