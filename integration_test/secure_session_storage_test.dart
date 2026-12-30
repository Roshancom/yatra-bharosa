// Runs on an Android device/emulator (needs the real Keystore):
//   flutter test integration_test -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:yatra_bharosa/core/network/secure_session_storage.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const key = 'yatra_bharosa.test.session';

  tearDown(() => SecureSessionStorage(key: key).removePersistedSession());

  testWidgets(
    'a persisted session survives a new storage instance (app restart)',
    (tester) async {
      final first = SecureSessionStorage(key: key);
      await first.initialize();
      expect(await first.hasAccessToken(), isFalse);

      await first.persistSession('{"access_token":"a","refresh_token":"r"}');

      // A new instance stands in for the app starting again.
      final second = SecureSessionStorage(key: key);
      await second.initialize();
      expect(await second.hasAccessToken(), isTrue);
      expect(
        await second.accessToken(),
        '{"access_token":"a","refresh_token":"r"}',
      );
    },
  );

  testWidgets('removing the session signs the user out for good', (
    tester,
  ) async {
    final storage = SecureSessionStorage(key: key);
    await storage.persistSession('session');
    await storage.removePersistedSession();
    expect(await SecureSessionStorage(key: key).accessToken(), isNull);
    expect(await storage.hasAccessToken(), isFalse);
  });

  testWidgets('the session is overwritten on refresh, not appended', (
    tester,
  ) async {
    final storage = SecureSessionStorage(key: key);
    await storage.persistSession('one');
    await storage.persistSession('two');
    expect(await storage.accessToken(), 'two');
  });
}
