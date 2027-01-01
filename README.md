<p align="center"><img src="docs/assets/icon.webp" width="112" alt="声屿图标"></p>

<h1 align="center">声屿 Isle</h1>

<p align="center">不用注册、打开就能听的播客应用，有安卓版和 Windows 版。</p>

<p align="center"><a href="https://jacknnnbauer.github.io/isle/">官网</a> · <a href="https://github.com/jacknnnbauer/isle/releases/latest/download/Isle.apk">下载安卓版</a> · <a href="https://github.com/jacknnnbauer/isle/releases/latest/download/Isle-Setup.exe">下载 Windows 版</a> · <a href="https://github.com/jacknnnbauer/isle/issues">反馈问题</a> · <a href="README.en.md">English</a></p>

<p align="center"><img src="docs/assets/desk-columns.webp" alt="Windows 版，三栏布局"></p>

<p align="center">
<img src="docs/assets/home.webp" width="24%" alt="首页">
<img src="docs/assets/show.webp" width="24%" alt="节目页">
<img src="docs/assets/player.webp" width="24%" alt="播放页">
<img src="docs/assets/library.webp" width="24%" alt="资料库">
</p>

## 这是什么

声屿想把听播客的第一步变短：装好，选几个感兴趣的话题，首页就有节目可以点。不用手机号，不用登录，也没有广告位。

它另外在意两件事：

- **好认。** 每档节目有自己的颜色，取自它的封面。节目页、卡片和播放页都跟着这个颜色走，找节目时认颜色就行。
- **东西归你。** 订阅、进度、下载和收听记录都存在你的设备上；订阅列表随时能导出成通用的 OPML 文件，带去别的播客应用。

## 下载和安装

| 系统 | 要求 | 安装包 |
| --- | --- | --- |
| 安卓 | 7.0 及以上，64 位手机 | [Isle.apk](https://github.com/jacknnnbauer/isle/releases/latest/download/Isle.apk) |
| Windows | 10 及以上，64 位 | [Isle-Setup.exe](https://github.com/jacknnnbauer/isle/releases/latest/download/Isle-Setup.exe) |

- 声屿没有上架应用商店。手机提示「来源未知」时，选择继续安装；Windows 弹出蓝色提示时，点「更多信息」，再点「仍要运行」。
- Windows 版只装给当前用户，不需要管理员权限。
- 更新时先退出声屿，再直接覆盖安装，订阅和进度都会保留。不要先卸载。
- 代码里有 iOS 工程，但还没有发布 iPhone 版。

## 功能

### 找节目

- **为你推荐**：八个话题（科技、商业、人文、历史、健康、喜剧、旅行、心理），从你选的话题的热门榜里轮流挑节目，每天更新。一个都不选，就显示编辑推荐。
- **榜单和分类**：热门榜前 50，以及分类热门。
- **搜索**：节目、单集、主播都能搜。
- 中文界面用中国区的目录，英文界面用美国区的目录，两边内容不同。

### 订阅

- 搜不到的节目，粘贴它的 RSS 链接就能订阅。
- 导入和导出 OPML。一次导入几十个订阅源，导入时界面照常能用。
- 资料库可以按最近更新、名称、未听最多排序；下载和收听历史也在这里。
- 单集多的节目先显示最近几集，更早的随后补上。

### 收听

| 功能 | 说明 |
| --- | --- |
| 倍速 | 0.8 到 2 倍；按住播放键临时 2 倍，松手恢复 |
| 章节 | 节目写了章节时列出来，点哪里听哪里 |
| 节目简介 | 重新分段排版，时间轴的每一行都可以点 |
| 睡眠定时 | 15、30、45、60 分钟，或者听完这一集 |
| 跳过片头 | 15、30 或 60 秒 |
| 跳过静音 | 自动略过说话间的长停顿 |
| 待播 | 排好接下来要听的，一集放完接着放下一集 |
| 后台控制 | 安卓的通知栏和锁屏上可以直接控制 |

### 离线

单集可以手动下载。订阅的节目会自动下载新单集：只在 Wi-Fi 下进行，每档保留最近 3 集，也可以关掉。

### 收听回顾

在「我的」里连点三下卡片打开，一共八页：听了多久、常在几点听、最爱哪一档、口味怎么分布、连续听了多少天。统计只在你的设备上算，不上传。

### 电脑版

- 三种窗口布局：**三栏**（导航、内容、正在播放各占一栏）、**顶栏**（内容铺满，播放条在底部）、**一屏**（常用的都摆在一个画面里）。
- **迷你小窗**：收成一小块，边做事边听。

| 按键 | 作用 |
| --- | --- |
| 空格 | 播放 / 暂停 |
| ← / → | 后退 15 秒 / 前进 30 秒 |
| Ctrl + K | 搜索 |
| Ctrl + M | 打开或收起迷你小窗 |
| Esc | 返回 |

### 外观

- **色块**（默认）：大块颜色、大字，按钮按下去会变形。
- **经典**：浅底、卡片，播放页用封面做模糊背景。
- **简洁模式**：没有推荐和榜单，首页只有你订阅的新单集。
- 都支持浅色、深色和跟随系统；界面有中文和 English。

## 隐私

不需要账号，没有统计和广告代码。订阅、进度和收听记录都只存在你的设备上，手机和电脑之间不会同步。

声屿会在这些时候联网，对方会收到正常的网络请求：

| 做什么 | 连到哪里 |
| --- | --- |
| 推荐、榜单、搜索 | Apple 播客的公开目录 |
| 读取节目、播放和下载 | 节目自己的 RSS 和音频地址 |
| 订阅源没有清楚的封面时 | 节目自己的网站，取它的图标 |
| 第一次显示某些字体时 | Google Fonts |

## 自己编译

用 Flutter 写成，安卓和 Windows 共用一套代码。状态管理用 Riverpod，播放用 just_audio 和 audio_service（Windows 上由 media_kit 解码）。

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

## 反馈和参与

遇到问题，或者有想要的功能，欢迎[提一个 issue](https://github.com/jacknnnbauer/isle/issues)。写上系统版本、声屿的版本号（在「我的 → 帮助与反馈」里），节目打不开时附上它的 RSS 链接，会好查很多。

改代码的话，提交前请跑一遍 `flutter analyze` 和 `flutter test`。

## 授权

代码采用 [MIT](LICENSE) 授权。随包字体 Bricolage Grotesque 和思源黑体采用 SIL OFL 1.1，授权文件在 `assets/fonts/`。
