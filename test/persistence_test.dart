import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';

void main() {
  late SharedPreferences prefs;

  /// 每次新建容器 = 模拟一次 App 重启（同一份本地存储）。
  ProviderContainer launch() {
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('设置重启后保留，会员状态不保留', () {
    final first = launch();
    first.read(settingsProvider.notifier)
      ..setUiMode(UiMode.simple)
      ..setThemeMode(ThemeMode.dark)
      ..setLocale(const Locale('en'))
      ..cycleDefaultSpeed()
      ..setPro(true)
      ..completeOnboarding();

    final st = launch().read(settingsProvider);
    expect(st.uiMode, UiMode.simple);
    expect(st.themeMode, ThemeMode.dark);
    expect(st.locale.languageCode, 'en');
    expect(st.defaultSpeed, 1.25); // 默认 1×，点一次到 1.25×
    expect(st.onboarded, isTrue);
    expect(st.isPro, isFalse);
  });

  test('首次安装：未完成引导，带示例订阅', () {
    final c = launch();
    expect(c.read(settingsProvider).onboarded, isFalse);
    expect(c.read(subscriptionsProvider), {'slow', 'breath', 'lib'});
  });

  test('订阅变化重启后保留（包括全部取消）', () {
    final first = launch();
    for (final id in ['slow', 'breath', 'lib']) {
      first.read(subscriptionsProvider.notifier).toggle(id);
    }
    expect(launch().read(subscriptionsProvider), isEmpty);
  });

  test('收听进度与上次播放的单集重启后恢复', () {
    final first = launch();
    final ep = sampleEpisodes[0];
    first.read(playerProvider.notifier)
      ..play(ep)
      ..seek(const Duration(minutes: 3));

    final second = launch();
    final np = second.read(playerProvider);
    expect(np.episode?.id, ep.id);
    expect(np.position, const Duration(minutes: 3));
    expect(np.playing, isFalse);

    final merged = second.read(episodesProvider).firstWhere((e) => e.id == ep.id);
    expect(merged.listened, const Duration(minutes: 3));
    expect(merged.playedOn, '今天');
  });

  test('只显示过、没听过的单集不写入历史', () {
    final first = launch();
    final shown = first.read(playerProvider).episode!;
    first.read(playerProvider.notifier).play(sampleEpisodes[0]);
    expect(first.read(progressProvider).containsKey(shown.id), isFalse);
  });

  test('最近搜索去重、新的在前、最多 8 条，重启后保留', () {
    final first = launch();
    final recent = first.read(recentSearchesProvider.notifier)..clear();
    for (var i = 0; i < 10; i++) {
      recent.add('q$i');
    }
    recent.add('q5');
    final saved = launch().read(recentSearchesProvider);
    expect(saved.first, 'q5');
    expect(saved, hasLength(8));
    expect(saved.where((q) => q == 'q5'), hasLength(1));
  });
}
