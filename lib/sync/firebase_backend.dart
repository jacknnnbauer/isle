import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'backend.dart';

/// Firebase Auth（Apple / Google 登录）+ Firestore（订阅与收听进度）。
/// 数据结构与安全规则见 firestore.rules、firebase-setup.md。
class FirebaseBackend implements AuthBackend, SyncBackend {
  FirebaseBackend({FirebaseAuth? auth, FirebaseFirestore? db})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  bool _googleReady = false;

  /// 用户主动取消时各平台返回的错误码。
  static const _canceledCodes = {'canceled', 'cancelled', 'web-context-canceled', 'user-cancelled'};

  @override
  bool get available => true;

  @override
  Account? get current => _toAccount(_auth.currentUser);

  @override
  Stream<Account?> changes() => _auth.authStateChanges().map(_toAccount);

  /// iOS 上是系统原生的 Apple 登录；Android 上 Firebase 走网页授权流程。
  @override
  Future<Account> signInWithApple() => _signIn(() => _auth.signInWithProvider(
        AppleAuthProvider()
          ..addScope('email')
          ..addScope('name'),
      ));

  @override
  Future<Account> signInWithGoogle() => _signIn(() async {
        final google = GoogleSignIn.instance;
        if (!_googleReady) {
          // Android 从 google-services.json 读取 Web 客户端 ID（flutterfire configure 会生成）。
          await google.initialize();
          _googleReady = true;
        }
        final GoogleSignInAccount account;
        try {
          account = await google.authenticate();
        } on GoogleSignInException catch (e) {
          if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) {
            throw const SignInCanceled();
          }
          rethrow;
        }
        return _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: account.authentication.idToken));
      });

  Future<Account> _signIn(Future<UserCredential> Function() run) async {
    try {
      final cred = await run();
      return _toAccount(cred.user)!;
    } on FirebaseAuthException catch (e) {
      if (_canceledCodes.contains(e.code)) throw const SignInCanceled();
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }

  static Account? _toAccount(User? u) {
    if (u == null) return null;
    final provider = u.providerData.map((p) => p.providerId).firstOrNull ?? '';
    return Account(
      uid: u.uid,
      name: u.displayName,
      email: u.email,
      provider: provider.startsWith('apple') ? 'apple' : 'google',
    );
  }

  CollectionReference<Map<String, dynamic>> _subs(String uid) =>
      _db.collection('users').doc(uid).collection('subscriptions');

  CollectionReference<Map<String, dynamic>> _progress(String uid) =>
      _db.collection('users').doc(uid).collection('progress');

  @override
  Future<Map<String, SubRecord>> pullSubscriptions(String uid) async {
    final snap = await _subs(uid).get();
    return {
      for (final d in snap.docs) d.id: SubRecord.fromJson({...d.data(), 'showId': d.id}),
    };
  }

  @override
  Future<({Map<String, RemoteListen> records, int? cursor})> pullProgress(String uid, {int? after}) async {
    // updatedAt 是服务器写入时间（见 pushProgress），按它增量拉取。
    Query<Map<String, dynamic>> q = _progress(uid).orderBy('updatedAt');
    if (after != null) q = q.where('updatedAt', isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(after));
    final snap = await q.get();
    var cursor = after;
    final records = <String, RemoteListen>{};
    for (final d in snap.docs) {
      final data = d.data();
      records[d.id] = (
        position: Duration(milliseconds: data['positionMs'] as int),
        at: DateTime.fromMillisecondsSinceEpoch(data['at'] as int),
      );
      if (data['updatedAt'] case final Timestamp t) {
        if (cursor == null || t.millisecondsSinceEpoch > cursor) cursor = t.millisecondsSinceEpoch;
      }
    }
    return (records: records, cursor: cursor);
  }

  @override
  Future<void> pushSubscriptions(String uid, Iterable<SubRecord> records) =>
      _batched([for (final r in records) (_subs(uid).doc(r.showId), r.toJson()..remove('showId'))]);

  @override
  Future<void> pushProgress(String uid, Map<String, RemoteListen> records) => _batched([
        for (final e in records.entries)
          (
            _progress(uid).doc(e.key),
            {
              'positionMs': e.value.position.inMilliseconds,
              'at': e.value.at.millisecondsSinceEpoch,
              // 服务器写入时间：其他设备按它增量拉取。
              'updatedAt': FieldValue.serverTimestamp(),
            }
          ),
      ]);

  /// Firestore 一个批次最多 500 次写入。
  Future<void> _batched(List<(DocumentReference<Map<String, dynamic>>, Map<String, Object?>)> writes) async {
    for (var i = 0; i < writes.length; i += 450) {
      final batch = _db.batch();
      for (final (ref, data) in writes.skip(i).take(450)) {
        batch.set(ref, data);
      }
      await batch.commit();
    }
  }
}
