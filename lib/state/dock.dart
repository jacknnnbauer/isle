import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 悬浮底栏是否显示：上滑浏览时隐藏，回滑时浮现。
final dockVisibleProvider = StateProvider<bool>((ref) => true);
