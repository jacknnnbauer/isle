<p align="center"><img src="docs/assets/icon.webp" width="112" alt="声屿图标"></p>

<h1 align="center">声屿 Isle</h1>

<p align="center">不用注册、打开就能听的播客应用。</p>

<p align="center"><a href="https://jacknnnbauer.github.io/isle/">官网</a> · <a href="https://github.com/jacknnnbauer/isle/releases/latest/download/Isle.apk">下载安卓版</a> · <a href="https://github.com/jacknnnbauer/isle/issues">反馈问题</a></p>

<p align="center">
<img src="docs/assets/home.webp" width="24%" alt="首页">
<img src="docs/assets/dark.webp" width="24%" alt="深色首页">
<img src="docs/assets/classic.webp" width="24%" alt="经典外观">
<img src="docs/assets/simple.webp" width="24%" alt="简洁模式">
</p>

> **Isle** is a podcast app for Android and Windows, built with Flutter. No account needed: pick a few topics and start listening. Subscriptions, downloads and progress stay on your device. The interface is available in Chinese and English.

## 功能

- **发现**：按你选的话题推荐节目，还有榜单、分类、编辑精选和搜索。中文和英文界面各有各的内容。
- **订阅**：粘贴 RSS 链接，或导入 / 导出 OPML。
- **收听**：后台播放、通知栏和锁屏控制、章节、倍速、按住临时两倍速、睡眠定时、跳过片头、跳过静音、连续播放。
- **离线**：下载单集；订阅的节目可以在 Wi-Fi 下自动下载，每档留最近 3 集。
- **收听回顾**：在「我的」里连点三下卡片打开。统计只在手机上算。
- **电脑版**：三种布局可选，另有迷你小窗。
- **外观**：色块、经典两种风格，另有简洁模式；浅色和深色；中文和 English。

安卓 7.0 及以上，Windows 10 及以上（64 位）。代码里有 iOS 工程，但还没有发布 iPhone 版。

## 隐私

不需要账号。订阅、进度和收听记录都只存在你的设备上。推荐、榜单和搜索使用 Apple 播客的公开目录，音频直接从节目自己的地址播放；自己添加的订阅源没有清楚的封面时，会到它的网站取图标。这些服务会收到正常的网络请求。

## 自己编译

需要 Flutter 3.38 或更新的版本。

```bash
flutter pub get
flutter run
```

```bash
flutter test
```

Windows 版需要 Visual Studio 的 C++ 工具，用 `flutter build windows` 编译；安装包的脚本在 `windows/installer/isle.nsi`，用 NSIS 打包。

没有配置签名时，安卓发布包会用调试签名。要用自己的签名，在用户目录下建 `.isle/key.properties`，写上 `storeFile`、`storePassword`、`keyAlias`、`keyPassword`。

登录同步（Apple / Google + Firestore）的代码已经写好，默认不启用，配置方法见 [firebase-setup.md](firebase-setup.md)。

## 代码结构

```
lib/
  audio/      播放、通知栏、锁屏
  data/       数据模型、RSS 解析、OPML、搜索接口
  download/   后台下载
  l10n/       中英文案（改完运行 flutter gen-l10n）
  screens/    block（色块）、rich（经典）、simple（简洁）和共用页面
  state/      Riverpod 状态
  sync/       登录与同步
  theme/      颜色、间距、圆角、动效
  widgets/    共用组件
docs/         官网
test/         自动测试
windows/      Windows 窗口与安装包
```

改代码时注意：

- 只在 Dart 里按名字使用的 Android 资源，要写进 `android/app/src/main/res/raw/keep.xml`，否则发布包会把它们删掉。
- 单集列表要逐行构建，不要整个放进 `Column`，大节目有上千集。
- 不要在循环里造本地时间 `DateTime(年, 月, 日)`，在 Windows 上很慢；用 `DateTime.utc`。
- 版本号要同时改 `pubspec.yaml` 和 `lib/screens/help_page.dart`。

## 授权

代码采用 [MIT](LICENSE) 授权。随包字体 Bricolage Grotesque 和思源黑体采用 SIL OFL 1.1，授权文件在 `assets/fonts/`。
