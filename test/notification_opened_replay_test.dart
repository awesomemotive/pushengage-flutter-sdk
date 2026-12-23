import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushengage_flutter_sdk/pushengage_flutter_sdk.dart';

/// Taps the native side replays when Dart attaches must reach the first
/// onNotificationOpened listener, even when the app touched another stream
/// first (which is what makes the native side replay them).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('PushEngage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> tapFromNative(String id) async {
    await messenger.handlePlatformMessage(
      'PushEngage',
      const StandardMethodCodec().encodeMethodCall(MethodCall(
        'onNotificationOpened',
        {
          'actionType': 'opened',
          'url': 'https://example.com/$id',
          'urlOpenedBySdk': true,
          'notificationId': id,
          'additionalData': const <String, String>{},
        },
      )),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
  }

  test('a tap replayed before anyone listens reaches the first listener',
      () async {
    // The app listens to another stream first: that attaches the native side,
    // which replays the kept launch tap straight away.
    final deepLinks = PushEngage.deepLinkStream.listen((_) {});
    await tapFromNative('launch');

    final events = <NotificationOpened>[];
    final sub = PushEngage.onNotificationOpened.listen(events.add);
    await Future<void>.delayed(Duration.zero);

    expect(events.map((e) => e.notificationId), ['launch']);

    // A later tap with a listener is delivered once, not kept again.
    await tapFromNative('later');
    expect(events.map((e) => e.notificationId), ['launch', 'later']);

    await sub.cancel();
    await deepLinks.cancel();
  });

  test('a kept tap is delivered to one listener only', () async {
    await tapFromNative('once');

    final first = <String?>[];
    final sub1 = PushEngage.onNotificationOpened
        .listen((e) => first.add(e.notificationId));
    await Future<void>.delayed(Duration.zero);
    final second = <String?>[];
    final sub2 = PushEngage.onNotificationOpened
        .listen((e) => second.add(e.notificationId));
    await Future<void>.delayed(Duration.zero);

    expect(first, ['once']);
    expect(second, isEmpty);

    await sub1.cancel();
    await sub2.cancel();
  });

  test('keeps at most the 32 most recent taps', () async {
    for (var i = 0; i < 40; i++) {
      await tapFromNative('t$i');
    }

    final events = <String?>[];
    final sub = PushEngage.onNotificationOpened
        .listen((e) => events.add(e.notificationId));
    await Future<void>.delayed(Duration.zero);

    expect(events, [for (var i = 8; i < 40; i++) 't$i']);
    await sub.cancel();
  });
}
