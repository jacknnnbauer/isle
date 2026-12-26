import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform.dart';

/// 电脑版导航胶囊里的搜索框和搜索页共用的输入内容。
class SearchBox {
  final controller = TextEditingController();
  final focus = FocusNode();

  /// 当前搜索页的提交方法。
  ValueChanged<String>? submit;
}

final searchBoxProvider = Provider<SearchBox>((ref) {
  final box = SearchBox();
  ref.onDispose(() {
    box.controller.dispose();
    box.focus.dispose();
  });
  return box;
});

/// 搜索框在外框里（导航胶囊展开的那种），搜索页就不再放自己的标题和输入框。
class SearchInFrame extends InheritedWidget {
  const SearchInFrame({super.key, required this.value, required super.child});
  final bool value;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SearchInFrame>()?.value ?? false;

  @override
  bool updateShouldNotify(SearchInFrame old) => old.value != value;
}

/// 各外观搜索页共用的输入：手机上用自己的，电脑版用 [SearchBox] 里的。
mixin SearchInput<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final SearchBox? _box = isDesktop ? ref.read(searchBoxProvider) : null;
  late final controller = _box?.controller ?? TextEditingController();

  /// 已提交的搜索词；为空时显示最近搜索、热门等。
  String submitted = '';

  void submit(String raw);

  @override
  void initState() {
    super.initState();
    _box?.submit = submit;
    controller.addListener(_changed);
  }

  void _changed() => setState(() {
        if (controller.text.trim().isEmpty) submitted = '';
      });

  void unfocus() {
    FocusScope.of(context).unfocus();
    _box?.focus.unfocus();
  }

  @override
  void dispose() {
    controller.removeListener(_changed);
    if (_box case final box?) {
      if (box.submit == submit) box.submit = null;
    } else {
      controller.dispose();
    }
    super.dispose();
  }
}
