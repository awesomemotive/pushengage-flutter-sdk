import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushengage_flutter_sdk/pushengage_flutter_sdk.dart';

/// onNotificationOpened, setLogLevel and setLogHandler.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('PushEngage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  dynamic Function(MethodCall call)? responder;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return responder?.call(call);
    });
  });

  tearDown(() async {
    responder = null;
    await PushEngage.setLogHandler(null);
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> fromNative(String method, Object? arguments) async {
    await messenger.handlePlatformMessage(
      'PushEngage',
      const StandardMethodCodec()
          .encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
  }

  group('onNotificationOpened', () {
    test('emits every field the native side sends', () async {
      final events = <NotificationOpened>[];
      final sub = PushEngage.onNotificationOpened.listen(events.add);

      await fromNative('onNotificationOpened', {
        'actionType': 'taken',
        'actionId': 'shop_now',
        'url': 'https://example.com/sale',
        'urlOpenedBySdk': true,
        'notificationId': '12345',
        'title': 'Sale',
        'body': 'Half price today',
        'additionalData': {'campaign': 'winter'},
      });

      final e = events.single;
      expect(e.actionType, NotificationActionType.taken);
      expect(e.actionId, 'shop_now');
      expect(e.url, 'https://example.com/sale');
      expect(e.urlOpenedBySdk, true);
      expect(e.notificationId, '12345');
      expect(e.title, 'Sale');
      expect(e.body, 'Half price today');
      expect(e.additionalData, {'campaign': 'winter'});
      await sub.cancel();
    });

    test('a body tap with no link has url null and urlOpenedBySdk false',
        () async {
      final events = <NotificationOpened>[];
      final sub = PushEngage.onNotificationOpened.listen(events.add);

      await fromNative('onNotificationOpened', {
        'actionType': 'opened',
        'actionId': null,
        'url': null,
        'urlOpenedBySdk': false,
        'notificationId': null,
        'title': null,
        'body': null,
        'additionalData': <String, String>{},
      });

      final e = events.single;
      expect(e.actionType, NotificationActionType.opened);
      expect(e.actionId, isNull);
      expect(e.url, isNull);
      expect(e.urlOpenedBySdk, false);
      expect(e.additionalData, isEmpty);
      await sub.cancel();
    });
  });

  group('NotificationOpened.fromMap', () {
    test('falls back instead of throwing on missing or mistyped fields', () {
      final e = NotificationOpened.fromMap({
        'actionType': 7,
        'actionId': 4,
        'url': 3,
        'urlOpenedBySdk': 'yes',
        'additionalData': {'n': 5, 'ok': true, 'skip': null, 9: 'x'},
      });
      expect(e.actionType, NotificationActionType.opened);
      expect(e.actionId, isNull);
      expect(e.url, isNull);
      expect(e.urlOpenedBySdk, false);
      expect(e.notificationId, isNull);
      expect(e.additionalData, {'n': '5', 'ok': 'true'});
    });
  });

  group('setLogLevel', () {
    test('sends the level name in capitals and returns the native answer',
        () async {
      responder = (_) => true;
      final res = await PushEngage.setLogLevel(PushEngageLogLevel.verbose);
      final call =
          calls.singleWhere((c) => c.method == 'PushEngage#setLogLevel');
      expect(call.arguments, {'level': 'VERBOSE'});
      expect(res.isSuccess, true);
      expect(res.data, true);
    });

    test('resolves false when the platform has no log levels (iOS)', () async {
      responder = (_) => false;
      final res = await PushEngage.setLogLevel(PushEngageLogLevel.none);
      expect(res.isSuccess, true);
      expect(res.data, false);
    });

    test('maps a platform exception to failure', () async {
      responder = (_) => throw PlatformException(code: 'INVALID_ARGUMENT');
      final res = await PushEngage.setLogLevel(PushEngageLogLevel.warn);
      expect(res.isSuccess, false);
    });
  });

  group('setLogHandler', () {
    test('enables native forwarding and passes each line to the handler',
        () async {
      responder = (_) => true;
      final records = <PushEngageLogRecord>[];
      final res = await PushEngage.setLogHandler(records.add);
      expect(res.data, true);
      expect(
          calls
              .where((c) => c.method == 'PushEngage#setLogHandler')
              .single
              .arguments,
          {'enabled': true});

      await fromNative('onLog', {
        'level': 'WARN',
        'tag': 'PushEngage',
        'message': '[SYNC] Site sync failed',
        'error': 'java.io.IOException: timeout',
      });

      final r = records.single;
      expect(r.level, PushEngageLogLevel.warn);
      expect(r.tag, 'PushEngage');
      expect(r.message, '[SYNC] Site sync failed');
      expect(r.error, 'java.io.IOException: timeout');
    });

    test('null disables native forwarding and stops delivery', () async {
      responder = (_) => true;
      final records = <PushEngageLogRecord>[];
      await PushEngage.setLogHandler(records.add);
      await PushEngage.setLogHandler(null);
      expect(
          calls
              .where((c) => c.method == 'PushEngage#setLogHandler')
              .last
              .arguments,
          {'enabled': false});

      await fromNative(
          'onLog', {'level': 'ERROR', 'tag': 'PushEngage', 'message': 'x'});
      expect(records, isEmpty);
    });

    test('is not kept when the platform has no log handler (iOS)', () async {
      responder = (_) => false;
      final records = <PushEngageLogRecord>[];
      final res = await PushEngage.setLogHandler(records.add);
      expect(res.data, false);

      await fromNative(
          'onLog', {'level': 'ERROR', 'tag': 'PushEngage', 'message': 'x'});
      expect(records, isEmpty);
    });

    test('a throwing handler does not stop other native events', () async {
      responder = (_) => true;
      await PushEngage.setLogHandler((_) => throw StateError('boom'));
      final opens = <NotificationOpened>[];
      final sub = PushEngage.onNotificationOpened.listen(opens.add);

      await fromNative(
          'onLog', {'level': 'ERROR', 'tag': 'PushEngage', 'message': 'x'});
      await fromNative('onNotificationOpened',
          {'actionType': 'opened', 'urlOpenedBySdk': false});

      expect(opens, hasLength(1));
      await sub.cancel();
    });
  });

  group('PushEngageLogRecord.fromMap', () {
    test('an unknown level counts as debug; missing fields get defaults', () {
      final r = PushEngageLogRecord.fromMap({'level': 'TRACE'});
      expect(r.level, PushEngageLogLevel.debug);
      expect(r.tag, 'PushEngage');
      expect(r.message, '');
      expect(r.error, isNull);
    });
  });
}
