import 'app_localizations.dart';

export 'app_localizations.dart';

/// 界面文案：由 `flutter gen-l10n` 从 lib/l10n/app_zh.arb（模板）与 app_en.arb 生成。
/// 新增文案：两份 ARB 都加上同名键，运行 `flutter gen-l10n`（构建时也会自动生成）。
/// 页面里通过 `ref.watch(stringsProvider)` 取用。
typedef S = AppLocalizations;

/// ARB 不支持数组、也不适合放拼接逻辑，这些放在扩展方法里。
extension SX on AppLocalizations {
  bool get _en => localeName.startsWith('en');

  /// 引导页话题（顺序与设置里保存的 topics 下标对应，不要调整）。
  List<String> get topics =>
      [topicTech, topicBusiness, topicCulture, topicHistory, topicHealth, topicComedy, topicTravel, topicPsychology];

  /// 首页分类：全部 + 前 6 个话题。
  List<String> get categories => [categoryAll, ...topics.take(6)];

  /// 搜索页分类卡片的副标题，与 categories[1..6] 一一对应。
  List<String> get categorySubs => [
        categoryTechSub,
        categoryBusinessSub,
        categoryCultureSub,
        categoryHistorySub,
        categoryHealthSub,
        categoryComedySub
      ];

  List<String> get themes => [themeLight, themeDark, themeSystem];

  /// 搜索页的热门搜索词（示例，接热搜接口后替换）：英文界面搜的是美区，词也用英文。
  List<String> get hotTerms => _en
      ? const [
          'True crime',
          'Daily news',
          'Sleep stories',
          'AI explained',
          'Startup stories',
          'Meditation',
          'History',
          'Stand-up comedy',
        ]
      : const ['城市漫游', '睡前故事', '人工智能入门', '商业案例拆解', '冥想十分钟', '宋朝的日常', '职场沟通', '脱口秀精选'];

  /// 搜索结果副标题：主播 · N 集，缺哪项省哪项。
  String searchResultMeta(String author, int episodes) =>
      [author, if (episodes > 0) episodeCount(episodes)].where((x) => x.isNotEmpty).join(' · ');

  /// 首页顶部的日期，如「10月4日 · 周日」/「Sun, Oct 4」。
  String todayLabel(DateTime d) {
    final week = weekdays.split(',')[d.weekday - 1];
    return _en ? '$week, ${_date(d, withYear: false)}' : '${_date(d, withYear: false)} · $week';
  }

  /// 历史分组与单集日期：今天 / 昨天 / 具体日期；不是今年的带上年份，免得把往年的单集看成今年的。
  String dayLabel(DateTime d, DateTime now) {
    // 只比日期，用 UTC 算：造本地时间在 Windows 上很慢，每次刷新要给几千集各算一遍，会停顿一秒左右。
    final diff = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    if (diff == 0) return today;
    if (diff == 1) return yesterday;
    return _date(d, withYear: d.year != now.year);
  }

  String _date(DateTime d, {required bool withYear}) {
    final name = monthNames.split(',')[d.month - 1];
    return withYear ? yearMonthDay(d.year, d.month, d.day, name) : monthDay(d.month, d.day, name);
  }
}
