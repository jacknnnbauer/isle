import '../data/recap.dart';

/// 「收听回顾」的文案。文案多、带拼接逻辑，不放 ARB，按语言在这里写两份。
class RecapStrings {
  const RecapStrings(this.en);
  final bool en;

  // ---- 入口卡 ----
  String cardKicker(int year) => en ? '$year · YOUR RECAP' : '$year · 收听回顾';
  String cardTitle(Recap r) =>
      en ? 'This year, you spent\n${amount(r.totalSeconds)} listening' : '这一年，你在声音里\n走了 ${amount(r.totalSeconds)}';
  String get cardEmpty => en ? 'Listen for a while —\nyour recap grows here' : '听一会儿，\n这里会长出你的回顾';
  String get cardEmptyHint => en ? 'Nothing to recap yet — play an episode first' : '还没有收听记录，先听一会儿吧';
  String get episodesUnit => en ? 'episodes' : '集';
  String get showsUnit => en ? 'shows' : '档节目';
  String get streakUnit => en ? 'day streak' : '天连听';

  /// 时长：不到 1 小时用分钟，否则用小时（整数）。
  String amount(double secs) {
    final (n, unit) = amountParts(secs);
    return '$n $unit';
  }

  (int, String) amountParts(double secs) {
    if (secs < 3600) {
      final m = (secs / 60).round();
      return (m, en ? (m == 1 ? 'minute' : 'minutes') : '分钟');
    }
    final h = (secs / 3600).round();
    return (h, en ? (h == 1 ? 'hour' : 'hours') : '小时');
  }

  String hm(double secs) {
    final h = secs ~/ 3600, m = (secs % 3600) ~/ 60;
    if (h == 0) return en ? '${m}m' : '$m 分钟';
    return en ? '${h}h ${m}m' : '$h 小时 $m 分';
  }

  String hours1(double secs) => (secs / 3600).toStringAsFixed(secs >= 36000 ? 0 : 1);

  // ---- 1 封面 ----
  String get brand => en ? 'ISLE' : '声屿 · ISLE';
  String get coverTitle => en ? 'Your year\nin listening' : '你的收听回顾';
  String get coverSub => en ? 'How far did your ears\ntake you this year?' : '这一年，你在声音里\n走了多远？';
  String get tapToContinue => en ? 'Tap to continue →' : '轻点继续 →';

  // ---- 2 总时长 ----
  String get timeKicker => en ? 'TIME LISTENED' : '总收听时长';
  String nonstop(double secs) {
    final d = secs ~/ 86400, h = (secs % 86400) ~/ 3600, m = (secs % 3600) ~/ 60;
    if (en) {
      if (d > 0) return '$d day${d == 1 ? '' : 's'} and $h hour${h == 1 ? '' : 's'}';
      if (h > 0) return '$h hour${h == 1 ? '' : 's'} and $m min';
      return '$m minutes';
    }
    if (d > 0) return '$d 天 $h 小时';
    if (h > 0) return '$h 小时 $m 分钟';
    return '$m 分钟';
  }

  String nonstopLead() => en ? "That's " : '相当于不间断地听了 ';
  String nonstopTail(int episodes, int shows) =>
      en ? ' non-stop —\n$episodes episodes from $shows shows' : '\n一共 $episodes 集，来自 $shows 档节目';
  String topMonth(int month, double secs) =>
      en ? 'Your biggest month: ${_monthsEn[month]} · ${hours1(secs)} h' : '${month + 1} 月听得最多 · ${hours1(secs)} 小时';
  String monthInitial(int m) => en ? 'JFMAMJJASOND'[m] : '${m + 1}';

  static const _monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  // ---- 3 时段 ----
  String get whenKicker => en ? 'WHEN YOU LISTEN' : '你什么时候在听';
  String get youAre => en ? "You're" : '你是';
  String listenTime(ListenTime t) => switch (t) {
        ListenTime.lateNight => en ? 'a night owl' : '深夜听众',
        ListenTime.earlyBird => en ? 'an early bird' : '早起听众',
        ListenTime.morning => en ? 'a morning listener' : '上午听众',
        ListenTime.afternoon => en ? 'an afternoon drifter' : '午后听众',
        ListenTime.evening => en ? 'a sunset listener' : '傍晚听众',
      };
  String clockLabel(int h) => en
      ? (h == 0
          ? '12 AM'
          : h < 12
              ? '$h AM'
              : h == 12
                  ? '12 PM'
                  : '${h - 12} PM')
      : '$h点';
  String peakLine(int h) => en ? 'You hit play most at ' : '最常在 ';
  String peakTime(int h) => en ? clockLabel(h) : '${h.toString().padLeft(2, '0')}:00';
  String peakTail(double nightShare) => en
      ? '.\n${(nightShare * 100).round()}% of your listening is after 9 PM.'
      : ' 按下播放。\n${(nightShare * 100).round()}% 的时间在晚上 9 点以后。';
  List<String> get weekdays =>
      en ? const ['M', 'T', 'W', 'T', 'F', 'S', 'S'] : const ['一', '二', '三', '四', '五', '六', '日'];

