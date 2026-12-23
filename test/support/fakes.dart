import 'dart:async';

import 'package:podcast_app/sync/backend.dart';

/// 内存里的「云端」，多台设备共用。
class FakeCloud implements SyncBackend {
  final subs = <String, Map<String, SubRecord>>{};
  final progress = <String, Map<String, RemoteListen>>{};

  /// 每条进度的服务器写入时间（自增计数器模拟服务器时钟）。
  final writtenAt = <String, Map<String, int>>{};
  int _serverClock = 0;
  int pushes = 0;

  @override
  Future<Map<String, SubRecord>> pullSubscriptions(String uid) async => {...?subs[uid]};

  @override
  Future<({Map<String, RemoteListen> records, int? cursor})> pullProgress(String uid, {int? after}) async {
    final written = writtenAt[uid] ?? const {};
    final ids = [
      for (final e in written.entries)
        if (after == null || e.value > after) e.key
    ];
    final cursor = ids.isEmpty ? after : ids.map((id) => written[id]!).reduce((a, b) => a > b ? a : b);
    return (records: {for (final id in ids) id: progress[uid]![id]!}, cursor: cursor);
  }

  @override
  Future<void> pushSubscriptions(String uid, Iterable<SubRecord> records) async {
    if (records.isEmpty) return;
    pushes++;
    (subs[uid] ??= {}).addAll({for (final r in records) r.showId: r});
  }

  @override
  Future<void> pushProgress(String uid, Map<String, RemoteListen> records) async {
    if (records.isEmpty) return;
    pushes++;
    (progress[uid] ??= {}).addAll(records);
    for (final id in records.keys) {
      (writtenAt[uid] ??= {})[id] = ++_serverClock;
    }
  }
}

/// 每台设备一个登录状态。
class FakeAuth implements AuthBackend {
  final _changes = StreamController<Account?>.broadcast();
  Account? _current;

  @override
  bool get available => true;
  @override
  Account? get current => _current;
  @override
  Stream<Account?> changes() => _changes.stream;

  Account _emit(Account? a) {
    _current = a;
    _changes.add(a);
    return a ?? const Account(uid: '', provider: '');
  }

  @override
  Future<Account> signInWithGoogle() async => _emit(const Account(uid: 'u1', email: 'a@test.com', provider: 'google'));
  @override
  Future<Account> signInWithApple() async => _emit(const Account(uid: 'u1', provider: 'apple'));
  @override
  Future<void> signOut() async => _emit(null);
}
