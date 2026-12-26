// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get home => 'Home';

  @override
  String get library => 'Library';

  @override
  String get me => 'Me';

  @override
  String get settings => 'Settings';

  @override
  String get search => 'Search';

  @override
  String get back => 'Back';

  @override
  String get more => 'More';

  @override
  String get cancel => 'Cancel';

  @override
  String get onboardingTitle => 'Great audio,\nin your pocket.';

  @override
  String get onboardingBody =>
      'Curated shows, smart picks, offline listening. Pick a few topics to start.';

  @override
  String get startListening => 'Start listening';

  @override
  String get noSignUp => 'No sign-up needed';

  @override
  String get discover => 'Discover';

  @override
  String get listen => 'Listen';

  @override
  String get continueListening => 'Continue listening';

  @override
  String get forYou => 'For you';

  @override
  String get seeAll => 'See all';

  @override
  String get editorsPick => 'EDITORS\' PICK · THIS WEEK';

  @override
  String get playCollection => 'Play';

  @override
  String get charts => 'Top charts';

  @override
  String get fullCharts => 'Full chart';

  @override
  String get pickTitle => 'Three shows that change how you see things';

  @override
  String get pickBody =>
      'Design, science and the mind: our editors\' weekend listening.';

  @override
  String get loadingCharts => 'Loading charts…';

  @override
  String get chartsFailed => 'Couldn\'t load the charts';

  @override
  String get latest => 'Latest';

  @override
  String get emptyHomeTitle => 'Nothing here yet';

  @override
  String get emptyHomeBody =>
      'Search for shows. New episodes from your subscriptions land here.';

  @override
  String get searchHint => 'Shows, episodes, hosts';

  @override
  String get searchHintSimple => 'Show, host or RSS link';

  @override
  String get addByRss => 'Paste RSS link / Import OPML';

  @override
  String get recentSearches => 'Recent';

  @override
  String get hotSearches => 'Trending';

  @override
  String get browseCategories => 'Browse categories';

  @override
  String get clear => 'Clear';

  @override
  String get remove => 'Remove';

  @override
  String get shows => 'Shows';

  @override
  String get episodes => 'Episodes';

  @override
  String get hosts => 'Hosts';

  @override
  String get searchEmptyHint =>
      'Search by show or host,\nor paste an RSS link.';

  @override
  String get subscribe => 'Subscribe';

  @override
  String get subscribed => 'Subscribed';

  @override
  String get latestEpisode => 'Latest';

  @override
  String get expand => 'More';

  @override
  String get allEpisodes => 'All episodes';

  @override
  String get notify => 'New episode alerts';

  @override
  String get share => 'Share';

  @override
  String get download => 'Download';

  @override
  String get addToQueue => 'Add to Up Next';

  @override
  String get about => 'About';

  @override
  String get similarShows => 'Similar';

  @override
  String get played => 'Played';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get newBadge => 'New';

  @override
  String get tabSubscriptions => 'Shows';

  @override
  String get tabDownloads => 'Downloads';

  @override
  String get tabHistory => 'History';

  @override
  String get emptyDownloadsTitle => 'No downloads yet';

  @override
  String get emptyDownloadsBody => 'Download episodes to listen offline.';

  @override
  String get emptyHistoryTitle => 'Nothing played yet';

  @override
  String get emptyHistoryBody =>
      'Episodes you play show up here, ready to pick up again.';

  @override
  String get interestTopics => 'Topics you like';

  @override
  String get interestTopicsBody =>
      '“For you” on Home follows these. Pick none to see our editors’ choices.';

  @override
  String topicsChosen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chosen',
      zero: 'None',
    );
    return '$_temp0';
  }

  @override
  String get goDiscover => 'Discover shows';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get sort => 'Sort';

  @override
  String get add => 'Add';

  @override
  String get recentlyUpdated => 'Recently updated';

  @override
  String get autoDownload => 'Auto-download new episodes';

  @override
  String get autoDownloadSub => 'Wi‑Fi only · keep 3 per show';

  @override
  String get autoDownloadShort => 'Auto-download';

  @override
  String get allListened => 'All played';

  @override
  String get noAudio => 'No audio';

  @override
  String get noAudioHint => 'This feed only has articles, nothing to play.';

  @override
  String get guest => 'Guest';

  @override
  String get signInSync => 'Sign in';

  @override
  String get localOnly => 'Not signed in · data stays on this device';

  @override
  String get proUntil => 'Pro until [EXPIRY DATE]';

  @override
  String get layoutMode => 'Layout';

  @override
  String get rich => 'Rich';

  @override
  String get richSub => 'Picks, curation and charts (default)';

  @override
  String get simple => 'Simple';

  @override
  String get simpleSub => 'Only your shows. Search and add yourself';

  @override
  String get simpleShort => 'Simple';

  @override
  String get richShort => 'Rich';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get playback => 'Playback';

  @override
  String get defaultSpeed => 'Default speed';

  @override
  String get autoplay => 'Autoplay next';

  @override
  String get newEpisodeAlerts => 'New episode alerts';

  @override
  String get trimSilence => 'Trim silence';

  @override
  String get general => 'General';

  @override
  String get downloadsStorage => 'Downloads & storage';

  @override
  String get wifiOnly => 'Wi‑Fi only';

  @override
  String get opml => 'Import / export OPML';

  @override
  String get help => 'Help & feedback';

  @override
  String get signInToSync => 'Sign in to sync';

  @override
  String get tapToCycle => 'Tap a value to change it';

  @override
  String get offLong => 'Off';

  @override
  String get on => 'On';

  @override
  String get off => 'Off';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get chapters => 'Chapters';

  @override
  String get speed => 'Speed';

  @override
  String get boosting => '2× boost';

  @override
  String get collapse => 'Collapse player';

  @override
  String get expandPlayer => 'Open player';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get back15 => 'Back 15 seconds';

  @override
  String get fwd30 => 'Forward 30 seconds';

  @override
  String get longPressHint => 'Long-press play for 2×';

  @override
  String get skipIntro => 'Skip intro';

  @override
  String get sleepTimer => 'Sleep timer';

  @override
  String get offline => 'Offline · showing downloads only';

  @override
  String get networkError => 'Connection problem';

  @override
  String get retry => 'Try again';

  @override
  String get addByRssLink => 'Add by RSS link';

  @override
  String get rssLinkHint => 'Paste the podcast RSS URL';

  @override
  String get importOpml => 'Import OPML';

  @override
  String get importOpmlSub => 'Subscriptions exported from another app';

  @override
  String get exportOpml => 'Export OPML';

  @override
  String get exportOpmlSub => 'Take your subscriptions to another app';

  @override
  String get loadingFeed => 'Loading show…';

  @override
  String get loadingOlder => 'Loading older episodes…';

  @override
  String recentOnly(int n) {
    return 'Only the latest $n episodes are available right now.';
  }

  @override
  String get nothingToExport => 'No RSS subscriptions to export yet';

  @override
  String get errorOffline => 'You seem to be offline. Try again later.';

  @override
  String get errorNotFeed => 'This link isn\'t a podcast feed';

  @override
  String get errorNotOpml => 'This file isn\'t OPML';

  @override
  String get searching => 'Searching…';

  @override
  String get noResults => 'No shows found';

  @override
  String get appName => 'Isle';

  @override
  String episodeCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String minutes(int m) {
    return '$m min';
  }

  @override
  String remaining(int m) {
    return '$m min left';
  }

  @override
  String unplayed(int n) {
    return '$n new';
  }

  @override
  String showsSummary(int shows, int unplayed) {
    String _temp0 = intl.Intl.pluralLogic(
      shows,
      locale: localeName,
      other: '$shows shows',
      one: '1 show',
    );
    return '$_temp0 · $unplayed unplayed';
  }

  @override
  String storageUsed(String size) {
    return '$size used';
  }

  @override
  String storageFree(String size) {
    return '$size free';
  }

  @override
  String downloadsSummary(int eps, int mb) {
    String _temp0 = intl.Intl.pluralLogic(
      eps,
      locale: localeName,
      other: '$eps episodes',
      one: '1 episode',
    );
    return '$_temp0 · $mb MB';
  }

  @override
  String seconds(int n) {
    return '$n s';
  }

  @override
  String chaptersSummary(int n, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n chapters',
      one: '1 chapter',
    );
    return '$_temp0 · $minutes min';
  }

  @override
  String importing(int done, int total) {
    return 'Importing $done/$total…';
  }

  @override
  String importResult(int ok, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      ok,
      locale: localeName,
      other: '$ok shows',
      one: '1 show',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: ', $failed failed',
      zero: '',
    );
    return 'Imported $_temp0$_temp1';
  }

  @override
  String refreshFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n shows',
      one: '1 show',
    );
    return 'Couldn\'t refresh $_temp0';
  }

  @override
  String get topicTech => 'Tech';

  @override
  String get topicBusiness => 'Business';

  @override
  String get topicCulture => 'Culture';

  @override
  String get topicHistory => 'History';

  @override
  String get topicHealth => 'Health';

  @override
  String get topicComedy => 'Comedy';

  @override
  String get topicTravel => 'Travel';

  @override
  String get topicPsychology => 'Psychology';

  @override
  String get categoryAll => 'All';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get categoryTechSub => 'AI · Web · Gadgets';

  @override
  String get categoryBusinessSub => 'Startups · Money';

  @override
  String get categoryCultureSub => 'Books · Art · Ideas';

  @override
  String get categoryHistorySub => 'Ancient · Modern';

  @override
  String get categoryHealthSub => 'Sleep · Mind · Body';

  @override
  String get categoryComedySub => 'Stand-up · Chat';

  @override
  String get weekdays => 'Mon,Tue,Wed,Thu,Fri,Sat,Sun';

  @override
  String monthDay(int month, int day, String monthName) {
    return '$monthName $day';
  }

  @override
  String yearMonthDay(int year, int month, int day, String monthName) {
    return '$monthName $day, $year';
  }

  @override
  String get monthNames => 'Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec';

  @override
  String get signInTitle => 'Sign in to sync your shows and progress';

  @override
  String get signInNote =>
      'Only your subscriptions and listening progress are synced. Everything works without signing in.';

  @override
  String get signInApple => 'Sign in with Apple';

  @override
  String get signInGoogle => 'Sign in with Google';

  @override
  String get signInUnavailable =>
      'Sign-in isn’t available yet. Your data stays on this device.';

  @override
  String get signInFailed => 'Sign-in failed. Please try again.';

  @override
  String get signOut => 'Sign out';

  @override
  String get signedOutNote =>
      'Signed out. Your shows and progress stay on this device.';

  @override
  String get signedIn => 'Signed in';

  @override
  String get syncing => 'Syncing…';

  @override
  String get synced => 'Synced';

  @override
  String get syncFailed => 'Sync failed · tap to retry';

  @override
  String get sleepEndOfEpisode => 'End of episode';

  @override
  String get noChapters => 'No chapters in this episode';

  @override
  String get deleteDownloadTitle => 'Delete download?';

  @override
  String deleteDownloadBody(String title) {
    return '“$title” will be removed from this device. You can still stream it.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get downloadFailed => 'Download failed · tap to retry';

  @override
  String downloadingPercent(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get waitingDownload => 'Waiting';

  @override
  String get markPlayed => 'Mark as played';

  @override
  String get markUnplayed => 'Mark as unplayed';

  @override
  String get goToShow => 'Go to show';

  @override
  String get removeDownload => 'Remove download';

  @override
  String get copyRss => 'Copy RSS link';

  @override
  String get rssCopied => 'RSS link copied';

  @override
  String get refreshShow => 'Refresh';

  @override
  String get markAllPlayed => 'Mark all as played';

  @override
  String get unsubscribe => 'Unsubscribe';

  @override
  String get sleepOff => 'Off';

  @override
  String sleepMinutes(int n) {
    return '$n min';
  }

  @override
  String get upNext => 'Up Next';

  @override
  String get addedToQueue => 'Added to Up Next';

  @override
  String get removeFromQueue => 'Remove from Up Next';

  @override
  String get sortRecent => 'Recently updated';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortUnplayed => 'Most unplayed';

  @override
  String topInCategory(String category) {
    return 'Top in $category';
  }

  @override
  String get noShowsInCategory => 'No shows in this category yet';

  @override
  String get showNotes => 'Show notes';

  @override
  String get noShowNotes => 'No show notes for this episode';

  @override
  String get loadingCollection => 'Loading the shows in this collection…';

  @override
  String get collectionFailed => 'Couldn’t load any show in this collection';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get faq1q => 'How do I add a show that isn’t in search?';

  @override
  String get faq1a =>
      'Tap “+” in the top-right of Library, choose “Add by RSS link” and paste the feed URL. You can also paste the link into search.';

  @override
  String get faq2q => 'How do I move my subscriptions from another app?';

  @override
  String get faq2a =>
      'Export an OPML file from your old app, then import it in Me → Import / export OPML.';

  @override
  String get faq3q => 'Can I listen offline?';

  @override
  String get faq3a =>
      'Tap the download button on an episode, or turn on auto-download (Wi‑Fi only) in settings. Downloaded episodes are under Library → Downloads.';

  @override
  String get faq4q => 'Will my subscriptions follow me to a new phone?';

  @override
  String get faq4a =>
      'Sign in with Apple or Google and your subscriptions and progress sync automatically. Without signing in they stay on this device.';

  @override
  String get faq5q => 'What is Up Next?';

  @override
  String get faq5a =>
      'Tap “Add to Up Next” on an episode and it plays after the current one, in order; played episodes drop off. When something is queued, the list shows at the top of Library → Subscriptions.';

  @override
  String get filterUnplayed => 'Unplayed';

  @override
  String get sortNewest => 'Newest';

  @override
  String get sortOldest => 'Oldest';

  @override
  String get version => 'Version';

  @override
  String get backAgainToExit => 'Swipe back again to exit';

  @override
  String get lookStyle => 'Style';

  @override
  String get lookBlock => 'Color blocks';

  @override
  String get lookClassic => 'Classic';

  @override
  String get desktopLayout => 'Window layout';

  @override
  String get layoutColumns => 'Three columns';

  @override
  String get layoutTopBar => 'Top bar';

  @override
  String get layoutBoard => 'One screen';

  @override
  String get miniPlayer => 'Mini player';

  @override
  String get windowMinimize => 'Minimize';

  @override
  String get windowMaximize => 'Maximize';

  @override
  String get windowRestore => 'Restore window';

  @override
  String get windowClose => 'Close';

  @override
  String get nothingPlaying => 'Nothing playing';

  @override
  String get nothingPlayingHint =>
      'Press play on any episode and it shows up here.';

  @override
  String listenedHours(int n) {
    return '$n hr this year';
  }

  @override
  String listenedMinutes(int n) {
    return '$n min this year';
  }

  @override
  String get greetMorning => 'Morning\nlistening';

  @override
  String get greetDay => 'Today’s\nlistening';

  @override
  String get greetNight => 'Tonight’s\nlistening';

  @override
  String get pickTopicsTitle => 'What do you\nlike to hear?';

  @override
  String get pickTopicsBody => 'Pick a few topics you enjoy';
}
