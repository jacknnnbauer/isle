import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sample_data.dart';
import '../l10n/strings.dart';

// 用 stringsProvider 的地方都需要 SX 扩展（列表、日期），随 settings 一起导出。
export '../l10n/strings.dart';
import 'storage.dart';

enum UiMode { rich, simple }

/// 丰富模式的外观：色块（2026-12 起默认）或原来的经典样式。
enum AppLook { block, classic }

/// 电脑版的窗口布局：三栏、顶栏加长波浪、一屏色块。
enum DesktopLayout { columns, topBar, board }

/// 没存过外观时用哪个。自动测试里设为经典。
AppLook defaultAppLook = AppLook.block;

@immutable
class Settings {
  const Settings({
    this.uiMode = UiMode.rich,
    this.look = AppLook.block,
    this.themeMode = ThemeMode.system,
    this.locale = const Locale('zh'),
    this.isPro = false,
    this.defaultSpeed = 1.0,
    this.autoplay = true,
    this.newEpisodeAlerts = true,
    this.trimSilence = false,
    this.topics = const {},
    this.onboarded = false,
    this.skipIntroSeconds = 0,
    this.autoDownload = true,
    this.desktopLayout = DesktopLayout.columns,
  });

  final UiMode uiMode;
  final AppLook look;
  final ThemeMode themeMode;
  final Locale locale;

  /// 会员状态以内购结果为准，不写入本地设置。
  final bool isPro;
  final double defaultSpeed;
  final bool autoplay;
  final bool newEpisodeAlerts;
  final bool trimSilence;
  final Set<int> topics;

  /// 引导页已完成：之后启动直接进首页。
  final bool onboarded;

  /// 从头播放一集时跳过的片头秒数；0 为关闭。
  final int skipIntroSeconds;

  /// 订阅的节目有新单集时自动下载（只在 Wi‑Fi 下，每个节目保留 3 集）。
  final bool autoDownload;

  /// 只在电脑版用。
  final DesktopLayout desktopLayout;

  bool get isSimple => uiMode == UiMode.simple;

  /// 当前显示的是不是色块外观（简洁模式没有色块）。
  bool get isBlock => look == AppLook.block && !isSimple;

  Settings copyWith({
    UiMode? uiMode,
    AppLook? look,
    ThemeMode? themeMode,
    Locale? locale,
    bool? isPro,
    double? defaultSpeed,
    bool? autoplay,
    bool? newEpisodeAlerts,
    bool? trimSilence,
    Set<int>? topics,
    bool? onboarded,
    int? skipIntroSeconds,
    bool? autoDownload,
    DesktopLayout? desktopLayout,
  }) {
    return Settings(
      uiMode: uiMode ?? this.uiMode,
      look: look ?? this.look,
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      isPro: isPro ?? this.isPro,
      defaultSpeed: defaultSpeed ?? this.defaultSpeed,
      autoplay: autoplay ?? this.autoplay,
      newEpisodeAlerts: newEpisodeAlerts ?? this.newEpisodeAlerts,
      trimSilence: trimSilence ?? this.trimSilence,
      topics: topics ?? this.topics,
      onboarded: onboarded ?? this.onboarded,
      skipIntroSeconds: skipIntroSeconds ?? this.skipIntroSeconds,
      autoDownload: autoDownload ?? this.autoDownload,
      desktopLayout: desktopLayout ?? this.desktopLayout,
    );
  }

  Map<String, Object> toJson() => {
        'uiMode': uiMode.name,
        'look': look.name,
        'themeMode': themeMode.name,
        'locale': locale.languageCode,
        'defaultSpeed': defaultSpeed,
        'autoplay': autoplay,
        'newEpisodeAlerts': newEpisodeAlerts,
        'trimSilence': trimSilence,
        'topics': topics.toList()..sort(),
        'onboarded': onboarded,
        'skipIntroSeconds': skipIntroSeconds,
        'autoDownload': autoDownload,
        'desktopLayout': desktopLayout.name,
      };

