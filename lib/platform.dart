import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 是不是电脑版（Windows）。
bool get isDesktop => defaultTargetPlatform == TargetPlatform.windows;

/// 这一页够不够宽，够宽就把手机上的竖排改成多列。
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 620;
