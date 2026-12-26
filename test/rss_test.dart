import 'package:flutter_test/flutter_test.dart';

import 'package:podcast_app/data/opml.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/rss.dart';

const _feed = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
<channel>
  <title>测试播客</title>
  <itunes:author>主播甲</itunes:author>
  <description><![CDATA[<p>一档<b>测试</b>节目&nbsp;简介</p>]]></description>
  <itunes:image href="https://example.com/cover.jpg"/>
  <itunes:category text="Technology"/>
  <item>
    <title>较早的一集</title>
    <itunes:title>不该用这个标题</itunes:title>
    <guid>ep-1</guid>
    <pubDate>Mon, 30 Sep 2024 08:00:00 +0800</pubDate>
    <itunes:duration>45:30</itunes:duration>
    <itunes:episode>1</itunes:episode>
    <enclosure url="https://example.com/1.mp3" length="52428800" type="audio/mpeg"/>
  </item>
  <item>
    <title>最新的一集</title>
    <guid>ep-2</guid>
    <pubDate>Wed, 02 Oct 2024 12:00:00 GMT</pubDate>
    <itunes:duration>3725</itunes:duration>
    <description>第二集简介</description>
    <enclosure url="https://example.com/2.mp3" type="audio/mpeg"/>
  </item>
  <item>
    <title>没有音频的公告</title>
    <guid>notice</guid>
  </item>
