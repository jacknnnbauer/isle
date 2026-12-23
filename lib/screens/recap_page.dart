import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/recap.dart';
import '../l10n/recap_strings.dart';
import '../state/listen_log.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import '../widgets/app_mark.dart';
import '../widgets/block_shapes.dart';
import '../widgets/common.dart' show speedLabel;
import '../widgets/cover.dart';

/// 每屏停留多久后自动翻到下一屏。
const kRecapSlideDuration = Duration(seconds: 6);

/// 大字标题：衬线粗体（系统衬线字体，不额外下载字体）。
const _serif = TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w900, height: 1.2, letterSpacing: -0.5);

/// 收听回顾：故事式全屏 8 屏。点右侧下一屏、点左侧上一屏、按住暂停、下滑关闭；每屏约 6 秒自动往后。
class RecapPage extends ConsumerStatefulWidget {
  const RecapPage({super.key});

  @override
  ConsumerState<RecapPage> createState() => _RecapPageState();
}

/// 一屏的配色和标题字体。经典、色块两种外观各一套，画面内容完全共用。
class _Palette {
  const _Palette(
    this.bg,
    this.fg, {
    this.hi = Colors.white,
    this.accent = const Color(0xFFE9B872),
    this.shape = const Color(0xFFE9B872),
    this.card = const Color(0xFFC9461A),
    this.cardInk = Colors.white,
    this.light = false,
    this.block = false,
  });

  /// 底色、正文色、标题色、强调色。
  final Color bg;
  final Color fg;
  final Color hi;
  final Color accent;

  /// 角落的装饰图形。
  final Color shape;

  /// 页面里那张大卡片（画像、分享）的底色和字色。
  final Color card;
  final Color cardInk;

  /// 浅底：状态栏、进度条、关闭按钮用深色。
  final bool light;
  final bool block;

  /// 标题字体：经典是衬线粗体，色块是随包的特粗大字。
  TextStyle get title => block ? blockText(30).copyWith(letterSpacing: -0.8) : _serif;

  /// 次要文字：经典按给定透明度变淡；色块底色鲜艳，变淡就看不清，几乎不减。
  Color soft(Color color, double alpha) => color.withValues(alpha: block ? 0.94 : alpha);

  /// 经典里写死的灰色，色块里换成正文色。
  Color muted(Color classic) => block ? soft(fg, 1) : classic;

  static _Palette of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_PaletteScope>()!.palette;
}

class _PaletteScope extends InheritedWidget {
  const _PaletteScope({required this.palette, required super.child});
  final _Palette palette;

  @override
  bool updateShouldNotify(_PaletteScope old) => old.palette != palette;
}

/// 经典外观每屏的颜色（取自节目封面那一组配色）。
const _classic = [
  _Palette(Color(0xFFC9461A), Colors.white),
  _Palette(Color(0xFF22303C), Colors.white),
  _Palette(Color(0xFF2F5D50), Color(0xFFDDE6E1)),
  _Palette(Color(0xFFF7F7F5), Color(0xFF111113), accent: Color(0xFFC9461A), light: true),
  _Palette(Color(0xFF5B4B8A), Color(0xFFEDE7FA)),
  _Palette(Color(0xFF7A3E2E), Color(0xFFE7DDCF)),
  _Palette(Color(0xFF3A2E14), Color(0xFFF2D16B),
      accent: Color(0xFFC9461A), card: Color(0xFFF2D16B), cardInk: Color(0xFF3A2E14)),
  _Palette(Color(0xFF111113), Colors.white),
];

/// 色块外观每屏的颜色。不分深浅色：全屏的大色块，深色模式下也一样鲜艳。
final _blocks = [
  for (final (tone, shape, card) in const [
    (BlockTone.tomato, BlockTone.sun, null),
    (BlockTone.blue, BlockTone.pink, null),
    (BlockTone.lilac, BlockTone.sky, null),
    (BlockTone.sun, null, null),
    (BlockTone.green, BlockTone.lime, null),
    (BlockTone.pink, BlockTone.tomato, null),
    (BlockTone.sky, BlockTone.lime, BlockTone.blue),
    (null, BlockTone.sun, BlockTone.tomato),
  ])
    _Palette(
      tone?.light ?? kInk,
      tone?.on ?? Colors.white,
      hi: tone?.on ?? Colors.white,
      accent: tone == null || tone == BlockTone.blue || card == BlockTone.blue ? BlockTone.sun.light : tone.on,
      shape: (shape ?? BlockTone.sun).light,
      card: (card ?? BlockTone.tomato).light,
      cardInk: (card ?? BlockTone.tomato).on,
      light: tone != null && tone != BlockTone.blue,
      block: true,
    ),
];

