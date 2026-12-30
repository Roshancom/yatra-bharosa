import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_auth_repository.dart';

/// Types [text] into the [index]-th text field on screen.
Future<void> typeInto(WidgetTester tester, int index, String text) async {
  await tester.enterText(find.byType(TextFormField).at(index), text);
}

/// On the register screen: creates an account and enters the emailed code.
Future<void> registerAndVerify(
  WidgetTester tester, {
  String email = 'sita@example.com',
  String password = 'Passw0rd!',
}) async {
  await typeInto(tester, 0, email);
  await typeInto(tester, 1, password);
  await typeInto(tester, 2, password);
  await tester.ensureVisible(find.text('Create account').last);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
  await tester.pumpAndSettle();
  expect(find.text('Check your email'), findsOneWidget);
  await typeInto(tester, 0, FakeAuthRepository.validCode);
  await tester.tap(find.text('Verify email'));
  await tester.pumpAndSettle();
}

/// On the create-profile screen: fills the form and saves.
Future<void> fillAndSaveProfile(
  WidgetTester tester, {
  String name = 'Sita Sharma',
  String phone = '+977 9841000000',
  String city = 'Kathmandu',
}) async {
  await typeInto(tester, 0, name);
  await typeInto(tester, 1, phone);
  await typeInto(tester, 2, city);
  await tester.ensureVisible(find.text('Save and continue'));
  await tester.tap(find.text('Save and continue'));
  await tester.pumpAndSettle();
}