</channel>
</rss>''';

void main() {
  group('RSS', () {
    final feed = parseFeed(_feed, feedUrl: 'https://example.com/feed.xml');

    test('单集简介取最完整的那份：content:encoded 比 itunes:summary 长时用前者，去掉 HTML、保留分段', () {
      const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:content="http://purl.org/rss/1.0/modules/content/">
<channel><title>T</title>
  <item>
    <title>E</title><guid>e</guid>
    <itunes:summary>一句话简介</itunes:summary>
    <description>稍长一点的简介</description>
    <content:encoded><![CDATA[<p>第一段：完整的节目笔记。</p><p>第二段：嘉宾与时间轴。</p>]]></content:encoded>
    <enclosure url="https://example.com/e.mp3" type="audio/mpeg"/>
  </item>
</channel></rss>''';
      final e = parseFeed(xml, feedUrl: 'https://example.com/f.xml').episodes.single;
      expect(e.summary, '第一段：完整的节目笔记。\n第二段：嘉宾与时间轴。');
    });

    test('字段写法各异也读得对：CDATA 里的标签、实体、属性引号、同名子标签', () {
      const xml = '''<rss><channel><title>甲 &amp; 乙</title>
<item><title><![CDATA[A </item> <b>]]> &amp; B</title><image><title>封面</title></image>
<guid isPermaLink="false">1</guid><description>&lt;p&gt;一&lt;/p&gt;&lt;p&gt;二&lt;/p&gt;</description>
<enclosure length='2097152' type="audio/mpeg" url='https://a.test/1.mp3?a=1&amp;b=2'/>
<itunes:duration/></item>
<!-- <item><title>注释掉的</title></item> -->
<link>https://a.test</link></channel></rss>''';
      final f = parseFeed(xml, feedUrl: 'https://a.test/rss');
      expect(f.show.title, '甲 & 乙');
      final e = f.episodes.single;
      expect(e.title, 'A </item> <b> & B');
      expect(e.summary, '一\n二');
      expect(e.audioUrl, 'https://a.test/1.mp3?a=1&b=2');
      expect(e.sizeMb, 2);
    });

    test('只有开头一段的 RSS：读出完整的那几集；旧的在前时不用', () {
      String item(int day) =>
          '<item><title>第$day集</title><guid>$day</guid><pubDate>${'$day'.padLeft(2, '0')} Sep 2024 08:00:00 GMT</pubDate>'
          '<enclosure url="https://a.test/$day.mp3"/></item>';
      const head = '<rss><channel><title>甲</title>';
      final f = parseFeedHead('$head${item(9)}${item(8)}<item><title>第7', feedUrl: 'https://a.test/rss')!;
      expect(f.partial, isTrue);
      expect(f.episodes.map((e) => e.title), ['第9集', '第8集']);
      expect(parseFeedHead('$head${item(1)}${item(2)}', feedUrl: 'https://a.test/rss'), isNull);
      expect(parseFeedHead('<html>', feedUrl: 'https://a.test/rss'), isNull);
    });

    test('节目信息', () {
      expect(feed.show.title, '测试播客');
      expect(feed.show.author, '主播甲');
      expect(feed.show.description, '一档测试节目 简介');
      expect(feed.show.imageUrl, 'https://example.com/cover.jpg');
      expect(feed.show.category, 'Technology');
      expect(feed.show.feedUrl, 'https://example.com/feed.xml');
      expect(feed.show.id, showIdFor('https://example.com/feed.xml'));
      expect(feed.show.meta, 'Technology');
    });

    test('文章配图不是音频；图和音频都有时取音频', () {
      String item(String body) => '<rss><channel><title>x</title><item><title>a</title>$body</item></channel></rss>';
      List<String?> audio(String body) =>
          parseFeed(item(body), feedUrl: 'https://x.test').episodes.map((e) => e.audioUrl).toList();
      expect(audio('<enclosure url="https://x.test/p.jpg" type="image/jpeg" length="1"/>'), isEmpty);
      expect(audio('<enclosure url="https://x.test/p.webp?w=1"/>'), isEmpty);
      expect(
          audio(
              '<enclosure url="https://x.test/p.jpg" type="image/jpeg"/><enclosure url="https://x.test/a.mp3" type="audio/mpeg"/>'),
          ['https://x.test/a.mp3']);
      expect(audio('<enclosure url="https://x.test/play?id=1"/>'), ['https://x.test/play?id=1']);
    });

    test('只收有音频的单集，按发布时间新的在前', () {
      expect(feed.episodes.map((e) => e.title), ['最新的一集', '较早的一集']);
      expect(feed.show.episodeCount, 2);
    });

    test('单集字段：标题取 <title>、编号、时长、大小、日期', () {
      final old = feed.episodes[1];
      expect(old.number, 'E1');
      expect(old.duration, const Duration(minutes: 45, seconds: 30));
      expect(old.sizeMb, 50);
      expect(old.audioUrl, 'https://example.com/1.mp3');
      expect(old.published!.toUtc(), DateTime.utc(2024, 9, 30, 0));

      final latest = feed.episodes[0];
      expect(latest.number, '');
      expect(latest.duration, const Duration(hours: 1, minutes: 2, seconds: 5));
      expect(latest.sizeMb, isNull);
      expect(latest.summary, '第二集简介');
    });

    test('单集 id 稳定且互不相同', () {
      final again = parseFeed(_feed, feedUrl: 'https://example.com/feed.xml');
      expect(again.episodes.map((e) => e.id), feed.episodes.map((e) => e.id));
      expect(feed.episodes[0].id, isNot(feed.episodes[1].id));
    });

    test('非 RSS 报格式错误', () {
      expect(() => parseFeed('<html></html>', feedUrl: 'x'), throwsA(isA<FeedFormatException>()));
      expect(() => parseFeed('not xml <', feedUrl: 'x'), throwsA(isA<FeedFormatException>()));
    });

    test('时长与日期的各种写法', () {
      expect(parseItunesDuration('90'), const Duration(seconds: 90));
      expect(parseItunesDuration('1:02:03'), const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(parseItunesDuration('abc'), Duration.zero);
      expect(parseItunesDuration(null), Duration.zero);
      expect(parseRfc822('Tue, 01 Oct 2024 10:00:00 PST')!.toUtc(), DateTime.utc(2024, 10, 1, 18));
      expect(parseRfc822('1 Oct 24 10:00 Z')!.toUtc(), DateTime.utc(2024, 10, 1, 10));
      expect(parseRfc822('昨天'), isNull);
    });
  });

  group('OPML', () {
    test('导出再导入，地址与名称不变', () {
      final entries = [
        (feedUrl: 'https://a.com/rss', title: '节目 A & B'),
        (feedUrl: 'https://b.com/feed?x=1&y=2', title: 'B'),
      ];
      expect(parseOpml(buildOpml(entries)), entries);
    });

    test('读取分组嵌套的 outline，按地址去重', () {
      const xml = '''<opml version="1.0"><body>
        <outline text="分组"><outline text="甲" xmlUrl="https://a.com/rss"/></outline>
        <outline title="乙" xmlUrl="https://b.com/rss"/>
        <outline text="甲重复" xmlUrl="https://a.com/rss"/>
        <outline text="没有地址"/>
      </body></opml>''';
      expect(parseOpml(xml), [(feedUrl: 'https://a.com/rss', title: '甲'), (feedUrl: 'https://b.com/rss', title: '乙')]);
    });

    test('不是 OPML 报错', () {
      expect(() => parseOpml('<rss/>'), throwsA(isA<FeedFormatException>()));
    });
  });

  test('iTunes 搜索结果：跳过没有 RSS 地址的', () {
    const json = '{"resultCount":2,"results":['
        '{"collectionName":"节目一","artistName":"甲","feedUrl":"https://a.com/rss","artworkUrl600":"https://a.com/600.jpg","primaryGenreName":"科技","trackCount":12},'
        '{"collectionName":"付费节目","artistName":"乙"}]}';
    final r = parseItunesResults(json);
    expect(r, hasLength(1));
    expect(r.single.title, '节目一');
    expect(r.single.feedUrl, 'https://a.com/rss');
    expect(r.single.imageUrl, 'https://a.com/600.jpg');
    expect(r.single.episodeCount, 12);
  });
}
