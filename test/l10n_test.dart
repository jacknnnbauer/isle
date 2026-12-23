import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:podcast_app/l10n/strings.dart';

Map<String, dynamic> _arb(String name) => jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final zhArb = _arb('app_zh.arb');
  final enArb = _arb('app_en.arb');
  Set<String> keys(Map<String, dynamic> arb) => arb.keys.where((k) => !k.startsWith('@')).toSet();

  test('中英 ARB 的键完全一致（漏翻会在这里报出来）', () {
    expect(keys(enArb).difference(keys(zhArb)), isEmpty, reason: '英文多出的键');
    expect(keys(zhArb).difference(keys(enArb)), isEmpty, reason: '英文缺少的键');
  });

  test('英文文案里没有中文（没翻译的会在这里报出来）', () {
    final cjk = RegExp(r'[一-鿿]');
    final untranslated = [
      for (final k in keys(enArb))
        if (cjk.hasMatch(enArb[k] as String)) k,
    ];
    expect(untranslated, isEmpty);
  });

  test('占位符在两种语言里都用到了', () {
    final placeholder = RegExp(r'\{(\w+)');
    for (final k in keys(zhArb)) {
      final declared = ((zhArb['@$k'] as Map?)?['placeholders'] as Map?)?.keys.toSet() ?? <String>{};
      if (declared.isEmpty) continue;
      for (final (lang, arb) in [('zh', zhArb), ('en', enArb)]) {
        final used = placeholder.allMatches(arb[k] as String).map((m) => m.group(1)).toSet();
        // 日期里中文用 month、英文用 monthName，各用其一；其余占位符两边都必须出现。
        final required = declared.difference({'month', 'monthName'});
        expect(used.containsAll(required), isTrue, reason: '$lang.$k 缺少占位符：${required.difference(used)}');
      }
    }
  });

  group('英文', () {
    final s = lookupAppLocalizations(const Locale('en'));

    test('单复数', () {
      expect(s.episodeCount(1), '1 episode');
      expect(s.episodeCount(3), '3 episodes');
      expect(s.importResult(1, 0), 'Imported 1 show');
      expect(s.importResult(2, 1), 'Imported 2 shows, 1 failed');
      expect(s.refreshFailed(1), "Couldn't refresh 1 show");
      expect(s.chaptersSummary(6, 55), '6 chapters · 55 min');
    });

    test('日期', () {
      final now = DateTime(2026, 10, 4, 9);
      expect(s.todayLabel(now), 'Sun, Oct 4');
      expect(s.dayLabel(DateTime(2026, 10, 4, 1), now), 'Today');
      expect(s.dayLabel(DateTime(2026, 10, 3), now), 'Yesterday');
      expect(s.dayLabel(DateTime(2026, 9, 2), now), 'Sep 2');
      expect(s.dayLabel(DateTime(2024, 9, 2), now), 'Sep 2, 2024');
    });

    test('列表与拼接', () {
      expect(s.topics, hasLength(8));
      expect(s.categories.first, 'All');
      expect(s.categories.skip(1), s.topics.take(6));
      expect(s.categorySubs, hasLength(6));
      expect(s.searchResultMeta('BBC', 1), 'BBC · 1 episode');
      expect(s.searchResultMeta('', 0), '');
    });
  });

  group('中文', () {
    final s = lookupAppLocalizations(const Locale('zh'));

    test('参数与日期', () {
      final now = DateTime(2026, 10, 4, 9);
      expect(s.episodeCount(1), '1 集');
      expect(s.importResult(2, 0), '已导入 2 个节目');
      expect(s.importResult(2, 1), '已导入 2 个节目，1 个失败');
      expect(s.todayLabel(now), '10月4日 · 周日');
      expect(s.dayLabel(DateTime(2026, 9, 2), now), '9月2日');
      expect(s.dayLabel(DateTime(2024, 9, 2), now), '2024年9月2日');
      expect(s.themes, ['浅色', '深色', '跟随系统']);
    });
  });
}
