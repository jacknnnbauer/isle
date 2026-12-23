// 占位文件：还没有配置 Firebase 项目。
//
// 配置好 Firebase 项目后，在项目根目录运行
//   flutterfire configure
// 会用真实配置覆盖这个文件（见 firebase-setup.md）。在那之前 App 以本机模式运行，
// 「登录同步」会提示服务暂未开通，其余功能不受影响。

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      throw UnsupportedError('还没有配置 Firebase：运行 flutterfire configure 生成 lib/firebase_options.dart');
}
