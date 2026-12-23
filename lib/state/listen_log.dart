import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/recap.dart';
import '../data/sample_data.dart';
import 'library.dart';
import 'storage.dart';

/// 收听日志里记下的节目信息（节目退订、缓存清掉后，回顾里仍能显示名字和封面色）。
@immutable
class LoggedShow {
  const LoggedShow({required this.title, required this.category, required this.bg, required this.fg, this.imageUrl});

  final String title;
  final String category;
  final int bg;
  final int fg;
  final String? imageUrl;

  factory LoggedShow.of(Show s) => LoggedShow(
        title: s.title,
        category: s.category,
        bg: s.coverBg.toARGB32(),
        fg: s.coverFg.toARGB32(),
        imageUrl: s.imageUrl,
      );

  Map<String, Object?> toJson() => {'t': title, 'c': category, 'bg': bg, 'fg': fg, 'img': imageUrl};

  /// 拼回一个 Show，好用现成的封面组件。
  Show toShow(String id) => Show(
        id: id,
        title: title,
        author: '',
        category: category,
        schedule: '',
        description: '',
        coverBg: Color(bg),
        coverFg: Color(fg),
        imageUrl: imageUrl,
      );

  factory LoggedShow.fromJson(Map<String, dynamic> j) => LoggedShow(
        title: j['t'] as String? ?? '',
        category: j['c'] as String? ?? '',
        bg: j['bg'] as int? ?? 0xFF22303C,
        fg: j['fg'] as int? ?? 0xFFE9B872,
        imageUrl: j['img'] as String?,
      );
}

/// 一集的收听累计。
@immutable
class LoggedEpisode {
  const LoggedEpisode({
    required this.showId,
    required this.title,
    required this.durationSec,
    this.wallSec = 0,
    this.contentSec = 0,
  });

  final String showId;
  final String title;
  final int durationSec;

  /// 真实花掉的时间（秒）。
  final double wallSec;

  /// 听过的内容长度（秒，= 真实时间 × 倍速）：超过时长两倍就是重听过。
  final double contentSec;

  int get plays => durationSec <= 0 ? 0 : (contentSec / durationSec).floor();

  LoggedEpisode add(double wall, double content) => LoggedEpisode(
      showId: showId,
      title: title,
      durationSec: durationSec,
      wallSec: wallSec + wall,
      contentSec: contentSec + content);

  Map<String, Object?> toJson() => {'s': showId, 't': title, 'd': durationSec, 'w': wallSec, 'c': contentSec};

  factory LoggedEpisode.fromJson(Map<String, dynamic> j) => LoggedEpisode(
        showId: j['s'] as String,
        title: j['t'] as String? ?? '',
        durationSec: j['d'] as int? ?? 0,
        wallSec: (j['w'] as num?)?.toDouble() ?? 0,
        contentSec: (j['c'] as num?)?.toDouble() ?? 0,
      );
}

/// 收听日志：真实听了多久、在什么时候、听的哪个节目、用什么倍速。全部只存在本机，用于「收听回顾」。
///
/// - [hours]：`yyyyMMddHH|showId` → 秒（本地时间，按小时合并，一年也就几千条）
/// - [speeds]：倍速 → 秒
@immutable
class ListenLog {
  const ListenLog({
    this.hours = const {},
    this.episodes = const {},
    this.shows = const {},
    this.speeds = const {},
  });

  final Map<String, double> hours;
  final Map<String, LoggedEpisode> episodes;
  final Map<String, LoggedShow> shows;
  final Map<String, double> speeds;

  bool get isEmpty => hours.isEmpty;

  static String hourKey(DateTime t, String showId) =>
      '${t.year.toString().padLeft(4, '0')}${_pad(t.month)}${_pad(t.day)}${_pad(t.hour)}|$showId';
  static String _pad(int n) => n.toString().padLeft(2, '0');

  /// 解析 [hours] 的键：本地时间（整点）和节目 id。
  static (DateTime, String) parseKey(String k) {
    final bar = k.indexOf('|');
    final d = k.substring(0, bar);
    return (
      DateTime(int.parse(d.substring(0, 4)), int.parse(d.substring(4, 6)), int.parse(d.substring(6, 8)),
          int.parse(d.substring(8, 10))),
      k.substring(bar + 1),
    );
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        'h': hours,
        'e': {for (final e in episodes.entries) e.key: e.value.toJson()},
        's': {for (final e in shows.entries) e.key: e.value.toJson()},
        'sp': speeds,
      };

