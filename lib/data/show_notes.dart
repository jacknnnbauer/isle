/// 单集简介重新排版：各家节目的简介格式五花八门，标题、时间轴、正文常常黏在一行。
/// 这里只分段、认标题和时间点，不改作者写的字。
sealed class NoteBlock {
  const NoteBlock(this.text);
  final String text;
}

class NoteHeading extends NoteBlock {
  const NoteHeading(super.text);
}

/// 一段正文；[label] 是开头「嘉宾：」这样的称呼，加粗显示。
class NoteText extends NoteBlock {
  const NoteText(super.text, {this.label});
  final String? label;
}

class NoteBullet extends NoteBlock {
  const NoteBullet(super.text);
}

/// 时间轴的一行，点了从 [start] 开始听。
class NoteTime extends NoteBlock {
  const NoteTime(this.start, super.text);
  final Duration start;
}

const _open = r'[(（「【\[]?', _close = r'[)）」】\]]?';
final _time = RegExp('$_open(?<![\\d:：])(\\d{1,3})[:：]([0-5]\\d)(?:[:：]([0-5]\\d))?(?![\\d:：])$_close');
final _emoji = RegExp(
    r'^(?:[\u2190-\u21ff\u2300-\u23ff\u2460-\u24ff\u25a0-\u27bf\u2b00-\u2bff\u{1f000}-\u{1faff}][\ufe0e\ufe0f\u200d\u{1f3fb}-\u{1f3ff}]*\s*)+',
    unicode: true);

/// 常见的小标题。长的排前面，先认长的。
const _titles = [
  '往期相关节目', '本期嘉宾', '本期主播', '本期提到', '节目简介', '嘉宾介绍', '嘉宾小记', '嘉宾简介', '主播介绍', '收听提示', //
  '收听地图', '你将听到', '猜你想看', '官网地址', '官方地址', '更多信息', '了解更多', '免责声明', '往期节目', '相关节目',
  '相关书籍', '相关链接', '创作团队', '制作团队', '参与录制', '话题征集', '商务合作', '联系我们', '联系方式', '财务工具',
  '时间轴', '时间戳', '时间线', '时间点',
];
final _englishTitle = RegExp(
    r'^(outline|links?|timestamps?|chapters?|show ?notes|contact|disclaimer|references?|resources?)\s*[:：]?$',
    caseSensitive: false);

List<NoteBlock> parseShowNotes(String raw) {
  final lines = _split(raw);
  final out = <NoteBlock>[];
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final time = _time.matchAsPrefix(line);
    if (time != null) {
      // 「00:30-06:15 标题」只留开头的时间。
      var rest = line.substring(time.end).replaceFirst(RegExp(r'^\s*[-–—~～至]+\s*(?=[(（]?\d)'), '\u0000');
      if (rest.startsWith('\u0000')) {
        rest = rest.substring(1);
        rest = rest.substring(_time.matchAsPrefix(rest)?.end ?? 0);
      }
      rest = rest.replaceFirst(RegExp(r'^[\s\-–—|｜:：、,，.]+'), '').trim();
      // 时间单独占一行，标题在下一行。
      if (rest.isEmpty && i + 1 < lines.length && lines[i + 1].length <= 80 && !lines[i + 1].startsWith(_time)) {
        rest = lines[++i];
      }
      if (rest.isNotEmpty) out.add(NoteTime(_duration(time), _space(rest)));
      continue;
    }
    if (_heading(line) case final title?) {
      out.add(NoteHeading(title));
      continue;
    }
    final bullet = RegExp(r'^(?:[•·●▪◦]\s*|[-–*]\s+)(?=\S)').firstMatch(line);
    if (bullet != null) {
      out.add(NoteBullet(_space(line.substring(bullet.end))));
      continue;
    }
    final label = RegExp(r'^([^\s\d：:，,。？！?!、；"“”「」]{1,12}|[A-Z][A-Za-z]*(?: [A-Z][A-Za-z]*){0,3})[：:]\s*(?=[^\s/])')
        .firstMatch(line);
    if (label != null && !RegExp(r'(说|道|问|写|是|即|如下|想|https?|答)$').hasMatch(label[1]!)) {
      out.add(NoteText(_space(line.substring(label.end)), label: label[1]));
      continue;
    }
    for (final p in _paragraphs(line)) {
      out.add(NoteText(_space(p)));
    }
  }
  // 后面什么都没有的标题不留。
  while (out.isNotEmpty && out.last is NoteHeading && out.length > 1) {
    out.removeLast();
  }
  return out;
}

Duration _duration(Match m) {
  final a = int.parse(m[1]!), b = int.parse(m[2]!);
  return m[3] == null ? Duration(minutes: a, seconds: b) : Duration(hours: a, minutes: b, seconds: int.parse(m[3]!));
}

