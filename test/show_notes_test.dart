import 'package:flutter_test/flutter_test.dart';
import 'package:podcast_app/data/rss.dart';
import 'package:podcast_app/data/show_notes.dart';

String show(String raw) => parseShowNotes(raw)
    .map((b) => switch (b) {
          NoteHeading() => '# ${b.text}',
          NoteTime(:final start) => '[${start.inSeconds}] ${b.text}',
          NoteBullet() => '• ${b.text}',
          NoteText(:final label) => label == null ? b.text : '*$label* ${b.text}',
        })
    .join('\n');

void main() {
  test('标题和第一个时间点、正文黏在一起时断开', () {
    expect(
      show('开场白。\n🕙 时间轴00:30 吃饭聊天\n06:15 2015年就开始投AI\n01:03:07 怎么休息？\n📡 嘉宾介绍张璐，投资人。'),
      '开场白。\n# 🕙 时间轴\n[30] 吃饭聊天\n[375] 2015年就开始投 AI\n[3787] 怎么休息？\n# 📡 嘉宾介绍\n张璐，投资人。',
    );
  });

  test('整条时间轴挤在一行时，逐个断开', () {
    expect(show('【你将听到】00:00:32 聊聊折腾00:17:01 王哥卤味00:26:43 最大遗憾'), '# 你将听到\n[32] 聊聊折腾\n[1021] 王哥卤味\n[1603] 最大遗憾');
    expect(show('(00:06:48) Act One: A story\n(00:30:07) Act Two: Another'),
        '[408] Act One: A story\n[1807] Act Two: Another');
  });

  test('正文里提到的时刻不当时间轴', () {
    expect(show('我们约在 12:30 见面，聊到 18:00 才散。'), '我们约在 12:30 见面，聊到 18:00 才散。');
    expect(show('00:30-02:10 开场\n02:10 正题'), '[30] 开场\n[130] 正题');
  });

  test('称呼、列表、分隔线、网址', () {
    expect(show('主持人：雨白\n———\n• 第一条\n- 第二条\n官网 https://a.cn/b中文\nhttps://a.cn'),
        '*主持人* 雨白\n• 第一条\n• 第二条\n官网 https://a.cn/b中文\nhttps://a.cn');
    expect(show(''), '');
  });

  test('没分段的长文按句子分段，字一个不少', () {
    final text = '这是一句大约二十个字左右的话，用来凑长度。' * 30;
    final blocks = parseShowNotes(text);
    expect(blocks.length, greaterThan(2));
    expect(blocks.map((b) => b.text).join(), text);
  });

  test('HTML 里的标题、列表各占一行', () {
    expect(plainText('<h2>时间轴</h2><ul><li>第一条</li><li><p>第二条</p></li></ul><div>完&#8212;&#x597d;</div>'),
        '时间轴\n• 第一条\n• 第二条\n完—好');
  });
}