class _RecapPageState extends ConsumerState<RecapPage> with SingleTickerProviderStateMixin {
  static const count = 8;
  late final _progress = AnimationController(vsync: this, duration: kRecapSlideDuration)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && _index < count - 1) _go(_index + 1);
    })
    ..forward();
  int _index = 0;

  /// 每次进入一屏都换一个 key，入场动画重新播一遍。
  int _visit = 0;
  final _shareKey = GlobalKey();

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= count) return;
    HapticFeedback.selectionClick();
    setState(() {
      _index = i;
      _visit++;
    });
    _progress.forward(from: 0);
  }

  void _restart() => _go(0);

  Future<void> _share(RecapStrings t, int year) async {
    HapticFeedback.lightImpact();
    final boundary = _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/isle-recap-$year.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    await SharePlus.instance
        .share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], text: t.shareText(year)));
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(recapProvider);
    final t = RecapStrings(ref.watch(settingsProvider.select((s) => s.locale.languageCode == 'en')));
    final p = (context.colors.block ? _blocks : _classic)[_index];
    final pad = MediaQuery.paddingOf(context);
    final barColor = p.light ? const Color(0xFF111113) : Colors.white;

    final slide = switch (_index) {
      0 => _CoverSlide(r: r, t: t),
      1 => _TimeSlide(r: r, t: t),
      2 => _WhenSlide(r: r, t: t),
      3 => _TopShowsSlide(r: r, t: t),
      4 => _TasteSlide(r: r, t: t),
      5 => _HighlightsSlide(r: r, t: t),
      6 => _PersonaSlide(r: r, t: t),
      _ => _ShareSlide(r: r, t: t, cardKey: _shareKey, onShare: () => _share(t, r.year), onReplay: _restart),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: p.bg,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final w = MediaQuery.sizeOf(context).width;
            d.localPosition.dx < w * 0.35 ? _go(_index - 1) : _go(_index + 1);
          },
          onLongPressStart: (_) => _progress.stop(),
          onLongPressEnd: (_) => _progress.forward(),
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 400) Navigator.of(context).maybePop();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            color: p.bg,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 450),
                    child: KeyedSubtree(
                      key: ValueKey(_visit),
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: p.fg),
                        child: _PaletteScope(palette: p, child: _Frame(palette: p, index: _index, child: slide)),
                      ),
                    ),
                  ),
                ),
                // 顶部进度条。
                Positioned(
                  top: pad.top + 10,
                  left: 16,
                  right: 16,
                  child: AnimatedBuilder(
                    animation: _progress,
                    builder: (_, __) => Row(
                      children: [
                        for (var i = 0; i < count; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: i < _index ? 1 : (i == _index ? _progress.value : 0),
                                minHeight: 3,
                                backgroundColor: barColor.withValues(alpha: p.light ? 0.14 : 0.3),
                                valueColor: AlwaysStoppedAnimation(barColor.withValues(alpha: 0.95)),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: pad.top + 22,
                  right: 8,
                  child: IconButton(
                    tooltip: t.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close_rounded, color: barColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 内容区至少要这么高；更矮的屏幕整屏等比缩小。
const _minContentHeight = 680.0;

/// 每屏的底：右上角被裁掉的大圆 + 内容区留白。
class _Frame extends StatelessWidget {
  const _Frame({required this.palette, required this.index, required this.child});
  final _Palette palette;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final circle = switch (index) {
      0 => (palette.shape, 330.0, -110.0, -90.0),
      1 => (palette.shape, 260.0, -120.0, -70.0),
      4 => (palette.block ? palette.shape : palette.fg, 220.0, -100.0, -80.0),
      3 || 7 => null,
      _ => (palette.block ? palette.shape : palette.fg.withValues(alpha: 0.13), 270.0, -135.0, -95.0),
    };
    return Stack(
      children: [
        if (circle case (final color, final size, final right, final top))
          Positioned(
            right: right,
            top: top,
            child: palette.block
                ? Flower(size: size, petals: 6 + index % 4 * 2, depth: 0.08, color: color)
                : Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(26, pad.top + 72, 26, pad.bottom + 24),
          // 矮屏（如 360×640）放不下就整屏等比缩小，不裁内容、不溢出。
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxHeight >= _minContentHeight) return child;
              final k = box.maxHeight / _minContentHeight;
              return FittedBox(
                alignment: Alignment.topCenter,
                child: SizedBox(width: box.maxWidth / k, height: _minContentHeight, child: child),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 入场：延迟 [delay] 后淡入并上移。
class _Rise extends StatefulWidget {
  const _Rise({required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.delay + 700))..forward();
  late final _a = CurvedAnimation(
    parent: _c,
    curve: Interval(widget.delay / (widget.delay + 700), 1, curve: const Cubic(0.2, 0.9, 0.3, 1)),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: Offset(0, 16 * (1 - _a.value)), child: child),
        ),
      );
}

Widget _rise(int delay, Widget child) => _Rise(delay: delay, child: child);

class _Kicker extends StatelessWidget {
  const _Kicker(this.text, {this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final base = DefaultTextStyle.of(context).style.color ?? Colors.white;
    return Text(
      text,
      style: TextStyle(
        fontSize: skin.block ? 14 : 12,
        letterSpacing: skin.block ? 0.5 : 3,
        fontWeight: FontWeight.w700,
        color: color ?? skin.soft(base, 0.65),
      ),
    );
  }
}

// ---------------------------------------------------------------- 1 封面

class _CoverSlide extends StatefulWidget {
  const _CoverSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  State<_CoverSlide> createState() => _CoverSlideState();
}

class _CoverSlideState extends State<_CoverSlide> with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final t = widget.t;
    const heights = [.5, .8, .6, 1.0, .7, .9, .45, .75];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.brand)),
        const SizedBox(height: 22),
        _rise(300, Text('${widget.r.year}', style: skin.title.copyWith(fontSize: 64, color: skin.hi))),
        const SizedBox(height: 6),
        _rise(550, Text(t.coverTitle, style: skin.title.copyWith(fontSize: 30, color: skin.hi))),
        const SizedBox(height: 14),
        _rise(
          800,
          Text(t.coverSub, style: TextStyle(fontSize: 15, height: 1.7, color: skin.soft(skin.hi, 0.8))),
        ),
        const Spacer(),
        _rise(
          1050,
          SizedBox(
            height: 120,
            child: AnimatedBuilder(
              animation: _wave,
              builder: (_, __) => Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < heights.length; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    Container(
                      width: 14,
                      height: 120 *
                          heights[i] *
                          (0.35 + 0.65 * (0.5 + 0.5 * math.sin((_wave.value - i * 0.09) * 2 * math.pi)).abs()),
                      decoration: BoxDecoration(color: skin.hi, borderRadius: BorderRadius.circular(7)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 40),
        Text(t.tapToContinue, style: TextStyle(fontSize: 12, color: skin.soft(skin.hi, 0.6))),
      ],
    );
  }
}

// ---------------------------------------------------------------- 2 总时长

class _TimeSlide extends StatelessWidget {
  const _TimeSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final amber = skin.accent;
    final (n, unit) = t.amountParts(r.totalSeconds);
    final maxMonth = r.months.fold(0.0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.timeKicker)),
        const SizedBox(height: 18),
        _rise(
          300,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: n.toDouble()),
                  duration: const Duration(milliseconds: 1700),
                  curve: const Interval(0.18, 1, curve: Curves.easeOutCubic),
                  onEnd: HapticFeedback.lightImpact,
                  builder: (_, v, __) =>
                      Text('${v.round()}', style: skin.title.copyWith(fontSize: 92, color: amber, height: 1)),
                ),
                const SizedBox(width: 8),
                Text(unit, style: skin.title.copyWith(fontSize: 26, color: skin.hi)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _rise(
          550,
          Text.rich(
            TextSpan(children: [
              TextSpan(text: t.nonstopLead()),
              TextSpan(
                text: t.nonstop(r.totalSeconds),
                style: TextStyle(color: amber, fontWeight: FontWeight.w700),
              ),
              TextSpan(text: t.nonstopTail(r.episodes, r.shows)),
            ]),
            style: TextStyle(fontSize: 15, height: 1.75, color: skin.soft(skin.hi, 0.85)),
          ),
        ),
        const SizedBox(height: 22),
        _rise(
          800,
          Text(
            t.topMonth(r.topMonth, r.months[r.topMonth]),
            style: TextStyle(fontSize: 13, color: skin.soft(skin.hi, 0.6)),
          ),
        ),
        const Spacer(),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 12; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: 900 + 500 + i * 50),
                        curve: Interval((500 + i * 50) / (900 + 500 + i * 50), 1, curve: Curves.easeOutCubic),
                        builder: (_, k, __) => Container(
                          height: math.max(3, 112 * k * (maxMonth == 0 ? 0 : r.months[i] / maxMonth)),
                          decoration: BoxDecoration(
                            color: i == r.topMonth ? amber : amber.withValues(alpha: 0.35),
                            borderRadius:
                                const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(t.monthInitial(i), style: TextStyle(fontSize: 10, color: skin.soft(skin.hi, 0.55))),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 3 时段

class _WhenSlide extends StatelessWidget {
  const _WhenSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final fg = skin.fg;
    final maxDay = r.weekdays.fold(0.0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.whenKicker)),
        const SizedBox(height: 14),
        _rise(
          300,
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${t.youAre}\n'),
              TextSpan(text: t.listenTime(r.listenTime), style: TextStyle(color: skin.hi)),
            ]),
            style: skin.title.copyWith(fontSize: 34, color: fg),
          ),
        ),
        Expanded(
          child: _rise(
            550,
            Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1600),
                  curve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
                  builder: (_, k, __) => CustomPaint(
                    painter: _ClockPainter(r.hours, r.peakHour, k, t.clockLabel(r.peakHour), fg, skin.bg),
                  ),
                ),
              ),
            ),
          ),
        ),
        _rise(
          800,
          Text.rich(
            TextSpan(children: [
              TextSpan(text: t.peakLine(r.peakHour)),
              TextSpan(
                text: t.peakTime(r.peakHour),
                style: TextStyle(color: skin.hi, fontWeight: FontWeight.w700),
              ),
              TextSpan(text: t.peakTail(r.nightShare)),
            ]),
            style: TextStyle(fontSize: 15, height: 1.75, color: skin.soft(fg, 0.9)),
          ),
        ),
        const SizedBox(height: 18),
        _rise(
          1050,
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 34,
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: 0.18 + 0.7 * (maxDay == 0 ? 0 : r.weekdays[i] / maxDay)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(t.weekdays[i], style: TextStyle(fontSize: 11, color: fg)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 24 小时表盘：每个小时一根放射线，越长听得越多；最常听的那几个小时高亮。
class _ClockPainter extends CustomPainter {
  _ClockPainter(this.hours, this.peak, this.k, this.label, this.fg, this.bg);
  final List<double> hours;
  final int peak;
  final double k;
  final String label;
  final Color fg;
  final Color bg;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final unit = size.shortestSide / 300;
    final maxH = hours.fold(0.0, math.max);
    final sorted = [...hours]..sort();
    // 前 4 个小时高亮。
    final hot = sorted[20];
    for (var h = 0; h < 24; h++) {
      final a = h / 24 * 2 * math.pi - math.pi / 2;
      final r0 = 62 * unit;
      final r1 = r0 + (14 + (maxH == 0 ? 0 : hours[h] / maxH) * 62) * unit * k;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + dir * r0,
        c + dir * r1,
        Paint()
          ..color = hours[h] > 0 && hours[h] >= hot ? fg : fg.withValues(alpha: 0.32)
          ..strokeWidth = 7 * unit
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final h in [0, 6, 12, 18]) {
      final a = h / 24 * 2 * math.pi - math.pi / 2;
      _text(canvas, '$h', c + Offset(math.cos(a), math.sin(a)) * 44 * unit, 11 * unit, fg.withValues(alpha: 0.6));
    }
    canvas.drawCircle(c, 32 * unit * k, Paint()..color = fg);
    if (k > 0.6) _text(canvas, label, c, 13 * unit, bg, bold: true);
  }

  void _text(Canvas canvas, String s, Offset at, double size, Color color, {bool bold = false}) {
    final tp = TextPainter(
      text:
          TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w900 : null)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.k != k || old.hours != hours;
}

// ---------------------------------------------------------------- 4 最爱节目

class _TopShowsSlide extends StatelessWidget {
  const _TopShowsSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final accent = skin.accent;
    final tertiary = skin.muted(const Color(0xFF6B6B73));
    final first = r.topShows.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.topKicker, color: accent)),
        const SizedBox(height: 16),
        if (first != null)
          _rise(
            300,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Cover(show: first.show.toShow(first.id), size: 150, radius: skin.block ? 40 : 14),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('#1', style: skin.title.copyWith(fontSize: 54, color: accent, height: 1)),
                      const SizedBox(height: 6),
                      Text(
                        first.show.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, height: 1.2),
                      ),
                      const SizedBox(height: 4),
                      Text(t.topMeta(first.seconds, first.episodes), style: TextStyle(fontSize: 13, color: tertiary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (first != null) ...[
          const SizedBox(height: 18),
          _rise(
            550,
            Text(
              t.topShare(first.seconds / r.totalSeconds),
              style: TextStyle(fontSize: 14, height: 1.7, color: skin.muted(const Color(0xFF5C5C63))),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Divider(color: skin.block ? skin.fg.withValues(alpha: 0.2) : const Color(0xFFE8E8E4), height: 1),
        for (var i = 1; i < r.topShows.length; i++)
          _rise(
            550 + i * 200,
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w900, color: skin.muted(const Color(0xFF9A9AA2)))),
                  ),
                  Cover(show: r.topShows[i].show.toShow(r.topShows[i].id), size: 46, radius: skin.block ? 15 : 10),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.topShows[i].show.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        if (r.topShows[i].show.category.isNotEmpty)
                          Text(r.topShows[i].show.category,
                              maxLines: 1, style: TextStyle(fontSize: 12, color: tertiary)),
                      ],
                    ),
                  ),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: t.hours1(r.topShows[i].seconds),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                    TextSpan(text: t.hoursShort, style: const TextStyle(fontSize: 12)),
                  ])),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 5 口味

