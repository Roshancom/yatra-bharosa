import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_ui.dart';
import '../helpers/test_app.dart';

void main() {
  setUpAll(preloadTestFonts);

  testWidgets('Full 6-screen navigation flow renders cleanly at 390x844', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester, buildTestApp());

    // Screen 1: Welcome
    expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
    expect(find.text('Create my profile'), findsOneWidget);
    expect(find.text('I already have a profile'), findsOneWidget);

    await tester.tap(find.text('Create my profile'));
    await tester.pumpAndSettle();

    // Account creation and email verification (see auth_flow_test.dart for
    // the failure paths).
    await registerAndVerify(tester);

    // Screen 2: Create profile
    expect(find.text('Step 1 of 1'), findsOneWidget);
    expect(find.text('Create your profile'), findsOneWidget);
    expect(find.text('Save and continue'), findsOneWidget);

    await fillAndSaveProfile(tester);

    // Screen 3: Yatri Start travel. Origin comes from the profile; the
    // destination is always chosen by the traveller.
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('Kathmandu'), findsWidgets);
    expect(find.text('Search destination city'), findsOneWidget);
    // A new account has no family yet; sharing is optional.
    expect(find.textContaining('No family members yet'), findsOneWidget);
    expect(find.text('+ Invite a family member'), findsOneWidget);

    ElevatedButton startButton() => tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Start travel'),
    );
    expect(startButton().onPressed, isNull, reason: 'no destination yet');

    await tester.tap(find.byKey(const ValueKey('map-pin-Pokhara')));
    await tester.pumpAndSettle();
    expect(startButton().onPressed, isNotNull);

    await tester.ensureVisible(find.text('Start travel'));
    await tester.tap(find.text('Start travel'));
    await tester.pumpAndSettle();

    // Screen 4: Yatri Live trip, recording real GPS (none received yet).
    expect(find.text('To Pokhara'), findsOneWidget);
    expect(find.text('Recording'), findsOneWidget);
    expect(
      find.textContaining('Waiting for the first GPS fix'),
      findsOneWidget,
    );
    expect(find.text('0 m'), findsOneWidget);

    await tester.ensureVisible(find.text('End trip'));
    await tester.tap(find.text('End trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'End trip'));
    await tester.pumpAndSettle();

    // The finished trip opens in its detail view and is listed in My trips.
    expect(find.text('Kathmandu to Pokhara'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    await tester.tap(find.text('My trips'));
    await tester.pumpAndSettle();
    expect(find.text('Kathmandu to Pokhara'), findsOneWidget);

    // Switch to Abhibhavak mode via ModeSwitch
    await tester.tap(find.text('Abhibhavak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();

    // Screen 5: Abhibhavak home lists trips shared with this user (none).
    expect(find.text('Shared with you'), findsOneWidget);
    expect(find.text('No trips shared with you'), findsOneWidget);
  });

  testWidgets('Existing profile button opens login screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester, buildTestApp());

    await tester.tap(find.text('I already have a profile'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('← Back'), findsOneWidget);

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.tap(find.text('← Back'));
    await tester.pumpAndSettle();
    expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
  });

  testWidgets('Interactive Nepal mini map sets origin and destination', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakes = signedInFakes();
    await pumpApp(
      tester,
      buildTestApp(auth: fakes.auth, profiles: fakes.profiles),
    );

    // Switch map target to Set From and tap Chitwan pin on mini map
    await tester.tap(find.text('Set From'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('map-pin-Chitwan')));
    await tester.pumpAndSettle();
    expect(find.text('Chitwan'), findsWidgets);

    // Target auto-switches to Set Destination; tap Butwal pin on mini map
    await tester.tap(find.byKey(const ValueKey('map-pin-Butwal')));
    await tester.pumpAndSettle();
    expect(find.text('Butwal'), findsWidgets);

    // Start travel and verify dynamic route Chitwan to Butwal
    await tester.ensureVisible(find.text('Start travel'));
    await tester.tap(find.text('Start travel'));
    await tester.pumpAndSettle();
    expect(find.text('To Butwal'), findsOneWidget);
    expect(find.textContaining('From Chitwan'), findsOneWidget);
  });
}
