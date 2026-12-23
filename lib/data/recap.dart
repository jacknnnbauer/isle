import 'dart:math' as math;

import '../state/listen_log.dart';

/// 回顾里的类别（把 Apple 的各种分类名、中英文写法归到几个大类）。
enum RecapCategory {
  history,
  society,
  business,
  tech,
  science,
  news,
  story,
  comedy,
  health,
  education,
  arts,
  sports,
  other
}

/// 人物画像的六个维度。顺序就是雷达图上的顺序。
enum PersonaAxis { depth, range, story, news, focus, night }

/// 收听时段类型。
enum ListenTime { lateNight, earlyBird, morning, afternoon, evening }

/// 把节目分类名归类（中英文、Apple 子分类都认）。
RecapCategory categorize(String raw) {
  final c = raw.toLowerCase();
  bool has(List<String> words) => words.any(c.contains);
  if (has(['历史', 'history'])) return RecapCategory.history;
  if (has(['新闻', '时事', '政治', 'news', 'politic'])) return RecapCategory.news;
  if (has(['商业', '财经', '投资', '理财', '创业', 'business', 'invest', 'entrepreneur', 'marketing', 'career'])) {
    return RecapCategory.business;
  }
  if (has(['科技', 'tech'])) return RecapCategory.tech;
  if (has(['科学', 'science', 'nature'])) return RecapCategory.science;
  if (has(['喜剧', '脱口秀', '幽默', 'comedy', 'humor'])) return RecapCategory.comedy;
  if (has(['故事', '小说', '犯罪', '纪实', 'fiction', 'crime', 'stor', 'drama'])) return RecapCategory.story;
  if (has(['健康', '心理', '冥想', '睡眠', 'health', 'fitness', 'mental', 'psycholog', 'medit'])) {
    return RecapCategory.health;
  }
  if (has(['教育', '学习', '语言', 'educat', 'learn', 'language', 'course'])) return RecapCategory.education;
  if (has(['艺术', '书', '设计', '电影', '音乐', 'art', 'book', 'design', 'film', 'music', 'tv'])) return RecapCategory.arts;
  if (has(['体育', '运动', 'sport'])) return RecapCategory.sports;
  if (has(['社会', '文化', '人文', '城市', '生活', 'society', 'culture', 'philosoph', 'religion', 'leisure', 'relationship'])) {
    return RecapCategory.society;
  }
  return RecapCategory.other;
}

class TopShow {
  const TopShow({required this.id, required this.show, required this.seconds, required this.episodes});
  final String id;
  final LoggedShow show;
  final double seconds;
  final int episodes;
}

class Replay {
  const Replay({required this.title, required this.show, required this.plays});
  final String title;
  final LoggedShow? show;
  final int plays;
}

class Persona {
  const Persona(
      {required this.scores, required this.first, required this.second, required this.history, required this.commuter});

  /// 0~1。
  final Map<PersonaAxis, double> scores;

  /// 最高的两项（决定称号）。
  final PersonaAxis first;
  final PersonaAxis second;

  /// 历史占比最高（「深夜考古学家」里的「考古」）。
  final bool history;

  /// 早晚通勤时段听得最多。
  final bool commuter;
}

/// 一个时间段的收听回顾。全部在本机从 [ListenLog] 算出来。
class Recap {
  Recap._({
    required this.year,
    required this.totalSeconds,
    required this.episodes,
    required this.shows,
    required this.days,
    required this.longestStreak,
    required this.streakStart,
    required this.months,
    required this.hours,
    required this.weekdays,
    required this.topShows,
    required this.categories,
    required this.longestDay,
    required this.longestDaySeconds,
    required this.completion,
    required this.favSpeed,
    required this.savedSeconds,
    required this.replay,
    required this.persona,
    required this.traits,
  });

  final int year;
  final double totalSeconds;
  final int episodes;
  final int shows;

  /// 有收听记录的天数。
  final int days;
  final int longestStreak;
  final DateTime? streakStart;

  /// 每月秒数（12 个）。
  final List<double> months;

  /// 每小时秒数（24 个）。
  final List<double> hours;

  /// 周一到周日的秒数。
  final List<double> weekdays;
  final List<TopShow> topShows;

  /// 类别占比，从多到少（0~1）。
  final List<(RecapCategory, double)> categories;
  final DateTime? longestDay;
  final double longestDaySeconds;

