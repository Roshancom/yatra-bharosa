import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatra_bharosa/core/error/app_failure.dart';
import 'package:yatra_bharosa/core/widgets/state_views.dart';

import '../../helpers/test_app.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  setUpAll(preloadTestFonts);

  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('AsyncValueView renders loading, data and error', (tester) async {
    Widget view(AsyncValue<int> v, {VoidCallback? onRetry}) => _wrap(
      AsyncValueView<int>(
        value: v,
        onRetry: onRetry,
        data: (n) => Text('value $n'),
      ),
    );

    await tester.pumpWidget(view(const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(view(const AsyncData(7)));
    expect(find.text('value 7'), findsOneWidget);

    var retried = false;
    await tester.pumpWidget(
      view(
        const AsyncError(NetworkFailure(), StackTrace.empty),
        onRetry: () => retried = true,
      ),
    );
    expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });

  testWidgets('unknown errors show the generic message', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AsyncValueView<int>(
          value: AsyncError(StateError('boom'), StackTrace.empty),
          data: (_) => const SizedBox(),
        ),
      ),
    );
    expect(find.text(const UnexpectedFailure().userMessage), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
  });

  testWidgets('EmptyStateView shows title and message', (tester) async {
    await tester.pumpWidget(
      _wrap(const EmptyStateView(title: 'No trips yet', message: 'Start one')),
    );
    expect(find.text('No trips yet'), findsOneWidget);
    expect(find.text('Start one'), findsOneWidget);
  });
}
