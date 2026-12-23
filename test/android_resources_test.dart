import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 回归：通知栏小图标只在 Dart 里按名字引用，release 资源压缩会把它删掉，一播放就闪退。
/// 这里检查 main.dart 里用到的 drawable 都在 keep.xml 里，并且图片文件确实存在。
void main() {
  test('通知栏图标在 keep.xml 里保留，且各密度图片都在', () {
    final main = File('lib/main.dart').readAsStringSync();
    final icon = RegExp(r"androidNotificationIcon:\s*'drawable/(\w+)'").firstMatch(main)?.group(1);
    expect(icon, isNotNull, reason: 'main.dart 里应设置 androidNotificationIcon');

    final keep = File('android/app/src/main/res/raw/keep.xml').readAsStringSync();
    expect(keep, contains('@drawable/$icon'), reason: 'release 构建会删掉没写进 keep.xml 的图标');

    for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(File('android/app/src/main/res/drawable-$d/$icon.png').existsSync(), isTrue, reason: d);
    }
  });
}