  /// 开始听的单集里听完的比例；没有数据为 null。
  final double? completion;
  final double favSpeed;

  /// 倍速省下的时间（秒）。
  final double savedSeconds;
  final Replay? replay;
  final Persona persona;
  final List<Trait> traits;

  bool get isEmpty => totalSeconds < 60;

  int get topMonth {
    var best = 0;
    for (var i = 1; i < 12; i++) {
      if (months[i] > months[best]) best = i;
    }
    return best;
  }

  int get peakHour {
    var best = 0;
    for (var i = 1; i < 24; i++) {
      if (hours[i] > hours[best]) best = i;
    }
    return best;
  }

  /// 晚上 9 点到凌晨 5 点的占比。
  double get nightShare => _share((h) => h >= 21 || h < 5);

  /// 早晚通勤（7–9 点、17–19 点）的占比。
  double get commuteShare => _share((h) => (h >= 7 && h < 10) || (h >= 17 && h < 20));

  double _share(bool Function(int h) test) {
    if (totalSeconds <= 0) return 0;
    var s = 0.0;
    for (var h = 0; h < 24; h++) {
      if (test(h)) s += hours[h];
    }
    return s / totalSeconds;
  }

  ListenTime get listenTime {
    final h = peakHour;
    if (h >= 21 || h < 5) return ListenTime.lateNight;
    if (h < 9) return ListenTime.earlyBird;
    if (h < 12) return ListenTime.morning;
    if (h < 18) return ListenTime.afternoon;
    return ListenTime.evening;
  }

