import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/app/router/app_router.dart';
import 'package:yatra_bharosa/app/router/app_routes.dart';
import 'package:yatra_bharosa/core/config/app_env.dart';
import 'package:yatra_bharosa/features/auth/data/unavailable_auth_repository.dart';

import '../fakes/fake_auth_repository.dart';
import '../fakes/fake_profile_repository.dart';
import '../helpers/auth_ui.dart';
import '../helpers/test_app.dart';

/// The router of the app under test, for navigating like a deep link would.
GoRouterHandle _router(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp).first),
  );
  return GoRouterHandle(container.read(goRouterProvider));
}

class GoRouterHandle {
  GoRouterHandle(this._router);
  final dynamic _router;
  void go(String location) => _router.go(location);
  String get location =>
      _router.routerDelegate.currentConfiguration.uri.path as String;
}

Future<void> _start(
  WidgetTester tester, {
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  AppEnv? env,
}) async {
  usePhoneViewport(tester);
  await pumpApp(tester, buildTestApp(auth: auth, profiles: profiles, env: env));
}

Future<void> _signIn(
  WidgetTester tester, {
  String email = 'sita@example.com',
  String password = 'Passw0rd!',
}) async {
  await typeInto(tester, 0, email);
  await typeInto(tester, 1, password);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(preloadTestFonts);

  group('route protection', () {
    testWidgets(
      'signed-out users are sent to welcome from every protected route',
      (tester) async {
        await _start(tester);
        expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
        final router = _router(tester);
        for (final route in [
          AppRoutes.yatri,
          AppRoutes.yatriLive,
          AppRoutes.yatriTrips,
          AppRoutes.yatriProfile,
          AppRoutes.abhibhavak,
          AppRoutes.abhibhavakHistory,
          AppRoutes.abhibhavakMap('sita'),
          AppRoutes.family,
          AppRoutes.createProfile,
        ]) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(router.location, AppRoutes.welcome, reason: route);
        }
      },
    );

    testWidgets('public routes stay reachable while signed out', (
      tester,
    ) async {
      await _start(tester);
      final router = _router(tester);
      for (final route in [
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.forgotPassword,
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        expect(router.location, route);
      }
    });

    testWidgets('a signed-in user with a profile skips the auth screens', (
      tester,
    ) async {
      final fakes = signedInFakes();
      await _start(tester, auth: fakes.auth, profiles: fakes.profiles);
      expect(find.text('Where to?'), findsOneWidget);
      final router = _router(tester);
      for (final route in [
        AppRoutes.welcome,
        AppRoutes.login,
        AppRoutes.register,
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        expect(router.location, AppRoutes.yatri, reason: route);
      }
    });

    testWidgets(
      'a signed-in user without a profile is held on create-profile',
      (tester) async {
        final auth = FakeAuthRepository()..seedSignedIn();
        await _start(tester, auth: auth, profiles: FakeProfileRepository());
        expect(find.text('Create your profile'), findsOneWidget);
        final router = _router(tester);
        router.go(AppRoutes.yatri);
        await tester.pumpAndSettle();
        expect(router.location, AppRoutes.createProfile);
      },
    );

    testWidgets('an unverified account is held on the verification screen', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..seedSignedIn(verified: false);
      await _start(tester, auth: auth);
      expect(find.text('Check your email'), findsOneWidget);
      final router = _router(tester);
      router.go(AppRoutes.yatri);
      await tester.pumpAndSettle();
      expect(router.location, AppRoutes.verifyEmail);
    });
  });

  group('sign in', () {
    testWidgets('valid credentials open the app', (tester) async {
      final auth = FakeAuthRepository()
        ..seedAccount('sita@example.com', 'Passw0rd!');
      final profiles = FakeProfileRepository()
        ..seed(FakeProfileRepository.sample('user-1'));
      await _start(tester, auth: auth, profiles: profiles);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await _signIn(tester);
      expect(find.text('Where to?'), findsOneWidget);
    });

    testWidgets(
      'wrong password shows a generic message and stays on the form',
      (tester) async {
        final auth = FakeAuthRepository()
          ..seedAccount('sita@example.com', 'Passw0rd!');
        await _start(tester, auth: auth);
        await tester.tap(find.text('I already have a profile'));
        await tester.pumpAndSettle();
        await _signIn(tester, password: 'WrongPass1');
        expect(
          find.text('Incorrect email or password. Please try again.'),
          findsOneWidget,
        );
        expect(find.text('Welcome Back'), findsOneWidget);
        expect(find.text('Where to?'), findsNothing);
      },
    );

    testWidgets('unknown email gets the same message as a wrong password', (
      tester,
    ) async {
      await _start(tester);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await _signIn(tester, email: 'nobody@example.com');
      expect(
        find.text('Incorrect email or password. Please try again.'),
        findsOneWidget,
      );
    });

    testWidgets('network failure is explained and can be retried', (
      tester,
    ) async {
      final auth = FakeAuthRepository()
        ..seedAccount('sita@example.com', 'Passw0rd!')
        ..networkDown = true;
      final profiles = FakeProfileRepository()
        ..seed(FakeProfileRepository.sample('user-1'));
      await _start(tester, auth: auth, profiles: profiles);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await _signIn(tester);
      expect(find.textContaining('Could not reach the server'), findsOneWidget);

      auth.networkDown = false;
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Where to?'), findsOneWidget);
    });

    testWidgets('empty fields are validated before any request', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await _start(tester, auth: auth);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email address'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      await typeInto(tester, 0, 'not-an-email');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets(
      'an account that was never verified is sent to the code screen',
      (tester) async {
        final auth = FakeAuthRepository()
          ..seedAccount('sita@example.com', 'Passw0rd!', verified: false);
        await _start(tester, auth: auth);
        await tester.tap(find.text('I already have a profile'));
        await tester.pumpAndSettle();
        await _signIn(tester);
        expect(find.text('Check your email'), findsOneWidget);
        expect(find.textContaining('sita@example.com'), findsOneWidget);
      },
    );

    testWidgets('the password field can be revealed', (tester) async {
      await _start(tester);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      EditableText field() =>
          tester.widget<EditableText>(find.byType(EditableText).at(1));
      expect(field().obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(field().obscureText, isFalse);
    });

    testWidgets(
      'without Supabase configured sign-in is refused, not bypassed',
      (tester) async {
        usePhoneViewport(tester);
        await pumpApp(
          tester,
          buildTestApp(auth: const UnavailableAuthRepository()),
        );
        await tester.tap(find.text('I already have a profile'));
        await tester.pumpAndSettle();
        await _signIn(tester);
        expect(
          find.text('The app is not configured correctly.'),
          findsOneWidget,
        );
        expect(find.text('Where to?'), findsNothing);
      },
    );
  });

  group('registration', () {
    testWidgets('validates email, password strength and confirmation', (
      tester,
    ) async {
      await _start(tester);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, 'bad');
      await typeInto(tester, 1, 'short');
      await typeInto(tester, 2, 'different');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(find.text('Use at least 8 characters'), findsOneWidget);
      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('sign up -> verify email -> create profile -> home', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      final profiles = FakeProfileRepository();
      await _start(tester, auth: auth, profiles: profiles);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await registerAndVerify(tester);
      expect(auth.signUpCalls, 1);
      expect(find.text('Create your profile'), findsOneWidget);
      await fillAndSaveProfile(tester, name: 'Rita Gurung', city: 'Pokhara');
      expect(find.text('Where to?'), findsOneWidget);
      final saved = profiles.profiles.values.single;
      expect(saved.fullName, 'Rita Gurung');
      expect(
        saved.phoneNumber,
        '+9779841000000',
        reason: 'stored in E.164 form',
      );
      expect(
        saved.id,
        auth.currentUser!.id,
        reason: 'profile belongs to the signed-in user',
      );
    });

    testWidgets('a wrong verification code is rejected', (tester) async {
      await _start(tester);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, 'sita@example.com');
      await typeInto(tester, 1, 'Passw0rd!');
      await typeInto(tester, 2, 'Passw0rd!');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, '000000');
      await tester.tap(find.text('Verify email'));
      await tester.pumpAndSettle();
      expect(find.textContaining('incorrect or has expired'), findsOneWidget);
      expect(find.text('Check your email'), findsOneWidget);
      await typeInto(tester, 0, '12');
      await tester.tap(find.text('Verify email'));
      await tester.pumpAndSettle();
      expect(find.text('The code is 6 to 10 digits'), findsOneWidget);
    });

    testWidgets('a code pasted with spaces verifies and moves on', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await _start(tester, auth: auth);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, 'sita@example.com');
      await typeInto(tester, 1, 'Passw0rd!');
      await typeInto(tester, 2, 'Passw0rd!');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle();
      // As copied from an email: padding, an inner space and a line break.
      await typeInto(tester, 0, ' 123 456\n');
      await tester.tap(find.text('Verify email'));
      await tester.pumpAndSettle();
      expect(auth.currentUser?.isVerified, isTrue);
      expect(find.text('Create your profile'), findsOneWidget);
    });

    testWidgets('a "?code=" appended to the email is not shown', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..seedSignedIn(verified: false);
      await _start(tester, auth: auth);
      _router(tester)
          .go('/verify-email?email=sita%40example.com%3Fcode%3Dabc123');
      await tester.pumpAndSettle();
      expect(find.textContaining('sita@example.com.'), findsOneWidget);
      expect(find.textContaining('code='), findsNothing);
    });

    testWidgets('the code can be re-sent only after the cooldown', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await _start(tester, auth: auth);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, 'sita@example.com');
      await typeInto(tester, 1, 'Passw0rd!');
      await typeInto(tester, 2, 'Passw0rd!');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining('Resend code in'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
      expect(find.text('Resend code'), findsOneWidget);
      await tester.tap(find.text('Resend code'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(auth.resendCalls, 1);
      expect(find.text('A new code is on its way.'), findsOneWidget);
      expect(find.textContaining('Resend code in'), findsOneWidget);
    });

    testWidgets('registering an email that already has an account says so', (
      tester,
    ) async {
      final auth = FakeAuthRepository()
        ..seedAccount('sita@example.com', 'Passw0rd!');
      await _start(tester, auth: auth);
      await tester.tap(find.text('Create my profile'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, 'sita@example.com');
      await typeInto(tester, 1, 'Passw0rd!');
      await typeInto(tester, 2, 'Passw0rd!');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
      await tester.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
    });

    testWidgets(
      'when the project skips email confirmation the user goes straight on',
      (tester) async {
        final auth = FakeAuthRepository(requireEmailVerification: false);
        await _start(tester, auth: auth);
        await tester.tap(find.text('Create my profile'));
        await tester.pumpAndSettle();
        await typeInto(tester, 0, 'sita@example.com');
        await typeInto(tester, 1, 'Passw0rd!');
        await typeInto(tester, 2, 'Passw0rd!');
        await tester.ensureVisible(
          find.widgetWithText(ElevatedButton, 'Create account'),
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
        await tester.pumpAndSettle();
        expect(find.text('Create your profile'), findsOneWidget);
      },
    );
  });

  group('password reset', () {
    testWidgets('request code -> new password -> signed in', (tester) async {
      final auth = FakeAuthRepository()
        ..seedAccount('sita@example.com', 'OldPassw0rd');
      final profiles = FakeProfileRepository()
        ..seed(FakeProfileRepository.sample('user-1'));
      await _start(tester, auth: auth, profiles: profiles);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Reset your password'), findsOneWidget);

      await typeInto(tester, 0, 'sita@example.com');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(auth.resetCodesSentTo, ['sita@example.com']);
      expect(find.text('Choose a new password'), findsOneWidget);

      await typeInto(tester, 0, FakeAuthRepository.validCode);
      await typeInto(tester, 1, 'NewPassw0rd');
      await typeInto(tester, 2, 'NewPassw0rd');
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await tester.pumpAndSettle();
      expect(find.text('Where to?'), findsOneWidget);

      // The new password works for the next sign-in.
      await auth.signOut();
      await tester.pumpAndSettle();
      await auth.signInWithEmail(
        email: 'sita@example.com',
        password: 'NewPassw0rd',
      );
    });

    testWidgets('a wrong code or weak password is rejected', (tester) async {
      final auth = FakeAuthRepository()
        ..seedAccount('sita@example.com', 'OldPassw0rd');
      await _start(tester, auth: auth);
      _router(tester).go(AppRoutes.resetPasswordFor('sita@example.com'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, '999999');
      await typeInto(tester, 1, 'NewPassw0rd');
      await typeInto(tester, 2, 'NewPassw0rd');
      await tester.ensureVisible(find.text('Save new password'));
      await tester.tap(find.text('Save new password'));
      await tester.pumpAndSettle();
      expect(find.textContaining('incorrect or has expired'), findsOneWidget);

      await typeInto(tester, 1, 'weak');
      await typeInto(tester, 2, 'weak');
      await tester.tap(find.text('Save new password'));
      await tester.pumpAndSettle();
      expect(find.text('Use at least 8 characters'), findsOneWidget);
    });

    testWidgets(
      'the reset request does not reveal whether the email has an account',
      (tester) async {
        final auth = FakeAuthRepository();
        await _start(tester, auth: auth);
        _router(tester).go(AppRoutes.forgotPassword);
        await tester.pumpAndSettle();
        await typeInto(tester, 0, 'stranger@example.com');
        await tester.tap(find.text('Send code'));
        await tester.pumpAndSettle();
        expect(find.text('Choose a new password'), findsOneWidget);
      },
    );
  });

  group('session persistence', () {
    testWidgets(
      'after an app restart the user is still signed in (no login screen)',
      (tester) async {
        final auth = FakeAuthRepository()
          ..seedAccount('sita@example.com', 'Passw0rd!');
        final profiles = FakeProfileRepository()
          ..seed(FakeProfileRepository.sample('user-1'));
        await _start(tester, auth: auth, profiles: profiles);
        await tester.tap(find.text('I already have a profile'));
        await tester.pumpAndSettle();
        await _signIn(tester);
        expect(find.text('Where to?'), findsOneWidget);

        // "Kill" the app and start it again on the same stored session.
        await tester.pumpWidget(const SizedBox());
        await pumpApp(tester, buildTestApp(auth: auth, profiles: profiles));
        expect(find.text('Where to?'), findsOneWidget);
        expect(find.text('Welcome Back'), findsNothing);
      },
    );

    testWidgets(
      'a restart while offline still opens the app from the saved profile',
      (tester) async {
        final fakes = signedInFakes();
        fakes.profiles.networkDown = true;
        await _start(tester, auth: fakes.auth, profiles: fakes.profiles);
        expect(find.text('Where to?'), findsOneWidget);
      },
    );

    testWidgets(
      'offline with no saved profile shows a retry instead of a blank screen',
      (tester) async {
        final auth = FakeAuthRepository()..seedSignedIn();
        final profiles = FakeProfileRepository()..networkDown = true;
        await _start(tester, auth: auth, profiles: profiles);
        expect(
          find.textContaining('Could not reach the server'),
          findsOneWidget,
        );
        expect(find.text('Sign out'), findsOneWidget);

        profiles.networkDown = false;
        profiles.seed(FakeProfileRepository.sample(auth.currentUser!.id));
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Where to?'), findsOneWidget);
      },
    );

    testWidgets(
      'when the session ends on the server the app returns to welcome',
      (tester) async {
        final fakes = signedInFakes();
        await _start(tester, auth: fakes.auth, profiles: fakes.profiles);
        expect(find.text('Where to?'), findsOneWidget);
        fakes.auth.expireSession();
        await tester.pumpAndSettle();
        expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
      },
    );
  });

  group('sign out', () {
    testWidgets('signing out returns to welcome and survives a restart', (
      tester,
    ) async {
      final fakes = signedInFakes();
      await _start(tester, auth: fakes.auth, profiles: fakes.profiles);
      _router(tester).go(AppRoutes.yatriProfile);
      await tester.pumpAndSettle();
      expect(find.text('sita@example.com'), findsOneWidget);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
      expect(fakes.auth.currentUser, isNull);
      expect(fakes.profiles.clearCalls, 1);

      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        buildTestApp(auth: fakes.auth, profiles: fakes.profiles),
      );
      expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
    });
  });

  group('profile', () {
    testWidgets('the profile tab shows the stored profile and can edit it', (
      tester,
    ) async {
      final fakes = signedInFakes();
      await _start(tester, auth: fakes.auth, profiles: fakes.profiles);
      _router(tester).go(AppRoutes.yatriProfile);
      await tester.pumpAndSettle();
      expect(find.text('Sita Sharma'), findsOneWidget);
      // A value saved when the field was still called City.
      expect(find.text('Permanent address: Kathmandu'), findsOneWidget);

      await tester.ensureVisible(find.text('Edit profile'));
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      expect(find.text('Edit your profile'), findsOneWidget);
      expect(find.text('Step 1 of 1'), findsNothing);
      expect(find.text('Permanent address'), findsOneWidget);
      expect(find.text('City'), findsNothing);
      final address = tester.widget<TextFormField>(
        find.byType(TextFormField).at(2),
      );
      expect(address.controller!.text, 'Kathmandu');
      await typeInto(tester, 2, 'Pokhara');
      await tester.ensureVisible(find.text('Save and continue'));
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(fakes.profiles.profiles.values.single.city, 'Pokhara');
    });

    testWidgets('invalid profile input is rejected before saving', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..seedSignedIn();
      final profiles = FakeProfileRepository();
      await _start(tester, auth: auth, profiles: profiles);
      await tester.ensureVisible(find.text('Save and continue'));
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your full name'), findsOneWidget);
      expect(find.text('Enter your phone number'), findsOneWidget);
      expect(find.text('Enter your permanent address'), findsOneWidget);
      await typeInto(tester, 0, 'Sita');
      await typeInto(tester, 1, '12345');
      await typeInto(tester, 2, 'Pokhara');
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter a valid number'), findsOneWidget);
      expect(profiles.profiles, isEmpty);
    });

    testWidgets('a failed save shows the reason and keeps the form', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..seedSignedIn();
      final profiles = FakeProfileRepository();
      await _start(tester, auth: auth, profiles: profiles);
      await typeInto(tester, 0, 'Sita');
      await typeInto(tester, 1, '9841000000');
      await typeInto(tester, 2, 'Pokhara');
      profiles.networkDown = true;
      await tester.ensureVisible(find.text('Save and continue'));
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not reach the server'), findsOneWidget);
      expect(find.text('Create your profile'), findsOneWidget);
      profiles.networkDown = false;
      await tester.tap(find.text('Save and continue'));
      await tester.pumpAndSettle();
      expect(find.text('Where to?'), findsOneWidget);
    });
  });

  group('phone sign-in', () {
    final phoneEnv = AppEnv.parse(const {
      'SUPABASE_URL': 'https://abc.supabase.co',
      'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_123',
      'PHONE_AUTH_ENABLED': 'true',
    });

    testWidgets('is hidden unless phone auth is enabled', (tester) async {
      await _start(tester);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in with phone number'), findsNothing);
      _router(tester).go(AppRoutes.loginPhone);
      await tester.pumpAndSettle();
      expect(find.text('Welcome Back'), findsOneWidget);
    });

    testWidgets('OTP flow signs the user in and prefills the profile phone', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await _start(tester, auth: auth, env: phoneEnv);
      await tester.tap(find.text('I already have a profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in with phone number'));
      await tester.pumpAndSettle();
      await typeInto(tester, 0, '9841000000');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(auth.phoneCodesSentTo, ['+9779841000000']);
      expect(find.textContaining('+9779841000000'), findsOneWidget);

      await typeInto(tester, 0, '111111');
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle();
      expect(find.textContaining('incorrect or has expired'), findsOneWidget);

      await typeInto(tester, 0, FakeAuthRepository.validCode);
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle();
      expect(find.text('Create your profile'), findsOneWidget);
      expect(
        find.text('+9779841000000'),
        findsOneWidget,
        reason: 'the verified number is the starting point for the profile',
      );
    });
  });
}
