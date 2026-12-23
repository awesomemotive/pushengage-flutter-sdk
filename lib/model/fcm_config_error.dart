/// An integration error reported by the PushEngage Android SDK.
///
/// Delivered via [PushEngage.onFcmConfigError]. Android only — the stream
/// never emits on iOS. Despite the name, it carries more than Firebase errors,
/// so check [code] before treating an event as an FCM misconfiguration.
///
/// Codes (full list:
/// https://www.pushengage.com/api/mobile-sdk/android/error-codes):
/// - `1xxx` — App ID or SDK setup (missing, placeholder or malformed App ID,
///   an API called before the SDK was initialized)
/// - `2xxx` — PushEngage rejected the site or subscriber (site not found,
///   site inactive, subscriber or sync request rejected)
/// - `3xxx` — device state: another Firebase messaging service takes
///   PushEngage's pushes (`3004`), or Google Play services is unavailable
///   (`3003`, debuggable builds only)
/// - `5001`–`5004` — Firebase configuration: sender ID mismatch, project ID
///   mismatch, invalid local config, or both IDs mismatched
///
/// Being offline (`2004`), notification permission not granted (`3001`) and
/// notifications switched off (`3002`) are never delivered here.
///
/// Each error is delivered once per app launch. A listener that subscribes
/// after errors were reported first receives the most recent ones (up to 32).
class FcmConfigError {
  /// The error code, for example `1001` or `5001`. See the class docs.
  final int code;

  /// A human-readable description in three lines: `[PE-nnnn]` and what
  /// happened, then a `Fix:` line and a `Docs:` link.
  final String message;

  const FcmConfigError({required this.code, required this.message});

  @override
  String toString() => 'FcmConfigError(code: $code, message: $message)';
}
