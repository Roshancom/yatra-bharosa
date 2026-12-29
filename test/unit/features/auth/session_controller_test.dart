import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/features/auth/auth_di.dart';
import 'package:yatra_bharosa/features/auth/domain/entities/user_profile.dart';
import 'package:yatra_bharosa/features/auth/presentation/controllers/session_controller.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_profile_repository.dart';

ProviderContainer _container(
  FakeAuthRepository auth,
  FakeProfileRepository profiles,
) {
  return ProviderContainer.test(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      profileRepositoryProvider.overrideWithValue(profiles),
    ],
  );
}

Future<SessionState> _settled(ProviderContainer c) async {
  // Keep the provider alive and wait for any in-flight load to finish.
  final sub = c.listen(sessionProvider, (_, _) {});
  addTearDown(sub.close);
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
    if (!c.read(sessionProvider).isLoading) break;
  }
  return c.read(sessionProvider).requireValue;
}

void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profiles;

  setUp(() {
    auth = FakeAuthRepository();
    profiles = FakeProfileRepository();
  });

  const draft = ProfileDraft(
    fullName: 'Sita Sharma',
    phoneNumber: '+9779841000000',
    city: 'Kathmandu',
  );

  group('session restoration after app restart', () {
    test('no stored session -> signed out', () async {
      expect(await _settled(_container(auth, profiles)), isA<SignedOut>());
    });

    test(
      'stored session with a profile -> signed in, profile loaded',
      () async {
        final user = auth.seedSignedIn();
        profiles.seed(FakeProfileRepository.sample(user.id));
        final state = await _settled(_container(auth, profiles)) as SignedIn;
        expect(state.user.email, 'sita@example.com');
        expect(state.profile.fullName, 'Sita Sharma');
      },
    );

    test('stored session without a profile -> needs a profile', () async {
      auth.seedSignedIn();
      expect(await _settled(_container(auth, profiles)), isA<NeedsProfile>());
    });

    test('stored but unverified account -> needs verification', () async {
      auth.seedSignedIn(verified: false);
      expect(
        await _settled(_container(auth, profiles)),
        isA<NeedsVerification>(),
      );
      expect(
        profiles.fetchCalls,
        0,
        reason: 'no profile read before verifying',
      );
    });

    test(
      'offline restart uses the cached profile and stays signed in',
      () async {
        final user = auth.seedSignedIn();
        profiles.seed(FakeProfileRepository.sample(user.id));
        profiles.networkDown = true;
        expect(await _settled(_container(auth, profiles)), isA<SignedIn>());
      },
    );

    test(
      'offline first start with no cache is an error, not a sign-out',
      () async {
        auth.seedSignedIn();
        profiles.networkDown = true;
        final c = _container(auth, profiles);
        c.listen(sessionProvider, (_, _) {});
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        final session = c.read(sessionProvider);
        expect(session.hasError, isTrue);
        expect(session.error, isA<NetworkFailure>());
        expect(auth.currentUser, isNotNull, reason: 'the session is kept');

        // Network returns: retry succeeds without signing in again.
        profiles.networkDown = false;
        profiles.seed(FakeProfileRepository.sample(auth.currentUser!.id));
        await c.read(sessionProvider.notifier).refresh();
        expect(c.read(sessionProvider).value, isA<SignedIn>());
      },
    );
  });

  group('sign in / out', () {
    test('signing in loads the profile', () async {
      auth.seedAccount('sita@example.com', 'Passw0rd!');
      final c = _container(auth, profiles);
      expect(await _settled(c), isA<SignedOut>());

      // A profile already exists for this account id.
      profiles.seed(FakeProfileRepository.sample('user-1'));
      await auth.signInWithEmail(
        email: 'sita@example.com',
        password: 'Passw0rd!',
      );
      expect(await _settled(c), isA<SignedIn>());
    });

    test(
      'a new account lands on create-profile, then saving signs in',
      () async {
        auth.seedAccount('sita@example.com', 'Passw0rd!');
        final c = _container(auth, profiles);
        await _settled(c);
        await auth.signInWithEmail(
          email: 'sita@example.com',
          password: 'Passw0rd!',
        );
        expect(await _settled(c), isA<NeedsProfile>());

        await c.read(sessionProvider.notifier).saveProfile(draft);
        final state = c.read(sessionProvider).requireValue as SignedIn;
        expect(state.profile.fullName, 'Sita Sharma');
        expect(profiles.profiles[state.user.id], isNotNull);
        expect(c.read(userProfileProvider)!.city, 'Kathmandu');
      },
    );

    test('saving again updates instead of creating a duplicate', () async {
      final user = auth.seedSignedIn();
      profiles.seed(FakeProfileRepository.sample(user.id));
      final c = _container(auth, profiles);
      await _settled(c);
      await c
          .read(sessionProvider.notifier)
          .saveProfile(
            const ProfileDraft(
              fullName: 'Sita S',
              phoneNumber: '+9779841000000',
              city: 'Pokhara',
            ),
          );
      expect(c.read(userProfileProvider)!.city, 'Pokhara');
      expect(profiles.profiles.length, 1);
    });

    test('a failed save keeps the user where they were', () async {
      auth.seedSignedIn();
      final c = _container(auth, profiles);
      await _settled(c);
      profiles.networkDown = true;
      await expectLater(
        c.read(sessionProvider.notifier).saveProfile(draft),
        throwsA(isA<NetworkFailure>()),
      );
      expect(c.read(sessionProvider).requireValue, isA<NeedsProfile>());
    });

    test('sign out clears the session and the local profile cache', () async {
      final user = auth.seedSignedIn();
      profiles.seed(FakeProfileRepository.sample(user.id));
      final c = _container(auth, profiles);
      await _settled(c);

      await c.read(sessionProvider.notifier).signOut();
      expect(c.read(sessionProvider).requireValue, isA<SignedOut>());
      expect(auth.currentUser, isNull);
      expect(profiles.clearCalls, 1);
      expect(c.read(userProfileProvider), isNull);
      expect(c.read(authUserProvider), isNull);
    });

    test('the server ending the session signs the user out', () async {
      final user = auth.seedSignedIn();
      profiles.seed(FakeProfileRepository.sample(user.id));
      final c = _container(auth, profiles);
      await _settled(c);
      auth.expireSession();
      expect(await _settled(c), isA<SignedOut>());
    });

    test('saveProfile without a session is a programming error', () async {
      final c = _container(auth, profiles);
      await _settled(c);
      await expectLater(
        c.read(sessionProvider.notifier).saveProfile(draft),
        throwsA(isA<StateError>()),
      );
    });
  });
}
