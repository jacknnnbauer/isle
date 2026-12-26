import 'package:flutter/painting.dart';
import 'package:xml/xml.dart';

import 'models.dart';

/// RSS 解析失败（不是播客 RSS、XML 损坏等）。
class FeedFormatException implements Exception {
  const FeedFormatException(this.message);
  final String message;
  @override
  String toString() => 'FeedFormatException: $message';
}

/// 把播客 RSS（RSS 2.0 + iTunes 扩展）解析成 [Feed]。只做解析，不联网。
/// [knownIds]：这个节目已经显示过的单集，音频地址 → 单集 id，见 [keepIds]。
///
/// 大节目有几千集、十来 MB，整份建成 XML 树要一两秒。所以先把每个 <item> 切出来直接取要用的几个字段，
/// 只有剩下的节目信息（很小）才走 XML 解析。
Feed parseFeed(String xml, {required String feedUrl, DateTime? now, Map<String, String> knownIds = const {}}) {
  final (:items, :rest) = _cutItems(xml);
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(rest);
  } on XmlException catch (e) {
    throw FeedFormatException('XML 无法解析：${e.message}');
  }
  final channel = doc.findAllElements('channel').firstOrNull;
  if (channel == null) throw const FeedFormatException('不是 RSS：缺少 <channel>');

  final showId = showIdFor(feedUrl);
  final palette = _palette[_hash(feedUrl.trim()) % _palette.length];

  final episodes = <Episode>[
    for (final (start, end) in items)
      if (_Item.read(xml, start, end) case final item when item.audioUrl != null)
        Episode(
          id: episodeIdFor(showId, item['guid'] ?? item.audioUrl!),
          showId: showId,
          number: switch (item['itunes:episode']) { final n? => 'E$n', _ => '' },
          title: item['title'] ?? '',
          summary: _showNotes(item),
          dateLabel: '',
          duration: parseItunesDuration(item['itunes:duration']),
          sizeMb: item.sizeMb,
          audioUrl: item.audioUrl,
          published: parseRfc822(item['pubDate']),
        ),
  ]..sort((a, b) => (b.published ?? noDate).compareTo(a.published ?? noDate));

  final image = channel.findElements('itunes:image').firstOrNull?.getAttribute('href') ??
      channel.findElements('image').firstOrNull?.findElements('url').firstOrNull?.innerText.trim();

  return Feed(
    show: Show(
      id: showId,
      title: _text(channel, 'title') ?? feedUrl,
      author: _itunes(channel, 'author') ?? _text(channel, 'managingEditor') ?? '',
      category: channel.findElements('itunes:category').firstOrNull?.getAttribute('text') ?? '',
      schedule: '',
      description: plainText(_itunes(channel, 'summary') ?? _text(channel, 'description') ?? ''),
      coverBg: palette.$1,
      coverFg: palette.$2,
      circleAt: palette.$3,
      episodeCount: episodes.length,
      feedUrl: feedUrl,
      imageUrl: (image == null || image.isEmpty) ? null : image,
      siteUrl: _text(channel, 'link'),
    ),
    episodes: keepIds(episodes, knownIds),
    fetchedAt: now ?? DateTime.now(),
  );
}

/// 只下载了开头一段的 RSS：读出已经完整的那些单集，先显示着。一集都没有，或者不是新的在前时返回 null。
Feed? parseFeedHead(String xml, {required String feedUrl, Map<String, String> knownIds = const {}}) {
  final items = _cutItems(xml).items;
  if (items.isEmpty) return null;
  DateTime? date((int, int) at) => parseRfc822(_Item.read(xml, at.$1, at.$2)['pubDate']);
  final first = date(items.first), last = date(items.last);
  if (first == null || last == null || first.isBefore(last)) return null;
  final Feed feed;
  try {
    feed = parseFeed('${xml.substring(0, items.last.$2)}</channel></rss>', feedUrl: feedUrl, knownIds: knownIds);
  } on FeedFormatException {
    return null;
  }
  return Feed(show: feed.show, episodes: feed.episodes, fetchedAt: feed.fetchedAt, partial: true);
}

/// 单集 id 由节目 id 和 guid 派生。
String episodeIdFor(String showId, String guid) => '$showId-${_hash(guid).toRadixString(16)}';