/// 整行就是标题时返回标题（去掉括号和冒号），否则 null。
String? _heading(String line) {
  final icon = _emoji.firstMatch(line)?[0] ?? '';
  final body = line.substring(icon.length).trim();
  if (body.isEmpty) return null;
  final bare = body.replaceFirst(RegExp(r'\s*[:：]$'), '');
  final boxed = RegExp(r'^【([^】]{1,20})】$').firstMatch(bare);
  if (boxed != null) return '$icon${boxed[1]}';
  final ended = RegExp(r'[。！？!?…～~，,；;]$').hasMatch(body);
  final titled = _titles.contains(bare) || _englishTitle.hasMatch(body);
  final short = bare.length <= 16 && !ended && !body.contains(RegExp(r'[@/]|https?|[：:].'));
  if (titled || (short && (icon.isNotEmpty || bare != body))) return '$icon$bare';
  return null;
}

/// 分行，并把黏在一起的标题、时间点拆开。
List<String> _split(String raw) {
  final lines = <String>[];
  var icon = '';
  for (var line
      in raw.replaceAll(RegExp(r'[\u200b\u2060\ufeff]'), '').replaceAll(RegExp(r'[\u00a0\u3000]'), ' ').split('\n')) {
    line = line.trim();
    if (line.isEmpty || RegExp(r'^[-—–=_*~·.\s]{3,}$').hasMatch(line)) continue;
    // 只有一个表情的行，并到下一行。
    if (_emoji.firstMatch(line)?.end == line.length) {
      icon = '$line ';
      continue;
    }
    line = '$icon$line';
    icon = '';
    lines.addAll(_unstick(line));
  }
  final out = <String>[];
  for (var i = 0; i < lines.length; i++) {
    final next = i + 1 < lines.length ? _time.matchAsPrefix(lines[i + 1]) : null;
    out.addAll(_atTimes(lines[i], next == null ? null : _duration(next)));
  }
  return out;
}

/// 「📡 嘉宾介绍张璐，……」「【你将听到】00:32 ……」：标题后面断开。
List<String> _unstick(String line) {
  final icon = _emoji.firstMatch(line)?[0] ?? '';
  final body = line.substring(icon.length);
  final boxed = RegExp(r'^(【[^】]{1,12}】)\s*(\S.*)$').firstMatch(body);
  if (boxed != null) return ['$icon${boxed[1]}', boxed[2]!];
  for (final t in _titles) {
    if (!body.startsWith(t) || body.length == t.length) continue;
    final rest = body.substring(t.length).trimLeft();
    final timed = _time.matchAsPrefix(rest) != null;
    // 没有表情开头时，只有后面紧跟时间才敢断开，免得把正文切碎。
    if (timed || (icon.isNotEmpty && !RegExp(r'^([:：]|引子|如下|的|是|在|里|中)').hasMatch(rest))) return ['$icon$t', rest];
    break;
  }
  return [line];
}

/// 在一行中间的时间点前断开：同一行里有三个以上依次变大的，或者正好接得上下一行的时间轴。
List<String> _atTimes(String line, Duration? next) {
  final all = [
    for (final m in _time.allMatches(line))
      if (m.start == 0 || !RegExp(r'(?:[-–—~～至到从在/]\s*|[A-Za-z])$').hasMatch(line.substring(0, m.start))) m,
  ];
  final inner = all.where((m) => m.start > 0).toList();
  if (inner.isEmpty) return [line];
  var rising = true;
  for (var i = 1; i < all.length; i++) {
    if (_duration(all[i]) <= _duration(all[i - 1])) rising = false;
  }
  if (!rising) return [line];
  final joins = next != null && _duration(all.last) < next;
  if (all.length < 3 && !joins) return [line];
  final cuts = [0, for (final m in inner) m.start, line.length];
  return [
    for (var i = 0; i + 1 < cuts.length; i++)
      if (line.substring(cuts[i], cuts[i + 1]).trim() case final part when part.isNotEmpty) part,
  ];
}

/// 一大段中文没有分段的，在句号后面断开，每段一百多字。
Iterable<String> _paragraphs(String text) sync* {
  if (text.length <= 280 || !RegExp(r'[\u4e00-\u9fff]').hasMatch(text)) {
    yield text;
    return;
  }
  var from = 0;
  for (final m in RegExp(r'[。！？…]+[”」』）)]*').allMatches(text)) {
    if (m.end - from >= 130 && text.length - m.end >= 60) {
      yield text.substring(from, m.end).trim();
      from = m.end;
    }
  }
  yield text.substring(from).trim();
}

/// 中文和英文单词之间留一点空。带网址、邮箱、账号的不动，复制出来还能用。
String _space(String s) {
  if (s.contains(RegExp(r'://|@|www\.'))) return s;
  return s
      .replaceAllMapped(RegExp(r'([\u4e00-\u9fff])([A-Za-z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(RegExp(r'([A-Za-z])([\u4e00-\u9fff])'), (m) => '${m[1]} ${m[2]}');
}
