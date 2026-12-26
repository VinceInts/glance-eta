# GlanceETA

See how long the drive will take, with live traffic, without opening a maps app. Made for the time you spend getting ready.

- **Lock Screen and Dynamic Island:** start a trip and the drive time updates about every 2 minutes.
- **Leave-by countdown:** set when you need to arrive and it counts down to when you need to go.
- **Trend:** shows whether the drive has got longer or shorter over the last 10 minutes.
- **Home Screen widget:** shows your latest destination, with a refresh button.
- **Ends itself** when you arrive, or after 3 hours.

Traffic comes from Apple Maps, so there's no API key, server or account.

## Run it on your iPhone

You need a Mac with Xcode 16 or later and an iPhone on iOS 17 or later.

1. Open `GlanceETA.xcodeproj`.
2. For both the `GlanceETA` and `GlanceETAWidget` targets, open **Signing & Capabilities** and choose your team.
3. Connect your iPhone, select it at the top of the window, and press Run.

If Xcode says a bundle ID or App Group is unavailable, change `com.vinceints.glanceeta` to something of your own in both targets, `Config/GlanceETA.entitlements` and `SharedStore.swift`.

## Good to know

- iOS doesn't tell apps when you unlock your phone, so updates run on a timer during a trip instead.
- A trip uses location in the background to keep updating. This uses some battery, and iOS shows its location indicator.
- The widget refreshes on iOS's schedule, usually every 15 minutes or more. Tap refresh for a current reading.
- Swiping the app away in the app switcher stops updates.
