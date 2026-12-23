import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_audio.dart';

/// 设了环境变量 SHOTS=目录 时，把页面渲染成图片存过去（人工看样子用）；平时不存。
final shotsDir = Platform.environment['SHOTS'];

Future<void> shot(WidgetTester tester, String name) async {
  if (shotsDir == null) return;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final size = tester.view.physicalSize;
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$shotsDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
  tester.takeException(); // 出图时谷歌字体的联网加载会报错，和页面无关
}

Future<void> loadFontFile(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())))).load();
}

Future<ProviderContainer> openBlock(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  String settings = '{"onboarded": true, "look": "block"}',
  Map<String, Object> prefsValues = const {},
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({StoreKeys.settings: settings, ...prefsValues});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
    ],
    child: const PodcastApp(),
  ));
  await settle(tester);
  return ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
}

/// 播放时花边和波浪一直在动，不能用 pumpAndSettle。
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> loadBlockFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await loadFontFile('Bricolage', 'assets/fonts/BricolageGrotesque-Bold.ttf');
  await loadFontFile('NotoSansSCBlack', 'assets/fonts/NotoSansSC-Black-GB2312.ttf');
  if (shotsDir != null) {
    await loadFontFile('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    for (final w in ['regular', '500', '600', '700', '800', '900']) {
      await loadFontFile('PlusJakartaSans_$w', 'C:/Windows/Fonts/msyh.ttc');
    }
  }
}
