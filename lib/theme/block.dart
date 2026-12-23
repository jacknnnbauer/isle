import 'package:flutter/material.dart';

/// 「色块」外观的八个固定颜色。节目封面取出主色后对到最接近的一个（[nearestTone]），
/// 不直接用封面原色：原色常发灰，字也不一定看得清。每个颜色配什么字色是定死的。
enum BlockTone {
  tomato(Color(0xFFFF5533), Color(0xFFF24E2E)),
  sun(Color(0xFFFFD23F), Color(0xFFF2C530)),
  blue(Color(0xFF2B45FF), Color(0xFF3A50F5)),
  green(Color(0xFF12C584), Color(0xFF10B378)),
  lilac(Color(0xFFC8B6FF), Color(0xFFB7A3F5)),
  pink(Color(0xFFFF8AC4), Color(0xFFF07AB4)),
  sky(Color(0xFF8FD3FF), Color(0xFF7CC4F2)),
  lime(Color(0xFFC5E84A), Color(0xFFB5D83C));

  const BlockTone(this.light, this.dark);
  final Color light;
  final Color dark;

  Color of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// 色块上的文字、图标颜色：只有深蓝用白字。
  Color get on => this == blue ? Colors.white : kInk;

  /// 次要文字：同字色略淡，仍保持 4.5:1 以上。
  Color get onSoft => this == blue ? const Color(0xFFE6E9FF) : const Color(0xF017130F);

  /// 色块上的按钮底色与图标色。
  Color button(BuildContext context) => this == blue ? sun.of(context) : kInk;
  Color get onButton => this == blue ? kInk : Colors.white;

  /// 搭配的装饰色（花边、角落的图形）。
  BlockTone get partner => switch (this) {
        tomato => sun,
        sun => tomato,
        blue => sun,
        green => lime,
        lilac => pink,
        pink => lilac,
        sky => blue,
        lime => green,
      };
}

const kInk = Color(0xFF17130F);

/// 把任意颜色对到最接近的色块颜色；基本没有彩色（黑白灰）时返回 null。
BlockTone? nearestTone(Color color) {
  final c = HSLColor.fromColor(color);
  if (c.saturation < 0.12 || c.lightness < 0.06 || c.lightness > 0.96) return null;
  final h = c.hue;
  if (h < 28 || h >= 345) return c.lightness > 0.74 ? BlockTone.pink : BlockTone.tomato;
  if (h < 58) return BlockTone.sun;
  if (h < 105) return BlockTone.lime;
  if (h < 185) return BlockTone.green;
  if (h < 250) return c.lightness > 0.6 || (h < 205 && c.lightness > 0.45) ? BlockTone.sky : BlockTone.blue;
  if (h < 290) return BlockTone.lilac;
  return BlockTone.pink;
}

/// 没有封面、封面是黑白、或还没取到颜色时：按节目 id 固定分一个，每次打开都一样。
BlockTone toneFromId(String id) {
  var h = 0;
  for (final u in id.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return BlockTone.values[h % BlockTone.values.length];
}

/// 色块外观的大字：拉丁字母用 Bricolage Grotesque，中文用随包的思源黑体特粗（assets/fonts）。
TextStyle blockText(double size, {Color? color, double height = 1.12}) => TextStyle(
      fontFamily: 'Bricolage',
      fontFamilyFallback: const ['NotoSansSCBlack'],
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: height,
      letterSpacing: -size * 0.025,
      color: color,
    );
