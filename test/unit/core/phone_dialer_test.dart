import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/device/phone_dialer.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/url_launcher');

  late List<MethodCall> calls;
  late PhoneDialer dial;

  void answer(Future<Object?> Function() reply) =>
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call);
        return reply();
      });

  setUp(() {
    calls = [];
    final container = ProviderContainer();
    addTearDown(container.dispose);
    dial = container.read(phoneDialerProvider);
  });
  tearDown(
    () =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  test('opens the dialer with the full number, "+" included', () async {
    answer(() async => true);
    expect(await dial('+9779800000001'), isTrue);
    expect(calls.single.method, 'launch');
    expect((calls.single.arguments as Map)['url'], 'tel:+9779800000001');
  });

  test('says so when the device cannot open a dialer', () async {
    answer(() async => false);
    expect(await dial('+9779800000001'), isFalse);
    answer(() async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'));
    expect(await dial('+9779800000001'), isFalse);
  });
}
