import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pushengage_flutter_sdk/helper/logger.dart';
import 'package:pushengage_flutter_sdk/model/dynamic_segment.dart';
import 'package:pushengage_flutter_sdk/model/goal.dart';
import 'package:pushengage_flutter_sdk/model/trigger_alert.dart';
import 'package:pushengage_flutter_sdk/model/trigger_campaign.dart';
import 'package:pushengage_flutter_sdk/model/fcm_config_error.dart';
import 'package:pushengage_flutter_sdk/model/environment.dart';
import 'package:pushengage_flutter_sdk/model/identify_fields.dart';
import 'package:pushengage_flutter_sdk/model/iam_custom_action.dart';
import 'package:pushengage_flutter_sdk/model/log_record.dart';
import 'package:pushengage_flutter_sdk/model/notification_opened.dart';
import 'package:pushengage_flutter_sdk/model/track_event_payload.dart';
import 'package:pushengage_flutter_sdk/helper/pushengage_result.dart';

// Public API surface — a single `import 'package:pushengage_flutter_sdk/
// pushengage_flutter_sdk.dart';` gives consumers every model and result type.
export 'package:pushengage_flutter_sdk/helper/pushengage_result.dart';
export 'package:pushengage_flutter_sdk/model/dynamic_segment.dart';
export 'package:pushengage_flutter_sdk/model/environment.dart';
export 'package:pushengage_flutter_sdk/model/fcm_config_error.dart';
export 'package:pushengage_flutter_sdk/model/goal.dart';
export 'package:pushengage_flutter_sdk/model/identify_fields.dart';
export 'package:pushengage_flutter_sdk/model/iam_custom_action.dart';
export 'package:pushengage_flutter_sdk/model/log_record.dart';
export 'package:pushengage_flutter_sdk/model/notification_opened.dart';
export 'package:pushengage_flutter_sdk/model/track_event_payload.dart';
export 'package:pushengage_flutter_sdk/model/trigger_alert.dart';
export 'package:pushengage_flutter_sdk/model/trigger_campaign.dart';

class PushEngage {
  static const MethodChannel _channel = MethodChannel('PushEngage');
  static StreamController<Map<String, dynamic>>? _deepLinkController;
  static StreamController<FcmConfigError>? _fcmErrorController;
  static StreamController<IAMCustomAction>? _iamCustomActionController;
  static StreamController<NotificationOpened>? _notificationOpenedController;

  /// Taps that arrived while nothing listened to [onNotificationOpened], kept
  /// for its next listener. The native side replays its kept taps as soon as
  /// Dart attaches, which happens on first use of *any* stream, and a
  /// broadcast stream drops events that have no listener.
  static final List<NotificationOpened> _pendingNotificationOpens = [];
  static const int _maxPendingNotificationOpens = 32;
  static void Function(PushEngageLogRecord record)? _logHandler;
  static bool _listenersAttached = false;
  static const _sdkVersion = "1.2.0";

  /// A stream of deep link data emitted when a notification is tapped while
  /// the app is running. Lazily initialized as a broadcast stream so multiple
  /// listeners are supported.
  ///
  /// Each event has a `deepLink` URL and `data`, the notification's
  /// additional data as a `Map`, or `null` when there is none.
  ///
  /// Cold-boot taps (notification taps that launch the app from a force-quit
  /// state on iOS) are NOT delivered here — use [getInitialNotification] for
  /// those.
  static Stream<Map<String, dynamic>?> get deepLinkStream {
    _ensureListeners();
    return _deepLinkController!.stream;
  }

  /// A stream of PushEngage integration errors (Android only).
  ///
  /// Emits a [FcmConfigError] for App ID and setup problems (`1xxx`), sites
  /// or subscribers PushEngage rejected (`2xxx`), device conflicts (`3xxx`)
  /// and Firebase configuration mismatches (`5001`–`5004`). Check
  /// [FcmConfigError.code] before treating an event as a Firebase error. See
  /// [FcmConfigError] for the codes. Never emits on iOS.
  static Stream<FcmConfigError> get onFcmConfigError {
    _ensureListeners();
    return _fcmErrorController!.stream;
  }

  /// A stream of in-app message custom actions.
  ///
  /// Emits an [IAMCustomAction] when the user taps a `custom`-type action
  /// button inside a displayed in-app message. The native SDKs handle
  /// `open_url`, `dismiss`, and `request_notification_permission` action
  /// types internally — only `custom` actions reach this stream.
  static Stream<IAMCustomAction> get onIAMCustomAction {
    _ensureListeners();
    return _iamCustomActionController!.stream;
  }

