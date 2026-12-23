import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/widgets/cover_backdrop.dart';
import 'package:podcast_app/widgets/wave_seek_bar.dart';

/// 造一张像素图：[colors] 里每种颜色占多少个像素。
Uint8List _pixels(List<(Color, int)> colors) {
  final out = <int>[];
  for (final (c, n) in colors) {
    for (var i = 0; i < n; i++) {
      out.addAll([(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round(), 255]);
    }
  }
  return Uint8List.fromList(out);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('封面取色', () {
    test('取彩色里分量最大的一组（蓝色多于黄色 → 蓝）', () {
      final c =
          pickAccent(_pixels([(const Color(0xFF0A6FD6), 500), (const Color(0xFFE9EC4A), 200), (Colors.white, 300)]))!;
      expect(HSVColor.fromColor(c).hue, inInclusiveRange(200, 220));
    });

    test('黑白封面没有主色', () {
      expect(pickAccent(_pixels([(Colors.black, 500), (Colors.white, 500), (const Color(0xFF777777), 200)])), isNull);
    });

    test('做成按钮色：太暗的提亮、太淡的加饱和；图标颜色按明暗选', () {
      final dark = buttonColorFrom(const Color(0xFF0B2A55));
      expect(HSLColor.fromColor(dark).lightness, greaterThanOrEqualTo(0.55 - 0.01));
      final pale = buttonColorFrom(const Color(0xFFF2EEE8));
      expect(HSLColor.fromColor(pale).saturation, greaterThanOrEqualTo(0.45 - 0.01));
      expect(onButtonColor(const Color(0xFFFFE14D)), const Color(0xFF111113));
      expect(onButtonColor(const Color(0xFF1F3B8F)), Colors.white);
    });
  });

  group('播放页', () {
    Future<ProviderContainer> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true}'});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        ],
        child: const PodcastApp(),
      ));
      await tester.pump(const Duration(seconds: 1));
      final c = ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
      c.read(routerProvider).push('/player');
      await tester.pumpAndSettle();
      return c;
    }

    double lift(WidgetTester tester) => tester
        .widget<CustomPaint>(find.descendant(of: find.byType(WaveSeekBar), matching: find.byType(CustomPaint)))
        .painter
        .asWave
        .lift;

    testWidgets('背景是封面色；播放键用封面主色（示例节目用封面图形的前景色）', (tester) async {
      final c = await open(tester);
      expect(find.byType(CoverBackdrop), findsOneWidget);
      final show = showById(c.read(playerProvider).episode!.showId);
      final button = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where((w) {
        final d = w.decoration;
        return d is BoxDecoration && d.shape == BoxShape.circle && w.constraints?.maxWidth == 80;
      }).single;
      expect((button.decoration! as BoxDecoration).color, buttonColorFrom(show.coverFg));
    });

    testWidgets('声波进度：按住竖条长高、松手恢复；点哪跳哪；听过的部分用封面主色', (tester) async {
      final c = await open(tester);
      expect(lift(tester), 0);
      final bar = find.byType(WaveSeekBar);
      final rect = tester.getRect(bar);
      final g = await tester.startGesture(rect.centerLeft + Offset(rect.width * 0.75, 0));
      await tester.pumpAndSettle();
      expect(lift(tester), closeTo(1, 0.001));
      await g.up();
      await tester.pumpAndSettle();
      expect(lift(tester), 0);
      expect(c.read(playerProvider).progress, closeTo(0.75, 0.03));

      final show = showById(c.read(playerProvider).episode!.showId);
      final painter = tester.widget<CustomPaint>(find.descendant(of: bar, matching: find.byType(CustomPaint))).painter!
          as WavePainter;
      expect(painter.playedColor, buttonColorFrom(show.coverFg));
    });

    test('同一集的波形每次都一样，不同集不一样', () {
      expect(WaveSeekBar.shape('ep-1'), WaveSeekBar.shape('ep-1'));
      expect(WaveSeekBar.shape('ep-1'), isNot(WaveSeekBar.shape('ep-2')));
      expect(WaveSeekBar.shape('ep-1'), hasLength(WaveSeekBar.barCount));
    });
  });
}

extension on CustomPainter? {
  WavePainter get asWave => this! as WavePainter;
}