  // ---- 4 最爱节目 ----
  String get topKicker => en ? 'YOUR TOP SHOWS' : '最爱的节目';
  String topMeta(double secs, int episodes) =>
      en ? '${hours1(secs)} h · $episodes episode${episodes == 1 ? '' : 's'}' : '${hours1(secs)} 小时 · $episodes 集';
  String topShare(double share) {
    if (share >= 0.5) return en ? 'More than half of your listening was this one.' : '你一半以上的时间都在听它。';
    final n = (1 / share).round().clamp(2, 20);
    return en ? 'One out of every $n hours you listened, it was this.' : '一年里每 $n 小时，就有 1 小时在听它。';
  }

  String get hoursShort => en ? ' h' : ' 时';

  // ---- 5 口味 ----
  String get tasteKicker => en ? 'YOUR TASTE' : '你的口味';
  String tasteTitle(RecapCategory c, double share) {
    final name = category(c);
    final part = share >= 0.5
        ? (en ? 'Over half' : '一半以上')
        : share >= 0.3
            ? (en ? 'A third' : '三分之一')
            : share >= 0.2
                ? (en ? 'A fifth' : '五分之一')
                : (en ? 'Most' : '最多');
    if (en) return '$part of your\ntime was ${name.toLowerCase()}';
    return part == '最多' ? '你听得最多的\n是$name' : '$part的时间\n在听$name';
  }

  String tasteSub(List<(RecapCategory, double)> cats) {
    final rest = cats.skip(1).where((c) => c.$1 != RecapCategory.other).take(2).map((c) => category(c.$1)).toList();
    if (rest.isEmpty) return en ? 'You know exactly what you like.' : '你很清楚自己喜欢什么。';
    if (en) return 'Then ${rest.map((x) => x.toLowerCase()).join(', and ')}.\n${cats.length} kinds of shows in all.';
    return '其次是${rest.join('和')}。\n一共听了 ${cats.length} 类节目。';
  }

  String category(RecapCategory c) => switch (c) {
        RecapCategory.history => en ? 'History' : '历史',
        RecapCategory.society => en ? 'Society & Culture' : '社会文化',
        RecapCategory.business => en ? 'Business' : '商业',
        RecapCategory.tech => en ? 'Technology' : '科技',
        RecapCategory.science => en ? 'Science' : '科学',
        RecapCategory.news => en ? 'News' : '新闻',
        RecapCategory.story => en ? 'Stories' : '故事',
        RecapCategory.comedy => en ? 'Comedy' : '喜剧',
        RecapCategory.health => en ? 'Health & Mind' : '健康心理',
        RecapCategory.education => en ? 'Learning' : '学习',
        RecapCategory.arts => en ? 'Arts & Books' : '艺术与书',
        RecapCategory.sports => en ? 'Sports' : '体育',
        RecapCategory.other => en ? 'Other' : '其他',
      };

  // ---- 6 高光 ----
  String get highlightsKicker => en ? 'HIGHLIGHTS' : '高光时刻';
  String get highlightsTitle => en ? 'Some nights,\nyou just kept going' : '有些夜晚，\n你不想停下';
  String days(int n) => en ? '$n day${n == 1 ? '' : 's'}' : '$n 天';
  String get longestStreak => en ? 'Longest streak' : '最长连续收听';
  String dateRange(DateTime a, int days) {
    final b = DateTime(a.year, a.month, a.day + days - 1);
    return days <= 1 ? date(a) : '${date(a)} — ${date(b)}';
  }

  String date(DateTime d) => en ? '${_monthsEn[d.month - 1].substring(0, 3)} ${d.day}' : '${d.month} 月 ${d.day} 日';
  String get longestDay => en ? 'Your longest day' : '听得最久的一天';
  String dayWithWeek(DateTime d) {
    const zh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const enW = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return en ? '${enW[d.weekday - 1]}, ${date(d)}' : '${date(d)}，${zh[d.weekday - 1]}';
  }

  String get finished => en ? 'of episodes you started,\nyou finished' : '开始听的单集\n最后都听完了';
  String get goToSpeed => en ? 'Your go-to speed' : '最常用的倍速';
  String saved(double secs) => en ? 'saved ${hm(secs)}' : '省下 ${hm(secs)}';
  String get noSpeed => en ? 'every word, as it was said' : '一字一句原速听';
  String replayLead(int plays) => en ? 'The episode you played $plays times' : '你听了 $plays 遍的一集';
  String get daysListened => en ? 'Days with listening' : '有收听的日子';

  // ---- 7 画像 ----
  String get personaKicker => en ? 'YOUR LISTENER PERSONA' : '你的收听画像';
  String get you => en ? 'You' : '本机用户';

  String axis(PersonaAxis a) => switch (a) {
        PersonaAxis.depth => en ? 'Depth' : '深度',
        PersonaAxis.range => en ? 'Range' : '广度',
        PersonaAxis.story => en ? 'Story' : '故事感',
        PersonaAxis.news => en ? 'News' : '时事度',
        PersonaAxis.focus => en ? 'Focus' : '专注',
        PersonaAxis.night => en ? 'Night' : '夜猫',
      };

