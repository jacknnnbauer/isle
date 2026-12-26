import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../data/remote.dart';
import '../data/rss.dart';
import '../data/sample_data.dart';
import '../platform.dart';
import '../state/feeds.dart';
import '../state/library.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'desktop_popup.dart';

/// 把异常翻成给用户看的一句话。
String feedErrorText(S s, Object e) => switch (e) {
      NetworkException() => s.errorOffline,
      FeedFormatException() => s.errorNotFeed,
      _ => s.errorNotFeed,
    };

/// 输入看起来像网址：搜索框里粘贴 RSS 链接时直接按 RSS 处理。
bool looksLikeUrl(String q) => RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(q.trim());

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

/// 读取期间盖一层不可关闭的进度提示；[label] 可以随进度更新。
Future<T> withProgress<T>(BuildContext context, ValueListenable<String> label, Future<T> Function() task) async {
  final nav = Navigator.of(popupContext(context), rootNavigator: true);
  showDialog<void>(
    context: popupContext(context),
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (ctx) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(color: ctx.colors.surface, borderRadius: BorderRadius.circular(Radii.button)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: ctx.colors.accent)),
              const SizedBox(width: 14),
              ValueListenableBuilder<String>(
                valueListenable: label,
                builder: (_, text, __) =>
                    Material(type: MaterialType.transparency, child: Text(text, style: ctx.text.bodyMedium)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    nav.pop();
  }
}

/// 读取一个 RSS 并打开节目详情（预览，不自动订阅）。
Future<void> openFeedUrl(BuildContext context, WidgetRef ref, String url) async {
  final s = ref.read(stringsProvider);
  try {
    final show =
        await withProgress(context, ValueNotifier(s.loadingFeed), () => ref.read(feedsProvider.notifier).fetch(url));
    if (context.mounted) openShow(context, show.id);
  } on Object catch (e) {
    if (context.mounted) showToast(context, feedErrorText(s, e));
  }
}

/// 打开在线搜到的单集：先读取所属节目的 RSS（读过就不再读），按标题找到这一集进详情；
/// 找不到（节目改过标题等）就进节目页。
Future<void> openEpisodeHit(BuildContext context, WidgetRef ref, EpisodeHit hit) async {
  final s = ref.read(stringsProvider);
  try {
    final id = showIdFor(hit.feedUrl);
    if (ref.read(feedsProvider)[id]?.partial ?? true) {
      await withProgress(
          context, ValueNotifier(s.loadingFeed), () => ref.read(feedsProvider.notifier).fetch(hit.feedUrl));
    }
    if (!context.mounted) return;
    final title = hit.title.trim();
    final ep = ref.read(episodesProvider).ofShow(id).where((e) => e.title.trim() == title).firstOrNull;
    if (ep != null) {
      openEpisode(context, ep.id);
    } else {
      openShow(context, id);
    }
  } on Object catch (e) {
    if (context.mounted) showToast(context, feedErrorText(s, e));
  }
}

/// 打开任意节目：示例节目或已读过 RSS 的直接进详情；搜索结果、榜单这类只有 RSS 地址的先读取再进（预览，不订阅）。
Future<void> openAnyShow(BuildContext context, WidgetRef ref, Show show) async {
  final url = show.feedUrl;
  if (url != null) {
    final cached = ref.read(feedsProvider)[show.id];
    if (cached == null) {
      // 还没读过：先用已知的名字和封面进节目页，RSS 在后台读，单集列表处显示加载中。
      registerPreviewShow(show);
      unawaited(ref.read(feedLoadProvider.notifier).load(url));
    } else if (cached.partial || DateTime.now().difference(cached.fetchedAt) > feedStaleAfter) {
      // 缓存旧了，或只有最近几集：先显示缓存，后台刷新。
      unawaited(ref.read(feedLoadProvider.notifier).load(url));
    }
  }
  openShow(context, show.id);
}

/// 订阅 / 取消订阅任意节目：轻震一下；还没读过 RSS 的先读取再订阅，失败时提示一句。
/// 节目页、榜单、搜索结果的订阅按钮都走这里。
Future<void> toggleSubscribeAny(BuildContext context, WidgetRef ref, Show show) async {
  HapticFeedback.lightImpact();
  final subscribed = ref.read(subscriptionsProvider).contains(show.id);
  if (subscribed || show.feedUrl == null || ref.read(feedsProvider).containsKey(show.id)) {
    ref.read(subscriptionsProvider.notifier).toggle(show.id);
    return;
  }
  registerPreviewShow(show); // 记下 Apple 封面，读完 RSS 后继续用它
  final feeds = ref.read(feedsProvider.notifier);
  // 有最近几集就先算订阅成功，完整的 RSS 在后台读。
  if (await feeds.showRecent(show)) {
    if (!ref.read(subscriptionsProvider).contains(show.id)) ref.read(subscriptionsProvider.notifier).toggle(show.id);
    unawaited(ref.read(feedLoadProvider.notifier).load(show.feedUrl!));
    return;
  }
  try {
    await feeds.subscribe(show.feedUrl!);
  } on Object catch (e) {
    if (context.mounted) showToast(context, feedErrorText(ref.read(stringsProvider), e));
  }
}

/// 下拉刷新：刷新所有 RSS 订阅，有失败时提示一句。
Future<void> refreshFeeds(BuildContext context, WidgetRef ref) async {
  final failed = await ref.read(feedsProvider.notifier).refreshAll();
  if (failed > 0 && context.mounted) showToast(context, ref.read(stringsProvider).refreshFailed(failed));
}

/// 弹出「通过 RSS 链接添加」：读取成功后订阅并打开详情。
Future<void> showAddFeedDialog(BuildContext context, WidgetRef ref) async {
  final s = ref.read(stringsProvider);
  final c = context.colors;
  final controller = TextEditingController();
  final url = await showDialog<String>(
    context: popupContext(context),
    builder: (ctx) => AlertDialog(
      backgroundColor: c.surface,
      title: Text(s.addByRssLink, style: ctx.text.titleMedium),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.url,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.pop(ctx, v),
        decoration: InputDecoration(hintText: s.rssLinkHint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
        TextButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          style: TextButton.styleFrom(foregroundColor: c.accent),
          child: Text(s.subscribe),
        ),
      ],
    ),
  );
  controller.dispose();
  if (url == null || url.trim().isEmpty || !context.mounted) return;
  try {
    final show = await withProgress(
        context, ValueNotifier(s.loadingFeed), () => ref.read(feedsProvider.notifier).subscribe(url));
    if (context.mounted) openShow(context, show.id);
  } on Object catch (e) {
    if (context.mounted) showToast(context, feedErrorText(s, e));
  }
}

