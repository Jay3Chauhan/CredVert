import 'dart:ui' show PictureRecorder;

import 'package:credvert/core/constants/app_assets.dart';
import 'package:credvert/core/constants/app_dimensions.dart';
import 'package:credvert/core/constants/app_icons.dart';
import 'package:credvert/core/constants/app_strings.dart';
import 'package:credvert/core/utils/context_ext.dart';
import 'package:credvert/core/widgets/app_illustration.dart';
import 'package:credvert/core/widgets/state_views.dart';
import 'package:credvert/features/remote_config/presentation/status_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const assets = [
    AppAssets.loadingCards,
    AppAssets.loadingDots,
    AppAssets.loadError,
    AppAssets.offline,
    AppAssets.offlineMark,
    AppAssets.alert,
    AppAssets.success,
    AppAssets.maintenance,
    AppAssets.update,
    AppAssets.featurePaused,
    AppAssets.cardFan,
    AppAssets.vaultLocked,
    AppAssets.walletEmpty,
    AppAssets.shortlistEmpty,
    AppAssets.compareCards,
    AppAssets.noResults,
    AppAssets.spendingEmpty,
    AppAssets.assistantWelcome,
    AppAssets.assistantHistory,
    AppAssets.assistantSearching,
    AppAssets.assistantWriting,
    AppAssets.assistantConfirmed,
  ];

  for (final asset in assets) {
    test('Bundled illustration renders without warnings: $asset', () async {
      final composition = await AssetLottie(asset).load();
      final drawable = LottieDrawable(composition);
      expect(drawable.size.aspectRatio, AppDimensions.illustrationAspectRatio);
      expect(composition.images, isEmpty);
      expect(composition.duration, greaterThan(Duration.zero));
      for (final progress in [0.0, 0.5, 1.0]) {
        drawable.setProgress(progress);
        final recorder = PictureRecorder();
        drawable.draw(Canvas(recorder), Offset.zero & drawable.size);
        recorder.endRecording().dispose();
      }
      expect(composition.warnings, isEmpty);
    });
  }

  testWidgets('Reduced motion shows the finished splash without a spinner', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: StartupSplash(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.widget<RawLottie>(find.byType(RawLottie)).progress, 1);
    expect(find.text(AppStrings.appName), findsOneWidget);
  });

  testWidgets('Wallet plays once and both actions remain reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var added = false;
    var samples = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 360),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: CustomScrollView(
              slivers: [
                TabEmptyState(
                  child: EmptyStateView(
                    illustration: AppAssets.walletEmpty,
                    icon: AppIcons.cardholder,
                    title: AppStrings.walletEmptyTitle,
                    message: AppStrings.walletEmptyBody,
                    actionLabel: AppStrings.walletAddFirst,
                    onAction: () => added = true,
                    secondaryLabel: AppStrings.walletLoadSamples,
                    onSecondary: () => samples = true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    double progress() =>
        tester.widget<RawLottie>(find.byType(RawLottie)).progress;
    expect(progress(), inExclusiveRange(0, 1));
    expect(
      tester.getSize(find.byType(AppIllustration)).height,
      AppDimensions.compactIllustrationHeight,
    );
    await tester.pump(const Duration(seconds: 2));
    expect(progress(), 1);
    for (final label in [
      AppStrings.walletAddFirst,
      AppStrings.walletLoadSamples,
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
    }
    expect(added && samples, isTrue);
  });

  testWidgets(
    'Empty tab centers artwork and copy above the navigation bar and compare tray',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const header = 180.0;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: header)),
                TabEmptyState(
                  extraClearance: AppDimensions.compareTrayHeight,
                  child: EmptyStateView(
                    illustration: AppAssets.noResults,
                    icon: AppIcons.search,
                    title: 'No cards found',
                    message: 'Try another search.',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      final view = find.byType(TabEmptyState);
      final art = tester.getRect(find.byType(AppIllustration));
      final bottom = tester.getBottomLeft(find.text('Try another search.')).dy;
      final context = tester.element(view);
      final availableBottom =
          MediaQuery.sizeOf(context).height -
          context.navClearance -
          AppDimensions.compareTrayHeight;
      expect(art.height, AppDimensions.illustrationHeight);
      expect(art.center.dx, context.screenWidth / 2);
      expect(art.top - header, closeTo(availableBottom - bottom, 1));
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .maxScrollExtent,
        0,
      );
    },
  );

  testWidgets('Invalid artwork falls back to the state icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AppIllustration(asset: 'missing.json', fallback: AppIcons.search),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.search), findsOneWidget);
  });
}
