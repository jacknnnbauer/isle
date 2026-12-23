import 'package:flutter/painting.dart';

import 'artwork.dart';
import 'models.dart';

/// 示例数据：接入 RSS / 搜索接口后替换。
const sampleShows = <Show>[
  Show(
    id: 'slow',
    title: '慢变量',
    author: '林一 · 独立制作',
    category: '科技与社会',
    schedule: '每周四更新',
    description: '那些缓慢、却决定长期走向的力量。每周一期，和研究者、工程师与写作者聊技术如何悄悄改变我们的注意力、工作与生活方式。',
    coverBg: Color(0xFF22303C),
    coverFg: Color(0xFFE9B872),
    circleAt: Alignment(0.82, -0.82),
    episodeCount: 128,
  ),
  Show(
    id: 'lib',
    title: '午夜图书馆',
    author: '午后书房',
    category: '人文',
    schedule: '今日更新',
    description: '每期重读一本书，聊书里的人和书外的世界。',
    coverBg: Color(0xFFE7DDCF),
    coverFg: Color(0xFF7A3E2E),
    circleAt: Alignment(-0.85, -0.85),
    episodeCount: 64,
  ),
  Show(
    id: 'edge',
    title: '边界实验室',
    author: '边界小组',
    category: '科技',
    schedule: '每周二',
    description: '前沿科技的边界在哪里，我们去现场看看。',
    coverBg: Color(0xFF3E5C4B),
    coverFg: Color(0xFFD9E4C8),
    circleAt: Alignment(1.0, -0.1),
    episodeCount: 42,
  ),
  Show(
    id: 'bar',
    title: '商业小酒馆',
    author: '小酒馆',
    category: '商业',
    schedule: '每周三更新',
    description: '一杯酒的时间，拆一个商业案例。',
    coverBg: Color(0xFFC9461A),
    coverFg: Color(0xFFFBEDE6),
    circleAt: Alignment(0.75, -1.0),
    episodeCount: 156,
  ),
  Show(
    id: 'breath',
    title: '深呼吸',
    author: '慢呼吸工作室',
    category: '健康',
    schedule: '每日',
    description: '每天十分钟，冥想、睡眠与身体扫描。',
    coverBg: Color(0xFFDDE6E1),
    coverFg: Color(0xFF2F5D50),
    circleAt: Alignment(0.7, -0.7),
    episodeCount: 320,
  ),
  Show(
    id: 'city',
    title: '城市漫游者',
    author: '漫游者',
    category: '旅行',
    schedule: '新上线',
    description: '用耳朵逛一座城市。',
    coverBg: Color(0xFF5B4B8A),
    coverFg: Color(0xFFEDE7FA),
    circleAt: Alignment(0.85, -0.85),
    episodeCount: 6,
  ),
  Show(
    id: 'echo',
    title: '旧时光的回响',
    author: '回响工作室',
    category: '历史',
    schedule: '双周更',
    description: '从一件旧物、一段日常，走进过去的人怎么生活。',
    coverBg: Color(0xFFB9C3D6),
    coverFg: Color(0xFF22303C),
    circleAt: Alignment(0.2, -1.0),
    episodeCount: 58,
  ),
  Show(
    id: 'joke',
    title: '冷笑话研究所',
    author: '研究所所长',
    category: '喜剧',
    schedule: '每周五',
    description: '认真研究不好笑的笑话。',
    coverBg: Color(0xFFF2D16B),
    coverFg: Color(0xFF3A2E14),
    circleAt: Alignment(-0.9, 0.0),
    episodeCount: 87,
  ),
];

const _chapters = <Chapter>[
  Chapter(Duration.zero, '开场：一个无聊的周日下午'),
  Chapter(Duration(minutes: 6, seconds: 40), '默认模式网络是什么'),
  Chapter(Duration(minutes: 16, seconds: 35), '发呆时大脑在做什么'),
  Chapter(Duration(minutes: 28, seconds: 45), '手机如何占据了空白时间'),
  Chapter(Duration(minutes: 37, seconds: 35), '无聊与创造力的关系'),
  Chapter(Duration(minutes: 45, seconds: 20), '给自己留白的五个练习'),
];

/// 示例音频：SoundHelix 公开的测试音乐（每段约 6 分钟），仅用于开发调试。
/// 真实时长以播放器读到的为准；接入 RSS 后换成单集自己的 enclosure 地址。
const _demoAudio = 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-';

