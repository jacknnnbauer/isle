import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/library.dart';
import '../../state/settings.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/now_playing_orb.dart';
import '../../widgets/search_results.dart';
import '../../widgets/topic_grid.dart';

/// 「色块」外观的搜索页版式；输入、提交的逻辑仍在 [RichSearchPage] 里。
class BlockSearchView extends ConsumerWidget {
  const BlockSearchView({
    super.key,
    required this.controller,
    required this.submitted,
    required this.scope,
    required this.onScope,
    required this.onSubmit,
    required this.onChanged,
    required this.onSearch,
    required this.onClear,
  });

  final TextEditingController controller;

  /// 已提交的搜索词；为空时显示最近搜索、热门和话题。
  final String submitted;
  final int scope;
  final ValueChanged<int> onScope;
  final ValueChanged<String> onSubmit;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSearch;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    OutlineInputBorder border(BorderSide side) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: side);
    final input = context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700);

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
                  Text(s.search, style: blockText(32, color: c.textPrimary)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.search,
                onSubmitted: onSubmit,
                onChanged: onChanged,
                style: input,
                cursorColor: c.textPrimary,
                decoration: InputDecoration(
                  hintText: s.searchHint,
                  hintStyle: input?.copyWith(color: c.textTertiary),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 18, right: 10),
                    child: Icon(Icons.search_rounded, size: 26, color: c.textPrimary),
                  ),
                  suffixIcon: controller.text.isEmpty
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: TapIcon(icon: Icons.close_rounded, size: 22, label: s.clear, onTap: onClear),
                        ),
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  enabledBorder: border(BorderSide.none),
                  focusedBorder: border(BorderSide(color: c.textPrimary, width: 2.5)),
                ),
              ),
            ),
            if (submitted.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Segmented(
                    labels: [s.categories[0], s.shows, s.episodes, s.hosts],
                    index: scope,
                    onChanged: onScope,
                  ),
                ),
              ),
              SearchResults(query: submitted, scope: SearchScope.values[scope]),
            ] else ...[
              _Recent(onSearch: onSearch),
              const SizedBox(height: 26),
              SectionHeader(title: s.hotSearches),
              const SizedBox(height: 10),
              _HotTerms(terms: s.hotTerms, onSearch: onSearch),
              const SizedBox(height: 24),
              SectionHeader(title: s.browseCategories),
              const SizedBox(height: 10),
              TopicGrid(onTap: (i) => onSearch(s.categories[i + 1])),
            ],
          ],
        ),
      ),
    );
  }
}

/// 最近搜索：一行横滑的胶囊，每个都能单独删。
class _Recent extends ConsumerWidget {
  const _Recent({required this.onSearch});
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final recent = ref.watch(recentSearchesProvider);
    if (recent.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
              title: s.recentSearches, action: s.clear, onAction: ref.read(recentSearchesProvider.notifier).clear),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Row(
              children: [
                for (final q in recent)
                  Container(
                    height: Space.minTap,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(22)),
                    child: Row(
                      children: [
                        Semantics(
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onSearch(q),
                            child: Container(
                              height: Space.minTap,
                              padding: const EdgeInsets.only(left: 17),
                              alignment: Alignment.center,
                              child: Text(q, style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: '${s.remove} $q',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => ref.read(recentSearchesProvider.notifier).remove(q),
                            child: SizedBox(
                              width: 38,
                              height: Space.minTap,
                              child: Icon(Icons.close_rounded, size: 16, color: c.textTertiary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 热门搜索：前三名是并排的色块，第 4～7 名两列小字。
class _HotTerms extends StatelessWidget {
  const _HotTerms({required this.terms, required this.onSearch});
  final List<String> terms;
  final ValueChanged<String> onSearch;

  static const _tones = [BlockTone.tomato, BlockTone.lilac, BlockTone.lime];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rest = terms.skip(3).take(4).toList();
    Widget small(int i) => Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSearch(rest[i]),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Row(
                children: [
                  SizedBox(width: 26, child: Text('${i + 4}', style: blockText(19, color: c.textTertiary))),
                  Expanded(
                    child: Text(rest[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, tone) in _tones.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      button: true,
                      child: GestureDetector(
                        onTap: () => onSearch(terms[i]),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 116),
                          padding: const EdgeInsets.fromLTRB(13, 11, 10, 13),
                          decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(27)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${i + 1}', style: blockText(36, color: tone.on)),
                              Text(terms[i],
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.labelLarge
                                      ?.copyWith(color: tone.on, fontWeight: FontWeight.w700, height: 1.3)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Column(
            children: [
              for (var i = 0; i < rest.length; i += 2)
                Row(children: [
                  Expanded(child: small(i)),
                  const SizedBox(width: 12),
                  Expanded(child: i + 1 < rest.length ? small(i + 1) : const SizedBox.shrink()),
                ]),
            ],
          ),
        ),
      ],
    );
  }
}