  /// A stream of every tap on a PushEngage notification: its body or one of
  /// its action buttons.
  ///
  /// Each [NotificationOpened] says what was tapped, its [NotificationOpened.url]
  /// and whether the SDK already opened that link
  /// ([NotificationOpened.urlOpenedBySdk]), plus the notification's ID, title,
  /// body and additional data. Use it to route a tap or record it. Check
  /// `urlOpenedBySdk` before opening `url` yourself, so a link is not opened
  /// twice.
  ///
  /// Unlike [deepLinkStream], it includes taps on links the SDK opened in the
  /// browser, and the tap that started the app: taps that arrive while nothing
  /// listens are kept (up to 32) and delivered to the next listener, even when
  /// the app subscribed to another PushEngage stream first.
  /// Sponsored notifications are not delivered.
  static Stream<NotificationOpened> get onNotificationOpened {
    _ensureListeners();
    return _notificationOpenedController!.stream;
  }

  /// Installs the single native→Dart method-call handler (once) and signals
  /// native that Dart is ready. On iOS this drains the cold-boot replay queue
  /// and routes runtime taps through `onDeepLink`; on Android it is a no-op.
  static void _ensureListeners() {
    // Create both controllers eagerly so that once the native->Dart handler is
    // installed it never has a null controller to drop an event into,
    // regardless of which stream the consumer subscribed to first.
    _deepLinkController ??= StreamController<Map<String, dynamic>>.broadcast();
    _fcmErrorController ??= StreamController<FcmConfigError>.broadcast();
    _iamCustomActionController ??=
        StreamController<IAMCustomAction>.broadcast();
    _notificationOpenedController ??=
        StreamController<NotificationOpened>.broadcast(
            onListen: _deliverPendingNotificationOpens);
    if (_listenersAttached) return;
    _listenersAttached = true;
    _channel.setMethodCallHandler(_handleNativeCall);
    // Fire-and-forget; swallow errors so a missing platform implementation
    // can't surface as an unhandled async error, and release the latch so a
    // later access retries.
    unawaited(
      _channel
          .invokeMethod('PushEngage#attachListeners')
          .catchError((Object e) {
        _listenersAttached = false;
        DebugLogger.log('Failed to attach native listeners: $e');
      }),
    );
  }

  /// Gives the taps kept while nothing listened to the listener that just
  /// subscribed. Called when [onNotificationOpened] goes from no listeners to
  /// one, so each kept tap is delivered once.
  static void _deliverPendingNotificationOpens() {
    if (_pendingNotificationOpens.isEmpty) return;
    final taps = List<NotificationOpened>.of(_pendingNotificationOpens);
    _pendingNotificationOpens.clear();
    taps.forEach(_notificationOpenedController!.add);
  }

