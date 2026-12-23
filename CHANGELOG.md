## 1.2.0

### Breaking changes

- **iOS now uses Swift Package Manager only.** The plugin can no longer be installed with
  CocoaPods: CocoaPods trunk became read-only on December 2, 2026, and the native iOS SDK
  ships through Swift Package Manager only from 1.2.0. iOS apps need Flutter 3.41 or later
  with Swift Package Manager on (the default from Flutter 3.44); with it off, `pod install`
  stops with a message saying so. Android builds are not affected and still work from
  Flutter 3.22.2. Remove any `pod 'PushEngage'` or
  `pod 'PushEngageExtension'` lines from your `Podfile`. If your app has a Notification
  Service or Content Extension, add the `PushEngageExtension` product of
  `https://github.com/awesomemotive/pushengage-ios-sdk.git` (Exact Version `1.3.0`) to it
  in Xcode. See the README's "iOS: Swift Package Manager" section.

### Added

- **`setInAppMessageInsets({top, bottom})`** keeps top and bottom banner in-app messages
  clear of your app's navigation, such as a tab bar, by adding fixed extra space in
  logical pixels (iOS points, Android dp). Works on Android, where values are rounded to
  whole dp and capped at half the screen height, and on iOS.
- **`onNotificationOpened` stream.** Delivers every notification tap as a
  `NotificationOpened`: whether the body or a button was tapped (`actionType`,
  `actionId`), the link of what was tapped (`url`), whether the SDK already opened that
  link (`urlOpenedBySdk`), and the notification's ID, title, body and additional data.
  Unlike `deepLinkStream`, it also sees links the SDK opened in the browser and taps with
  no link. Taps before the first listener, such as the one that launched the app, are
  kept (up to 32). Sponsored notifications are not delivered.
- **`setLogLevel(PushEngageLogLevel)` and `setLogHandler(handler)` (Android).** Set how
  much the native SDK logs, and send its log lines (level, tag, message, error) to your
  Dart code instead of logcat; pass `null` to go back to logcat. On iOS both resolve
  `false`: the iOS SDK has only `enableLogging`.

### Changed

- **Native SDKs updated to Android 1.2.0 and iOS 1.3.0.** These carry the native
  security and crash-safety fixes: a bounded JSON parser for backend responses,
  notification-click URL scheme checks, a locked-down In-App Messaging WebView, no
  FCM token in logs, safer handling of malformed backend responses, and on iOS, a
  failure result instead of an error for NaN or infinite numbers in alert prices or
  attributes. iOS 1.3.0 also includes 1.2.0's fixes: In-App Messaging works in apps
  that link PassKit (Apple Pay), and `logout(['profile_id'])` clears the profile ID as
  expected. No Dart method signatures change, but two streams behave differently
  (below).
- **`onFcmConfigError` now reports more than Firebase errors (Android).** Native 1.2.0
  sends App ID and setup errors (`1xxx`), site or subscriber rejections by PushEngage
  (`2xxx`) and device conflicts (`3004`, and `3003` in debuggable builds) through the
  same listener, alongside the Firebase codes `5001`–`5004`. A listener that subscribes
  late first receives up to the 32 most recent errors, and `message` is now three
  lines: what happened, a `Fix:` line and a `Docs:` link. If your app treats every
  event as a Firebase misconfiguration, check `code` first. Being offline,
  notification permission not granted and notifications switched off are never
  reported. See `FcmConfigError` for the codes.
- **`deepLinkStream` events now carry `data` as a `Map` or `null`, never another type.**
  On Android any app can send the deep-link intent, so a `data` string that is not a
  JSON object (plain text, a JSON array or number) used to reach your listener as a
  `String`, `List` or `num`. It now arrives as `null`. A `data` extra that is not a
  string at all (for example a `HashMap` or `int` put on a deep-link intent by your own
  code or another SDK) is also no longer forwarded. PushEngage notification taps are
  not affected: they always send a JSON object.

### Fixed

- Android: deep-link intents with a malformed `data` extra are now handled safely. A
  value that is not a string, or that cannot be read, arrives as `data: null` on
  `deepLinkStream`, and an event the platform channel cannot encode is dropped. Each
  dropped link or event logs a warning with a `[Flutter]` prefix under the `PushEngage`
  logcat tag, next to the native SDK's logs.
- Android: a notification tap is no longer delivered to `deepLinkStream` a second time when
  the app is reopened from Recents after Android closed it in the background.