class _TasteSlide extends StatelessWidget {
  const _TasteSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final fg = skin.fg;
    final cats = r.categories.take(6).toList();
    final maxShare = cats.isEmpty ? 1.0 : cats.map((c) => c.$2).fold(0.0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.tasteKicker)),
        const SizedBox(height: 14),
        if (cats.isNotEmpty)
          _rise(
              300,
              Text(t.tasteTitle(cats.first.$1, cats.first.$2),
                  style: skin.title.copyWith(fontSize: 32, color: skin.hi))),
        const SizedBox(height: 10),
        _rise(
          550,
          Text(t.tasteSub(r.categories), style: TextStyle(fontSize: 14, height: 1.7, color: skin.soft(fg, 0.85))),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < cats.length; i++)
          _rise(
            800 + i * 120,
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(t.category(cats[i].$1), style: const TextStyle(fontSize: 14))),
                      Text('${(cats[i].$2 * 100).round()}%',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      height: 12,
                      color: fg.withValues(alpha: 0.14),
                      alignment: Alignment.centerLeft,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: cats[i].$2 / maxShare),
                        duration: const Duration(milliseconds: 1000),
                        curve: Curves.easeOutCubic,
                        builder: (_, w, __) => FractionallySizedBox(
                          widthFactor: w.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: fg.withValues(alpha: 1 - i * 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 6 高光

class _HighlightsSlide extends StatelessWidget {
  const _HighlightsSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final fg = skin.fg;
    BoxDecoration box(BlockTone tone) => skin.block
        ? BoxDecoration(color: tone.light, borderRadius: BorderRadius.circular(26))
        : BoxDecoration(
            color: fg.withValues(alpha: 0.1),
            border: Border.all(color: fg.withValues(alpha: 0.16)),
            borderRadius: BorderRadius.circular(18),
          );
    Widget tile(BlockTone tone, String big, String small) => Container(
          padding: const EdgeInsets.all(14),
          decoration: box(tone),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(big, style: skin.title.copyWith(fontSize: 26, color: fg)),
              ),
              const SizedBox(height: 4),
              Text(small, style: TextStyle(fontSize: 12, height: 1.5, color: skin.soft(fg, 0.7))),
            ],
          ),
        );
    final streak = r.streakStart == null
        ? tile(BlockTone.sun, t.days(r.days), t.daysListened)
        : tile(BlockTone.sun, t.days(r.longestStreak),
            '${t.longestStreak}\n${t.dateRange(r.streakStart!, r.longestStreak)}');
    final day = r.longestDay == null
        ? tile(BlockTone.sky, '—', t.longestDay)
        : tile(BlockTone.sky, t.hm(r.longestDaySeconds), '${t.longestDay}\n${t.dayWithWeek(r.longestDay!)}');
    final third = r.completion == null
        ? tile(BlockTone.lime, t.days(r.days), t.daysListened)
        : tile(BlockTone.lime, '${(r.completion! * 100).round()}%', t.finished);
    final speed = tile(
      BlockTone.tomato,
      speedLabel(r.favSpeed),
      '${t.goToSpeed}\n${r.savedSeconds >= 60 ? t.saved(r.savedSeconds) : t.noSpeed}',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.highlightsKicker)),
        const SizedBox(height: 14),
        _rise(300, Text(t.highlightsTitle, style: skin.title.copyWith(fontSize: 32, color: skin.hi))),
        const SizedBox(height: 22),
        _rise(
          550,
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: streak),
              const SizedBox(width: 10),
              Expanded(child: day),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        _rise(
          800,
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: third),
              const SizedBox(width: 10),
              Expanded(child: speed),
            ]),
          ),
        ),
        if (r.replay case final rp?) ...[
          const SizedBox(height: 10),
          _rise(
            1050,
            Container(
              padding: const EdgeInsets.all(14),
              decoration: box(BlockTone.lilac),
              child: Row(
                children: [
                  if (rp.show != null) ...[
                    Cover(show: rp.show!.toShow('replay'), size: 52, radius: 10),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.replayLead(rp.plays), style: TextStyle(fontSize: 12, color: skin.soft(fg, 0.7))),
                        const SizedBox(height: 2),
                        Text(
                          [if (rp.show != null) rp.show!.title, rp.title].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: skin.hi),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- 7 画像

class _PersonaSlide extends StatelessWidget {
  const _PersonaSlide({required this.r, required this.t});
  final Recap r;
  final RecapStrings t;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final ink = skin.cardInk;
    final p = r.persona;
    final topCat = r.categories.firstOrNull?.$1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(100, _Kicker(t.personaKicker)),
        const SizedBox(height: 10),
        _rise(300, Text(t.personaTitle(p), style: skin.title.copyWith(fontSize: 34, color: skin.hi, height: 1.15))),
        const SizedBox(height: 8),
        _rise(
          550,
          Text(t.personaDesc(p), style: TextStyle(fontSize: 14, height: 1.7, color: skin.soft(skin.fg, 0.85))),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _rise(
            800,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: skin.card, borderRadius: BorderRadius.circular(skin.block ? 36 : 26)),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: ink),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // 卡片本身是深色，图标底换成墨色，不和卡片混在一起。
                        const AppMark(size: 44, background: kInk),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.you, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                            Text(t.scoreLine(p), style: TextStyle(fontSize: 12, color: skin.soft(ink, 0.7))),
                          ],
                        ),
                      ],
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 1800),
                        curve: const Interval(0.45, 1, curve: Curves.easeOutBack),
                        builder: (_, k, __) => CustomPaint(
                          size: Size.infinite,
                          painter: _RadarPainter(
                              [for (final a in PersonaAxis.values) (t.axis(a), p.scores[a]!)], k, ink, skin.accent),
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tr in r.traits)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: ink.withValues(alpha: skin.block ? 0.16 : 0.1),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(t.trait(tr, topCat),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.axes, this.k, this.ink, this.fill);
  final List<(String, double)> axes;
  final double k;
  final Color ink;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 22;
    if (radius <= 0) return;
    Offset pt(int i, double r) {
      final a = i / axes.length * 2 * math.pi - math.pi / 2;
      return c + Offset(math.cos(a), math.sin(a)) * r;
    }

    final grid = Paint()
      ..color = ink.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke;
    for (final f in [1 / 3, 2 / 3, 1.0]) {
      canvas.drawPath(Path()..addPolygon([for (var i = 0; i < axes.length; i++) pt(i, radius * f)], true), grid);
    }
    final shape = Path()..addPolygon([for (var i = 0; i < axes.length; i++) pt(i, radius * axes[i].$2 * k)], true);
    canvas.drawPath(shape, Paint()..color = fill.withAlpha(0xD1));
    canvas.drawPath(
      shape,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < axes.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: axes[i].$1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pt(i, radius + 13) - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.k != k;
}

// ---------------------------------------------------------------- 8 分享

class _ShareSlide extends StatelessWidget {
  const _ShareSlide({
    required this.r,
    required this.t,
    required this.cardKey,
    required this.onShare,
    required this.onReplay,
  });
  final Recap r;
  final RecapStrings t;
  final GlobalKey cardKey;
  final VoidCallback onShare;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    final skin = _Palette.of(context);
    final stats = [
      t.amountParts(r.totalSeconds),
      (r.episodes, t.episodesUnit),
      (r.shows, t.showsUnit),
      (r.longestStreak, t.streakUnit),
    ];
    return Column(
      children: [
        _rise(100, _Kicker(t.shareKicker)),
        const SizedBox(height: 16),
        Expanded(
          child: _rise(
            300,
            Center(
              child: RepaintBoundary(
                key: cardKey,
                child: Container(
                  width: 270,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: skin.card,
                    borderRadius: BorderRadius.circular(skin.block ? 36 : 24),
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 20))],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -70,
                        top: -70,
                        child: skin.block
                            ? Flower(size: 190, petals: 8, depth: 0.09, color: skin.shape)
                            : Container(
                                width: 180,
                                height: 180,
                                decoration: BoxDecoration(color: skin.shape, shape: BoxShape.circle),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(color: skin.cardInk),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(t.shareBrand(r.year),
                                  style:
                                      TextStyle(fontSize: 11, letterSpacing: 2, color: skin.soft(skin.cardInk, 0.8))),
                              const SizedBox(height: 6),
                              Text(t.personaTitle(r.persona),
                                  style: skin.title.copyWith(fontSize: 24, color: skin.cardInk, height: 1.1)),
                              const SizedBox(height: 20),
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                childAspectRatio: 1.9,
                                children: [
                                  for (final (n, unit) in stats)
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('$n',
                                            style: skin.title.copyWith(fontSize: 28, color: skin.cardInk, height: 1.1)),
                                        Text(unit, style: TextStyle(fontSize: 11, color: skin.soft(skin.cardInk, 0.8))),
                                      ],
                                    ),
                                ],
                              ),
                              if (r.topShows.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  t.topLabel + r.topShows.take(3).map((s) => s.show.title).join(' / '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: skin.soft(skin.cardInk, 0.85)),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    for (final s in r.topShows.take(5)) ...[
                                      Cover(show: s.show.toShow(s.id), size: 38, radius: 8),
                                      const SizedBox(width: 6),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _rise(
          800,
          Row(
            children: [
              Expanded(
                  child: _PillAction(
                      label: t.replay, onTap: onReplay, bg: Colors.white.withValues(alpha: 0.12), fg: Colors.white)),
              const SizedBox(width: 10),
              Expanded(
                child: _PillAction(
                    label: t.share,
                    onTap: onShare,
                    bg: skin.block ? skin.accent : const Color(0xFFFF7A45),
                    fg: const Color(0xFF1A0E08)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PillAction extends StatelessWidget {
  const _PillAction({required this.label, required this.onTap, required this.bg, required this.fg});
  final String label;
  final VoidCallback onTap;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Center(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg))),
          ),
        ),
      );
}