  static Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onDeepLink':
        final arguments = Map<String, dynamic>.from(call.arguments as Map);
        // `data` may arrive as a JSON string; decode it so consumers always
        // see a Map. On Android any app can send this intent, so anything
        // that is not a JSON object becomes null rather than another type.
        var data = arguments['data'];
        if (data is String) {
          try {
            data = jsonDecode(data);
          } on FormatException {
            data = null;
          }
        }
        arguments['data'] = data is Map ? data : null;
        DebugLogger.log("Data from deeplink: $arguments");
        _deepLinkController?.add(arguments);
        break;
      case 'onFcmConfigError':
        final map = Map<String, dynamic>.from(call.arguments as Map);
        _fcmErrorController?.add(FcmConfigError(
          code: map['code'] as int,
          message: map['message'] as String,
        ));
        break;
      case 'onIAMCustomAction':
        final map = Map<String, dynamic>.from(call.arguments as Map);
        _iamCustomActionController?.add(IAMCustomAction(
          actionId: map['actionId'] as String,
          parameters: Map<String, String>.from(map['parameters'] as Map),
        ));
        break;
      case 'onNotificationOpened':
        final args = call.arguments;
        if (args is Map) {
          final tap = NotificationOpened.fromMap(args);
          final controller = _notificationOpenedController;
          if (controller != null && controller.hasListener) {
            controller.add(tap);
          } else {
            // Keep the most recent taps, like the native side does.
            _pendingNotificationOpens.add(tap);
            if (_pendingNotificationOpens.length >
                _maxPendingNotificationOpens) {
              _pendingNotificationOpens.removeAt(0);
            }
          }
        }
        break;
      case 'onLog':
        final args = call.arguments;
        final handler = _logHandler;
        if (args is Map && handler != null) {
          try {
            handler(PushEngageLogRecord.fromMap(args));
          } catch (e) {
            // A throwing handler must not break the method-call handler for
            // the other native events.
            DebugLogger.log('Log handler threw: $e');
          }
        }
        break;
    }
    return null;
  }

  /// Returns the notification that cold-launched the app (iOS), exactly once.
  ///
  /// On a cold-boot tap, iOS fires the open handler before Dart can subscribe
  /// to [deepLinkStream], so that tap is delivered here instead. Call this
  /// once on startup (in addition to listening on [deepLinkStream]). Resolves
  /// `null` on Android and on every call after the first (idempotent drain).
  static Future<PushEngageResult<Map<String, dynamic>?>>
      getInitialNotification() async {
    try {
      final res = await _channel
          .invokeMethod<dynamic>('PushEngage#getInitialNotification');
      if (res == null) return PushEngageResult.success(null);
      return PushEngageResult.success(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Switches the SDK between staging and production backends.
  ///
  /// Must be called BEFORE [setAppId] — the native Android SDK caches its base
  /// URLs when the app id is set.
  ///
  /// [environment] The [Environment] to use.
  static Future<void> setEnvironment(Environment environment) async {
    try {
      await _channel.invokeMethod(
          'PushEngage#setEnvironment', {'environment': environment.wireValue});
    } catch (e) {
      DebugLogger.log('Failed to set environment: $e');
    }
  }

  /// Sets the application ID for PushEngage.
  ///
  /// This method sets the application ID.
  ///
  /// [appId] The application ID to be set.
  static Future<void> setAppId(String appId) async {
    try {
      // Forward the SDK version for native attribution.
      await _channel.invokeMethod(
          'PushEngage#setAppId', {'appId': appId, 'sdkVersion': _sdkVersion});
      DebugLogger.log('App Id set successfully');
    } on PlatformException catch (e) {
      DebugLogger.log('Failed to set AppId: ${e.message}');
    }
  }

  /// Returns the current version of the SDK.
  ///
  /// This method retrieves the version of the SDK as a string.
  ///
  /// Returns:
  ///   A [String] representing the SDK version.
  static String getSdkVersion() {
    return _sdkVersion;
  }

  /// Sets the app icon badge count. Pass `0` to clear it.
  ///
  /// On iOS, uses the system badge (iOS 16+ API with a fallback). On Android,
  /// the stored count is applied to subsequently displayed notifications
  /// (`setNumber`), negative values are clamped to `0`, and `0` also cancels
  /// all of the app's active notifications. Values outside the 32-bit integer
  /// range are treated as `0` (cleared).
  static Future<void> setBadgeCount(int count) async {
    final coerced = (count < -2147483648 || count > 2147483647) ? 0 : count;
    try {
      await _channel
          .invokeMethod('PushEngage#setBadgeCount', {'count': coerced});
    } catch (e) {
      DebugLogger.log('Failed to set badge count: $e');
    }
  }

  /// Android only
  /// Sets the small icon resource for notifications on Android.
  ///
  /// This method is only applicable for Android platforms.
  ///
  /// The [resourceName] parameter should be the name of the drawable resource
  /// to be used as the small icon in notifications.
  ///
  static Future<void> setSmallIconResource(String resourceName) async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod(
            'PushEngage#setSmallIconResource', {'resourceName': resourceName});
      } on PlatformException catch (e) {
        DebugLogger.log('Failed to set small icon resource: ${e.message}');
      }
    }
  }

  /// Retrieves the device token hash for Android devices.
  ///
  /// This method invokes a platform-specific method to get the device token hash.
  ///
  /// Returns a [Future] that completes with a [PushEngageResult] containing the
  /// device token hash or an error message.
  ///
  /// Returns:
  /// - A [Future] that completes with the device token hash as a [String], or `null` if
  ///   an error occurs or the platform is not Android.
  static Future<PushEngageResult<String?>> getDeviceTokenHash() async {
    if (Platform.isAndroid) {
      try {
        final deviceTokenHash =
            await _channel.invokeMethod('PushEngage#getDeviceTokenHash');
        return PushEngageResult.success(deviceTokenHash);
      } catch (e) {
        return PushEngageResult.failure(e);
      }
    }
    return PushEngageResult.failure('Platform is not Android');
  }

  /// Enables or disables logging for the PushEngage SDK.
  ///
  /// This method allows you to control whether logging is enabled or disabled
  /// for debugging purposes. When logging is enabled, debug information will
  /// be printed to the console.
  ///
  /// The method also communicates the logging preference to the native side
  /// via a method channel.
  ///
  /// - Parameter shouldEnable: A boolean value indicating whether logging
  ///   should be enabled (`true`) or disabled (`false`).
  ///
  static void enableLogging(bool shouldEnable) {
    if (shouldEnable) {
      DebugLogger.enableLogging();
    } else {
      DebugLogger.disableLogging();
    }
    try {
      _channel
          .invokeMethod('PushEngage#enableLogging', {'status': shouldEnable});
    } catch (e) {
      DebugLogger.log('Failed to enable logging: $e');
    }
  }

  /// Sets how much the native PushEngage SDK logs (Android only).
  ///
  /// The default is [PushEngageLogLevel.debug] in debuggable builds and
  /// [PushEngageLogLevel.warn] in release builds. [PushEngageLogLevel.none]
  /// turns the SDK's logs off. This replaces any level set with
  /// [enableLogging] before, and the next call to [enableLogging] replaces
  /// it. Can be called before [setAppId].
  ///
  /// Resolves `true` when the level was applied and `false` on iOS, whose SDK
  /// only has [enableLogging].
  static Future<PushEngageResult<bool>> setLogLevel(
      PushEngageLogLevel level) async {
    try {
      final applied = await _channel.invokeMethod<bool>(
              'PushEngage#setLogLevel', {'level': level.name.toUpperCase()}) ??
          false;
      return PushEngageResult.success(applied);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Sends the native PushEngage SDK's log lines to [handler] instead of
  /// logcat (Android only), for example to route them into your own logger or
  /// crash reporter.
  ///
  /// [handler] gets every line that passes the level set with [setLogLevel],
  /// with personal data removed from the message. While a handler is set the
  /// SDK does not also print to logcat, so lines are not duplicated. Pass
  /// `null` to remove it and go back to logcat. Lines arrive on the main
  /// isolate shortly after the SDK logs them; keep the handler quick.
  ///
  /// Resolves `true` when the handler was set (or removed) and `false` on iOS,
  /// whose SDK has no log handler; the handler is then not kept.
  static Future<PushEngageResult<bool>> setLogHandler(
      void Function(PushEngageLogRecord record)? handler) async {
    // The native side sends lines through the same method-call handler as the
    // other events, so make sure it is installed first.
    _ensureListeners();
    final previous = _logHandler;
    _logHandler = handler;
    try {
      final applied = await _channel.invokeMethod<bool>(
              'PushEngage#setLogHandler', {'enabled': handler != null}) ??
          false;
      if (!applied) _logHandler = null;
      return PushEngageResult.success(applied);
    } catch (e) {
      _logHandler = previous;
      return PushEngageResult.failure(e);
    }
  }

  /// Update trigger campaign status
  ///
  /// - [status]: The trigger status of type [TriggerStatusType]. If the status
  ///   is [TriggerStatusType.enabled], the notification will be sent.
  ///
  /// Returns a [Future] that completes with a [PushEngageResult] containing
  /// the result of the notification operation. If the operation is successful,
  /// the result will contain a [String] message. If there is an error, the
  /// result will contain the error message.
  static Future<PushEngageResult<String?>> automatedNotification(
      TriggerStatusType status) async {
    try {
      final String result = await _channel.invokeMethod(
          'PushEngage#automatedNotification',
          {'status': status == TriggerStatusType.enabled});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Sends a trigger event for a specific campaign.
  ///
  /// Returns a [PushEngageResult] containing a [String] if the operation
  /// is successful, or an error message if it fails.
  ///
  /// - Parameter [trigger]: The [TriggerCampaign] object containing the
  ///   data for the trigger event.
  ///
  /// - Returns: A [Future] that completes with a [PushEngageResult] containing
  ///   either the result of the trigger event or an error message.
  static Future<PushEngageResult<String?>> sendTriggerEvent(
      TriggerCampaign trigger) async {
    try {
      final String result = await _channel.invokeMethod(
          'PushEngage#sendTriggerEvent', trigger.toMap());
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Sends a goal event.
  ///
  /// It returns a [PushEngageResult] containing the result
  /// as a string. If an error occurs, it logs the error and returns a
  /// [PushEngageResult] containing the error message.
  ///
  /// - Parameter goal: The [Goal] object to be sent.
  /// - Returns: A [Future] that completes with a [PushEngageResult] containing
  ///   either the result string or an error message.
  static Future<PushEngageResult<String?>> sendGoal(Goal goal) async {
    try {
      final String result =
          await _channel.invokeMethod('PushEngage#sendGoal', goal.toMap());
      return PushEngageResult.success(result);
    } catch (e) {
      DebugLogger.log('Unexpected error: $e');
      return PushEngageResult.failure(e);
    }
  }

  /// Adds an alert to be triggered.
  ///
  /// This method sends a request to add a new alert using the provided
  /// [TriggerAlert] object.
  ///
  /// [alert] - The [TriggerAlert] object representing the alert to be added.
  ///
  /// Returns a [Future] that completes with a [PushEngageResult] containing
  /// either a success or an error message.
  static Future<PushEngageResult<String?>> addAlert(TriggerAlert alert) async {
    try {
      final String result =
          await _channel.invokeMethod('PushEngage#addAlert', alert.toMap());
      return PushEngageResult.success(result);
    } catch (e) {
      DebugLogger.log('Unexpected error: $e');
      return PushEngageResult.failure(e);
    }
  }

  /// Retrieves the details of a subscriber based on the provided values.
  ///
  /// The [values] parameter is a list of strings that specify the details to
  /// be retrieved.
  ///
  /// Returns a [Future] that completes with a [PushEngageResult] containing
  /// a map of the subscriber details or an error message.
  ///
  static Future<PushEngageResult<Map<String, dynamic>?>> getSubscriberDetails(
      List<String>? values) async {
    try {
      // Native returns a JSON string of the record, or an error if the user
      // is not subscribed.
      final String response = await _channel
          .invokeMethod('PushEngage#getSubscriberDetails', {'values': values});
      final Map<String, dynamic> decodedData =
          jsonDecode(response) as Map<String, dynamic>;
      return PushEngageResult.success(decodedData);
    } catch (e) {
      DebugLogger.log('Unexpected error: $e');
      return PushEngageResult.failure(e);
    }
  }

  /// Requests notification permission from the user.
  ///
  /// Returns a [PushEngageResult] containing a boolean value indicating the success
  /// of the permission request.
  ///
  /// If an error occurs during the permission request, it catches the exception
  /// and returns a [PushEngageResult] with a value of `false`.
  static Future<PushEngageResult<bool>> requestNotificationPermission() async {
    try {
      final bool? isGranted = await _channel
          .invokeMethod<bool>('PushEngage#requestNotificationPermission');
      return PushEngageResult.success(isGranted == true);
    } catch (e) {
      return PushEngageResult.success(false);
    }
  }

  /// Gets the current notification permission status.
  ///
  /// Returns a [PushEngageResult] containing a string indicating the current
  /// notification permission state:
  /// - "granted": The application is authorized to post user notifications
  /// - "denied": The application is not authorized to post user notifications
  /// - "notYetRequested": iOS only — permission has not been requested yet
  ///   (Android reports only "granted"/"denied")
  ///
  /// This method works synchronously and returns the current system-level
  /// notification permission status.
  static Future<PushEngageResult<String>>
      getNotificationPermissionStatus() async {
    try {
      final String status = await _channel.invokeMethod<String>(
              'PushEngage#getNotificationPermissionStatus') ??
          'denied';
      return PushEngageResult.success(status);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Gets the current subscription status for push notifications.
  ///
  /// This method checks if the user is subscribed to the push notification
  /// service by examining various conditions including:
  /// - Site status (active/inactive)
  /// - Manual unsubscription status
  /// - Notification permission status
  /// - Subscriber hash existence
  /// - Remote subscription flags (has_unsubscribed, notification_disabled)
  ///
  /// Returns:
  /// - `true`: User is subscribed to push notifications
  /// - `false`: User is not subscribed (unsubscribed or never subscribed)
  ///
  /// The method performs both local and remote checks to determine the
  /// accurate subscription status.
  static Future<PushEngageResult<bool>> getSubscriptionStatus() async {
    try {
      final bool isSubscribed = await _channel
              .invokeMethod<bool>('PushEngage#getSubscriptionStatus') ??
          false;
      return PushEngageResult.success(isSubscribed);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Gets the current subscription notification status.
  ///
  /// This method checks if the user is both subscribed to push notifications AND
  /// has system notification permission granted. This represents the complete
  /// ability to receive push notifications. The implementation matches iOS logic
  /// by first checking subscription status and then notification permissions.
  ///
  /// Returns:
  /// - `true`: User can receive notifications (subscribed AND permission granted)
  /// - `false`: User cannot receive notifications (not subscribed or permission denied)
  ///
  /// This method combines the results of [getSubscriptionStatus] and
  /// [getNotificationPermissionStatus] to provide a comprehensive status
  /// indicating whether the user can actually receive push notifications.
  static Future<PushEngageResult<bool>>
      getSubscriptionNotificationStatus() async {
    try {
      final bool canReceiveNotifications = await _channel.invokeMethod<bool>(
              'PushEngage#getSubscriptionNotificationStatus') ??
          false;
      return PushEngageResult.success(canReceiveNotifications);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Gets the unique subscriber ID for a user.
  ///
  /// Use this method to retrieve the unique subscriber ID for a user. PushEngage
  /// generates this ID for every user based on their subscription data. Sometimes,
  /// this ID is referred to as the 'subscriber_hash'. The subscriber ID remains
  /// consistent unless there's a change in the user's subscription.
  ///
  /// Returns:
  /// - `String`: The subscriber ID if the user is subscribed and has a valid hash
  /// - `null`: If the user is not subscribed or doesn't have a valid hash
  ///
  /// The method first checks the subscription status using [getSubscriptionStatus]
  /// and only returns the subscriber hash if the user is currently subscribed.
  static Future<PushEngageResult<String?>> getSubscriberId() async {
    try {
      final String? subscriberId =
          await _channel.invokeMethod<String?>('PushEngage#getSubscriberId');
      return PushEngageResult.success(subscriberId);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Manually unsubscribes the user from push notifications.
  ///
  /// This method unsubscribes the user from receiving push notifications while
  /// preserving their subscription record. The user can be re-subscribed later
  /// using the subscribe() method.
  ///
  /// The method performs the following operations:
  /// - Sets the manually unsubscribed flag locally
  /// - Updates the server with the unsubscribed status
  /// - Reverts local changes if the server update fails
  ///
  /// Returns:
  /// - `true`: Unsubscribe operation completed successfully
  /// - Error: If the unsubscribe operation failed
  ///
  /// If the user doesn't have a valid subscription hash, the operation
  /// succeeds immediately without making server calls.
  static Future<PushEngageResult<bool>> unsubscribe() async {
    try {
      final bool success =
          await _channel.invokeMethod<bool>('PushEngage#unsubscribe') ?? false;
      return PushEngageResult.success(success);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Manually subscribes the user to push notifications.
  ///
  /// This method subscribes the user to push notifications. The implementation
  /// matches iOS logic for cross-platform consistency. It checks permission status
  /// and subscriber hash to determine the appropriate action.
  ///
  /// The method performs the following operations:
  /// - Checks notification permission status and subscriber hash
  /// - If permission is granted AND subscriber data exists: updates subscription status
  /// - If permission is not granted: requests permission first, then adds subscriber
  /// - If subscriber data doesn't exist: calls add subscriber API
  /// - Handles 404 responses by retrying the add subscriber process
  ///
  /// Returns:
  /// - `true`: Subscribe operation completed successfully
  /// - Error: If the subscribe operation failed
  ///
  /// The method automatically handles permission requests and may show the
  /// system permission dialog if notification permission is not granted.
  static Future<PushEngageResult<bool>> subscribe() async {
    try {
      final bool success =
          await _channel.invokeMethod<bool>('PushEngage#subscribe') ?? false;
      return PushEngageResult.success(success);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Retrieves the attributes of a subscriber.
  ///
  /// This method invokes the 'PushEngage#getSubscriberAttributes' method
  /// on the platform channel and returns the result.
  ///
  /// Returns a [PushEngageResult] containing a map of subscriber attributes
  /// if the operation is successful, or an error message if it fails.
  ///
  /// Throws an exception if there is an error during the method invocation.
  static Future<PushEngageResult<Map<String, dynamic>>>
      getSubscriberAttributes() async {
    try {
      final res =
          await _channel.invokeMethod('PushEngage#getSubscriberAttributes');
      if (res is Map) {
        return PushEngageResult.success(Map<String, dynamic>.from(res));
      } else {
        return PushEngageResult.failure('Unexpected response');
      }
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Adds subscriber to segments.
  ///
  /// [segments] A list of segment names to be added.
  ///
  /// Returns a [PushEngageResult] containing the result of the operation.
  /// If successful, the result will contain a [String?] value. If an error
  /// occurs, the result will contain the error message.
  ///
  static Future<PushEngageResult<String?>> addSegment(
      List<String> segments) async {
    try {
      final String? result = await _channel
          .invokeMethod('PushEngage#addSegment', {'segments': segments});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Remove Segments for Subscriber.
  ///
  /// [segments] A list of segment names to be removed.
  ///
  /// Returns a [PushEngageResult] containing a [String] which is the result of the operation.
  /// If the operation is successful, the result will be a success with the corresponding message.
  /// If the operation fails, the result will be a failure with the error message.
  static Future<PushEngageResult<String?>> removeSegment(
      List<String> segments) async {
    try {
      final String? result = await _channel
          .invokeMethod('PushEngage#removeSegment', {'segments': segments});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Add subscriber to dynamic segments.
  ///
  /// Returns a [PushEngageResult] containing a [String] if the operation
  /// is successful, or an error message if it fails.
  ///
  /// - Parameters:
  ///   - segments: A list of [DynamicSegment] objects to be added.
  ///
  /// - Returns: A [Future] that completes with a [PushEngageResult] containing
  ///   a [String] if successful, or an error message if it fails.
  static Future<PushEngageResult<String?>> addDynamicSegment(
      List<DynamicSegment> segments) async {
    try {
      List<Map<String, dynamic>> serializedSegments =
          segments.map((segment) => segment.toMap()).toList();

      final String result = await _channel.invokeMethod(
        'PushEngage#addDynamicSegment',
        {'segments': serializedSegments},
      );
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Updates attributes of a subscriber. If an attribute with the specified key already exists, the existing value
  /// will be replaced.
  ///
  /// If the operation is successful, a [PushEngageResult] containing the result
  /// string is returned. If an error occurs, a [PushEngageResult] containing
  /// the error message is returned.
  ///
  /// - Parameters:
  ///   - attributes: A map of attributes to be added for the subscriber.
  ///
  /// - Returns: A [Future] that resolves to a [PushEngageResult] containing
  ///   either the result string or an error message.
  static Future<PushEngageResult<String?>> addSubscriberAttributes(
      Map<String, dynamic> attributes) async {
    try {
      String attributesJsonString = jsonEncode(attributes);

      final String result = await _channel.invokeMethod(
          'PushEngage#addSubscriberAttributes',
          {'attributes': attributesJsonString});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Deletes Subscriber Attributes.
  ///
  /// [attributes] A list of attribute names to be deleted.
  ///
  /// Returns a [PushEngageResult] containing a [String] message indicating
  /// the result of the operation. If the operation is successful, the message
  /// will contain the result string. If the operation fails, the message will
  /// contain the error string.
  ///
  static Future<PushEngageResult<String?>> deleteSubscriberAttributes(
      List<String> attributes) async {
    try {
      final String result = await _channel.invokeMethod(
          'PushEngage#deleteSubscriberAttributes', {'attributes': attributes});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Add a subscriber profile ID.
  /// Use this method to associate a subscriber ID (e.g., the username of the subscriber in the host application) with the SDK.
  /// [profileId]: The profile ID to be added.
  ///
  /// Returns a [Future] that completes with a [PushEngageResult] containing
  /// either the result or the error message.
  static Future<PushEngageResult<String?>> addProfileId(
      String profileId) async {
    try {
      final String result = await _channel
          .invokeMethod('PushEngage#addProfileId', {'profileId': profileId});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Sets attributes of a subscriber replacing any previously associated attributes.
  ///
  /// The [attributes] parameter is a map where the keys are attribute names
  /// and the values are the corresponding attribute values.
  ///
  /// Returns a [PushEngageResult] containing a [String] which indicates
  /// the result of the operation. If the operation is successful, the result
  /// will be a success message. If there is an error, the result will be a
  /// failure message containing the error description.
  ///
  static Future<PushEngageResult<String?>> setSubscriberAttributes(
      Map<String, dynamic> attributes) async {
    try {
      String attributesJsonString = jsonEncode(attributes);

      final String result = await _channel.invokeMethod(
          'PushEngage#setSubscriberAttributes',
          {'attributes': attributesJsonString});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Identifies the subscriber with the predefined [IdentifyFields].
  ///
  /// Only the fields that were set are sent. Calls with identical fields
  /// short-circuit locally in the native SDK (24h TTL on iOS).
  static Future<PushEngageResult<String?>> identify(
      IdentifyFields fields) async {
    try {
      final result = await _channel.invokeMethod<String>(
          'PushEngage#identify', {'fields': jsonEncode(fields.toMap())});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Removes subscriber identification fields.
  ///
  /// Pass `null` or an empty list to clear the default PII set (first_name,
  /// last_name, email, phone, gender, dob, profile_id).
  static Future<PushEngageResult<String?>> logout(
      List<String>? fieldNames) async {
    try {
      final result = await _channel.invokeMethod<String>(
          'PushEngage#logout', {'fieldNames': fieldNames});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Validates the device's Firebase configuration against the PushEngage
  /// dashboard (Android only). Resolves `true` if the configuration matches.
  /// Always resolves `true` on iOS (no FCM surface).
  static Future<PushEngageResult<bool>> runConfigValidation(
      String senderId, String projectId) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
              'PushEngage#runConfigValidation',
              {'senderId': senderId, 'projectId': projectId}) ??
          false;
      return PushEngageResult.success(ok);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Tracks a custom analytics event.
  ///
  /// [event] must carry a non-empty `eventName`; unset optional fields are not
  /// sent and the native SDK applies its defaults for `provider`/`eventType`.
  static Future<PushEngageResult<String?>> trackEvent(
      TrackEventPayload event) async {
    try {
      final result = await _channel.invokeMethod<String>(
          'PushEngage#trackEvent', event.toMap());
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Triggers an in-app message event with the specified name and parameters.
  ///
  /// In-app messages configured on the dashboard with a matching custom
  /// trigger event are displayed when this fires. Parameter values should be
  /// a `String`, `num` or `bool` (the same set the React Native SDK allows;
  /// Dart has no union type to enforce it). Values are stringified natively
  /// before trigger matching, so numbers/booleans are compared as strings
  /// (`2` matches `"2"`). Any other value type is not rejected but is handled
  /// differently per platform — Android compares its `toString()`, iOS drops
  /// the key from trigger matching entirely — so do not rely on it.
  ///
  /// Requires the SDK to be initialized via [setAppId] first. In-app
  /// messaging works independently of the push subscription — no
  /// notification permission is required.
  static Future<PushEngageResult<String?>> triggerIAMEvent(String eventName,
      [Map<String, dynamic>? parameters]) async {
    try {
      final result = await _channel.invokeMethod<String>(
          'PushEngage#triggerIAMEvent',
          {'eventName': eventName, 'parameters': parameters});
      return PushEngageResult.success(result);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }

  /// Keeps `top` and `bottom` banner in-app messages clear of your app's own
  /// navigation, such as a tab bar, toolbar or bottom navigation bar.
  ///
  /// [top] and [bottom] are extra space in logical pixels (iOS points,
  /// Android dp), added on top of the safe area and the SDK's standard margin: [top] is used for
  /// top banners and [bottom] for bottom banners. Center and full-screen
  /// messages are not affected. The values stay in place until you call this
  /// again, so call it whenever your layout changes (for example when a screen
  /// with a tab bar opens or closes). Pass `0` for both to go back to the
  /// standard layout.
  ///
  /// On Android the values are rounded to whole dp, and the SDK caps the extra
  /// space at half the screen height. Resolves `true` when the insets were
  /// applied. Negative or non-finite values resolve to a failure.
  static Future<PushEngageResult<bool>> setInAppMessageInsets(
      {double top = 0, double bottom = 0}) async {
    if (!top.isFinite || !bottom.isFinite || top < 0 || bottom < 0) {
      return PushEngageResult.failure(ArgumentError(
          'top and bottom must be finite and not negative (got top: $top, bottom: $bottom)'));
    }
    try {
      final applied = await _channel.invokeMethod<bool>(
              'PushEngage#setInAppMessageInsets',
              {'top': top, 'bottom': bottom}) ??
          false;
      return PushEngageResult.success(applied);
    } catch (e) {
      return PushEngageResult.failure(e);
    }
  }
}
