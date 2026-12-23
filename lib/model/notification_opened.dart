/// What was tapped on a notification.
enum NotificationActionType {
  /// The notification body.
  opened,

  /// One of the notification's action buttons.
  taken,
}

/// One tap on a PushEngage notification, delivered via
/// [PushEngage.onNotificationOpened].
///
/// Unlike [PushEngage.deepLinkStream], which only sees links that bring the
/// app to the foreground, this is delivered for every tap: the body or a
/// button, including links the SDK opened in the browser. Sponsored
/// notifications are always opened by the SDK and are not delivered.
class NotificationOpened {
  /// Whether the body or an action button was tapped.
  final NotificationActionType actionType;

  /// The ID of the tapped action button, as set for the button on the
  /// PushEngage dashboard. `null` for a tap on the body.
  final String? actionId;

  /// The link of what was tapped: for a body tap the notification's deep link
  /// or launch URL, for a button tap the button's link. `null` when there is
  /// no link.
  final String? url;

  /// `true` when the SDK already opened [url] itself, so your app should not
  /// open it again. `false` when there is no link, when the SDK could not open
  /// it, or when the app opens links itself (Android:
  /// `com.pushengage.auto_handle_deeplink_url` set to `false` in the
  /// manifest; iOS: `PushEngageAutoHandleDeeplinkURL` set to `NO` in
  /// Info.plist).
  final bool urlOpenedBySdk;

  /// The notification's ID in PushEngage, or `null` if the payload has none.
  final String? notificationId;

  /// The notification's title, or `null` if it has none.
  final String? title;

  /// The notification's body text, or `null` if it has none.
  final String? body;

  /// The notification's additional data; empty when there is none. Values
  /// that were not text in the payload arrive as their JSON text (`"5"`,
  /// `"true"`).
  final Map<String, String> additionalData;

  const NotificationOpened({
    required this.actionType,
    this.actionId,
    required this.url,
    required this.urlOpenedBySdk,
    required this.notificationId,
    required this.title,
    required this.body,
    required this.additionalData,
  });

  /// Builds a tap from the platform channel's map. Missing or mistyped fields
  /// fall back to `null`, `false`, an empty map or [NotificationActionType.opened]
  /// rather than throwing.
  factory NotificationOpened.fromMap(Map<dynamic, dynamic> map) {
    String? text(Object? value) => value is String ? value : null;
    final rawData = map['additionalData'];
    final data = <String, String>{};
    if (rawData is Map) {
      rawData.forEach((key, value) {
        if (key is String && value != null) data[key] = value.toString();
      });
    }
    return NotificationOpened(
      actionType: map['actionType'] == 'taken'
          ? NotificationActionType.taken
          : NotificationActionType.opened,
      actionId: text(map['actionId']),
      url: text(map['url']),
      urlOpenedBySdk: map['urlOpenedBySdk'] == true,
      notificationId: text(map['notificationId']),
      title: text(map['title']),
      body: text(map['body']),
      additionalData: data,
    );
  }

  @override
  String toString() => 'NotificationOpened(actionType: ${actionType.name}, '
      'actionId: $actionId, url: $url, urlOpenedBySdk: $urlOpenedBySdk, '
      'notificationId: $notificationId, title: $title, body: $body, '
      'additionalData: $additionalData)';
}