/// 同一个音频沿用已经用过的 id：Apple 目录里的 guid 有时和 RSS 里的不同（2026-12-23 实测约两成节目有），
/// 直接换 id 的话，先显示的那几集在完整列表读完后会丢掉进度、打开着的单集页也会失效。
List<Episode> keepIds(List<Episode> episodes, Map<String, String> knownIds) {
  if (knownIds.isEmpty) return episodes;
  final used = {for (final e in episodes) e.id};
  return [
    for (final e in episodes)
      if (knownIds[e.audioUrl] case final id? when used.add(id)) e.withId(id) else e,
  ];
}

/// 还没抓取 RSS 时（如搜索结果）用来显示封面和标题的节目对象，id 与抓取后的一致。
Show previewShow({
  required String feedUrl,
  required String title,
  String author = '',
  String category = '',
  String? imageUrl,
  int episodeCount = 0,
  String? appleId,
}) {
  final palette = _palette[_hash(feedUrl.trim()) % _palette.length];
  return Show(
    id: showIdFor(feedUrl),
    title: title,
    author: author,
    category: category,
    schedule: '',
    description: '',
    coverBg: palette.$1,
    coverFg: palette.$2,
    circleAt: palette.$3,
    episodeCount: episodeCount,
    feedUrl: feedUrl,
    imageUrl: imageUrl,
    appleId: appleId,
  );
}

/// 节目 id 由 RSS 地址派生：稳定、可放进路由路径。
String showIdFor(String feedUrl) => 'rss-${_hash(feedUrl.trim()).toRadixString(16)}';

/// itunes:duration 可能是秒数、MM:SS 或 HH:MM:SS；读不出时为 0。
Duration parseItunesDuration(String? raw) {
  final s = raw?.trim() ?? '';
  if (s.isEmpty) return Duration.zero;
  final parts = s.split(':').map((p) => int.tryParse(p.split('.').first)).toList();
  if (parts.any((p) => p == null)) return Duration.zero;
  var seconds = 0;
  for (final p in parts) {
    seconds = seconds * 60 + p!;
  }
  return Duration(seconds: seconds);
}

const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};
const _zones = {
  'GMT': 0,
  'UT': 0,
  'UTC': 0,
  'Z': 0,
  'EST': -5,
  'EDT': -4,
  'CST': -6,
  'CDT': -5,
  'MST': -7,
  'MDT': -6,
  'PST': -8,
  'PDT': -7
};
final _rfc822 =
    RegExp(r'(\d{1,2})\s+([A-Za-z]{3})[a-z]*\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|[A-Z]{1,3})?');

/// RSS pubDate（RFC 822，如 "Wed, 02 Oct 2024 08:00:00 +0800"）；读不出时为 null。
DateTime? parseRfc822(String? raw) {
  final m = _rfc822.firstMatch(raw ?? '');
  if (m == null) return null;
  final month = _months[m.group(2)!.toLowerCase()];
  if (month == null) return null;
  var year = int.parse(m.group(3)!);
  if (year < 100) year += 2000;
  final utc = DateTime.utc(year, month, int.parse(m.group(1)!), int.parse(m.group(4)!), int.parse(m.group(5)!),
      int.parse(m.group(6) ?? '0'));
  final zone = m.group(7) ?? 'GMT';
  final Duration offset;
  if (zone.startsWith('+') || zone.startsWith('-')) {
    final sign = zone.startsWith('-') ? -1 : 1;
    offset = Duration(hours: int.parse(zone.substring(1, 3)), minutes: int.parse(zone.substring(3, 5))) * sign;
  } else {
    offset = Duration(hours: _zones[zone] ?? 0);
  }
  return utc.subtract(offset).toLocal();
}

/// 去掉简介里的 HTML 标签与实体，压缩空白。
String plainText(String html) {
  // 标题、列表、分块都要换行，不然会和后面的正文黏在一起。
  final noTags = html
      .replaceAll(RegExp(r'<li\b[^>]*>', caseSensitive: false), '\n• ')
      .replaceAll(
          RegExp(r'<br\s*/?>|</?(?:p|div|li|ul|ol|h[1-6]|blockquote|section|article|figure|table|tr|hr)\b[^>]*>',
              caseSensitive: false),
          '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  final decoded = noTags
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAllMapped(RegExp(r'&#(?:x([0-9a-fA-F]{1,6})|(\d{1,7}));'), (m) => _charOf(m[1], m[2]) ?? m[0]!)
      .replaceAll('&amp;', '&');
  return decoded
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'•\s*\n\s*'), '• ')
      .replaceAll(RegExp(r'\s*\n\s*'), '\n')
      .trim();
}

String? _text(XmlElement parent, String name) {
  final t = parent.findElements(name).firstOrNull?.innerText.trim();
  return (t == null || t.isEmpty) ? null : t;
}

