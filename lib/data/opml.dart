import 'package:xml/xml.dart';

import 'rss.dart';

/// OPML 里的一个订阅：RSS 地址 + 节目名（可能为空）。
typedef OpmlEntry = ({String feedUrl, String title});

/// 读取 OPML 里所有带 xmlUrl 的 outline（支持分组嵌套），按地址去重。
List<OpmlEntry> parseOpml(String xml) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(xml);
  } on XmlException catch (e) {
    throw FeedFormatException('OPML 无法解析：${e.message}');
  }
  if (doc.findAllElements('opml').isEmpty) throw const FeedFormatException('不是 OPML 文件');
  final seen = <String>{};
  return [
    for (final o in doc.findAllElements('outline'))
      if (o.getAttribute('xmlUrl')?.trim() case final url? when url.isNotEmpty && seen.add(url))
        (feedUrl: url, title: o.getAttribute('title') ?? o.getAttribute('text') ?? ''),
  ];
}

/// 生成 OPML 2.0，其他播客 App 都能导入。
String buildOpml(List<OpmlEntry> entries, {DateTime? now}) {
  final b = XmlBuilder()..processing('xml', 'version="1.0" encoding="UTF-8"');
  b.element('opml', attributes: {'version': '2.0'}, nest: () {
    b.element('head', nest: () {
      b.element('title', nest: '声屿订阅');
      b.element('dateCreated', nest: (now ?? DateTime.now()).toUtc().toIso8601String());
    });
    b.element('body', nest: () {
      for (final e in entries) {
        b.element('outline', attributes: {'type': 'rss', 'text': e.title, 'title': e.title, 'xmlUrl': e.feedUrl});
      }
    });
  });
  return b.buildDocument().toXmlString(pretty: true);
}
