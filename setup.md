## Setup

1. Open your Flutter project in a code editor.
2. Add the SDK to `pubspec.yaml`:
   ```yaml
   dependencies:
     pushengage_flutter_sdk: ^1.2.0
   ```
3. Run:
   ```bash
   flutter pub get
   ```
4. **Android only** — the PushEngage Android SDK is distributed via
   [JitPack](https://jitpack.io), so add JitPack to your app's repositories
   (the `allprojects` block in `android/build.gradle(.kts)`, or
   `dependencyResolutionManagement` in `settings.gradle(.kts)` if your project
   declares repositories there). See the README's "Android: add the JitPack
   repository" section for Kotlin and Groovy snippets:
   ```groovy
   maven { url 'https://jitpack.io' }
   ```

5. **iOS** — needs Flutter 3.41 or later with Swift Package Manager on (the default from
   Flutter 3.44). The plugin gets the native iOS SDK 1.3.0 through Swift Package Manager; it
   can't be installed with CocoaPods from 1.2.0. Notification Service and Content Extensions need
   the `PushEngageExtension` product added by hand; see the README's "iOS: Swift Package
   Manager" section.

## Demo project

We have added a demo project for showcasing the various features available and ways to interact with the SDK. The project can be found inside the `example/` folder.

Steps to run the sample project:
1. Clone this repo.
2. From the repo root, run:
   ```bash
   cd example
   flutter pub get
   flutter run
   ```
   The example needs Flutter 3.41 or later. On iOS it uses Swift Package Manager only (no
   Podfile); Xcode resolves the packages on the first build.
3. To pick a specific simulator, emulator or device, list them with `flutter devices` and run
   `flutter run -d <device-id>`.
