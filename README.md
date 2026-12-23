<p align="center">
  <a href="https://www.pushengage.com">
    <img src="https://assetscdn.pushengage.com/site_assets/img/pushengage-logo.png" width="300" alt="PushEngage"/>
  </a>
</p>

<p align="center">
  <strong>Flutter Push Notification SDK</strong><br/>
  Add cross-platform push notifications to your Flutter app.
</p>

<p align="center">
  <a href="https://pub.dev/packages/pushengage_flutter_sdk"><img src="https://img.shields.io/pub/v/pushengage_flutter_sdk.svg?style=flat-square" alt="pub.dev"/></a>
  <a href="#"><img src="https://img.shields.io/badge/platform-Android%20%7C%20iOS-blue.svg?style=flat-square" alt="Platform"/></a>
  <a href="#"><img src="https://img.shields.io/badge/Flutter-%3E%3D%203.3.0-02569B.svg?style=flat-square" alt="Flutter"/></a>
  <a href="#"><img src="https://img.shields.io/badge/Dart-%3E%3D%203.4.3-0175C2.svg?style=flat-square" alt="Dart"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green.svg?style=flat-square" alt="License"/></a>
</p>

---

## Why PushEngage?

PushEngage is a complete push notification platform that supports **web and mobile** from a single dashboard. Unlike wiring up Firebase Cloud Messaging and APNs yourself, PushEngage gives you a full marketing toolkit on top of reliable cross-platform delivery: audience segmentation, automated drip campaigns, A/B testing, analytics, and a no-code campaign builder.

**Key features of the Flutter SDK:**

- **Cross-Platform** -- single API for both Android and iOS
- **Rich Notifications** -- images, action buttons, custom sounds
- **Deep Linking** -- native `Stream`-based deep link handling
- **Audience Segmentation** -- static and dynamic segments based on user behavior
- **Triggered Campaigns** -- send notifications based on in-app events
- **Goal Tracking** -- measure conversions tied to notifications
- **Price Drop & Inventory Alerts** -- e-commerce trigger notifications
- **Subscriber Attributes** -- store custom key-value data per subscriber
- **Type-Safe Results** -- all async methods return `PushEngageResult<T>` with built-in error handling

---

## Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  pushengage_flutter_sdk: ^1.2.0
```

Then run:

```bash
flutter pub get
```

### Android: add the JitPack repository

The PushEngage Android SDK is distributed through [JitPack](https://jitpack.io), so your app must
list JitPack as a repository. Without it, the Android build fails with
`Could not find com.github.awesomemotive:pushengage-android-sdk`.

Add it to the `allprojects` block in `android/build.gradle.kts` (projects created with current
Flutter versions):

```kotlin
allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://jitpack.io") }
    }
}
```

or in `android/build.gradle` (older Groovy projects):

```groovy
allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url 'https://jitpack.io' }
    }
}
```

If your project declares repositories centrally in `settings.gradle(.kts)` under
`dependencyResolutionManagement`, add the same `maven` line there instead.

### iOS: Swift Package Manager

From 1.2.0 the plugin supports iOS through Swift Package Manager only, the same as the native
PushEngage iOS SDK: CocoaPods trunk became read-only on December 2, 2026, and the plugin can no
longer be installed with CocoaPods.

- **Flutter 3.41 or later is needed for iOS**, with Swift Package Manager on. It is on by
  default from Flutter 3.44; on Flutter 3.41–3.43 turn it on with
  `flutter config --enable-swift-package-manager`. The plugin then gets iOS SDK **1.3.0**
  through its `Package.swift`; nothing else is needed for the app target.
- **Swift Package Manager off:** Android builds work, but `pod install` for iOS stops with a
  message that the plugin needs Swift Package Manager. Turn it on as above. Flutter keeps using
  CocoaPods for any other plugins that still need it.
- **Flutter older than 3.41:** upgrade Flutter to build for iOS. Android works from Flutter
  3.22.2.
- **Moving an app from an earlier plugin version:** remove any `pod 'PushEngage'` or
  `pod 'PushEngageExtension'` lines from your `ios/Podfile`, then run `flutter run` or
  `flutter build ios` once so Flutter adds the Swift packages to the Xcode project.

**Notification Service and Content Extensions.** Extension targets are not managed by Flutter,
so add the SDK to them yourself: in Xcode choose **File > Add Package Dependencies**, enter
`https://github.com/awesomemotive/pushengage-ios-sdk.git`, set **Dependency Rule** to
**Exact Version** `1.3.0`, and add the **PushEngageExtension** product to each extension
target (not to `Runner`). Remove any `pod 'PushEngageExtension'` lines for those targets from
your `Podfile`: two copies of the same modules cause duplicate-symbol and module errors.

