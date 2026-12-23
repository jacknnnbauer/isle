import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../theme/block.dart';
import '../widgets/cover_backdrop.dart';
import 'storage.dart';

/// 已经算过的封面颜色，按封面地址存在本机：下次打开直接用，不会先显示别的颜色再跳变。
class ToneStore {
  ToneStore(this._prefs) {
    final raw = _prefs.getString(StoreKeys.tones);
    if (raw == null) return;
    try {
      (jsonDecode(raw) as Map<String, dynamic>).forEach((url, name) {
        final tone = BlockTone.values.asNameMap()[name];
        if (tone != null) _map[url] = tone;
      });
    } on FormatException {
      // 坏数据当作没有，重新算。
    }
  }

  static const _limit = 500;
  final SharedPreferences _prefs;
  final _map = <String, BlockTone>{};

  BlockTone? operator [](String url) => _map[url];

  void put(String url, BlockTone tone) {
    if (_map[url] == tone) return;
    _map[url] = tone;
    // 只留最近的，免得逛榜单越存越多。
    while (_map.length > _limit) {
      _map.remove(_map.keys.first);
    }
    _prefs.setString(StoreKeys.tones, jsonEncode({for (final e in _map.entries) e.key: e.value.name}));
  }
}

final toneStoreProvider = Provider<ToneStore>((ref) => ToneStore(ref.watch(prefsProvider)));

final coverToneProvider = FutureProvider.family<BlockTone?, String>((ref, url) async {
  final accent = await ref.watch(coverAccentProvider(url).future);
  final tone = accent == null ? null : nearestTone(accent);
  if (tone != null) ref.read(toneStoreProvider).put(url, tone);
  return tone;
});

/// 节目的色块颜色。
BlockTone toneOf(WidgetRef ref, Show show) {
  final url = show.imageUrl;
  if (url == null) return nearestTone(show.coverBg) ?? nearestTone(show.coverFg) ?? toneFromId(show.id);
  return ref.watch(toneStoreProvider)[url] ?? ref.watch(coverToneProvider(url)).valueOrNull ?? toneFromId(show.id);
}
