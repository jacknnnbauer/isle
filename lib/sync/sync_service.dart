import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/feeds.dart';
import '../state/library.dart';
import '../state/storage.dart';
import 'backend.dart';

/// main() 里按 Firebase 是否配置成功 override；默认（含测试）为未开通。
final authBackendProvider = Provider<AuthBackend>((ref) => const UnavailableBackend());
final syncBackendProvider = Provider<SyncBackend>((ref) => const UnavailableBackend());

enum SyncStatus { signedOut, syncing, synced, failed }

@immutable
class SyncState {
  const SyncState({this.account, this.status = SyncStatus.signedOut, this.lastSynced});

  final Account? account;
  final SyncStatus status;
  final DateTime? lastSynced;

  SyncState copyWith({SyncStatus? status, DateTime? lastSynced}) =>
      SyncState(account: account, status: status ?? this.status, lastSynced: lastSynced ?? this.lastSynced);
}

/// 登录状态与同步。同步的内容：RSS 订阅（含取消）、每集收听进度；冲突时按时间取较新的一方。
///
/// - 登录时：完整同步一次（订阅全量对比；进度只拉上次同步后的变更，并推送本机在那之后的改动）。
/// - 登录后：订阅变化 2 秒内推送；进度变化攒 10 秒推一次；App 切到后台时立即推送（见 app.dart）。
class SyncNotifier extends Notifier<SyncState> {
  StreamSubscription<Account?>? _accountSub;
  Timer? _flushTimer;
  final _dirtySubs = <String>{};
  final _dirtyProgress = <String>{};

  /// 正在把云端数据写进本地：这期间的本地变化不是用户的新改动，不能再推回去。
  bool _applying = false;
  Future<void>? _running;

  AuthBackend get _auth => ref.read(authBackendProvider);
  SyncBackend get _cloud => ref.read(syncBackendProvider);

  @override
  SyncState build() {
    _accountSub = _auth.changes().listen(_onAccount);
    ref.onDispose(() {
      _accountSub?.cancel();
      _flushTimer?.cancel();
    });
    ref.listen(subscriptionLogProvider, (prev, next) {
      _markDirty(_dirtySubs, prev ?? const {}, next, const Duration(seconds: 2));
    });
    ref.listen(progressProvider, (prev, next) {
      _markDirty(_dirtyProgress, prev ?? const {}, next, const Duration(seconds: 10));
    });
    final account = _auth.current;
    if (account != null) scheduleMicrotask(syncNow);
    return SyncState(account: account, status: account == null ? SyncStatus.signedOut : SyncStatus.syncing);
  }

  bool get available => _auth.available;

  Future<void> signInWithApple() => _auth.signInWithApple();
  Future<void> signInWithGoogle() => _auth.signInWithGoogle();

  /// 退出登录：本机的订阅和进度保留，只是不再同步。先把没推完的推上去。
  Future<void> signOut() async {
    await flush();
    await _auth.signOut();
  }

  void _onAccount(Account? account) {
    if (account?.uid == state.account?.uid) return;
    _dirtySubs.clear();
    _dirtyProgress.clear();
    state = SyncState(account: account, status: account == null ? SyncStatus.signedOut : SyncStatus.syncing);
    if (account != null) syncNow();
  }

  void _markDirty<V>(Set<String> dirty, Map<String, V> prev, Map<String, V> next, Duration delay) {
    if (_applying || state.account == null) return;
    for (final e in next.entries) {
      if (!identical(prev[e.key], e.value)) dirty.add(e.key);
    }
    if (dirty.isEmpty) return;
    // 已经排了更早的推送就不往后推迟，避免一直在听就一直不推。
    _flushTimer ??= Timer(delay, () {
      _flushTimer = null;
      flush();
    });
  }