/// 选一个 OPML 文件导入，显示进度与结果。
Future<void> importOpml(BuildContext context, WidgetRef ref) async {
  final s = ref.read(stringsProvider);
  // .opml 在 Android 上没有对应的 MIME 类型，按扩展名过滤会选不到文件，所以不限类型。
  final file = await FilePicker.pickFile(type: FileType.any);
  if (file == null || !context.mounted) return;
  final String xml;
  try {
    xml = utf8.decode(await file.readAsBytes(), allowMalformed: true);
  } on Object {
    if (context.mounted) showToast(context, s.errorNotOpml);
    return;
  }
  if (!context.mounted) return;
  // 进度放在底部的提示条里，不盖住界面：有的网站要等十几秒，期间照常浏览、收听，读到的节目陆续出现。
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final label = ValueNotifier(s.importing(0, 0));
  final bar = messenger.showSnackBar(SnackBar(
    content: ValueListenableBuilder(valueListenable: label, builder: (_, text, __) => Text(text)),
    behavior: SnackBarBehavior.floating,
    duration: const Duration(hours: 1),
  ));
  var open = true;
  unawaited(bar.closed.then((_) {
    open = false;
    label.dispose();
  }));
  String result;
  try {
    final r = await ref.read(feedsProvider.notifier).importOpml(xml, onProgress: (d, t) {
      if (open) label.value = s.importing(d, t);
    });
    result = s.importResult(r.ok, r.failed);
  } on FeedFormatException {
    result = s.errorNotOpml;
  }
  if (open) bar.close();
  messenger.showSnackBar(SnackBar(content: Text(result), behavior: SnackBarBehavior.floating));
}

/// 导出已订阅的 RSS 节目为 OPML，交给系统分享（存到文件、发给自己等）。
Future<void> exportOpml(BuildContext context, WidgetRef ref) async {
  final s = ref.read(stringsProvider);
  final xml = ref.read(feedsProvider.notifier).exportOpml();
  if (xml == null) {
    showToast(context, s.nothingToExport);
    return;
  }
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}isle-subscriptions.opml');
  await file.writeAsString(xml);
  // 分享面板不依赖 context，这里不需要 mounted 检查。
  await SharePlus.instance
      .share(ShareParams(files: [XFile(file.path, mimeType: 'text/x-opml')], subject: s.exportOpml));
}

/// 底部面板：通过 RSS 添加 / 导入 OPML / 导出 OPML。
Future<void> showFeedSheet(BuildContext context, WidgetRef ref, {bool includeAdd = true, bool includeExport = true}) {
  final s = ref.read(stringsProvider);
  final c = context.colors;
  // 关闭面板必须用面板自己的 context：用页面的 context 会关掉 Tab 里唯一的页面，导致黑屏。
  Widget item(BuildContext sheet, IconData icon, String title, String? sub, Future<void> Function() run) => ListTile(
        minTileHeight: 56,
        leading: Icon(icon, color: c.textPrimary),
        title: Text(title, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
        subtitle: sub == null ? null : Text(sub, style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
        onTap: () {
          Navigator.pop(sheet);
          run();
        },
      );
  Widget menu(BuildContext sheet) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (includeAdd)
              item(sheet, Icons.rss_feed_rounded, s.addByRssLink, null, () => showAddFeedDialog(context, ref)),
            item(sheet, Icons.file_download_outlined, s.importOpml, s.importOpmlSub, () => importOpml(context, ref)),
            if (includeExport)
              item(sheet, Icons.ios_share_rounded, s.exportOpml, s.exportOpmlSub, () => exportOpml(context, ref)),
          ],
        ),
      );
  if (isDesktop) return showPointerMenu(builder: menu, color: c.surface, radius: 22);
  return showModalBottomSheet<void>(
    context: popupContext(context),
    useRootNavigator: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    builder: (sheet) => SafeArea(child: menu(sheet)),
  );
}
