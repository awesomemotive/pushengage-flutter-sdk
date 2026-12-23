#
# PushEngage Flutter SDK supports iOS through Swift Package Manager only, from
# 1.2.0: see pushengage_flutter_sdk/Package.swift. This podspec is not a way to
# install the plugin with CocoaPods.
#
# It exists because Flutter refuses every build, Android included, when Swift
# Package Manager is off and an iOS plugin has a Package.swift but no podspec.
# With Swift Package Manager on, Flutter skips this file. With it off, Android
# builds work and `pod install` for iOS stops here with the fix.
#
raise Pod::Informative, <<~MSG
  pushengage_flutter_sdk supports iOS through Swift Package Manager only (from 1.2.0).
  Use Flutter 3.41 or later and turn Swift Package Manager on:
    flutter config --enable-swift-package-manager
  Then remove any `pod 'PushEngage'` or `pod 'PushEngageExtension'` lines from ios/Podfile.
  See https://github.com/awesomemotive/pushengage-flutter-sdk#ios-swift-package-manager
MSG
