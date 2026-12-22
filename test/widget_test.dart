import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:yatra_bharosa/main.dart';

void main() {
  testWidgets('Full 6-screen navigation flow renders cleanly at 390x844', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: YatraBharosaApp()));
    await tester.pumpAndSettle();

    // Screen 1: Welcome
    expect(find.text('Peace of Mind for\nEvery Journey'), findsOneWidget);
    expect(find.text('Create my profile'), findsOneWidget);
    expect(find.text('I already have a profile'), findsOneWidget);

    await tester.tap(find.text('Create my profile'));
    await tester.pumpAndSettle();

    // Screen 2: Create profile
    expect(find.text('Step 1 of 1'), findsOneWidget);
    expect(find.text('Create your profile'), findsOneWidget);
    expect(find.text('Save and continue'), findsOneWidget);

    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    // Screen 3: Yatri Start travel
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('My location, Kathmandu'), findsOneWidget);
    expect(find.text('Pokhara'), findsWidgets);
    expect(find.text('Sunita'), findsOneWidget);
    expect(find.text('Rajan'), findsOneWidget);
    expect(find.text('Anita'), findsOneWidget);

    // Deselect both Sunita and Rajan -> Start travel becomes disabled
    await tester.tap(find.text('Sunita'));
    await tester.tap(find.text('Rajan'));
    await tester.pumpAndSettle();
    final disabledButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Start travel'),
    );
    expect(disabledButton.onPressed, isNull);

    // Re-select Sunita and Rajan -> Start travel becomes enabled
    await tester.tap(find.text('Sunita'));
    await tester.tap(find.text('Rajan'));
    await tester.pumpAndSettle();
    final enabledButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Start travel'),
    );
    expect(enabledButton.onPressed, isNotNull);

    await tester.ensureVisible(find.text('Start travel'));
    await tester.tap(find.text('Start travel'));
    await tester.pumpAndSettle();

    // Screen 4: Yatri Live trip (with checkpoints, connectivity, SOS, guardians)
    expect(find.text('Kathmandu to Pokhara'), findsOneWidget);
    expect(find.text('48'), findsOneWidget);
    expect(find.text('112 km'), findsOneWidget);
    expect(find.text('88 km'), findsOneWidget);

    await tester.ensureVisible(find.text('HIGHWAY CHECKPOINTS'));
    expect(find.text('HIGHWAY CHECKPOINTS'), findsOneWidget);
    expect(find.text('Mugling'), findsOneWidget);

    await tester.ensureVisible(
      find.text('Sunita and Rajan are following your trip.'),
    );
    expect(
      find.text('Sunita and Rajan are following your trip.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('End travel'));
    await tester.tap(find.text('End travel'));
    await tester.pumpAndSettle();

    // Verify completed trip was saved to My trips
    await tester.tap(find.text('My trips'));
    await tester.pumpAndSettle();
    expect(find.text('Kathmandu to Chitwan'), findsOneWidget);
    expect(find.text('Kathmandu to Pokhara'), findsOneWidget);

    // Switch to Abhibhavak mode via ModeSwitch
    await tester.tap(find.text('Abhibhavak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();

    // Screen 5: Abhibhavak Following
    expect(find.text('People you follow'), findsOneWidget);
    expect(find.text('Sita'), findsOneWidget);
    expect(find.text('Mohan'), findsOneWidget);
    expect(find.text('Kiran'), findsOneWidget);

    await tester.tap(find.text('Sita'));
    await tester.pumpAndSettle();

    // Screen 6: Abhibhavak Map
    expect(find.text('To Pokhara · Live now'), findsOneWidget);
    expect(find.text('48 km/h'), findsOneWidget);
    expect(find.text('112 km'), findsOneWidget);
    expect(find.text('5:30 PM'), findsOneWidget);

    await tester.ensureVisible(find.text('Call Sita'));
    expect(find.text('Call Sita'), findsOneWidget);
  });

  testWidgets('Offline buffering, auto-sync, and SOS flow work on live trip', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: YatraBharosaApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create my profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Start travel'));
    await tester.tap(find.text('Start travel'));
    await tester.pumpAndSettle();

    // Switch connectivity to Offline and advance checkpoint
    await tester.ensureVisible(find.text('Offline'));
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Advance checkpoint'));
    await tester.tap(find.text('Advance checkpoint'));
    await tester.pumpAndSettle();
    expect(find.text('1 queued'), findsOneWidget);

    // Restore Online -> buffered packets flush automatically
    await tester.ensureVisible(find.text('Online'));
    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    expect(find.text('1 queued'), findsNothing);

    // Trigger SOS emergency flow
    await tester.ensureVisible(find.text('SOS Emergency'));
    await tester.tap(find.text('SOS Emergency'));
    await tester.pumpAndSettle();
    expect(find.text('Trigger SOS Emergency?'), findsOneWidget);

    await tester.tap(find.text('Send SOS Alert'));
    await tester.pumpAndSettle();
    expect(find.text('SOS Active'), findsOneWidget);

    // Dismiss snackbar before tapping End travel
    ScaffoldMessenger.of(
      tester.element(find.text('SOS Active')),
    ).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    // End travel cleans up background timer cleanly
    await tester.ensureVisible(find.text('End travel'));
    await tester.tap(find.text('End travel'));
    await tester.pumpAndSettle();
  });

  testWidgets('Existing profile button opens login screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: YatraBharosaApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('I already have a profile'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Gmail Address'), findsOneWidget);
    expect(find.text('Continue / Login'), findsOneWidget);
    expect(find.text('← Back'), findsOneWidget);

    await tester.tap(find.text('Continue / Login'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Enter your Gmail address'), findsOneWidget);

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

    await tester.pumpWidget(const ProviderScope(child: YatraBharosaApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create my profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    // Switch map target to Set From and tap Chitwan pin on mini map
    await tester.tap(find.text('Set From'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('map-pin-Chitwan')));
    await tester.pumpAndSettle();
    expect(find.text('My location, Chitwan'), findsOneWidget);

    // Target auto-switches to Set Destination; tap Butwal pin on mini map
    await tester.tap(find.byKey(const ValueKey('map-pin-Butwal')));
    await tester.pumpAndSettle();
    expect(find.text('Butwal'), findsWidgets);

    // Start travel and verify dynamic route Chitwan to Butwal
    await tester.ensureVisible(find.text('Start travel'));
    await tester.tap(find.text('Start travel'));
    await tester.pumpAndSettle();
    expect(find.text('Chitwan to Butwal'), findsOneWidget);

    await tester.ensureVisible(find.text('End travel'));
    await tester.tap(find.text('End travel'));
    await tester.pumpAndSettle();
  });
}
