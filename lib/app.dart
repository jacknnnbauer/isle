import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'state/settings.dart';
import 'sync/sync_service.dart';
import 'theme/app_theme.dart';

class PodcastApp extends ConsumerWidget {
  const PodcastApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, block: settings.isBlock),
      darkTheme: buildTheme(Brightness.dark, block: settings.isBlock),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => _SyncOnBackground(child: child!),
    );
  }
}

/// App 切到后台时立即推送没同步的改动（平时进度攒 10 秒才推，切走可能就被系统杀掉了）。
class _SyncOnBackground extends ConsumerStatefulWidget {
  const _SyncOnBackground({required this.child});
  final Widget child;

  @override
  ConsumerState<_SyncOnBackground> createState() => _SyncOnBackgroundState();
}

class _SyncOnBackgroundState extends ConsumerState<_SyncOnBackground> {
  late final _listener = AppLifecycleListener(onHide: () => ref.read(syncProvider.notifier).flush());

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _listener; // 首次构建时创建监听
    return widget.child;
  }
}
