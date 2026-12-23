import 'package:flutter/foundation.dart';

/// 已登录的账号。
@immutable
class Account {
  const Account({required this.uid, this.name, this.email, required this.provider});

  final String uid;
  final String? name;
  final String? email;

  /// 'apple' 或 'google'。
  final String provider;

  /// 资料卡上显示的名字：昵称 > 邮箱 > 空（由界面显示「已登录」）。
  String? get label => (name?.isNotEmpty ?? false) ? name : ((email?.isNotEmpty ?? false) ? email : null);
}

/// 一个节目的订阅状态。取消订阅也保留记录（on = false），这样另一台设备同步时知道要取消，
/// 而不是把它当成「对方没有」又加回来。
@immutable
class SubRecord {
  const SubRecord(
      {required this.showId, required this.feedUrl, required this.title, required this.on, required this.at});

  final String showId;
  final String feedUrl;
  final String title;
  final bool on;
  final DateTime at;

  Map<String, Object> toJson() =>
      {'showId': showId, 'feedUrl': feedUrl, 'title': title, 'on': on, 'at': at.millisecondsSinceEpoch};

  factory SubRecord.fromJson(Map<String, dynamic> j) => SubRecord(
        showId: j['showId'] as String,
        feedUrl: j['feedUrl'] as String,
        title: j['title'] as String? ?? '',
        on: j['on'] as bool,
        at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
      );
}

/// 一集的收听进度（与 state/library.dart 的 ListenRecord 同构，单独定义以免同步层依赖状态层）。
typedef RemoteListen = ({Duration position, DateTime at});

/// 登录用户被取消、关掉了登录窗口：不算错误，不提示。
class SignInCanceled implements Exception {
  const SignInCanceled();
}

/// 登录服务没开通（还没配置 Firebase）。
class SignInUnavailable implements Exception {
  const SignInUnavailable();
}

/// 登录。现在的实现是 Firebase Auth（Apple / Google）。
abstract interface class AuthBackend {
  /// 是否已配置好、可以登录。没配置时 App 以本机模式运行。
  bool get available;
  Account? get current;
  Stream<Account?> changes();
  Future<Account> signInWithApple();
  Future<Account> signInWithGoogle();
  Future<void> signOut();
}

/// 云端存取。现在的实现是 Firestore：users/{uid}/subscriptions/{showId}、users/{uid}/progress/{episodeId}。
abstract interface class SyncBackend {
  Future<Map<String, SubRecord>> pullSubscriptions(String uid);

  /// 增量拉取进度：只取「写入云端的时间」在游标 [after] 之后的记录（after 为 null 取全部），
  /// 并返回新的游标。游标来自服务器时钟，不能用记录里的收听时间代替——
  /// 离线设备晚上传的旧记录，收听时间早于上次同步，但写入时间更晚，按收听时间筛会被永远漏掉。
  Future<({Map<String, RemoteListen> records, int? cursor})> pullProgress(String uid, {int? after});

  Future<void> pushSubscriptions(String uid, Iterable<SubRecord> records);
  Future<void> pushProgress(String uid, Map<String, RemoteListen> records);
}

/// 没配置 Firebase 时用：不能登录，也没有云端。
class UnavailableBackend implements AuthBackend, SyncBackend {
  const UnavailableBackend();

  @override
  bool get available => false;
  @override
  Account? get current => null;
  @override
  Stream<Account?> changes() => const Stream.empty();
  @override
  Future<Account> signInWithApple() => Future.error(const SignInUnavailable());
  @override
  Future<Account> signInWithGoogle() => Future.error(const SignInUnavailable());
  @override
  Future<void> signOut() async {}
  @override
  Future<Map<String, SubRecord>> pullSubscriptions(String uid) async => const {};
  @override
  Future<({Map<String, RemoteListen> records, int? cursor})> pullProgress(String uid, {int? after}) async =>
      (records: const <String, RemoteListen>{}, cursor: after);
  @override
  Future<void> pushSubscriptions(String uid, Iterable<SubRecord> records) async {}
  @override
  Future<void> pushProgress(String uid, Map<String, RemoteListen> records) async {}
}
