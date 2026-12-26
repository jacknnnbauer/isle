import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh')
  ];

  /// No description provided for @home.
  ///
  /// In zh, this message translates to:
  /// **'首页'**
  String get home;

  /// No description provided for @library.
  ///
  /// In zh, this message translates to:
  /// **'资料库'**
  String get library;

  /// No description provided for @me.
  ///
  /// In zh, this message translates to:
  /// **'我的'**
  String get me;

  /// No description provided for @settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings;

  /// No description provided for @search.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get search;

  /// No description provided for @back.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get back;

  /// No description provided for @more.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get more;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @onboardingTitle.
  ///
  /// In zh, this message translates to:
  /// **'把好声音，\n装进口袋。'**
  String get onboardingTitle;

  /// No description provided for @onboardingBody.
  ///
  /// In zh, this message translates to:
  /// **'精选节目、智能推荐、离线收听。先选几个你感兴趣的话题。'**
  String get onboardingBody;

  /// No description provided for @startListening.
  ///
  /// In zh, this message translates to:
  /// **'开始收听'**
  String get startListening;

  /// No description provided for @noSignUp.
  ///
  /// In zh, this message translates to:
  /// **'无需注册，选好即可开始'**
  String get noSignUp;

  /// No description provided for @discover.
  ///
  /// In zh, this message translates to:
  /// **'发现'**
  String get discover;

  /// No description provided for @listen.
  ///
  /// In zh, this message translates to:
  /// **'收听'**
  String get listen;

  /// No description provided for @continueListening.
  ///
  /// In zh, this message translates to:
  /// **'继续收听'**
  String get continueListening;

  /// No description provided for @forYou.
  ///
  /// In zh, this message translates to:
  /// **'为你推荐'**
  String get forYou;

  /// No description provided for @seeAll.
  ///
  /// In zh, this message translates to:
  /// **'查看全部'**
  String get seeAll;

  /// No description provided for @editorsPick.
  ///
  /// In zh, this message translates to:
  /// **'编辑精选 · 本周'**
  String get editorsPick;

  /// No description provided for @playCollection.
  ///
  /// In zh, this message translates to:
  /// **'收听合集'**
  String get playCollection;

  /// No description provided for @charts.
  ///
  /// In zh, this message translates to:
  /// **'热门榜单'**
  String get charts;

  /// No description provided for @fullCharts.
  ///
  /// In zh, this message translates to:
  /// **'完整榜单'**
  String get fullCharts;

  /// No description provided for @pickTitle.
  ///
  /// In zh, this message translates to:
  /// **'三档节目，\n读懂城市的另一面'**
  String get pickTitle;

  /// No description provided for @pickBody.
  ///
  /// In zh, this message translates to:
  /// **'城市、空间与地方记忆：编辑部的周末收听清单。'**
  String get pickBody;

  /// No description provided for @loadingCharts.
  ///
  /// In zh, this message translates to:
  /// **'正在加载榜单…'**
  String get loadingCharts;

  /// No description provided for @chartsFailed.
  ///
  /// In zh, this message translates to:
  /// **'榜单没加载出来'**
  String get chartsFailed;

  /// No description provided for @latest.
  ///
  /// In zh, this message translates to:
  /// **'最新'**
  String get latest;

  /// No description provided for @emptyHomeTitle.
  ///
  /// In zh, this message translates to:
  /// **'这里还是空的'**
  String get emptyHomeTitle;

  /// No description provided for @emptyHomeBody.
  ///
  /// In zh, this message translates to:
  /// **'搜索你想听的节目，订阅后新单集会出现在这里。'**
  String get emptyHomeBody;

  /// No description provided for @searchHint.
  ///
  /// In zh, this message translates to:
  /// **'节目、单集、主播'**
  String get searchHint;

  /// No description provided for @searchHintSimple.
  ///
  /// In zh, this message translates to:
  /// **'节目、主播或 RSS 链接'**
  String get searchHintSimple;

  /// No description provided for @addByRss.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 RSS 链接 / 导入 OPML'**
  String get addByRss;

  /// No description provided for @recentSearches.
  ///
  /// In zh, this message translates to:
  /// **'最近搜索'**
  String get recentSearches;

  /// No description provided for @hotSearches.
  ///
  /// In zh, this message translates to:
  /// **'热门搜索'**
  String get hotSearches;

  /// No description provided for @browseCategories.
  ///
  /// In zh, this message translates to:
  /// **'按分类浏览'**
  String get browseCategories;

  /// No description provided for @clear.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get clear;

  /// No description provided for @remove.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get remove;

  /// No description provided for @shows.
  ///
  /// In zh, this message translates to:
  /// **'节目'**
  String get shows;

  /// No description provided for @episodes.
  ///
  /// In zh, this message translates to:
  /// **'单集'**
  String get episodes;

  /// No description provided for @hosts.
  ///
  /// In zh, this message translates to:
  /// **'主播'**
  String get hosts;

  /// No description provided for @searchEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'输入节目名或主播搜索，\n也可以直接粘贴 RSS 链接。'**
  String get searchEmptyHint;

  /// No description provided for @subscribe.
  ///
  /// In zh, this message translates to:
  /// **'订阅'**
  String get subscribe;

  /// No description provided for @subscribed.
  ///
  /// In zh, this message translates to:
  /// **'已订阅'**
  String get subscribed;

  /// No description provided for @latestEpisode.
  ///
  /// In zh, this message translates to:
  /// **'最新一集'**
  String get latestEpisode;

  /// No description provided for @expand.
  ///
  /// In zh, this message translates to:
  /// **'展开简介'**
  String get expand;

  /// No description provided for @allEpisodes.
  ///
  /// In zh, this message translates to:
  /// **'全部单集'**
  String get allEpisodes;

  /// No description provided for @notify.
  ///
  /// In zh, this message translates to:
  /// **'新单集通知'**
  String get notify;

  /// No description provided for @share.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get share;

  /// No description provided for @download.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get download;

  /// No description provided for @addToQueue.
  ///
  /// In zh, this message translates to:
  /// **'加入待播'**
  String get addToQueue;

  /// No description provided for @about.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get about;

  /// No description provided for @similarShows.
  ///
  /// In zh, this message translates to:
  /// **'相似节目'**
  String get similarShows;

  /// No description provided for @played.
  ///
  /// In zh, this message translates to:
  /// **'已播完'**
  String get played;

  /// No description provided for @downloaded.
  ///
  /// In zh, this message translates to:
  /// **'已下载'**
  String get downloaded;

  /// No description provided for @newBadge.
  ///
  /// In zh, this message translates to:
  /// **'新'**
  String get newBadge;

  /// No description provided for @tabSubscriptions.
  ///
  /// In zh, this message translates to:
  /// **'订阅'**
  String get tabSubscriptions;

  /// No description provided for @tabDownloads.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get tabDownloads;

  /// No description provided for @tabHistory.
  ///
  /// In zh, this message translates to:
  /// **'历史'**
  String get tabHistory;

  /// No description provided for @emptyDownloadsTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有下载的单集'**
  String get emptyDownloadsTitle;

  /// No description provided for @emptyDownloadsBody.
  ///
  /// In zh, this message translates to:
  /// **'下载后可离线收听，通勤、飞行时也不怕断网。'**
  String get emptyDownloadsBody;

  /// No description provided for @emptyHistoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有收听记录'**
  String get emptyHistoryTitle;

  /// No description provided for @emptyHistoryBody.
  ///
  /// In zh, this message translates to:
  /// **'听过的单集会出现在这里，随时接着听。'**
  String get emptyHistoryBody;

  /// No description provided for @interestTopics.
  ///
  /// In zh, this message translates to:
  /// **'感兴趣的话题'**
  String get interestTopics;

  /// No description provided for @interestTopicsBody.
  ///
  /// In zh, this message translates to:
  /// **'首页「为你推荐」按这些话题来；一个都不选，就显示编辑推荐。'**
  String get interestTopicsBody;

  /// No description provided for @topicsChosen.
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =0{未选} other{已选 {count} 个}}'**
  String topicsChosen(int count);

  /// No description provided for @goDiscover.
  ///
  /// In zh, this message translates to:
  /// **'去发现节目'**
  String get goDiscover;

  /// No description provided for @today.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In zh, this message translates to:
  /// **'昨天'**
  String get yesterday;

  /// No description provided for @sort.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get sort;

  /// No description provided for @add.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get add;

  /// No description provided for @recentlyUpdated.
  ///
  /// In zh, this message translates to:
  /// **'最近更新'**
  String get recentlyUpdated;

  /// No description provided for @autoDownload.
  ///
  /// In zh, this message translates to:
  /// **'自动下载新单集'**
  String get autoDownload;

  /// No description provided for @autoDownloadSub.
  ///
  /// In zh, this message translates to:
  /// **'仅 Wi‑Fi · 每个节目保留 3 集'**
  String get autoDownloadSub;

  /// No description provided for @autoDownloadShort.
  ///
  /// In zh, this message translates to:
  /// **'自动下载'**
  String get autoDownloadShort;

  /// No description provided for @allListened.
  ///
  /// In zh, this message translates to:
  /// **'已听完'**
  String get allListened;

  /// No description provided for @noAudio.
  ///
  /// In zh, this message translates to:
  /// **'没有音频'**
  String get noAudio;

  /// No description provided for @noAudioHint.
  ///
  /// In zh, this message translates to:
  /// **'这个订阅源里只有文章，没有能播放的音频。'**
  String get noAudioHint;

  /// No description provided for @guest.
  ///
  /// In zh, this message translates to:
  /// **'本机用户'**
  String get guest;

  /// No description provided for @signInSync.
  ///
  /// In zh, this message translates to:
  /// **'登录同步'**
  String get signInSync;

  /// No description provided for @localOnly.
  ///
  /// In zh, this message translates to:
  /// **'未登录 · 订阅与进度保存在本机'**
  String get localOnly;

  /// No description provided for @proUntil.
  ///
  /// In zh, this message translates to:
  /// **'会员有效期至 [到期日期]'**
  String get proUntil;

  /// No description provided for @layoutMode.
  ///
  /// In zh, this message translates to:
  /// **'界面模式'**
  String get layoutMode;

  /// No description provided for @rich.
  ///
  /// In zh, this message translates to:
  /// **'丰富模式'**
  String get rich;

  /// No description provided for @richSub.
  ///
  /// In zh, this message translates to:
  /// **'推荐、精选、榜单一应俱全（默认）'**
  String get richSub;

  /// No description provided for @simple.
  ///
  /// In zh, this message translates to:
  /// **'简洁模式'**
  String get simple;

  /// No description provided for @simpleSub.
  ///
  /// In zh, this message translates to:
  /// **'首页只有你的订阅，内容自己搜索添加'**
  String get simpleSub;

  /// No description provided for @simpleShort.
  ///
  /// In zh, this message translates to:
  /// **'简洁'**
  String get simpleShort;

  /// No description provided for @richShort.
  ///
  /// In zh, this message translates to:
  /// **'丰富'**
  String get richShort;

  /// No description provided for @language.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get theme;

  /// No description provided for @playback.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get playback;

  /// No description provided for @defaultSpeed.
  ///
  /// In zh, this message translates to:
  /// **'默认倍速'**
  String get defaultSpeed;

  /// No description provided for @autoplay.
  ///
  /// In zh, this message translates to:
  /// **'连续播放'**
  String get autoplay;

  /// No description provided for @newEpisodeAlerts.
  ///
  /// In zh, this message translates to:
  /// **'新单集通知'**
  String get newEpisodeAlerts;

  /// No description provided for @trimSilence.
  ///
  /// In zh, this message translates to:
  /// **'跳过静音片段'**
  String get trimSilence;

  /// No description provided for @general.
  ///
  /// In zh, this message translates to:
  /// **'通用'**
  String get general;

  /// No description provided for @downloadsStorage.
  ///
  /// In zh, this message translates to:
  /// **'下载与存储'**
  String get downloadsStorage;

  /// No description provided for @wifiOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅 Wi‑Fi'**
  String get wifiOnly;

  /// No description provided for @opml.
  ///
  /// In zh, this message translates to:
  /// **'导入 / 导出 OPML'**
  String get opml;

  /// No description provided for @help.
  ///
  /// In zh, this message translates to:
  /// **'帮助与反馈'**
  String get help;

  /// No description provided for @signInToSync.
  ///
  /// In zh, this message translates to:
  /// **'登录以同步订阅'**
  String get signInToSync;

  /// No description provided for @tapToCycle.
  ///
  /// In zh, this message translates to:
  /// **'点击右侧数值即可切换'**
  String get tapToCycle;

  /// No description provided for @offLong.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get offLong;

  /// No description provided for @on.
  ///
  /// In zh, this message translates to:
  /// **'开'**
  String get on;

  /// No description provided for @off.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get off;

  /// No description provided for @nowPlaying.
  ///
  /// In zh, this message translates to:
  /// **'正在播放'**
  String get nowPlaying;

  /// No description provided for @chapters.
  ///
  /// In zh, this message translates to:
  /// **'章节'**
  String get chapters;

  /// No description provided for @speed.
  ///
  /// In zh, this message translates to:
  /// **'播放速度'**
  String get speed;

  /// No description provided for @boosting.
  ///
  /// In zh, this message translates to:
  /// **'2× 加速中'**
  String get boosting;

  /// No description provided for @collapse.
  ///
  /// In zh, this message translates to:
  /// **'收起播放器'**
  String get collapse;

  /// No description provided for @expandPlayer.
  ///
  /// In zh, this message translates to:
  /// **'展开播放器'**
  String get expandPlayer;

  /// No description provided for @play.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get pause;

  /// No description provided for @back15.
  ///
  /// In zh, this message translates to:
  /// **'后退 15 秒'**
  String get back15;

  /// No description provided for @fwd30.
  ///
  /// In zh, this message translates to:
  /// **'快进 30 秒'**
  String get fwd30;

  /// No description provided for @longPressHint.
  ///
  /// In zh, this message translates to:
  /// **'长按播放键可临时 2×'**
  String get longPressHint;

  /// No description provided for @skipIntro.
  ///
  /// In zh, this message translates to:
  /// **'跳过片头'**
  String get skipIntro;

  /// No description provided for @sleepTimer.
  ///
  /// In zh, this message translates to:
  /// **'睡眠定时'**
  String get sleepTimer;

  /// No description provided for @offline.
  ///
  /// In zh, this message translates to:
  /// **'离线模式 · 仅显示已下载内容'**
  String get offline;

  /// No description provided for @networkError.
  ///
  /// In zh, this message translates to:
  /// **'网络开小差了'**
  String get networkError;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重新加载'**
  String get retry;

  /// No description provided for @addByRssLink.
  ///
  /// In zh, this message translates to:
  /// **'通过 RSS 链接添加'**
  String get addByRssLink;

  /// No description provided for @rssLinkHint.
  ///
  /// In zh, this message translates to:
  /// **'粘贴播客的 RSS 地址'**
  String get rssLinkHint;

  /// No description provided for @importOpml.
  ///
  /// In zh, this message translates to:
  /// **'导入 OPML'**
  String get importOpml;

  /// No description provided for @importOpmlSub.
  ///
  /// In zh, this message translates to:
  /// **'从其他播客 App 导出的订阅文件'**
  String get importOpmlSub;

  /// No description provided for @exportOpml.
  ///
  /// In zh, this message translates to:
  /// **'导出 OPML'**
  String get exportOpml;

  /// No description provided for @exportOpmlSub.
  ///
  /// In zh, this message translates to:
  /// **'把订阅带到其他播客 App'**
  String get exportOpmlSub;

  /// No description provided for @loadingFeed.
  ///
  /// In zh, this message translates to:
  /// **'正在读取节目…'**
  String get loadingFeed;

  /// No description provided for @loadingOlder.
  ///
  /// In zh, this message translates to:
  /// **'正在读取更早的单集…'**
  String get loadingOlder;

  /// No description provided for @recentOnly.
  ///
  /// In zh, this message translates to:
  /// **'目前只能读到最近 {n} 集。'**
  String recentOnly(int n);

  /// No description provided for @nothingToExport.
  ///
  /// In zh, this message translates to:
  /// **'还没有可以导出的 RSS 订阅'**
  String get nothingToExport;

  /// No description provided for @errorOffline.
  ///
  /// In zh, this message translates to:
  /// **'网络不可用，请稍后再试'**
  String get errorOffline;

  /// No description provided for @errorNotFeed.
  ///
  /// In zh, this message translates to:
  /// **'这个链接不是播客 RSS'**
  String get errorNotFeed;

  /// No description provided for @errorNotOpml.
  ///
  /// In zh, this message translates to:
  /// **'这个文件不是 OPML'**
  String get errorNotOpml;

  /// No description provided for @searching.
  ///
  /// In zh, this message translates to:
  /// **'正在搜索…'**
  String get searching;

  /// No description provided for @noResults.
  ///
  /// In zh, this message translates to:
  /// **'没有找到相关节目'**
  String get noResults;

  /// 应用名，引导页 logo 旁与窗口标题
  ///
  /// In zh, this message translates to:
  /// **'声屿'**
  String get appName;

  /// No description provided for @episodeCount.
  ///
  /// In zh, this message translates to:
  /// **'{n} 集'**
  String episodeCount(int n);

  /// No description provided for @minutes.
  ///
  /// In zh, this message translates to:
  /// **'{m} 分钟'**
  String minutes(int m);

  /// No description provided for @remaining.
  ///
  /// In zh, this message translates to:
  /// **'剩余 {m} 分钟'**
  String remaining(int m);

  /// No description provided for @unplayed.
  ///
  /// In zh, this message translates to:
  /// **'{n} 集未播'**
  String unplayed(int n);

  /// No description provided for @showsSummary.
  ///
  /// In zh, this message translates to:
  /// **'{shows} 个节目 · {unplayed} 集未播'**
  String showsSummary(int shows, int unplayed);

  /// No description provided for @storageUsed.
  ///
  /// In zh, this message translates to:
  /// **'已用 {size}'**
  String storageUsed(String size);

  /// No description provided for @storageFree.
  ///
  /// In zh, this message translates to:
  /// **'设备剩余 {size}'**
  String storageFree(String size);

  /// No description provided for @downloadsSummary.
  ///
  /// In zh, this message translates to:
  /// **'共 {eps} 集 · 占用 {mb} MB'**
  String downloadsSummary(int eps, int mb);

  /// No description provided for @seconds.
  ///
  /// In zh, this message translates to:
  /// **'{n} 秒'**
  String seconds(int n);

  /// No description provided for @chaptersSummary.
  ///
  /// In zh, this message translates to:
  /// **'{n} 个章节 · {minutes} 分钟'**
  String chaptersSummary(int n, int minutes);

  /// No description provided for @importing.
  ///
  /// In zh, this message translates to:
  /// **'正在导入 {done}/{total}…'**
  String importing(int done, int total);

  /// No description provided for @importResult.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {ok} 个节目{failed, plural, =0{} other{，{failed} 个失败}}'**
  String importResult(int ok, int failed);

  /// No description provided for @refreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'有 {n} 个节目刷新失败'**
  String refreshFailed(int n);

  /// No description provided for @topicTech.
  ///
  /// In zh, this message translates to:
  /// **'科技'**
  String get topicTech;

  /// No description provided for @topicBusiness.
  ///
  /// In zh, this message translates to:
  /// **'商业'**
  String get topicBusiness;

  /// No description provided for @topicCulture.
  ///
  /// In zh, this message translates to:
  /// **'人文'**
  String get topicCulture;

  /// No description provided for @topicHistory.
  ///
  /// In zh, this message translates to:
  /// **'历史'**
  String get topicHistory;

  /// No description provided for @topicHealth.
  ///
  /// In zh, this message translates to:
  /// **'健康'**
  String get topicHealth;

  /// No description provided for @topicComedy.
  ///
  /// In zh, this message translates to:
  /// **'喜剧'**
  String get topicComedy;

  /// No description provided for @topicTravel.
  ///
  /// In zh, this message translates to:
  /// **'旅行'**
  String get topicTravel;

  /// No description provided for @topicPsychology.
  ///
  /// In zh, this message translates to:
  /// **'心理'**
  String get topicPsychology;

  /// No description provided for @categoryAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get categoryAll;

  /// No description provided for @themeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get themeSystem;

  /// No description provided for @categoryTechSub.
  ///
  /// In zh, this message translates to:
  /// **'AI · 互联网 · 数码'**
  String get categoryTechSub;

  /// No description provided for @categoryBusinessSub.
  ///
  /// In zh, this message translates to:
  /// **'创业 · 投资 · 职场'**
  String get categoryBusinessSub;

  /// No description provided for @categoryCultureSub.
  ///
  /// In zh, this message translates to:
  /// **'读书 · 艺术 · 哲学'**
  String get categoryCultureSub;

  /// No description provided for @categoryHistorySub.
  ///
  /// In zh, this message translates to:
  /// **'古代 · 近代 · 人物'**
  String get categoryHistorySub;

  /// No description provided for @categoryHealthSub.
  ///
  /// In zh, this message translates to:
  /// **'冥想 · 睡眠 · 运动'**
  String get categoryHealthSub;

  /// No description provided for @categoryComedySub.
  ///
  /// In zh, this message translates to:
  /// **'脱口秀 · 闲聊'**
  String get categoryComedySub;

  /// 逗号分隔的 7 个星期简称，周一在前
  ///
  /// In zh, this message translates to:
  /// **'周一,周二,周三,周四,周五,周六,周日'**
  String get weekdays;

  /// 不带年份的日期；中文用 month，英文用 monthName
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日'**
  String monthDay(int month, int day, String monthName);

  /// No description provided for @yearMonthDay.
  ///
  /// In zh, this message translates to:
  /// **'{year}年{month}月{day}日'**
  String yearMonthDay(int year, int month, int day, String monthName);

  /// 逗号分隔的 12 个月份简称
  ///
  /// In zh, this message translates to:
  /// **'1月,2月,3月,4月,5月,6月,7月,8月,9月,10月,11月,12月'**
  String get monthNames;

  /// No description provided for @signInTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录以同步订阅和收听进度'**
  String get signInTitle;

  /// No description provided for @signInNote.
  ///
  /// In zh, this message translates to:
  /// **'只同步订阅和收听进度。不登录也能正常使用。'**
  String get signInNote;

  /// No description provided for @signInApple.
  ///
  /// In zh, this message translates to:
  /// **'通过 Apple 登录'**
  String get signInApple;

  /// No description provided for @signInGoogle.
  ///
  /// In zh, this message translates to:
  /// **'通过 Google 登录'**
  String get signInGoogle;

  /// No description provided for @signInUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'登录服务暂未开通，数据会继续保存在本机'**
  String get signInUnavailable;

  /// No description provided for @signInFailed.
  ///
  /// In zh, this message translates to:
  /// **'登录失败，请稍后再试'**
  String get signInFailed;

  /// No description provided for @signOut.
  ///
  /// In zh, this message translates to:
  /// **'退出登录'**
  String get signOut;

  /// No description provided for @signedOutNote.
  ///
  /// In zh, this message translates to:
  /// **'已退出登录，订阅和进度仍保存在本机'**
  String get signedOutNote;

  /// No description provided for @signedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get signedIn;

  /// No description provided for @syncing.
  ///
  /// In zh, this message translates to:
  /// **'正在同步…'**
  String get syncing;

  /// No description provided for @synced.
  ///
  /// In zh, this message translates to:
  /// **'已同步'**
  String get synced;

  /// No description provided for @syncFailed.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，点此重试'**
  String get syncFailed;

  /// No description provided for @sleepEndOfEpisode.
  ///
  /// In zh, this message translates to:
  /// **'本集结束'**
  String get sleepEndOfEpisode;

  /// No description provided for @noChapters.
  ///
  /// In zh, this message translates to:
  /// **'这一集没有章节信息'**
  String get noChapters;

  /// No description provided for @deleteDownloadTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除下载？'**
  String get deleteDownloadTitle;

  /// No description provided for @deleteDownloadBody.
  ///
  /// In zh, this message translates to:
  /// **'「{title}」会从本机删除，之后仍可在线收听。'**
  String deleteDownloadBody(String title);

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @cancelDownload.
  ///
  /// In zh, this message translates to:
  /// **'取消下载'**
  String get cancelDownload;

  /// No description provided for @downloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败，点按重试'**
  String get downloadFailed;

  /// No description provided for @downloadingPercent.
  ///
  /// In zh, this message translates to:
  /// **'下载中 {percent}%'**
  String downloadingPercent(int percent);

  /// No description provided for @waitingDownload.
  ///
  /// In zh, this message translates to:
  /// **'等待下载'**
  String get waitingDownload;

  /// No description provided for @markPlayed.
  ///
  /// In zh, this message translates to:
  /// **'标记为已听'**
  String get markPlayed;

  /// No description provided for @markUnplayed.
  ///
  /// In zh, this message translates to:
  /// **'标记为未听'**
  String get markUnplayed;

  /// No description provided for @goToShow.
  ///
  /// In zh, this message translates to:
  /// **'查看节目'**
  String get goToShow;

  /// No description provided for @removeDownload.
  ///
  /// In zh, this message translates to:
  /// **'删除下载'**
  String get removeDownload;

  /// No description provided for @copyRss.
  ///
  /// In zh, this message translates to:
  /// **'复制 RSS 链接'**
  String get copyRss;

  /// No description provided for @rssCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制 RSS 链接'**
  String get rssCopied;

  /// No description provided for @refreshShow.
  ///
  /// In zh, this message translates to:
  /// **'刷新节目'**
  String get refreshShow;

  /// No description provided for @markAllPlayed.
  ///
  /// In zh, this message translates to:
  /// **'全部标为已听'**
  String get markAllPlayed;

  /// No description provided for @unsubscribe.
  ///
  /// In zh, this message translates to:
  /// **'取消订阅'**
  String get unsubscribe;

  /// No description provided for @sleepOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get sleepOff;

  /// No description provided for @sleepMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{n} 分钟'**
  String sleepMinutes(int n);

  /// No description provided for @upNext.
  ///
  /// In zh, this message translates to:
  /// **'待播'**
  String get upNext;

  /// No description provided for @addedToQueue.
  ///
  /// In zh, this message translates to:
  /// **'已加入待播'**
  String get addedToQueue;

  /// No description provided for @removeFromQueue.
  ///
  /// In zh, this message translates to:
  /// **'移出待播'**
  String get removeFromQueue;

  /// No description provided for @sortRecent.
  ///
  /// In zh, this message translates to:
  /// **'最近更新'**
  String get sortRecent;

  /// No description provided for @sortTitle.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get sortTitle;

  /// No description provided for @sortUnplayed.
  ///
  /// In zh, this message translates to:
  /// **'未听最多'**
  String get sortUnplayed;

  /// No description provided for @topInCategory.
  ///
  /// In zh, this message translates to:
  /// **'{category}热门'**
  String topInCategory(String category);

  /// No description provided for @noShowsInCategory.
  ///
  /// In zh, this message translates to:
  /// **'这个分类下还没有节目'**
  String get noShowsInCategory;

  /// No description provided for @showNotes.
  ///
  /// In zh, this message translates to:
  /// **'单集简介'**
  String get showNotes;

  /// No description provided for @noShowNotes.
  ///
  /// In zh, this message translates to:
  /// **'这一集没有简介'**
  String get noShowNotes;

  /// No description provided for @loadingCollection.
  ///
  /// In zh, this message translates to:
  /// **'正在读取合集里的节目…'**
  String get loadingCollection;

  /// No description provided for @collectionFailed.
  ///
  /// In zh, this message translates to:
  /// **'合集里的节目都没读取到'**
  String get collectionFailed;

  /// No description provided for @appVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本 {version}'**
  String appVersion(String version);

  /// No description provided for @faq1q.
  ///
  /// In zh, this message translates to:
  /// **'怎么订阅不在搜索结果里的节目？'**
  String get faq1q;

  /// No description provided for @faq1a.
  ///
  /// In zh, this message translates to:
  /// **'在资料库右上角点「+」，选「通过 RSS 链接添加」，粘贴节目的 RSS 地址即可。也可以直接把 RSS 链接粘贴到搜索框。'**
  String get faq1a;

  /// No description provided for @faq2q.
  ///
  /// In zh, this message translates to:
  /// **'怎么从其他播客 App 搬过来？'**
  String get faq2q;

  /// No description provided for @faq2a.
  ///
  /// In zh, this message translates to:
  /// **'在原来的 App 里导出 OPML 文件，然后在「我的 → 导入 / 导出 OPML」里导入。'**
  String get faq2a;

  /// No description provided for @faq3q.
  ///
  /// In zh, this message translates to:
  /// **'没有网络时能听吗？'**
  String get faq3q;

  /// No description provided for @faq3a.
  ///
  /// In zh, this message translates to:
  /// **'点单集旁的下载按钮，或在设置里打开自动下载（仅 Wi‑Fi）。已下载的单集在资料库的「下载」里。'**
  String get faq3a;

  /// No description provided for @faq4q.
  ///
  /// In zh, this message translates to:
  /// **'换手机后订阅和进度还在吗？'**
  String get faq4q;

  /// No description provided for @faq4a.
  ///
  /// In zh, this message translates to:
  /// **'用 Apple 或 Google 账号登录后，订阅和收听进度会自动同步；没登录时只保存在本机。'**
  String get faq4a;

  /// No description provided for @faq5q.
  ///
  /// In zh, this message translates to:
  /// **'「待播」是什么？'**
  String get faq5q;

  /// No description provided for @faq5a.
  ///
  /// In zh, this message translates to:
  /// **'在单集旁点「加入待播」，当前这集播完会接着按顺序放，放过的自动移出。排了内容时，资料库「订阅」页最上面会显示待播列表。'**
  String get faq5a;

  /// No description provided for @filterUnplayed.
  ///
  /// In zh, this message translates to:
  /// **'未播'**
  String get filterUnplayed;

  /// No description provided for @sortNewest.
  ///
  /// In zh, this message translates to:
  /// **'最新'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In zh, this message translates to:
  /// **'最早'**
  String get sortOldest;

  /// No description provided for @version.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get version;

  /// No description provided for @backAgainToExit.
  ///
  /// In zh, this message translates to:
  /// **'再滑一次退出'**
  String get backAgainToExit;

  /// No description provided for @lookStyle.
  ///
  /// In zh, this message translates to:
  /// **'外观风格'**
  String get lookStyle;

  /// No description provided for @lookBlock.
  ///
  /// In zh, this message translates to:
  /// **'色块'**
  String get lookBlock;

  /// No description provided for @lookClassic.
  ///
  /// In zh, this message translates to:
  /// **'经典'**
  String get lookClassic;

  /// No description provided for @desktopLayout.
  ///
  /// In zh, this message translates to:
  /// **'窗口布局'**
  String get desktopLayout;

  /// No description provided for @layoutColumns.
  ///
  /// In zh, this message translates to:
  /// **'三栏'**
  String get layoutColumns;

  /// No description provided for @layoutTopBar.
  ///
  /// In zh, this message translates to:
  /// **'顶栏'**
  String get layoutTopBar;

  /// No description provided for @layoutBoard.
  ///
  /// In zh, this message translates to:
  /// **'一屏'**
  String get layoutBoard;

  /// No description provided for @miniPlayer.
  ///
  /// In zh, this message translates to:
  /// **'迷你小窗'**
  String get miniPlayer;

  /// No description provided for @windowMinimize.
  ///
  /// In zh, this message translates to:
  /// **'最小化'**
  String get windowMinimize;

  /// No description provided for @windowMaximize.
  ///
  /// In zh, this message translates to:
  /// **'最大化'**
  String get windowMaximize;

  /// No description provided for @windowRestore.
  ///
  /// In zh, this message translates to:
  /// **'还原窗口'**
  String get windowRestore;

  /// No description provided for @windowClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get windowClose;

  /// No description provided for @nothingPlaying.
  ///
  /// In zh, this message translates to:
  /// **'还没有在播放'**
  String get nothingPlaying;

  /// No description provided for @nothingPlayingHint.
  ///
  /// In zh, this message translates to:
  /// **'点任何一集的播放键，就会出现在这里。'**
  String get nothingPlayingHint;

  /// No description provided for @listenedHours.
  ///
  /// In zh, this message translates to:
  /// **'今年 {n} 小时'**
  String listenedHours(int n);

  /// No description provided for @listenedMinutes.
  ///
  /// In zh, this message translates to:
  /// **'今年 {n} 分钟'**
  String listenedMinutes(int n);

  /// No description provided for @greetMorning.
  ///
  /// In zh, this message translates to:
  /// **'早上\n听什么'**
  String get greetMorning;

  /// No description provided for @greetDay.
  ///
  /// In zh, this message translates to:
  /// **'今天\n听什么'**
  String get greetDay;

  /// No description provided for @greetNight.
  ///
  /// In zh, this message translates to:
  /// **'今晚\n听什么'**
  String get greetNight;

  /// No description provided for @pickTopicsTitle.
  ///
  /// In zh, this message translates to:
  /// **'你平时\n爱听什么？'**
  String get pickTopicsTitle;

  /// No description provided for @pickTopicsBody.
  ///
  /// In zh, this message translates to:
  /// **'选几个感兴趣的话题'**
  String get pickTopicsBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
