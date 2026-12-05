import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';

void main() {
  group('ResponsiveMetrics (Material Design 3 Window Size Classes)', () {
    test('Ponsel portrait (390x844) masuk kelas compact tanpa NavigationRail', () {
      final metrics = ResponsiveMetrics.fromSize(const Size(390, 844));
      expect(metrics.widthClass, WindowWidthClass.compact);
      expect(metrics.heightClass, WindowHeightClass.medium);
      expect(metrics.isCompact, isTrue);
      expect(metrics.useNavigationRail, isFalse);
      expect(metrics.useExtendedRail, isFalse);
      expect(metrics.useTwoPane, isFalse);
      expect(metrics.pageMargin, 16);
    });

    test('Tablet 7 inci portrait (600x960) masuk kelas medium dengan NavigationRail', () {
      final metrics = ResponsiveMetrics.fromSize(const Size(600, 960));
      expect(metrics.widthClass, WindowWidthClass.medium);
      expect(metrics.heightClass, WindowHeightClass.expanded);
      expect(metrics.isTabletOrLarger, isTrue);
      expect(metrics.useNavigationRail, isTrue);
      expect(metrics.useExtendedRail, isFalse);
      expect(metrics.useTwoPane, isFalse);
      expect(metrics.pageMargin, 24);
    });

    test('Tablet 7 inci landscape (960x600) masuk kelas expanded + two-pane + shortHeight', () {
      final metrics = ResponsiveMetrics.fromSize(const Size(960, 600));
      expect(metrics.widthClass, WindowWidthClass.expanded);
      expect(metrics.heightClass, WindowHeightClass.medium);
      expect(metrics.useNavigationRail, isTrue);
      expect(metrics.useExtendedRail, isFalse);
      expect(metrics.useTwoPane, isTrue);
      expect(metrics.isShortHeight, isTrue);
      expect(metrics.useLandscapeSplit, isTrue);
    });

    test('Tablet 11 inci portrait (800x1280) masuk kelas medium dengan NavigationRail', () {
      final metrics = ResponsiveMetrics.fromSize(const Size(800, 1280));
      expect(metrics.widthClass, WindowWidthClass.medium);
      expect(metrics.heightClass, WindowHeightClass.expanded);
      expect(metrics.useNavigationRail, isTrue);
      expect(metrics.useExtendedRail, isFalse);
      expect(metrics.useTwoPane, isFalse);
    });

    test('Pixel Tablet 11 inci landscape (1280x800) masuk kelas large + extended rail + two-pane', () {
      final metrics = ResponsiveMetrics.fromSize(const Size(1280, 800));
      expect(metrics.widthClass, WindowWidthClass.large);
      expect(metrics.heightClass, WindowHeightClass.medium);
      expect(metrics.useNavigationRail, isTrue);
      expect(metrics.useExtendedRail, isTrue);
      expect(metrics.useTwoPane, isTrue);
      expect(metrics.isShortHeight, isFalse);
      expect(metrics.pageMargin, 24);
    });

    test('LayoutTokens memenuhi batas lebar M3 untuk modal dan reading measure', () {
      expect(LayoutTokens.maxBottomSheetWidth, 640);
      expect(LayoutTokens.maxDialogWidth, 560);
      expect(LayoutTokens.maxReadingWidth, lessThanOrEqualTo(740));
      expect(LayoutTokens.maxBannerWidth, lessThanOrEqualTo(520));
    });
  });
}
