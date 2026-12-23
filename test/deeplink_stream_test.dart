import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushengage_flutter_sdk/pushengage_flutter_sdk.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('PushEngage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('deepLinkStream emits when native calls onDeepLink', () async {
    // Swallow the outgoing attachListeners call triggered on first listen.
    messenger.setMockMethodCallHandler(channel, (call) async => null);

    final events = <Map<String, dynamic>?>[];
    final sub = PushEngage.deepLinkStream.listen(events.add);

    await messenger.handlePlatformMessage(
      'PushEngage',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onDeepLink', {
          'deepLink': 'app://x',
          'data': {'k': 'v'}
        }),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(events.single, {
      'deepLink': 'app://x',
      'data': {'k': 'v'}
    });
    await sub.cancel();
  });

  test('deepLinkStream decodes a JSON-string data field (Android wire shape)',
      () async {
    // The Android SDK stores the notification's additional data in the
    // deep-link intent as a Gson JSON string; iOS sends a map. Dart must
    // normalize both to a Map so consumers see one shape.
    messenger.setMockMethodCallHandler(channel, (call) async => null);

    final events = <Map<String, dynamic>?>[];
    final sub = PushEngage.deepLinkStream.listen(events.add);

    await messenger.handlePlatformMessage(
      'PushEngage',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onDeepLink', {
          'deepLink': 'app://x',
          'data': '{"k":"v"}',
        }),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(events.single, {
      'deepLink': 'app://x',
      'data': {'k': 'v'}
    });
    await sub.cancel();
  });

  // On Android any app can send the deep-link intent, so `data` can be any
  // string. Only a JSON object is passed on, so consumers can rely on a Map.
  final nonMapData = <String, Object?>{
    'a non-JSON string': 'not json',
    'a JSON array': '[1,2]',
    'a JSON number': '5',
    'a JSON string': '"text"',
    'JSON null': 'null',
    'a native list': [1, 2],
    'a native number': 5,
  };
  nonMapData.forEach((label, data) {
    test('deepLinkStream sets data to null for $label', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      final events = <Map<String, dynamic>?>[];
      final sub = PushEngage.deepLinkStream.listen(events.add);

      await messenger.handlePlatformMessage(
        'PushEngage',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onDeepLink', {'deepLink': 'app://x', 'data': data}),
        ),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(events.single, {'deepLink': 'app://x', 'data': null});
      await sub.cancel();
    });
  });
}