  /// 算 [year] 年（本地时间）的回顾。[doneIds]：已听完的单集 id（看听完率）。
  factory Recap.compute(ListenLog log, {required int year, Set<String> doneIds = const {}}) {
    final months = List<double>.filled(12, 0);
    final hours = List<double>.filled(24, 0);
    final weekdays = List<double>.filled(7, 0);
    final byShow = <String, double>{};
    final byDay = <DateTime, double>{};
    var total = 0.0;
    for (final MapEntry(key: k, value: secs) in log.hours.entries) {
      final (t, showId) = ListenLog.parseKey(k);
      if (t.year != year) continue;
      total += secs;
      months[t.month - 1] += secs;
      hours[t.hour] += secs;
      weekdays[t.weekday - 1] += secs;
      byShow[showId] = (byShow[showId] ?? 0) + secs;
      final day = DateTime(t.year, t.month, t.day);
      byDay[day] = (byDay[day] ?? 0) + secs;
    }

    // 这一年听过的单集：日志里的单集只存了累计，用「节目今年听过」来近似筛选。
    final eps = {
      for (final e in log.episodes.entries)
        if (byShow.containsKey(e.value.showId) && e.value.wallSec >= 30) e.key: e.value,
    };

    // 节目排行。
    final epCount = <String, int>{};
    for (final e in eps.values) {
      epCount[e.showId] = (epCount[e.showId] ?? 0) + 1;
    }
    final ranked = byShow.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = [
      for (final e in ranked.take(5))
        TopShow(
          id: e.key,
          show: log.shows[e.key] ?? const LoggedShow(title: '', category: '', bg: 0xFF22303C, fg: 0xFFE9B872),
          seconds: e.value,
          episodes: epCount[e.key] ?? 0,
        ),
    ];

    // 类别。
    final byCat = <RecapCategory, double>{};
    for (final e in byShow.entries) {
      final c = categorize(log.shows[e.key]?.category ?? '');
      byCat[c] = (byCat[c] ?? 0) + e.value;
    }
    final cats = [
      for (final e in byCat.entries) (e.key, total == 0 ? 0.0 : e.value / total),
    ]..sort((a, b) {
        // 「其他」永远排最后。
        if (a.$1 == RecapCategory.other) return 1;
        if (b.$1 == RecapCategory.other) return -1;
        return b.$2.compareTo(a.$2);
      });

    // 连续收听天数。
    final days = byDay.keys.toList()..sort();
    var best = 0, run = 0;
    DateTime? bestStart, runStart, prev;
    for (final d in days) {
      if (prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d) {
        run++;
      } else {
        run = 1;
        runStart = d;
      }
      if (run > best) {
        best = run;
        bestStart = runStart;
      }
      prev = d;
    }
    DateTime? longestDay;
    var longestSecs = 0.0;
    for (final e in byDay.entries) {
      if (e.value > longestSecs) {
        longestSecs = e.value;
        longestDay = e.key;
      }
    }

    // 倍速（所有记录一起算：倍速没按年分开存）。
    var favSpeed = 1.0, favSecs = -1.0, saved = 0.0, speedTotal = 0.0;
    for (final e in log.speeds.entries) {
      final sp = double.tryParse(e.key) ?? 1;
      speedTotal += e.value;
      if (e.value > favSecs) {
        favSecs = e.value;
        favSpeed = sp;
      }
      saved += e.value * (sp - 1);
    }
    // 按今年占全部的比例折算省下的时间。
    final allTotal = log.hours.values.fold(0.0, (a, b) => a + b);
    if (allTotal > 0 && speedTotal > 0) saved = saved * (total / allTotal);

    final completion = eps.isEmpty ? null : eps.keys.where(doneIds.contains).length / eps.length;

    Replay? replay;
    for (final e in eps.values) {
      if (e.plays >= 2 && (replay == null || e.plays > replay.plays)) {
        replay = Replay(title: e.title, show: log.shows[e.showId], plays: e.plays);
      }
    }

    // 人物画像。
    double catShare(Set<RecapCategory> s) => cats.where((c) => s.contains(c.$1)).fold(0.0, (a, c) => a + c.$2);
    double share(bool Function(int) test) {
      if (total <= 0) return 0;
      var s = 0.0;
      for (var h = 0; h < 24; h++) {
        if (test(h)) s += hours[h];
      }
      return s / total;
    }

    final night = share((h) => h >= 21 || h < 5);
    final knowledge = catShare({
      RecapCategory.history,
      RecapCategory.science,
      RecapCategory.education,
      RecapCategory.tech,
      RecapCategory.business,
      RecapCategory.health,
    });
    final scores = <PersonaAxis, double>{
      PersonaAxis.depth: (knowledge * 0.8 + (completion ?? 0.5) * 0.3).clamp(0.08, 1.0),
      PersonaAxis.range:
          ((byShow.length / 12).clamp(0.0, 1.0) * 0.6 + (cats.length / 6).clamp(0.0, 1.0) * 0.4).clamp(0.08, 1.0),
      PersonaAxis.story:
          (catShare({RecapCategory.story, RecapCategory.comedy, RecapCategory.society, RecapCategory.arts}) * 1.4)
              .clamp(0.08, 1.0),
      PersonaAxis.news: (catShare({RecapCategory.news}) * 2.2).clamp(0.08, 1.0),
      PersonaAxis.focus: (completion ?? 0.4).clamp(0.08, 1.0),
      PersonaAxis.night: (night * 2).clamp(0.08, 1.0),
    };
    final order = PersonaAxis.values.toList()..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    final topCat = cats.isEmpty ? null : cats.first.$1;
    final commute = share((h) => (h >= 7 && h < 10) || (h >= 17 && h < 20));
    final persona = Persona(
      scores: scores,
      first: order[0],
      second: order[1],
      history: topCat == RecapCategory.history,
      commuter: commute >= 0.4,
    );

    final traits = <Trait>[
      if (night >= 0.3) Trait.nightOwl,
      if (commute >= 0.3) Trait.commuter,
      if (topCat != null && topCat != RecapCategory.other) Trait.categoryFan,
      if ((completion ?? 0) >= 0.75) Trait.finisher,
      if (replay != null) Trait.relistener,
      if (favSpeed > 1.05) Trait.speedy,
      if (byShow.length >= 10) Trait.explorer,
    ].take(4).toList();

    return Recap._(
      year: year,
      totalSeconds: total,
      episodes: eps.length,
      shows: byShow.length,
      days: byDay.length,
      longestStreak: best,
      streakStart: bestStart,
      months: months,
      hours: hours,
      weekdays: weekdays,
      topShows: top,
      categories: cats,
      longestDay: longestDay,
      longestDaySeconds: longestSecs,
      completion: completion,
      favSpeed: favSpeed,
      savedSeconds: math.max(0, saved),
      replay: replay,
      persona: persona,
      traits: traits,
    );
  }
}

/// 画像下面的性格标签。
enum Trait { nightOwl, commuter, categoryFan, finisher, relistener, speedy, explorer }
