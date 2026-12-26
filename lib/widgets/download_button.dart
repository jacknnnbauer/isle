import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../download/downloader.dart';
import '../state/downloads.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'desktop_popup.dart';

/// 单集的下载按钮（44×44）：未下载 → 下载；下载中 → 进度圈，点了取消；已下载 → 点了确认删除；失败 → 点了重试。
class DownloadButton extends ConsumerWidget {
  const DownloadButton({super.key, required this.episode, this.size = 22, this.idleColor, this.tint});
  final Episode episode;
  final double size;
  final Color? idleColor;

  /// 所有状态都用这个颜色（放在色块上时）。
  final Color? tint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final record = ref.watch(downloadsProvider.select((m) => m[episode.id]));
    final dls = ref.read(downloadsProvider.notifier);

    final (String label, Widget icon, VoidCallback onTap) = switch (record) {
      null => (
          s.download,
          Icon(Icons.download_rounded, size: size, color: tint ?? idleColor ?? c.textSecondary),
          () => dls.download(episode)
        ),
      DownloadRecord(done: true) => (
          s.downloaded,
          Icon(Icons.download_done_rounded, size: size, color: tint ?? c.accent),
          () => confirmDeleteDownload(context, ref, episode),
        ),
      DownloadRecord(status: DlStatus.failed) => (
          s.downloadFailed,
          Icon(Icons.error_outline_rounded, size: size, color: tint ?? c.danger),
          () => dls.download(episode),
        ),
      final r => (
          r.progress == null ? s.waitingDownload : s.downloadingPercent((r.progress! * 100).round()),
          _Progress(
              value: r.progress,
              size: size,
              color: tint ?? c.accent,
              track: tint?.withValues(alpha: 0.28) ?? c.divider,
              stop: tint ?? c.textSecondary),
          () => dls.cancel(episode.id),
        ),
    };
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Clickable(
        onTap: onTap,
        child: SizedBox(width: Space.minTap, height: Space.minTap, child: Center(child: icon)),
      ),
    );
  }
}

/// 下载中：外圈进度 + 中间停止方块（暗示可以点了取消）。进度未知时转圈。
class _Progress extends StatelessWidget {
  const _Progress(
      {required this.value, required this.size, required this.color, required this.track, required this.stop});
  final double? value;
  final double size;
  final Color color;
  final Color track;
  final Color stop;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(value: value, strokeWidth: 2.2, color: color, backgroundColor: track),
          Container(width: size * 0.3, height: size * 0.3, color: stop),
        ],
      ),
    );
  }
}

/// 删除下载前确认。
Future<void> confirmDeleteDownload(BuildContext context, WidgetRef ref, Episode e) async {
  final s = ref.read(stringsProvider);
  final c = context.colors;
  final ok = await showDialog<bool>(
    context: popupContext(context),
    builder: (ctx) => AlertDialog(
      backgroundColor: c.surface,
      title: Text(s.deleteDownloadTitle, style: ctx.text.titleMedium),
      content: Text(s.deleteDownloadBody(e.fullTitle), style: ctx.text.bodyMedium?.copyWith(color: c.textSecondary)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: c.danger),
          child: Text(s.delete),
        ),
      ],
    ),
  );
  if (ok == true) await ref.read(downloadsProvider.notifier).delete(e.id);
}

/// 字节数显示为 MB / GB。
String formatBytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(1)} GB' : '${mb.round()} MB';
}
