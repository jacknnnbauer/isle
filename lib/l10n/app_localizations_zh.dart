// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get home => '首页';

  @override
  String get library => '资料库';

  @override
  String get me => '我的';

  @override
  String get settings => '设置';

  @override
  String get search => '搜索';

  @override
  String get back => '返回';

  @override
  String get more => '更多';

  @override
  String get cancel => '取消';

  @override
  String get onboardingTitle => '把好声音，\n装进口袋。';

  @override
  String get onboardingBody => '精选节目、智能推荐、离线收听。先选几个你感兴趣的话题。';

  @override
  String get startListening => '开始收听';

  @override
  String get noSignUp => '无需注册，选好即可开始';

  @override
  String get discover => '发现';

  @override
  String get listen => '收听';

  @override
  String get continueListening => '继续收听';

  @override
  String get forYou => '为你推荐';

  @override
  String get seeAll => '查看全部';

  @override
  String get editorsPick => '编辑精选 · 本周';

  @override
  String get playCollection => '收听合集';

  @override
  String get charts => '热门榜单';

  @override
  String get fullCharts => '完整榜单';

  @override
  String get pickTitle => '三档节目，\n读懂城市的另一面';

  @override
  String get pickBody => '城市、空间与地方记忆：编辑部的周末收听清单。';

  @override
  String get loadingCharts => '正在加载榜单…';

  @override
  String get chartsFailed => '榜单没加载出来';

  @override
  String get latest => '最新';

  @override
  String get emptyHomeTitle => '这里还是空的';

  @override
  String get emptyHomeBody => '搜索你想听的节目，订阅后新单集会出现在这里。';

  @override
  String get searchHint => '节目、单集、主播';

  @override
  String get searchHintSimple => '节目、主播或 RSS 链接';

  @override
  String get addByRss => '粘贴 RSS 链接 / 导入 OPML';

  @override
  String get recentSearches => '最近搜索';

  @override
  String get hotSearches => '热门搜索';

  @override
  String get browseCategories => '按分类浏览';

  @override
  String get clear => '清除';

  @override
  String get remove => '删除';

  @override
  String get shows => '节目';

  @override
  String get episodes => '单集';

  @override
  String get hosts => '主播';

  @override
  String get searchEmptyHint => '输入节目名或主播搜索，\n也可以直接粘贴 RSS 链接。';

  @override
  String get subscribe => '订阅';

  @override
  String get subscribed => '已订阅';

  @override
  String get latestEpisode => '最新一集';

  @override
  String get expand => '展开简介';

  @override
  String get allEpisodes => '全部单集';

  @override
  String get notify => '新单集通知';

  @override
  String get share => '分享';

  @override
  String get download => '下载';

  @override
  String get addToQueue => '加入待播';

  @override
  String get about => '关于';

  @override
  String get similarShows => '相似节目';

  @override
  String get played => '已播完';

  @override
  String get downloaded => '已下载';

  @override
  String get newBadge => '新';

  @override
  String get tabSubscriptions => '订阅';

  @override
  String get tabDownloads => '下载';

  @override
  String get tabHistory => '历史';

  @override
  String get emptyDownloadsTitle => '还没有下载的单集';

  @override
  String get emptyDownloadsBody => '下载后可离线收听，通勤、飞行时也不怕断网。';

  @override
  String get emptyHistoryTitle => '还没有收听记录';

  @override
  String get emptyHistoryBody => '听过的单集会出现在这里，随时接着听。';

  @override
  String get interestTopics => '感兴趣的话题';

  @override
  String get interestTopicsBody => '首页「为你推荐」按这些话题来；一个都不选，就显示编辑推荐。';

  @override
  String topicsChosen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已选 $count 个',
      zero: '未选',
    );
    return '$_temp0';
  }

  @override
  String get goDiscover => '去发现节目';

  @override
  String get today => '今天';

  @override
  String get yesterday => '昨天';

  @override
  String get sort => '排序';

  @override
  String get add => '添加';

  @override
  String get recentlyUpdated => '最近更新';

  @override
  String get autoDownload => '自动下载新单集';

  @override
  String get autoDownloadSub => '仅 Wi‑Fi · 每个节目保留 3 集';

  @override
  String get autoDownloadShort => '自动下载';

  @override
  String get allListened => '已听完';

  @override
  String get noAudio => '没有音频';

  @override
  String get noAudioHint => '这个订阅源里只有文章，没有能播放的音频。';

  @override
  String get guest => '本机用户';

  @override
  String get signInSync => '登录同步';

  @override
  String get localOnly => '未登录 · 订阅与进度保存在本机';

  @override
  String get proUntil => '会员有效期至 [到期日期]';

  @override
  String get layoutMode => '界面模式';

  @override
  String get rich => '丰富模式';

  @override
  String get richSub => '推荐、精选、榜单一应俱全（默认）';

  @override
  String get simple => '简洁模式';

  @override
  String get simpleSub => '首页只有你的订阅，内容自己搜索添加';

  @override
  String get simpleShort => '简洁';

  @override
  String get richShort => '丰富';

  @override
  String get language => '语言';

  @override
  String get theme => '主题';

  @override
  String get playback => '播放';

  @override
  String get defaultSpeed => '默认倍速';

  @override
  String get autoplay => '连续播放';

  @override
  String get newEpisodeAlerts => '新单集通知';

  @override
  String get trimSilence => '跳过静音片段';

  @override
  String get general => '通用';

  @override
  String get downloadsStorage => '下载与存储';

  @override
  String get wifiOnly => '仅 Wi‑Fi';

  @override
  String get opml => '导入 / 导出 OPML';

  @override
  String get help => '帮助与反馈';

  @override
  String get signInToSync => '登录以同步订阅';

  @override
  String get tapToCycle => '点击右侧数值即可切换';

  @override
  String get offLong => '关闭';

  @override
  String get on => '开';

  @override
  String get off => '关';

  @override
  String get nowPlaying => '正在播放';

  @override
  String get chapters => '章节';

  @override
  String get speed => '播放速度';

  @override
  String get boosting => '2× 加速中';

  @override
  String get collapse => '收起播放器';

  @override
  String get expandPlayer => '展开播放器';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get back15 => '后退 15 秒';

  @override
  String get fwd30 => '快进 30 秒';

  @override
  String get longPressHint => '长按播放键可临时 2×';

  @override
  String get skipIntro => '跳过片头';

  @override
  String get sleepTimer => '睡眠定时';

  @override
  String get offline => '离线模式 · 仅显示已下载内容';

  @override
  String get networkError => '网络开小差了';

  @override
  String get retry => '重新加载';

  @override
  String get addByRssLink => '通过 RSS 链接添加';

  @override
  String get rssLinkHint => '粘贴播客的 RSS 地址';

  @override
  String get importOpml => '导入 OPML';

  @override
  String get importOpmlSub => '从其他播客 App 导出的订阅文件';

  @override
  String get exportOpml => '导出 OPML';

  @override
  String get exportOpmlSub => '把订阅带到其他播客 App';

  @override
  String get loadingFeed => '正在读取节目…';

  @override
  String get loadingOlder => '正在读取更早的单集…';

  @override
  String recentOnly(int n) {
    return '目前只能读到最近 $n 集。';
  }

  @override
  String get nothingToExport => '还没有可以导出的 RSS 订阅';

  @override
  String get errorOffline => '网络不可用，请稍后再试';

  @override
  String get errorNotFeed => '这个链接不是播客 RSS';

  @override
  String get errorNotOpml => '这个文件不是 OPML';

  @override
  String get searching => '正在搜索…';

  @override
  String get noResults => '没有找到相关节目';

  @override
  String get appName => '声屿';

  @override
  String episodeCount(int n) {
    return '$n 集';
  }

  @override
  String minutes(int m) {
    return '$m 分钟';
  }

  @override
  String remaining(int m) {
    return '剩余 $m 分钟';
  }

  @override
  String unplayed(int n) {
    return '$n 集未播';
  }

  @override
  String showsSummary(int shows, int unplayed) {
    return '$shows 个节目 · $unplayed 集未播';
  }

  @override
  String storageUsed(String size) {
    return '已用 $size';
  }

  @override
  String storageFree(String size) {
    return '设备剩余 $size';
  }

  @override
  String downloadsSummary(int eps, int mb) {
    return '共 $eps 集 · 占用 $mb MB';
  }

  @override
  String seconds(int n) {
    return '$n 秒';
  }

  @override
  String chaptersSummary(int n, int minutes) {
    return '$n 个章节 · $minutes 分钟';
  }

  @override
  String importing(int done, int total) {
    return '正在导入 $done/$total…';
  }

  @override
  String importResult(int ok, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '，$failed 个失败',
      zero: '',
    );
    return '已导入 $ok 个节目$_temp0';
  }

  @override
  String refreshFailed(int n) {
    return '有 $n 个节目刷新失败';
  }

  @override
  String get topicTech => '科技';

  @override
  String get topicBusiness => '商业';

  @override
  String get topicCulture => '人文';

  @override
  String get topicHistory => '历史';

  @override
  String get topicHealth => '健康';

  @override
  String get topicComedy => '喜剧';

  @override
  String get topicTravel => '旅行';

  @override
  String get topicPsychology => '心理';

  @override
  String get categoryAll => '全部';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get categoryTechSub => 'AI · 互联网 · 数码';

  @override
  String get categoryBusinessSub => '创业 · 投资 · 职场';

  @override
  String get categoryCultureSub => '读书 · 艺术 · 哲学';

  @override
  String get categoryHistorySub => '古代 · 近代 · 人物';

  @override
  String get categoryHealthSub => '冥想 · 睡眠 · 运动';

  @override
  String get categoryComedySub => '脱口秀 · 闲聊';

  @override
  String get weekdays => '周一,周二,周三,周四,周五,周六,周日';

  @override
  String monthDay(int month, int day, String monthName) {
    return '$month月$day日';
  }

  @override
  String yearMonthDay(int year, int month, int day, String monthName) {
    return '$year年$month月$day日';
  }

  @override
  String get monthNames => '1月,2月,3月,4月,5月,6月,7月,8月,9月,10月,11月,12月';

  @override
  String get signInTitle => '登录以同步订阅和收听进度';

  @override
  String get signInNote => '只同步订阅和收听进度。不登录也能正常使用。';

  @override
  String get signInApple => '通过 Apple 登录';

  @override
  String get signInGoogle => '通过 Google 登录';

  @override
  String get signInUnavailable => '登录服务暂未开通，数据会继续保存在本机';

  @override
  String get signInFailed => '登录失败，请稍后再试';

  @override
  String get signOut => '退出登录';

  @override
  String get signedOutNote => '已退出登录，订阅和进度仍保存在本机';

  @override
  String get signedIn => '已登录';

  @override
  String get syncing => '正在同步…';

  @override
  String get synced => '已同步';

  @override
  String get syncFailed => '同步失败，点此重试';

  @override
  String get sleepEndOfEpisode => '本集结束';

  @override
  String get noChapters => '这一集没有章节信息';

  @override
  String get deleteDownloadTitle => '删除下载？';

  @override
  String deleteDownloadBody(String title) {
    return '「$title」会从本机删除，之后仍可在线收听。';
  }

  @override
  String get delete => '删除';

  @override
  String get cancelDownload => '取消下载';

  @override
  String get downloadFailed => '下载失败，点按重试';

  @override
  String downloadingPercent(int percent) {
    return '下载中 $percent%';
  }

  @override
  String get waitingDownload => '等待下载';

  @override
  String get markPlayed => '标记为已听';

  @override
  String get markUnplayed => '标记为未听';

  @override
  String get goToShow => '查看节目';

  @override
  String get removeDownload => '删除下载';

  @override
  String get copyRss => '复制 RSS 链接';

  @override
  String get rssCopied => '已复制 RSS 链接';

  @override
  String get refreshShow => '刷新节目';

  @override
  String get markAllPlayed => '全部标为已听';

  @override
  String get unsubscribe => '取消订阅';

  @override
  String get sleepOff => '关闭';

  @override
  String sleepMinutes(int n) {
    return '$n 分钟';
  }

  @override
  String get upNext => '待播';

  @override
  String get addedToQueue => '已加入待播';

  @override
  String get removeFromQueue => '移出待播';

  @override
  String get sortRecent => '最近更新';

  @override
  String get sortTitle => '名称';

  @override
  String get sortUnplayed => '未听最多';

  @override
  String topInCategory(String category) {
    return '$category热门';
  }

  @override
  String get noShowsInCategory => '这个分类下还没有节目';

  @override
  String get showNotes => '单集简介';

  @override
  String get noShowNotes => '这一集没有简介';

  @override
  String get loadingCollection => '正在读取合集里的节目…';

  @override
  String get collectionFailed => '合集里的节目都没读取到';

  @override
  String appVersion(String version) {
    return '版本 $version';
  }

  @override
  String get faq1q => '怎么订阅不在搜索结果里的节目？';

  @override
  String get faq1a =>
      '在资料库右上角点「+」，选「通过 RSS 链接添加」，粘贴节目的 RSS 地址即可。也可以直接把 RSS 链接粘贴到搜索框。';

  @override
  String get faq2q => '怎么从其他播客 App 搬过来？';

  @override
  String get faq2a => '在原来的 App 里导出 OPML 文件，然后在「我的 → 导入 / 导出 OPML」里导入。';

  @override
  String get faq3q => '没有网络时能听吗？';

  @override
  String get faq3a => '点单集旁的下载按钮，或在设置里打开自动下载（仅 Wi‑Fi）。已下载的单集在资料库的「下载」里。';

  @override
  String get faq4q => '换手机后订阅和进度还在吗？';

  @override
  String get faq4a => '用 Apple 或 Google 账号登录后，订阅和收听进度会自动同步；没登录时只保存在本机。';

  @override
  String get faq5q => '「待播」是什么？';

  @override
  String get faq5a =>
      '在单集旁点「加入待播」，当前这集播完会接着按顺序放，放过的自动移出。排了内容时，资料库「订阅」页最上面会显示待播列表。';

  @override
  String get filterUnplayed => '未播';

  @override
  String get sortNewest => '最新';

  @override
  String get sortOldest => '最早';

  @override
  String get version => '版本';

  @override
  String get backAgainToExit => '再滑一次退出';

  @override
  String get lookStyle => '外观风格';

  @override
  String get lookBlock => '色块';

  @override
  String get lookClassic => '经典';

  @override
  String get desktopLayout => '窗口布局';

  @override
  String get layoutColumns => '三栏';

  @override
  String get layoutTopBar => '顶栏';

  @override
  String get layoutBoard => '一屏';

  @override
  String get miniPlayer => '迷你小窗';

  @override
  String get windowMinimize => '最小化';

  @override
  String get windowMaximize => '最大化';

  @override
  String get windowRestore => '还原窗口';

  @override
  String get windowClose => '关闭';

  @override
  String get nothingPlaying => '还没有在播放';

  @override
  String get nothingPlayingHint => '点任何一集的播放键，就会出现在这里。';

  @override
  String listenedHours(int n) {
    return '今年 $n 小时';
  }

  @override
  String listenedMinutes(int n) {
    return '今年 $n 分钟';
  }

  @override
  String get greetMorning => '早上\n听什么';

  @override
  String get greetDay => '今天\n听什么';

  @override
  String get greetNight => '今晚\n听什么';

  @override
  String get pickTopicsTitle => '你平时\n爱听什么？';

  @override
  String get pickTopicsBody => '选几个感兴趣的话题';
}
