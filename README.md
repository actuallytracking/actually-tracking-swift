# Actually Tracking for Swift

Product analytics for iOS, macOS, tvOS and watchOS apps: events, screen views and identified users, sent to [Actually Tracking](https://actuallytracking.com).

## Install

In Xcode choose **File → Add Package Dependencies** and enter:

```
https://github.com/actuallytracking/actually-tracking-swift
```

Or add it to `Package.swift`:

```swift
.package(url: "https://github.com/actuallytracking/actually-tracking-swift", from: "1.0.0")
```

and add `"ActuallyTracking"` to your target's dependencies.

## Set up

Call `initialize` once, when the app starts:

```swift
import ActuallyTracking

ActuallyTracking.initialize(options: .init(
    clientId: "YOUR_CLIENT_ID",
    clientSecret: "YOUR_CLIENT_SECRET",
    automaticTracking: true // app_opened and app_closed
))
```

Create a client for the app in **Project settings → API keys**. A secret inside an app can be extracted, so use a client for the app alone.

## Use it

```swift
// A screen, counted like a page view
ActuallyTracking.screenView(path: "/settings")

// An event; it records the last screen too
ActuallyTracking.track(name: "plan_selected", properties: ["plan": "pro"])

// The signed-in user
ActuallyTracking.identify(payload: IdentifyPayload(
    profileId: user.id,
    firstName: user.firstName,
    email: user.email
))

// Properties sent with every event
ActuallyTracking.setGlobalProperties(["release_channel": "beta"])

// On sign-out
ActuallyTracking.clear()
```

Every event carries the app's version and build number. Report revenue from your server, after it has verified the purchase.

Full documentation: [actuallytracking.com/docs/sdks/swift](https://actuallytracking.com/docs/sdks/swift)

## Requirements

iOS 13, macOS 10.15, tvOS 13 or watchOS 6 and Swift 5.5 or later.

## License

MIT