String? _itunes(XmlElement parent, String name) => _text(parent, 'itunes:$name');

/// 单集简介（单集详情页显示全文，列表里只显示两行）：content:encoded、description、itunes:summary
/// 里取去掉 HTML 后最长的那个。很多节目的 itunes:summary 只有一两句，完整的节目笔记在另外两个里。
String _showNotes(_Item item) {
  var best = '';
  final seen = <String>{};
  for (final name in const ['content:encoded', 'description', 'itunes:summary']) {
    final raw = item[name];
    // 去掉标签只会变短：原文都不比它长的不用再处理。常见的是三份一模一样。
    if (raw == null || raw.length <= best.length || !seen.add(raw)) continue;
    final t = plainText(raw);
    if (t.length > best.length) best = t;
  }
  return best;
}

/// 切出每个 <item>…</item> 的起止位置；[rest] 是去掉它们以后剩下的部分。
/// CDATA 和注释里出现的标签不算。
({List<(int, int)> items, String rest}) _cutItems(String xml) {
  final items = <(int, int)>[];
  final rest = StringBuffer();
  var kept = 0, i = 0;
  while (true) {
    i = xml.indexOf('<', i);
    if (i < 0) break;
    final skip = _skipOpaque(xml, i);
    if (skip != null) {
      i = skip;
    } else if (xml.startsWith('<item', i) && i + 5 < xml.length && _nameEnds(xml.codeUnitAt(i + 5))) {
      final end = _closing(xml, 'item', i + 5, xml.length);
      if (end == null) break; // 没有结尾：留给 XML 解析报错。
      rest.write(xml.substring(kept, i));
      items.add((i, end.$2));
      i = kept = end.$2;
    } else {
      i++;
    }
  }
  rest.write(xml.substring(kept));
  return (items: items, rest: rest.toString());
}

/// [at] 处是 CDATA 或注释时，返回它后面的位置。
int? _skipOpaque(String s, int at) {
  if (!s.startsWith('<!', at)) return null;
  final close = s.startsWith('<![CDATA[', at) ? ']]>' : (s.startsWith('<!--', at) ? '-->' : null);
  if (close == null) return null;
  final end = s.indexOf(close, at);
  return end < 0 ? s.length : end + 3;
}

bool _nameEnds(int c) => c == 0x3E || c == 0x2F || c <= 0x20;

/// 从 [from] 往后找 </name>，返回它的起止位置。
(int, int)? _closing(String s, String name, int from, int limit) {
  final tag = '</$name';
  var i = from;
  while (true) {
    i = s.indexOf('<', i);
    if (i < 0 || i >= limit) return null;
    final skip = _skipOpaque(s, i);
    if (skip != null) {
      i = skip;
    } else if (s.startsWith(tag, i) && i + tag.length < s.length && _nameEnds(s.codeUnitAt(i + tag.length))) {
      final gt = s.indexOf('>', i);
      return gt < 0 ? null : (i, gt + 1);
    } else {
      i++;
    }
  }
}

/// 一个 <item> 里要用的字段。取值方式和 XML 解析一致：只看直接子标签，同名取第一个，空的当没有。
class _Item {
  _Item._(this._text, this.audioUrl, this.sizeMb);
  final Map<String, String> _text;
  final String? audioUrl;
  final int? sizeMb;

  String? operator [](String name) => _text[name];

  static const _wanted = {
    'title', 'guid', 'pubDate', 'description', 'content:encoded', //
    'itunes:summary', 'itunes:episode', 'itunes:duration',
  };
  static final _attribute = RegExp(r'''([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''');

