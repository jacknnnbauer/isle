import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../sync/backend.dart';
import '../sync/sync_service.dart';
import '../theme/tokens.dart';
import 'feed_actions.dart';
import 'desktop_popup.dart';

/// 资料卡 / 设置里「登录同步」的入口：未登录弹出登录面板，已登录确认后退出。
Future<void> onAccountTap(BuildContext context, WidgetRef ref) async {
  final sync = ref.read(syncProvider);
  if (sync.account == null) return showSignInSheet(context, ref);
  if (sync.status == SyncStatus.failed) {
    await ref.read(syncProvider.notifier).syncNow();
    return;
  }
  await signOut(context, ref);
}

Future<void> signOut(BuildContext context, WidgetRef ref) async {
  final s = ref.read(stringsProvider);
  await ref.read(syncProvider.notifier).signOut();
  if (context.mounted) showToast(context, s.signedOutNote);
}

/// 资料卡副标题：同步状态。
String syncStatusText(S s, SyncState sync) => switch (sync.status) {
      SyncStatus.signedOut => s.localOnly,
      SyncStatus.syncing => s.syncing,
      SyncStatus.synced => s.synced,
      SyncStatus.failed => s.syncFailed,
    };

/// 登录面板：通过 Apple / Google 登录。没配置登录服务时按钮仍在，点了提示「暂未开通」。
Future<void> showSignInSheet(BuildContext context, WidgetRef ref) {
  final c = context.colors;
  return showModalBottomSheet<void>(
    context: popupContext(context),
    useRootNavigator: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    builder: (_) => const _SignInSheet(),
  );
}

class _SignInSheet extends ConsumerStatefulWidget {
  const _SignInSheet();

  @override
  ConsumerState<_SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends ConsumerState<_SignInSheet> {
  String? _busy; // 'apple' / 'google'

  /// 登录失败的原因，显示在面板里（提示条会被面板挡住，看不见）。
  String? _error;

  Future<void> _run(String which, Future<void> Function() signIn) async {
    final s = ref.read(stringsProvider);
    setState(() {
      _busy = which;
      _error = null;
    });
    String? message;
    try {
      await signIn();
    } on SignInCanceled {
      // 用户自己关掉了登录窗口，不提示
    } on SignInUnavailable {
      message = s.signInUnavailable;
    } on Object catch (e) {
      debugPrint('登录失败：$e');
      message = s.signInFailed;
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = message;
    });
    if (message != null) return;
    // 登录成功（或取消）后，只有真的登上了才关面板。
    if (ref.read(syncProvider).account != null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final sync = ref.read(syncProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.page, Space.page, Space.page, Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.signInTitle, style: context.text.titleMedium),
            const SizedBox(height: Space.s),
            Text(s.signInNote, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
            if (!sync.available) ...[
              const SizedBox(height: Space.m),
              Text(s.signInUnavailable, style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
            ],
            const SizedBox(height: Space.xxl),
            // Apple 的按钮规范：黑底白字（深色模式白底黑字），与 Google 按钮同等大小。
            _ProviderButton(
              label: s.signInApple,
              icon: Icons.apple,
              filled: true,
              busy: _busy == 'apple',
              onTap: _busy == null ? () => _run('apple', sync.signInWithApple) : null,
            ),
            const SizedBox(height: Space.m),
            _ProviderButton(
              label: s.signInGoogle,
              icon: Icons.g_mobiledata_rounded,
              filled: false,
              busy: _busy == 'google',
              onTap: _busy == null ? () => _run('google', sync.signInWithGoogle) : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: Space.m),
              Text(_error!, textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: c.danger)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = filled ? c.bg : c.textPrimary;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: filled ? c.textPrimary : c.surface,
            borderRadius: BorderRadius.circular(Radii.button),
            border: Border.all(color: filled ? c.textPrimary : c.divider),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
              else
                Icon(icon, size: 24, color: fg),
              const SizedBox(width: 10),
              Text(label, style: context.text.bodyLarge?.copyWith(color: fg, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