> **Prerequisites:** Firebase project (Android) + Apple Developer account (iOS). See the [Getting Started Guide](https://www.pushengage.com/documentation/setting-up-app-push-notification-in-flutter-using-pushengage/) for platform-specific setup.

---

## Quick Start

### 1. Initialize the SDK

```dart
import 'package:pushengage_flutter_sdk/pushengage_flutter_sdk.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  PushEngage.setAppId('YOUR_APP_ID');

  runApp(MyApp());
}
```

### 2. Request Permission & Subscribe

```dart
final permResult = await PushEngage.requestNotificationPermission();
if (permResult.data == true) {
  final subResult = await PushEngage.subscribe();
  print('Subscribed: ${subResult.data}');
}
```

### 3. Handle Deep Links

```dart
PushEngage.deepLinkStream.listen((data) {
  if (data != null) {
    // Navigate to the appropriate screen based on data
    print('Deep link received: $data');
  }
});
```

To see every notification tap, including the button that was tapped and the link the SDK
opened, listen to `onNotificationOpened`. Taps that happen before you listen (for example the tap
that launched the app) are kept, up to 32, and delivered when you start listening:

```dart
PushEngage.onNotificationOpened.listen((opened) {
  // opened.actionType is NotificationActionType.opened for a tap on the body,
  // or .taken for an action button (opened.actionId says which one).
  // opened.url is the link of the tapped body or button, if any, and
  // opened.urlOpenedBySdk says whether the SDK already opened it.
  print('Tapped ${opened.notificationId}: ${opened.url}');
});
```

Taps on sponsored notifications are not delivered.

### 4. Send a Goal Event

```dart
final goal = Goal(name: 'purchase_complete', count: 1, value: 49.99);
await PushEngage.sendGoal(goal);
```

### 5. In-App Messaging

In-app messages are configured on the PushEngage dashboard and sync to the device automatically once `setAppId` is set — no push subscription or notification permission required. Fire a trigger event to display campaigns configured with a matching custom trigger:

```dart
// Parameters are optional and used for additional targeting. Values are
// compared as strings after native stringification (2 matches "2").
await PushEngage.triggerIAMEvent('onboarding_complete', {
  'step': 'finished',
});
```

Message action buttons of type `open_url`, `dismiss`, and `request_notification_permission` are handled by the SDK. Buttons configured with a `custom` action reach your Dart code through `onIAMCustomAction`:

```dart
final subscription = PushEngage.onIAMCustomAction.listen((action) {
  // parameters['action'] is the "Action name" entered for the button on the
  // dashboard — route on it. actionId is the button's internal key (e.g.
  // "t04B05"), generated by the dashboard; don't route on it.
  switch (action.parameters['action']) {
    case 'open_offers':
      // navigate to your offers screen
      break;
  }
});
// Later: subscription.cancel()
```

To keep top and bottom banners clear of your own navigation (for example a tab bar), set extra
space in logical pixels (iOS points, Android dp). It applies to every banner until you call it
again; `0` and `0` restore the standard layout. On Android the values are rounded to whole dp,
and the SDK caps the extra space at half the screen height:

```dart
final res = await PushEngage.setInAppMessageInsets(bottom: 56);
// res.data == true when the insets were applied
```

> **Android 13+ note:** if your campaigns use the `request_notification_permission` action, no host-app code is required. The SDK requests the permission through its own fragment (on `ComponentActivity` hosts) or an invisible helper activity, receives the system result itself, and subscribes the user automatically on grant — do **not** forward `onRequestPermissionsResult` to the SDK.

---

## API Overview

| Category | Methods |
|----------|---------|
| **Setup** | `setAppId`, `getSdkVersion`, `setSmallIconResource` (Android), `setBadgeCount`, `runConfigValidation` (Android), `enableLogging` |
| **Logging** | `setLogLevel` (Android), `setLogHandler` (Android) |
| **Permissions** | `requestNotificationPermission`, `getNotificationPermissionStatus` |
| **Subscription** | `subscribe`, `unsubscribe`, `getSubscriptionStatus`, `getSubscriptionNotificationStatus` |
| **Subscriber Data** | `getSubscriberId`, `getSubscriberDetails`, `getDeviceTokenHash` (Android), `addProfileId`, `identify`, `logout` |
| **Attributes** | `addSubscriberAttributes`, `setSubscriberAttributes`, `getSubscriberAttributes`, `deleteSubscriberAttributes` |
| **Segments** | `addSegment`, `removeSegment`, `addDynamicSegment` |
| **Events** | `sendTriggerEvent`, `sendGoal`, `addAlert`, `trackEvent` |
| **Notifications** | `getInitialNotification` (iOS) |
| **Campaigns** | `automatedNotification` (enable/disable) |
| **In-App Messaging** | `triggerIAMEvent`, `setInAppMessageInsets` |
| **Streams** | `deepLinkStream` (deep link data), `onNotificationOpened` (every notification tap, with its link), `onFcmConfigError` (Android integration errors: App ID, site, Firebase config), `onIAMCustomAction` (in-app message custom actions) |

All async methods return `PushEngageResult<T>` which wraps the response data and any errors for safe handling.

**Logging (Android).** `setLogLevel` sets how much the native SDK logs, from
`PushEngageLogLevel.verbose` to `PushEngageLogLevel.none`. `setLogHandler` sends the SDK's log
lines to your Dart code instead of logcat, for example to forward them to your own crash
reporter; pass `null` to go back to logcat. On iOS both resolve `false` and `enableLogging` stays
the only switch.

```dart
await PushEngage.setLogLevel(PushEngageLogLevel.info);
await PushEngage.setLogHandler((record) {
  // record.level, record.tag, record.message, and record.error (a stack trace or null)
  myLogger.log('${record.level.name} ${record.tag}: ${record.message}');
});
```

Full API reference: [Flutter SDK Public APIs](https://pushengage.com/api/mobile-sdk/flutter-sdk)

---

## Example Project

The **`example/`** directory contains a complete Flutter app demonstrating:

- Push notification setup and permission handling
- Home screen with subscriber management
- Alert entries (price drop / inventory)
- Trigger campaigns
- Goal tracking
- In-App Messaging (trigger events and custom-action handling)

The example needs Flutter 3.50 or later. Its Android project uses the Android Gradle plugin 9 and
Kotlin 2.4 versions that Flutter 3.50 requires, and on iOS it gets the native SDK through Swift
Package Manager, including the `PushEngageExtension` product for its Notification Service and
Content Extensions. Your own app does not need these versions (see Requirements). To run the
example:

```bash
cd example
flutter pub get
flutter run
```

---

## Documentation

- [Getting Started Guide](https://www.pushengage.com/documentation/setting-up-app-push-notification-in-flutter-using-pushengage/) -- step-by-step setup for Android and iOS
- [Flutter SDK API Reference](https://pushengage.com/api/mobile-sdk/flutter-sdk) -- complete API docs
- [PushEngage Dashboard](https://app.pushengage.com) -- manage campaigns and analytics

---

## Requirements

| Requirement | Minimum |
|-------------|---------|
| Flutter | 3.22.2+ for Android; 3.41+ with Swift Package Manager for iOS |
| Dart | 3.4.3+ |
| iOS | 15.0+ |
| Android | 5.0+ (API 21) |
| Firebase | Required (Android) |
| APNs | Required (iOS) |

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

---

## Support

Having trouble? We're here to help.

- **Issues & Bugs** -- [Open a GitHub issue](https://github.com/awesomemotive/pushengage-flutter-sdk/issues)
- **General Support** -- Contact us from your [PushEngage dashboard](https://app.pushengage.com) or email [care@pushengage.com](mailto:care@pushengage.com)

---

## License

MIT -- see [LICENSE](LICENSE) for details.
