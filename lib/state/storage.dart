import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地键值存储。main() 里 `SharedPreferences.getInstance()` 后 override；
/// 测试里先 `SharedPreferences.setMockInitialValues({})` 再 override。
///
/// 现在只存设置、订阅、收听进度这类小数据；接入 RSS 后节目与单集改存数据库（drift）。
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider 需要在 ProviderScope 里 override'),
);

/// 所有存储键集中在这里，避免拼写不一致。
class StoreKeys {
  static const settings = 'settings.v1';
  static const subscriptions = 'subscriptions.v1';
  static const subscriptionLog = 'subscriptions.log.v1';

  /// 云端进度的增量游标（服务器写入时间，按账号）。
  static String progressCursor(String uid) => 'sync.progressCursor.$uid';

  /// 上次把本机进度推上去的时间（本机时钟，按账号）：之后本机改过的进度下次同步时推送。
  static String progressPushedAt(String uid) => 'sync.progressPushedAt.$uid';
  static const progress = 'progress.v1';
  static const downloads = 'downloads.v1';
  static const lastEpisode = 'player.lastEpisode.v1';
  static const recentSearches = 'search.recent.v1';

  /// 待播队列（单集 id，按顺序）。
  static const queue = 'queue.v1';

  /// 封面地址 → 色块颜色（BlockTone.name）。
  static const tones = 'cover.tones.v1';

  /// 资料库排序方式（LibrarySort.name）。
  static const librarySort = 'library.sort.v1';

  /// 发现页：上次取到的榜单与推荐节目封面（英文美区 / 中文中国区，分开存）。
  static const discoverEn = 'discover.en.v1';
  static const discoverZh = 'discover.zh.v1';

  /// 收听日志（真实收听时长 / 时段 / 节目 / 倍速），用于「收听回顾」，只存在本机。
  static const listenLog = 'listen.log.v1';
}