  factory _Item.read(String s, int start, int end) {
    final raw = <String, String>{};
    var media = const <String, String>{};
    var i = s.indexOf('>', start) + 1;
    while (true) {
      i = s.indexOf('<', i);
      if (i < 0 || i >= end) break;
      final skip = _skipOpaque(s, i);
      if (skip != null) {
        i = skip;
        continue;
      }
      var n = i + 1;
      while (n < end && !_nameEnds(s.codeUnitAt(n))) {
        n++;
      }
      final name = s.substring(i + 1, n);
      if (name.isEmpty) break; // </item>
      // 标签结尾；属性值里的 > 不算。
      var gt = n, quote = 0;
      for (; gt < end; gt++) {
        final c = s.codeUnitAt(gt);
        if (quote != 0) {
          if (c == quote) quote = 0;
        } else if (c == 0x22 || c == 0x27) {
          quote = c;
        } else if (c == 0x3E) {
          break;
        }
      }
      if (name == 'enclosure' && media.isEmpty) {
        final attrs = {
          for (final m in _attribute.allMatches(s.substring(n, gt))) m[1]!: _entities(m[2] ?? m[3]!),
        };
        if (_isMedia(attrs['type'] ?? '', attrs['url']?.trim() ?? '')) media = attrs;
      }
      if (gt < end && s.codeUnitAt(gt - 1) == 0x2F) {
        if (_wanted.contains(name)) raw.putIfAbsent(name, () => '');
        i = gt + 1;
        continue;
      }
      final close = _closing(s, name, gt + 1, end);
      if (close == null) {
        i = gt + 1;
        continue;
      }
      if (_wanted.contains(name)) raw.putIfAbsent(name, () => _innerText(s.substring(gt + 1, close.$1)).trim());
      i = close.$2;
    }
    raw.removeWhere((_, v) => v.isEmpty);
    final url = media['url']?.trim() ?? '';
    final bytes = int.tryParse(media['length'] ?? '') ?? 0;
    return _Item._(raw, url.isEmpty ? null : url, bytes <= 0 ? null : (bytes / (1024 * 1024)).round());
  }
}

final _notMediaType = RegExp(r'^\s*(image|text)/|^\s*application/pdf', caseSensitive: false);
final _notMediaFile = RegExp(r'\.(jpe?g|png|gif|webp|avif|svg|pdf|html?)$', caseSensitive: false);

/// 附件是不是能播的。新闻网站的 RSS 用同一个标签放文章配图，不能当成一集。
bool _isMedia(String type, String url) {
  if (url.isEmpty || _notMediaType.hasMatch(type)) return false;
  return type.startsWith(RegExp('audio/|video/')) || !_notMediaFile.hasMatch(url.split(RegExp('[?#]')).first);
}

/// 标签里的文字：CDATA 原样，其余去掉标签、换回实体。
String _innerText(String raw) {
  if (!raw.contains('<')) return _entities(raw);
  final out = StringBuffer();
  var i = 0;
  while (i < raw.length) {
    final lt = raw.indexOf('<', i);
    if (lt < 0) {
      out.write(_entities(raw.substring(i)));
      break;
    }
    if (lt > i) out.write(_entities(raw.substring(i, lt)));
    final skip = _skipOpaque(raw, lt);
    if (skip != null) {
      if (raw.startsWith('<![CDATA[', lt)) out.write(raw.substring(lt + 9, skip - 3));
      i = skip;
    } else {
      final gt = raw.indexOf('>', lt);
      if (gt < 0) break;
      i = gt + 1;
    }
  }
  return out.toString();
}

final _entity = RegExp(r'&(?:(amp|lt|gt|quot|apos)|#x([0-9a-fA-F]{1,6})|#(\d{1,7}));');

String _entities(String s) {
  if (!s.contains('&')) return s;
  return s.replaceAllMapped(_entity, (m) {
    if (m[1] case final name?) return const {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'"}[name]!;
    return _charOf(m[2], m[3]) ?? m[0]!;
  });
}

/// &#x…; / &#…; 对应的字；不合法的返回 null。
String? _charOf(String? hex, String? decimal) {
  final code = hex != null ? int.parse(hex, radix: 16) : int.parse(decimal!);
  return code == 0 || code > 0x10ffff || (code >= 0xd800 && code < 0xe000) ? null : String.fromCharCode(code);
}

/// FNV-1a 32 位：跨平台、跨版本稳定（String.hashCode 不保证）。
int _hash(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// 没有封面图时的占位配色，取自示例节目的配色。
const _palette = <(Color, Color, Alignment)>[
  (Color(0xFF22303C), Color(0xFFE9B872), Alignment(0.82, -0.82)),
  (Color(0xFFE7DDCF), Color(0xFF7A3E2E), Alignment(-0.85, -0.85)),
  (Color(0xFF3E5C4B), Color(0xFFD9E4C8), Alignment(1.0, -0.1)),
  (Color(0xFFC9461A), Color(0xFFFBEDE6), Alignment(0.75, -1.0)),
  (Color(0xFFDDE6E1), Color(0xFF2F5D50), Alignment(0.7, -0.7)),
  (Color(0xFF5B4B8A), Color(0xFFEDE7FA), Alignment(0.85, -0.85)),
  (Color(0xFFB9C3D6), Color(0xFF22303C), Alignment(0.2, -1.0)),
  (Color(0xFFF2D16B), Color(0xFF3A2E14), Alignment(-0.9, 0.0)),
];
