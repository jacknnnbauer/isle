import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/library.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/now_playing_orb.dart';
import '../../widgets/search_results.dart';
import '../../widgets/topic_grid.dart';
import '../block/block_search.dart';

/// 丰富模式搜索：从首页右上角进入。
class RichSearchPage extends ConsumerStatefulWidget {
  const RichSearchPage({super.key});

  @override
  ConsumerState<RichSearchPage> createState() => _RichSearchPageState();
}

class _RichSearchPageState extends ConsumerState<RichSearchPage> {
  final _controller = TextEditingController();
  int _scope = 0;

  /// 已提交的搜索词；为空时显示最近搜索、热门与分类。
  String _submitted = '';

  void _submit(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    // 粘贴的是 RSS 链接：直接打开节目。
    if (looksLikeUrl(q)) {
      openFeedUrl(context, ref, q);
      return;
    }
    ref.read(recentSearchesProvider.notifier).add(q);
    setState(() => _submitted = q);
  }

  void _searchFor(String q) {
    _controller.text = q;
    _submit(q);
  }

  void _clear() {
    _controller.clear();
    setState(() => _submitted = '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final recent = ref.watch(recentSearchesProvider);
    // 示例热词：替换为接口数据。
    final hot = s.hotTerms;

    if (c.block) {
      return BlockSearchView(
        controller: _controller,
        submitted: _submitted,
        scope: _scope,
        onScope: (i) => setState(() => _scope = i),
        onSubmit: _submit,
        onChanged: (v) {
          if (v.isEmpty && _submitted.isNotEmpty) _clear();
          setState(() {}); // 刷新右侧的清除按钮
        },
        onSearch: _searchFor,
        onClear: _clear,
      );
    }

    return Scaffold(
      body: OrbOverlay(
        orb: const NowPlayingOrb(),
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, top + 6, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  TapIcon(icon: Icons.arrow_back_ios_new_rounded, size: 20, label: s.back, onTap: () => context.pop()),
                  Text(s.search, style: context.text.headlineMedium),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 14, Space.page, 0),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onSubmitted: _submit,
                onChanged: (v) {
                  if (v.isEmpty && _submitted.isNotEmpty) _clear();
                  setState(() {}); // 刷新右侧的清除 / 语音按钮
                },
                style: context.text.bodyLarge,
                decoration: InputDecoration(
                  hintText: s.searchHint,
                  hintStyle: context.text.bodyLarge?.copyWith(color: c.textTertiary),
                  prefixIcon: Icon(Icons.search_rounded, color: c.textTertiary),
                  suffixIcon: _controller.text.isEmpty
                      // TODO: 语音搜索。
                      ? Icon(Icons.mic_none_rounded, color: c.textSecondary)
                      : TapIcon(
                          icon: Icons.cancel_outlined, size: 20, label: s.clear, color: c.textTertiary, onTap: _clear),
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Radii.button),
                    borderSide: BorderSide(color: c.divider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Radii.button),
                    borderSide: BorderSide(color: c.accent, width: 1.5),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 0),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _scope = i),
                        child: AnimatedContainer(
                          duration: Motion.state,
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _scope == i ? c.textPrimary : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text([s.categories[0], s.shows, s.episodes, s.hosts][i],
                              style: context.text.labelLarge?.copyWith(
                                color: _scope == i ? c.bg : c.textSecondary,
                              )),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_submitted.isNotEmpty) ...[
              const SizedBox(height: 8),
              SearchResults(query: _submitted, scope: SearchScope.values[_scope]),
            ] else ...[
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Row(
                    children: [
                      Expanded(child: Text(s.recentSearches, style: context.text.titleSmall)),
                      TextButton(
                        onPressed: ref.read(recentSearchesProvider.notifier).clear,
                        style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.textTertiary),
                        child: Text(s.clear, style: context.text.labelLarge?.copyWith(color: c.textTertiary)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  child: Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      for (final q in recent)
                        _RecentChip(
                          label: q,
                          removeLabel: s.remove,
                          onTap: () => _searchFor(q),
                          onRemove: () => ref.read(recentSearchesProvider.notifier).remove(q),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Text(s.hotSearches, style: context.text.titleSmall),
              ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: Space.page),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.cover)),
                child: Column(
                  children: [
                    for (var row = 0; row < hot.length; row += 2)
                      Row(
                        children: [
                          for (final i in [row, row + 1]) ...[
                            if (i == row + 1) const SizedBox(width: 16),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _searchFor(hot[i]),
                                child: SizedBox(
                                  height: 46,
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        child: Text('${i + 1}',
                                            style: context.text.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: i < 3 ? c.accent : c.textTertiary,
                                            )),
                                      ),
                                      Expanded(
                                        child: Text(hot[i],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w500)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: Text(s.browseCategories, style: context.text.titleSmall),
              ),
              const SizedBox(height: 12),
              // 分类名取首页分类（去掉「全部」），点了按分类名搜索。
              TopicGrid(onTap: (i) => _searchFor(s.categories[i + 1])),
            ],
          ],
        ),
      ),
    );
  }
}

/// 最近搜索：时钟图标 + 关键词 + 删除按钮，高 40。
class _RecentChip extends StatelessWidget {
  const _RecentChip({required this.label, required this.removeLabel, required this.onTap, required this.onRemove});
  final String label;
  final String removeLabel;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.small),
        border: Border.all(color: c.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history_rounded, size: 16, color: c.textTertiary),
                const SizedBox(width: 6),
                Text(label,
                    style: context.text.labelLarge?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: '$removeLabel $label',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: SizedBox(width: 32, height: 40, child: Icon(Icons.close_rounded, size: 14, color: c.textTertiary)),
            ),
          ),
        ],
      ),
    );
  }
}