const sampleEpisodes = <Episode>[
  Episode(
    id: 'slow-129',
    audioUrl: '${_demoAudio}1.mp3',
    showId: 'slow',
    number: 'E129',
    title: '当工作变成一种“表演”',
    summary: '为什么我们越来越忙，却越来越难说清自己做了什么？聊聊“可见性劳动”和它的代价。',
    dateLabel: '10月2日',
    duration: Duration(minutes: 52),
    isNew: true,
  ),
  Episode(
    id: 'slow-128',
    audioUrl: '${_demoAudio}2.mp3',
    showId: 'slow',
    number: 'E128',
    title: '无聊的价值：大脑为什么需要空白',
    summary: '神经科学研究者谈默认模式网络，以及刷手机如何挤占了发呆的时间。',
    dateLabel: '9月25日',
    duration: Duration(minutes: 55, seconds: 20),
    listened: Duration(minutes: 23, seconds: 10),
    chapters: _chapters,
    playedOn: '今天',
  ),
  Episode(
    id: 'slow-127',
    audioUrl: '${_demoAudio}3.mp3',
    showId: 'slow',
    number: 'E127',
    title: '一座城市的算法',
    summary: '从红绿灯到外卖调度，城市是怎样被看不见的规则塑造的。',
    dateLabel: '9月18日',
    duration: Duration(minutes: 47),
    sizeMb: 52,
  ),
  Episode(
    id: 'slow-126',
    audioUrl: '${_demoAudio}4.mp3',
    showId: 'slow',
    number: 'E126',
    title: '慢工具：为什么我回到了纸笔',
    summary: '三位写作者分享他们“降级”工具的实验，以及意外的收获。',
    dateLabel: '9月11日',
    duration: Duration(minutes: 49),
    listened: Duration(minutes: 49),
    playedOn: '昨天',
  ),
  Episode(
    id: 'breath-1',
    audioUrl: '${_demoAudio}5.mp3',
    showId: 'breath',
    number: '',
    title: '十分钟身体扫描练习',
    summary: '躺下，从脚尖开始。',
    dateLabel: '今天',
    duration: Duration(minutes: 11),
  ),
  Episode(
    id: 'lib-1',
    audioUrl: '${_demoAudio}6.mp3',
    showId: 'lib',
    number: '',
    title: '重读《看不见的城市》',
    summary: '卡尔维诺笔下的五十五座城市。',
    dateLabel: '9月30日',
    duration: Duration(minutes: 64),
    sizeMb: 74,
  ),
  Episode(
    id: 'breath-0',
    audioUrl: '${_demoAudio}7.mp3',
    showId: 'breath',
    number: '',
    title: '入睡前的呼吸节奏',
    summary: '4-7-8 呼吸法，帮你慢慢沉下来。',
    dateLabel: '9月29日',
    duration: Duration(minutes: 15),
    listened: Duration(minutes: 15),
    sizeMb: 41,
    playedOn: '今天',
  ),
  Episode(
    id: 'edge-1',
    audioUrl: '${_demoAudio}8.mp3',
    showId: 'edge',
    number: '',
    title: '机器学会“看见”之后',
    summary: '计算机视觉走出实验室的十年。',
    dateLabel: '9月30日',
    duration: Duration(minutes: 58),
    sizeMb: 68,
  ),
  Episode(
    id: 'bar-1',
    audioUrl: '${_demoAudio}9.mp3',
    showId: 'bar',
    number: '',
    title: '一家小面馆的定价学问',
    summary: '一碗面卖多少钱，背后是一整套生意。',
    dateLabel: '2 天前',
    duration: Duration(minutes: 41),
    isNew: true,
  ),
  Episode(
    id: 'echo-1',
    audioUrl: '${_demoAudio}10.mp3',
    showId: 'echo',
    number: '',
    title: '宋朝人的一天',
    summary: '从早市到夜市，跟着一位汴京市民过一天。',
    dateLabel: '9月27日',
    duration: Duration(minutes: 56),
    listened: Duration(minutes: 38),
    playedOn: '昨天',
  ),
  Episode(
    id: 'joke-1',
    audioUrl: '${_demoAudio}11.mp3',
    showId: 'joke',
    number: '',
    title: '冷场的艺术',
    summary: '为什么有些笑话越冷越好笑。',
    dateLabel: '9月26日',
    duration: Duration(minutes: 47),
    listened: Duration(minutes: 7),
    playedOn: '昨天',
  ),
];

/// 示例数据开关：虚构节目 / 单集 / 测试音频。
/// 正式运行为 false——中英文首页都用真实播客，资料库和「继续收听」不出现示例；
/// 自动测试里打开（test/flutter_test_config.dart），界面测试用它们，不用联网。
bool showDemoContent = false;

/// RSS 订阅源里的节目，由 FeedsNotifier（state/feeds.dart）在订阅源变化时同步进来，
/// 让各页面沿用 showById 查节目。页面通过监听 episodesProvider / showsProvider 获得刷新。
final _rssShows = <String, Show>{};

void registerRssShows(Iterable<Show> shows) {
  _rssShows
    ..clear()
    ..addEntries(shows.map((s) => MapEntry(s.id, s)));
}

/// 点开了、但 RSS 还在读取中的节目（搜索结果 / 榜单 / 推荐带来的名字、封面）。
/// 节目页先用它把头部画出来，读取完成后 _rssShows 里的完整信息优先。
final _previewShows = <String, Show>{};

void registerPreviewShow(Show show) => _previewShows[show.id] = show;

/// 这个节目已知的 Apple 封面（来自推荐 / 榜单 / 搜索，或上次读取时保留的）；没有为 null。
String? knownAppleArtwork(String id) {
  for (final url in [_rssShows[id]?.imageUrl, _previewShows[id]?.imageUrl]) {
    if (isAppleArtwork(url)) return url;
  }
  return null;
}

/// 这个节目已知的 Apple 节目 id；没有为 null。
String? knownAppleId(String id) => _previewShows[id]?.appleId ?? _rssShows[id]?.appleId;

Show showById(String id) =>
    _rssShows[id] ?? _previewShows[id] ?? sampleShows.firstWhere((s) => s.id == id, orElse: () => sampleShows.first);

List<Episode> episodesOf(String showId) => sampleEpisodes.where((e) => e.showId == showId).toList();
