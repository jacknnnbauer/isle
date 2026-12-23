import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/library.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/search_results.dart';

/// 简洁模式搜索：只有输入框与结果，没有热门与分类。
class SimpleSearchPage extends ConsumerStatefulWidget {
  const SimpleSearchPage({super.key});

  @override
  ConsumerState<SimpleSearchPage> createState() => _SimpleSearchPageState();
}

class _SimpleSearchPageState extends ConsumerState<SimpleSearchPage> {
  final _controller = TextEditingController();

  /// 已提交的搜索词；也可以直接粘贴 RSS 链接。
  String _submitted = '';

  void _submit(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    if (looksLikeUrl(q)) {
      openFeedUrl(context, ref, q);
      return;
    }
    ref.read(recentSearchesProvider.notifier).add(q);
    setState(() => _submitted = q);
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

    return Scaffold(
      backgroundColor: c.bgSimple,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.pageSimple, 6, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _submit,
                      onChanged: (v) {
                        if (v.trim().isEmpty) setState(() => _submitted = '');
                      },
                      style: context.text.bodyLarge,
                      decoration: InputDecoration(
                        hintText: s.searchHintSimple,
                        hintStyle: context.text.bodyLarge?.copyWith(color: c.textTertiary),
                        prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.textTertiary),
                        filled: true,
                        fillColor: c.segmentTrack,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border:
                            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.pop(),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.textPrimary),
                    child: Text(s.cancel, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            if (_submitted.isEmpty)
              Expanded(
                child: Center(
                  child: Text(s.searchEmptyHint,
                      textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                ),
              )
            else
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 12, bottom: 40),
                  children: [SearchResults(query: _submitted, simple: true)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
