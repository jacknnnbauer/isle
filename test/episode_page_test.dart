import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/episode_page.dart';
import 'package:podcast_app/screens/rich/rich_show.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/storage.dart';

/// 单集详情页：从节目页单集标题、首页「继续收听」进入。
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<ProviderContainer> launch(WidgetTester tester) async {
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
    return ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
  }

  final edge = sampleEpisodes.firstWhere((e) => e.id == 'edge-1');

  testWidgets('节目页点单集标题 → 详情页（完整简介）；点播放播的是这一集；返回回到节目页', (tester) async {
    final c = await launch(tester);
    final GoRouter router = c.read(routerProvider);
    router.push('/show/edge');
    await tester.pumpAndSettle();
    for (var i = 0; i < 6 && find.text(edge.fullTitle).hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(edge.fullTitle).hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(EpisodePage), findsOneWidget);
    expect(find.text(edge.summary), findsOneWidget);

    await tester.tap(find.text('播放'));
    await tester.pumpAndSettle();
    expect(c.read(playerProvider).episode?.id, 'edge-1');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EpisodePage), findsNothing);
    expect(find.byType(RichShowPage), findsOneWidget);
  });

  testWidgets('首页「继续收听」点标题 → 详情页；点节目名 → 节目页', (tester) async {
    final c = await launch(tester);
    final ep = c.read(playerProvider).episode!;
    await tester.tap(find.text(ep.fullTitle).first);
    await tester.pumpAndSettle();
    expect(find.byType(EpisodePage), findsOneWidget);

    await tester.tap(find.text(showById(ep.showId).title).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.byType(RichShowPage), findsOneWidget);
  });
}