- Android: taps on a notification whose link the SDK does not open itself (no URL, a link
  type it never opens such as `content:`, or one no app handles) now reach
  `deepLinkStream`. Before, the app opened but the stream stayed silent. `deepLink` is the
  notification's URL, or `null` when it has none, and `data` is its additional data.

## 1.1.0

Adds In-App Messaging and raises the minimum iOS version to 15.0.

### Breaking — minimum iOS raised to 15.0

This release pins the native iOS SDK **1.1.0**, which requires **iOS 15.0** (was 12.0).
Set `platform :ios, '15.0'` in your app's `ios/Podfile` (and the Runner target's
minimum deployment target) before upgrading. Apps that must still support iOS 12–14
should stay on version **1.0.0** of this plugin —
it remains available but does not receive In-App Messaging or later features.
The Android minimum is unchanged (API 21).

### Added

- **In-App Messaging.** Campaigns are fetched from the dashboard, stored locally and
  shown inside the app, with no push subscription or notification permission required.
  - `triggerIAMEvent(eventName, [parameters])` — show event-driven campaigns.
    Parameters are stringified natively before trigger matching, so numbers and
    booleans are accepted but compared as strings (`2` matches `"2"`).
  - `onIAMCustomAction` stream — emits an `IAMCustomAction` (`actionId` plus string
    `parameters`) when the user taps a `custom`-type button. Route on
    `parameters['action']` (the button's Action name on the dashboard); `actionId` is a
    dashboard-generated internal key. Buttons also support `open_url` (http/https only,
    opened externally), `dismiss` and `request_notification_permission`.
  - Audience targeting over device and subscriber-backed fields, per-campaign date
    windows, `one_time` / `capped` / `recurring` frequency caps, four display
    positions (`top`, `bottom`, `center`, `full`) with a priority queue, and
    impression/click analytics queued offline.

### Changed

- Native SDK pins raised: iOS `1.0.0` → `1.1.0`, Android `0.1.0` → `1.0.0` (the
  In-App Messaging releases of each).

### Fixed

- **iOS: apps on the UIScene life cycle.** Apps built with the iOS 27 SDK must use
  UIScene, which makes Flutter register plugins later, after app launch has finished.
  On older Flutter versions (seen on 3.35) the plugin's launch hook then never ran, so
  notification-tap and In-App Messaging custom-action callbacks were never set up. The
  plugin now sets up the native SDK as soon as it is registered, so it works on every
  Flutter version, with or without scenes. Your PushEngage integration needs no changes;
  to move the app itself to UIScene, follow Flutter's
  [UIScene migration guide](https://docs.flutter.dev/release/breaking-changes/uiscenedelegate)
  (Flutter 3.41+ migrates an unmodified `AppDelegate` automatically).

## 1.0.0

Adds subscriber identification, custom event tracking,
environment switching, badge control, cold-boot notification recovery, and FCM
configuration diagnostics, with behaviour aligned across iOS and Android.

### Added
- `setEnvironment(Environment)` — switch between staging and production. Must be called before `setAppId`.
- `getInitialNotification()` — recover the notification that cold-launched the app from a terminated state (iOS); resolves `null` on Android.
- `setBadgeCount(int)` — set or clear the app icon badge.
- `identify(IdentifyFields)` and `logout(List<String>?)` — subscriber identification across the 12 predefined fields.
- `trackEvent(TrackEventPayload)` — send custom workflow events.
- `runConfigValidation(senderId, projectId)` — validate the device's Firebase configuration (Android).
- `onFcmConfigError` stream — observe FCM configuration errors (Android).
- New models: `Environment`, `IdentifyFields`, `TrackEventPayload`, `FcmConfigError`.

### Changed
- `TriggerAlert.expiryTimestamp` is now serialized as a UTC ISO-8601 timestamp (fractional seconds + `Z`) so iOS and Android parse it identically.
- The SDK now reports its platform and wrapper version to PushEngage for attribution.
- `deepLinkStream` events now always carry `data` as a `Map` on both platforms (Android previously delivered a JSON string).
- `getSubscriberDetails` accepts a `null`/empty field list to fetch all fields, and returns a failure when the user is not subscribed (consistent across iOS, Android, and the native SDKs).

### Fixed
- iOS notifications that launch the app from a terminated state are no longer dropped — recover them via `getInitialNotification()`.
- Native SDK error callbacks with a null error code no longer crash on Android.

## 0.0.2

For detailed version history and comprehensive release notes, visit our GitHub releases page: https://github.com/awesomemotive/pushengage-flutter-sdk/releases

