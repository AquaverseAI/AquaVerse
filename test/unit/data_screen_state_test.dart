import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aquaverse_farmer_app/l10n/app_localizations.dart';
import 'package:aquaverse_farmer_app/shared/widgets/data_screen_state.dart';
import 'package:aquaverse_farmer_app/shared/widgets/loading_state_widget.dart';
import 'package:aquaverse_farmer_app/shared/widgets/empty_state_widget.dart';
import 'package:aquaverse_farmer_app/shared/widgets/error_state_widget.dart';

void main() {
  testWidgets('state surfaces fit small phone with 2x text and retry works', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var retries = 0;
    Future<void> show(
      bool loading,
      bool error, {
      String language = 'en',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: DataScreenState(
              loading: loading,
              error: error,
              emptyTitle: 'No records',
              onRetry: () => retries++,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await show(true, false);
    expect(find.byType(LoadingStateWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
    await show(false, false);
    expect(find.byType(EmptyStateWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
    await show(false, true);
    expect(find.byType(ErrorStateWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
    final retry = find.byType(ElevatedButton);
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    expect(retries, 1);
    await show(false, true, language: 'ta');
    expect(tester.takeException(), isNull);
  });
}