  /// 读不到或字段缺失时用默认值，兼容以后新增字段。
  factory Settings.fromJson(Map<String, dynamic> j) {
    const d = Settings();
    T pick<T>(String k, T fallback) => j[k] is T ? j[k] as T : fallback;
    return Settings(
      uiMode: UiMode.values.asNameMap()[j['uiMode']] ?? d.uiMode,
      look: AppLook.values.asNameMap()[j['look']] ?? defaultAppLook,
      themeMode: ThemeMode.values.asNameMap()[j['themeMode']] ?? d.themeMode,
      locale: Locale(pick<String>('locale', d.locale.languageCode)),
      defaultSpeed: (j['defaultSpeed'] as num?)?.toDouble() ?? d.defaultSpeed,
      autoplay: pick('autoplay', d.autoplay),
      newEpisodeAlerts: pick('newEpisodeAlerts', d.newEpisodeAlerts),
      trimSilence: pick('trimSilence', d.trimSilence),
      topics: {for (final t in pick<List<dynamic>>('topics', const [])) t as int},
      onboarded: pick('onboarded', d.onboarded),
      skipIntroSeconds: pick('skipIntroSeconds', d.skipIntroSeconds),
      autoDownload: pick('autoDownload', d.autoDownload),
      desktopLayout: DesktopLayout.values.asNameMap()[j['desktopLayout']] ?? d.desktopLayout,
    );
  }
}

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final raw = ref.read(prefsProvider).getString(StoreKeys.settings);
    if (raw == null) return Settings(topics: const {0, 2}, look: defaultAppLook);
    try {
      return Settings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      return Settings(topics: const {0, 2}, look: defaultAppLook);
    }
  }

  @override
  set state(Settings value) {
    super.state = value;
    ref.read(prefsProvider).setString(StoreKeys.settings, jsonEncode(value.toJson()));
  }

  void setUiMode(UiMode m) => state = state.copyWith(uiMode: m);
  void setLook(AppLook l) => state = state.copyWith(look: l);
  void setDesktopLayout(DesktopLayout l) => state = state.copyWith(desktopLayout: l);
  void setThemeMode(ThemeMode m) => state = state.copyWith(themeMode: m);
  void setLocale(Locale l) => state = state.copyWith(locale: l);
  void setPro(bool v) => state = state.copyWith(isPro: v);
  void setAutoplay(bool v) => state = state.copyWith(autoplay: v);
  void setNewEpisodeAlerts(bool v) => state = state.copyWith(newEpisodeAlerts: v);
  void setTrimSilence(bool v) => state = state.copyWith(trimSilence: v);
  void setAutoDownload(bool v) => state = state.copyWith(autoDownload: v);
  void completeOnboarding() => state = state.copyWith(onboarded: true);

  /// 跳过片头：关 → 15 → 30 → 60 秒 → 关。
  void cycleSkipIntro() {
    const options = [0, 15, 30, 60];
    final i = options.indexOf(state.skipIntroSeconds);
    state = state.copyWith(skipIntroSeconds: options[(i + 1) % options.length]);
  }

  void cycleDefaultSpeed() {
    const speeds = [1.0, 1.25, 1.5];
    final i = speeds.indexOf(state.defaultSpeed);
    state = state.copyWith(defaultSpeed: speeds[(i + 1) % speeds.length]);
  }

  void toggleTopic(int i) {
    final t = {...state.topics};
    t.contains(i) ? t.remove(i) : t.add(i);
    state = state.copyWith(topics: t);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

/// 当前语言的文案（生成的 AppLocalizations）。不依赖 BuildContext，状态层也能用。
final stringsProvider = Provider<S>(
  (ref) => lookupAppLocalizations(Locale(ref.watch(settingsProvider.select((s) => s.locale.languageCode)))),
);

/// 示例节目是否出现在资料库、首页、播放圈里：
/// 只在打开示例数据（自动测试）且是中文界面时出现；正式运行一律不出现。
final showSamplesProvider = Provider<bool>(
  (ref) => showDemoContent && ref.watch(settingsProvider.select((s) => s.locale.languageCode != 'en')),
);
