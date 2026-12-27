import 'dart:async';

import 'package:credvert/core/constants/app_assets.dart';
import 'package:credvert/core/constants/app_strings.dart';
import 'package:credvert/core/network/api_result.dart';
import 'package:credvert/core/theme/app_theme.dart';
import 'package:credvert/core/utils/app_toast.dart';
import 'package:credvert/core/utils/view_state.dart';
import 'package:credvert/core/widgets/app_button.dart';
import 'package:credvert/core/widgets/app_illustration.dart';
import 'package:credvert/core/widgets/state_views.dart';
import 'package:credvert/features/catalog/domain/entities/catalog_card.dart';
import 'package:credvert/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:credvert/features/catalog/presentation/widgets/card_picker_sheet.dart';
import 'package:credvert/features/content/data/content_repository.dart';
import 'package:credvert/features/content/domain/content_models.dart';
import 'package:credvert/features/content/presentation/providers/help_provider.dart';
import 'package:credvert/features/content/presentation/providers/shortlist_provider.dart';
import 'package:credvert/features/content/presentation/screens/help_screen.dart';
import 'package:credvert/features/content/presentation/screens/shortlist_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

class _Content extends Fake implements ContentRepository {
  var answers = Completer<ApiResult<List<FaqItem>>>();
  var cards = Completer<ApiResult<List<CatalogCard>>>();

  @override
  Future<ApiResult<List<FaqItem>>> faq() => answers.future;
  @override
  Future<ApiResult<List<CatalogCard>>> savedCards() => cards.future;
}

class _Catalog extends Fake implements CatalogRepository {
  int attempts = 0;

  @override
  Future<ApiResult<PagedResult<CatalogCard>>> getCards({
    CatalogQuery query = const CatalogQuery(),
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    if (++attempts == 1) return const ApiFailure('Search failed');
    return const ApiSuccess(
      PagedResult(items: [], page: 1, total: 0, hasNext: false),
    );
  }
}

Finder artwork(String asset) =>
    find.byWidgetPredicate((w) => w is AppIllustration && w.asset == asset);

void main() {
  for (final mode in ThemeMode.values.where((m) => m != ThemeMode.system)) {
    Widget app(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: mode,
      home: home,
    );

    testWidgets('Help distinguishes loading, offline and retry in $mode', (
      tester,
    ) async {
      final content = _Content();
      await tester.pumpWidget(
        Provider<ContentRepository>.value(
          value: content,
          child: app(const HelpScreen()),
        ),
      );
      expect(artwork(AppAssets.loadingCards), findsOneWidget);
      content.answers.complete(
        const ApiFailure('Check your connection.', isNetworkError: true),
      );
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.offline), findsOneWidget);
      content.answers = Completer();
      await tester.tap(find.text(AppStrings.retry));
      await tester.pump();
      expect(artwork(AppAssets.loadingCards), findsOneWidget);
      content.answers.complete(const ApiSuccess([]));
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.noResults), findsOneWidget);
      expect(find.byType(ErrorStateView), findsNothing);
    });

    testWidgets('A failed shortlist is never presented as empty in $mode', (
      tester,
    ) async {
      final content = _Content();
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ShortlistProvider(content)..refresh(),
          child: app(const ShortlistScreen()),
        ),
      );
      expect(artwork(AppAssets.loadingCards), findsOneWidget);
      content.cards.complete(const ApiFailure('Temporarily unavailable.'));
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.loadError), findsOneWidget);
      expect(find.text('Nothing saved yet'), findsNothing);
      content.cards = Completer()..complete(const ApiSuccess([]));
      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.shortlistEmpty), findsOneWidget);
    });

    testWidgets(
      'A search failure can be retried before showing zero matches in $mode',
      (tester) async {
        await tester.pumpWidget(
          Provider<CatalogRepository>.value(
            value: _Catalog(),
            child: app(const Scaffold()),
          ),
        );
        showCardPicker(tester.element(find.byType(Scaffold)));
        await tester.pumpAndSettle();
        expect(artwork(AppAssets.loadError), findsOneWidget);
        expect(artwork(AppAssets.noResults), findsNothing);
        await tester.tap(find.text(AppStrings.retry));
        await tester.pumpAndSettle();
        expect(artwork(AppAssets.noResults), findsOneWidget);
      },
    );

    testWidgets('Action feedback swaps from warning to confirmation in $mode', (
      tester,
    ) async {
      await tester.pumpWidget(app(const Scaffold()));
      final context = tester.element(find.byType(Scaffold));
      AppToast.error(context, message: 'Try again.');
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.alert), findsOneWidget);
      AppToast.success(context, message: 'Saved');
      await tester.pumpAndSettle();
      expect(artwork(AppAssets.success), findsOneWidget);
      expect(artwork(AppAssets.alert), findsNothing);
      toastification.dismissAll(delayForAnimation: false);
      await tester.pump(const Duration(seconds: 6));
    });
  }

  test('Help retains the last good response after a failed refresh', () async {
    final content = _Content();
    final help = HelpProvider(content);
    addTearDown(help.dispose);
    content.answers.complete(
      const ApiSuccess([
        FaqItem(id: '1', topic: 'Cards', question: 'How?', answer: 'Here.'),
      ]),
    );
    await help.load();
    content.answers = Completer()
      ..complete(const ApiFailure('Offline', isNetworkError: true));
    await help.load();
    expect(help.state, ViewState.error);
    expect(help.items.single.question, 'How?');
    expect(help.networkError, isTrue);
  });

  testWidgets('A busy button stays still and labeled with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: AppButton(label: 'Save', isLoading: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Save, loading'), findsOneWidget);
    expect(tester.widget<RawLottie>(find.byType(RawLottie)).progress, 1);
  });

  testWidgets('Retry is reachable with larger text on a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 360),
            textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(
            body: ErrorStateView(
              message: 'Your saved cards could not be loaded. Check your connection and try again.',
              bottomClearance: 92,
              networkError: true,
              onRetry: () => retried = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(AppStrings.retry));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.retry));
    expect(retried, isTrue);
  });
}