  String personaTitle(Persona p) {
    if (p.commuter && p.first != PersonaAxis.night) return en ? 'The Commute\nScholar' : '通勤学习家';
    final pair = {p.first, p.second};
    bool is2(PersonaAxis a, PersonaAxis b) => pair.contains(a) && pair.contains(b);
    const d = PersonaAxis.depth, r = PersonaAxis.range, s = PersonaAxis.story;
    const n = PersonaAxis.news, f = PersonaAxis.focus, ni = PersonaAxis.night;
    if (is2(d, ni)) {
      return p.history ? (en ? 'The Midnight\nArchaeologist' : '深夜考古学家') : (en ? 'The Midnight\nScholar' : '深夜求知者');
    }
    if (is2(d, f)) return p.history ? (en ? 'The Time\nTraveler' : '时间旅行者') : (en ? 'The Deep\nDiver' : '深度挖掘者');
    if (is2(d, r)) return en ? 'The Curious\nWanderer' : '好奇漫游者';
    if (is2(d, s)) return en ? 'The Thoughtful\nListener' : '故事里的思考者';
    if (is2(d, n)) return en ? 'The City\nWatcher' : '城市观察员';
    if (is2(r, n) || is2(n, f)) return en ? 'The Headline\nHunter' : '时事追踪者';
    if (is2(r, s)) return en ? 'The Sound\nTraveler' : '声音旅行家';
    if (is2(r, f)) return en ? 'The Omnivore' : '杂食学家';
    if (is2(r, ni)) return en ? 'The Night\nRover' : '夜航漫游者';
    if (is2(s, ni)) return en ? 'The Bedtime\nStoryteller' : '枕边故事家';
    if (is2(s, f)) return en ? 'The Story\nCollector' : '故事收藏家';
    if (is2(s, n)) return en ? 'The People\nWatcher' : '人间观察者';
    if (is2(n, ni)) return en ? 'The Night\nEditor' : '夜班编辑';
    return en ? 'The Late-Night\nFinisher' : '深夜长听者';
  }

  /// 画像说明：最高两项各一句。
  String personaDesc(Persona p) {
    String zh(PersonaAxis a) => switch (a) {
          PersonaAxis.depth => p.history ? '你喜欢跟着声音钻进一段历史' : '你喜欢把一个问题听透',
          PersonaAxis.range => '什么都想听一点',
          PersonaAxis.story => '你被好故事吸引',
          PersonaAxis.news => '你想知道世界正在发生什么',
          PersonaAxis.focus => '一听就是一整集',
          PersonaAxis.night => '夜深人静的时候',
        };
    String e(PersonaAxis a) => switch (a) {
          PersonaAxis.depth => p.history ? 'you dig into the past' : 'you like to get to the bottom of things',
          PersonaAxis.range => 'you want a little of everything',
          PersonaAxis.story => 'a good story pulls you in',
          PersonaAxis.news => 'you keep up with the world',
          PersonaAxis.focus => 'you stay till the end',
          PersonaAxis.night => 'when the house goes quiet',
        };
    // 「夜晚」那句放前面读起来更顺。
    final parts = [p.first, p.second]..sort((a, b) => a == PersonaAxis.night ? -1 : (b == PersonaAxis.night ? 1 : 0));
    if (en) {
      final a = e(parts[0]), b = e(parts[1]);
      return '${a[0].toUpperCase()}${a.substring(1)} — $b.';
    }
    return '${zh(parts[0])}，${zh(parts[1])}。';
  }

  String trait(Trait t, RecapCategory? top) => switch (t) {
        Trait.nightOwl => en ? '🌙 Night owl' : '🌙 夜猫',
        Trait.commuter => en ? '🚇 Commuter' : '🚇 通勤党',
        Trait.categoryFan =>
          en ? '⭐ ${category(top ?? RecapCategory.other)} fan' : '⭐ ${category(top ?? RecapCategory.other)}控',
        Trait.finisher => en ? '🎧 Finisher' : '🎧 听完才走',
        Trait.relistener => en ? '🔁 Re-listener' : '🔁 爱重听',
        Trait.speedy => en ? '⏩ Speed listener' : '⏩ 倍速党',
        Trait.explorer => en ? '🧭 Explorer' : '🧭 爱尝鲜',
      };

  String scoreLine(Persona p) =>
      '${axis(p.first)} ${(p.scores[p.first]! * 100).round()} · ${axis(p.second)} ${(p.scores[p.second]! * 100).round()}';

  // ---- 8 分享 ----
  String get shareKicker => en ? 'SHARE YOUR YEAR' : '分享你的这一年';
  String shareBrand(int year) => en ? 'ISLE · $year' : '声屿 · $year';
  String get topLabel => en ? 'Top · ' : '最爱 · ';
  String get replay => en ? 'Watch again' : '再看一遍';
  String get share => en ? 'Share' : '分享';
  String shareText(int year) => en ? 'My $year in listening · Isle' : '我的 $year 收听回顾 · 声屿';
  String get close => en ? 'Close' : '关闭';
}
