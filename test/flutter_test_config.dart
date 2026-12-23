import 'dart:async';

import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/widgets/cover.dart';
import 'package:podcast_app/widgets/cover_backdrop.dart';

/// 所有测试共用：打开示例数据，界面测试用示例节目，不联网。
/// 正式运行时 showDemoContent 为 false（中英文首页都是真实播客）。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  showDemoContent = true;
  useCoverDiskCache = false; // 测试环境没有磁盘缓存需要的插件
  preloadLastEpisode = false; // 只在专门的测试里打开
  prefetchRecentEpisodes = false; // 不联网
  extractCoverColors = false; // 没有网络图片，不取封面色
  defaultAppLook = AppLook.classic; // 老测试按经典外观写；色块有自己的测试
  await testMain();
}
