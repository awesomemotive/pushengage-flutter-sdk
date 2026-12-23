/// How much the native PushEngage SDK logs, for [PushEngage.setLogLevel].
///
/// Each level includes the ones after it: [warn] also logs errors. [none]
/// turns the SDK's logs off.
enum PushEngageLogLevel { verbose, debug, info, warn, error, none }

/// One line the native PushEngage SDK logged, passed to the handler set with
/// [PushEngage.setLogHandler].
class PushEngageLogRecord {
  /// The line's level. Never [PushEngageLogLevel.none].
  final PushEngageLogLevel level;

  /// The log tag the SDK uses, `PushEngage`.
  final String tag;

  /// The line, with personal data such as tokens and emails removed by the SDK.
  final String message;

  /// The exception that came with the line, as text with its stack trace, or
  /// `null` when there is none. The SDK does not remove personal data from it.
  final String? error;

  const PushEngageLogRecord({
    required this.level,
    required this.tag,
    required this.message,
    required this.error,
  });

  /// Builds a record from the platform channel's map. An unknown level counts
  /// as [PushEngageLogLevel.debug].
  factory PushEngageLogRecord.fromMap(Map<dynamic, dynamic> map) {
    final levelName = map['level'];
    final level = PushEngageLogLevel.values.firstWhere(
      (l) => levelName is String && l.name == levelName.toLowerCase(),
      orElse: () => PushEngageLogLevel.debug,
    );
    return PushEngageLogRecord(
      level: level,
      tag: map['tag'] is String ? map['tag'] as String : 'PushEngage',
      message: map['message'] is String ? map['message'] as String : '',
      error: map['error'] is String ? map['error'] as String : null,
    );
  }

  @override
  String toString() =>
      'PushEngageLogRecord(level: ${level.name}, tag: $tag, message: $message'
      '${error == null ? '' : ', error: $error'})';
}