  factory ListenLog.fromJson(Map<String, dynamic> j) => ListenLog(
        hours: {for (final e in (j['h'] as Map? ?? {}).entries) e.key as String: (e.value as num).toDouble()},
        episodes: {
          for (final e in (j['e'] as Map? ?? {}).entries)
            e.key as String: LoggedEpisode.fromJson((e.value as Map).cast<String, dynamic>())
        },
        shows: {
          for (final e in (j['s'] as Map? ?? {}).entries)
            e.key as String: LoggedShow.fromJson((e.value as Map).cast<String, dynamic>())
        },
        speeds: {for (final e in (j['sp'] as Map? ?? {}).entries) e.key as String: (e.value as num).toDouble()},
      );
}

/// 收听日志。播放器每 0.5 秒报一次 [add]；先攒在内存里，每 30 秒或暂停时 [flush] 一次，
/// 免得「我的」页上的回顾卡跟着每半秒重建、也免得频繁写盘。
class ListenLogNotifier extends Notifier<ListenLog> {
  final _hours = <String, double>{};
  final _episodes = <String, LoggedEpisode>{};
  final _shows = <String, LoggedShow>{};
  final _speeds = <String, double>{};
  bool _dirty = false;

  @override
  ListenLog build() {
    final raw = ref.read(prefsProvider).getString(StoreKeys.listenLog);
    if (raw != null) {
      try {
        final log = ListenLog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        _hours.addAll(log.hours);
        _episodes.addAll(log.episodes);
        _shows.addAll(log.shows);
        _speeds.addAll(log.speeds);
        return log;
      } catch (_) {
        // 坏数据就从头记。
      }
    }
    _seedFromProgress();
    final log = _snapshot();
    if (_dirty) {
      _dirty = false;
      ref.read(prefsProvider).setString(StoreKeys.listenLog, jsonEncode(log.toJson()));
    }
    return log;
  }

  /// 第一次用：日志还没有，就用已有的收听进度粗算一份（只知道听到哪、最后在什么时候听的）。
  void _seedFromProgress() {
    final progress = ref.read(progressProvider);
    if (progress.isEmpty) return;
    final episodes = {for (final e in ref.read(episodesProvider)) e.id: e};
    for (final MapEntry(key: id, value: r) in progress.entries) {
      final e = episodes[id];
      if (e == null || r.position <= Duration.zero) continue;
      final secs = r.position.inSeconds.toDouble();
      _record(e, showById(e.showId), secs, 1.0, r.at);
    }
  }

  ListenLog _snapshot() => ListenLog(
        hours: Map.unmodifiable(_hours),
        episodes: Map.unmodifiable(_episodes),
        shows: Map.unmodifiable(_shows),
        speeds: Map.unmodifiable(_speeds),
      );

  /// 记一段真实收听：[seconds] 是真实经过的秒数，[speed] 是当时的倍速。
  void add(Episode e, double seconds, double speed, {DateTime? at}) {
    if (seconds <= 0) return;
    _record(e, showById(e.showId), seconds, speed, at ?? DateTime.now());
  }

  void _record(Episode e, Show show, double seconds, double speed, DateTime at) {
    final hk = ListenLog.hourKey(at, e.showId);
    _hours[hk] = (_hours[hk] ?? 0) + seconds;
    _shows[e.showId] = LoggedShow.of(show);
    final prev = _episodes[e.id] ?? LoggedEpisode(showId: e.showId, title: e.title, durationSec: e.duration.inSeconds);
    _episodes[e.id] = prev.add(seconds, seconds * speed);
    final sk = speed.toStringAsFixed(2);
    _speeds[sk] = (_speeds[sk] ?? 0) + seconds;
    _dirty = true;
  }

  /// 把攒下的记录发布出去并写盘。
  void flush() {
    if (!_dirty) return;
    _dirty = false;
    final log = _snapshot();
    state = log;
    ref.read(prefsProvider).setString(StoreKeys.listenLog, jsonEncode(log.toJson()));
  }
}

final listenLogProvider = NotifierProvider<ListenLogNotifier, ListenLog>(ListenLogNotifier.new);

/// 今年的收听回顾（日志每 30 秒发布一次，跟着更新）。
final recapProvider = Provider<Recap>((ref) {
  final log = ref.watch(listenLogProvider);
  final done = {
    for (final e in ref.watch(episodesProvider))
      if (e.done) e.id
  };
  return Recap.compute(log, year: DateTime.now().year, doneIds: done);
});
