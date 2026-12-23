# 开通登录同步（Firebase）

代码已经写好。没配置之前 App 以本机模式运行：「登录同步」会提示服务暂未开通，其余功能不受影响。
按下面的步骤配置后，重新编译即可登录。

## 1. 创建 Firebase 项目

1. 打开 <https://console.firebase.google.com>，用你的 Google 账号登录，新建项目（名字随意，如 `isle`）。
2. 左侧 **Build → Firestore Database → 创建数据库**：选离用户近的区域（如 `asia-east2` 香港），以「生产模式」创建。
3. 在 Firestore 的 **规则** 页，把本仓库的 `firestore.rules` 内容粘贴进去并发布。
   （每个用户只能读写自己的数据。）
4. **Build → Authentication → 开始使用 → Sign-in method**，启用 **Google** 和 **Apple**。

## 2. 生成配置文件

在电脑上装好命令行工具（只需一次）：

```bash
npm install -g firebase-tools
```

```bash
dart pub global activate flutterfire_cli
```

登录并生成配置（在项目根目录运行；会覆盖占位的 `lib/firebase_options.dart`，并为 Android 加上 `google-services.json`）：

```bash
firebase login
```

```bash
flutterfire configure --platforms=android,ios
```

## 3. Google 登录（Android）

Google 登录要求在 Firebase 里登记 App 签名的 SHA-1 指纹：

```bash
cd android && gradlew signingReport
```

把输出里 `debug` 和（将来）`release` 的 **SHA1** 填到 Firebase 控制台 → 项目设置 → 你的 Android 应用 → 添加指纹，
然后重新运行一次 `flutterfire configure`（更新 `google-services.json`）。

## 4. Apple 登录

- **iOS**：需要 Apple 开发者账号。在 Xcode 里给 Runner 打开 *Sign in with Apple* 能力；Firebase 控制台的 Apple 提供方保持默认即可。
- **Android**：Firebase 走网页授权。需要在 Apple 开发者后台创建 *Services ID*、私钥，并按 Firebase 控制台 Apple 提供方页面的说明填写。
  不需要 Android 端 Apple 登录的话，可以先只配 Google。

App Store 审核要求：iOS 上提供了 Google 登录，就必须同时提供 Apple 登录（已经做了）。

## 5. 验证

重新编译安装后，在「我的」点「登录同步」：

- 登录成功：资料卡显示账号名或邮箱，副标题「已同步」，按钮变成「退出登录」。
- 换一台设备登录同一账号：订阅（RSS 节目）和收听进度会同步过来。

## 同步规则（给开发者）

- 同步内容：RSS 订阅（含取消）和每集收听进度。示例节目没有 RSS 地址，不参与同步。
- 冲突：每个节目 / 每一集各自按时间取较新的一方。
- 增量：进度按服务器写入时间（`updatedAt`）增量拉取，避免离线设备晚上传的旧记录被漏掉。
- 时机：登录时完整同步一次；之后订阅变化 2 秒内推送，进度攒 10 秒推一次，App 切到后台时立即推送。
- 代码：`lib/sync/`（`sync_service.dart` 是合并逻辑，`firebase_backend.dart` 是 Firebase 实现），测试见 `test/sync_test.dart`。