  /// 把攒着的本地改动推上去。失败时保留，下次再推。
  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    final uid = state.account?.uid;
    if (uid == null || (_dirtySubs.isEmpty && _dirtyProgress.isEmpty)) return;
    final subs = ref.read(subscriptionLogProvider);
    final progress = ref.read(progressProvider);
    final subIds = {..._dirtySubs}, progressIds = {..._dirtyProgress};
    _dirtySubs.clear();
    _dirtyProgress.clear();
    try {
      if (subIds.isNotEmpty) {
        await _cloud.pushSubscriptions(uid, [
          for (final id in subIds)
            if (subs[id] case final r?) r,
        ]);
      }
      if (progressIds.isNotEmpty) {
        await _cloud.pushProgress(uid, {
          for (final id in progressIds)
            if (progress[id] case final r?) id: r
        });
      }
      state = state.copyWith(status: SyncStatus.synced, lastSynced: DateTime.now());
    } on Object catch (e) {
      debugPrint('推送失败：$e');
      _dirtySubs.addAll(subIds);
      _dirtyProgress.addAll(progressIds);
      state = state.copyWith(status: SyncStatus.failed);
    }
  }

  /// 完整同步一次。同时只跑一个，重复调用等同一次的结果。
  Future<void> syncNow() => _running ??= _sync().whenComplete(() => _running = null);

  Future<void> _sync() async {
    final account = state.account;
    if (account == null) return;
    final uid = account.uid;
    final prefs = ref.read(prefsProvider);
    final cursorKey = StoreKeys.progressCursor(uid), pushedKey = StoreKeys.progressPushedAt(uid);
    final pushedMs = prefs.getInt(pushedKey);
    // 本机改动按本机时钟判断（都是本机写的时间，彼此可比）；云端变更按服务器游标判断。
    final pushedSince = pushedMs == null ? null : DateTime.fromMillisecondsSinceEpoch(pushedMs);
    final startedAt = DateTime.now();
    state = state.copyWith(status: SyncStatus.syncing);
    try {
      // 订阅：全量对比，每个节目取时间较新的一方。
      final remoteSubs = await _cloud.pullSubscriptions(uid);
      final localSubs = ref.read(subscriptionLogProvider);
      final fromCloud = [
        for (final r in remoteSubs.values)
          if (localSubs[r.showId] == null || r.at.isAfter(localSubs[r.showId]!.at)) r,
      ];
      final toCloud = [
        for (final r in localSubs.values)
          if (remoteSubs[r.showId] == null || r.at.isAfter(remoteSubs[r.showId]!.at)) r,
      ];

      // 进度：拉云端在游标之后写入的变更；推本机在上次推送之后的改动。
      final pulled = await _cloud.pullProgress(uid, after: prefs.getInt(cursorKey));
      final remoteProgress = pulled.records;
      final localProgress = ref.read(progressProvider);
      final progressToCloud = {
        for (final e in localProgress.entries)
          if ((pushedSince == null || e.value.at.isAfter(pushedSince)) &&
              (remoteProgress[e.key] == null || e.value.at.isAfter(remoteProgress[e.key]!.at)))
            e.key: e.value,
      };

      _applying = true;
      try {
        ref.read(subscriptionLogProvider.notifier).merge(fromCloud);
        for (final r in fromCloud) {
          ref.read(subscriptionsProvider.notifier).applyRemote(r.showId, r.on);
        }
        ref.read(progressProvider.notifier).mergeRemote(remoteProgress);
      } finally {
        _applying = false;
      }

      await _cloud.pushSubscriptions(uid, toCloud);
      await _cloud.pushProgress(uid, progressToCloud);
      if (pulled.cursor != null) await prefs.setInt(cursorKey, pulled.cursor!);
      await prefs.setInt(pushedKey, startedAt.millisecondsSinceEpoch);
      state = state.copyWith(status: SyncStatus.synced, lastSynced: DateTime.now());

      // 云端新订阅、本机还没有的节目：抓取 RSS（慢，放在最后，失败不影响同步结果）。
      final feeds = ref.read(feedsProvider.notifier);
      for (final r in fromCloud.where((r) => r.on && !ref.read(feedsProvider).containsKey(r.showId))) {
        try {
          await feeds.fetch(r.feedUrl);
        } on Object catch (e) {
          debugPrint('同步后抓取 ${r.feedUrl} 失败：$e');
        }
      }
    } on Object catch (e) {
      debugPrint('同步失败：$e');
      state = state.copyWith(status: SyncStatus.failed);
    }
  }
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(SyncNotifier.new);
