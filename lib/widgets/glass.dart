import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 玻璃/导航层封装：页面只用这里的组件，不直接依赖 prism_ui 的细节。
/// 玻璃只用在导航与控制层（底部 dock、搜索框、小按钮），内容区保持实底。

/// 自绘图标（prism_ui 的 Glyph 引擎，24x24 网格）。
abstract final class AppGlyphs {
  static const book = Glyph([
    GlyphBox(5, 4, 19, 20, 2),
    GlyphPolyline([
      GlyphVertex(9, 4),
      GlyphVertex(9, 20),
    ], role: GlyphRole.line),
  ]);

  static const star = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 4),
      GlyphVertex(14.2, 9.6),
      GlyphVertex(20, 10.2),
      GlyphVertex(15.6, 14),
      GlyphVertex(17, 19.6),
      GlyphVertex(12, 16.4),
      GlyphVertex(7, 19.6),
      GlyphVertex(8.4, 14),
      GlyphVertex(4, 10.2),
      GlyphVertex(9.8, 9.6),
      GlyphVertex(12, 4),
    ]),
  ]);

  static const clock = Glyph([
    GlyphCircle(12, 12, 8),
    GlyphPolyline([
      GlyphVertex(12, 8),
      GlyphVertex(12, 12.4),
      GlyphVertex(15.2, 14),
    ], role: GlyphRole.line),
  ]);

  static const speaker = Glyph([
    GlyphPolyline([
      GlyphVertex(4, 10),
      GlyphVertex(8, 10),
      GlyphVertex(13, 5.5),
      GlyphVertex(13, 18.5),
      GlyphVertex(8, 14),
      GlyphVertex(4, 14),
      GlyphVertex(4, 10),
    ]),
    GlyphArc(14, 12, 4.5, -0.9, 1.8, role: GlyphRole.line),
  ]);

  static const search = Glyphs.search;
  static const back = Glyphs.chevronBack;
  static const chevronDown = Glyphs.chevronDown;
  static const close = Glyphs.close;

  /// 左上菜单：两条横线（第二条短一截）。
  static const menu = Glyph([
    GlyphPolyline([
      GlyphVertex(4, 9),
      GlyphVertex(20, 9),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(4, 15),
      GlyphVertex(15, 15),
    ], role: GlyphRole.line),
  ]);

  static const plus = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 5),
      GlyphVertex(12, 19),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5, 12),
      GlyphVertex(19, 12),
    ], role: GlyphRole.line),
  ]);

  /// 每日一词：日历。
  static const calendar = Glyph([
    GlyphBox(4, 6, 20, 20, 2),
    GlyphPolyline([
      GlyphVertex(4, 10),
      GlyphVertex(20, 10),
    ], role: GlyphRole.line),
    GlyphPolyline([GlyphVertex(8, 4), GlyphVertex(8, 8)], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(16, 4),
      GlyphVertex(16, 8),
    ], role: GlyphRole.line),
  ]);

  /// 每日语录：引号。
  static const quote = Glyph([
    GlyphCircle(8, 10, 2.6, solid: true),
    GlyphCircle(16.5, 10, 2.6, solid: true),
    GlyphPolyline([
      GlyphVertex(10.4, 9),
      GlyphVertex(7.6, 16),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(18.9, 9),
      GlyphVertex(16.1, 16),
    ], role: GlyphRole.line),
  ]);

  /// 随机一词：骰子。
  static const dice = Glyph([
    GlyphBox(4, 4, 20, 20, 4),
    GlyphCircle(8.5, 8.5, 1.4, solid: true),
    GlyphCircle(12, 12, 1.4, solid: true),
    GlyphCircle(15.5, 15.5, 1.4, solid: true),
  ]);

  /// 设置：齿轮（圆 + 八个齿点）。
  static const gear = Glyph([
    GlyphCircle(12, 12, 3.2),
    GlyphCircle(12, 12, 7),
    GlyphPolyline([
      GlyphVertex(12, 2.8),
      GlyphVertex(12, 5),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(12, 19),
      GlyphVertex(12, 21.2),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(2.8, 12),
      GlyphVertex(5, 12),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(19, 12),
      GlyphVertex(21.2, 12),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(5.5, 5.5),
      GlyphVertex(7, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(17, 17),
      GlyphVertex(18.5, 18.5),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(18.5, 5.5),
      GlyphVertex(17, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(7, 17),
      GlyphVertex(5.5, 18.5),
    ], role: GlyphRole.line),
  ]);

  /// 清除历史：垃圾桶。
  static const trash = Glyph([
    GlyphBox(6, 7, 18, 20, 1.5),
    GlyphPolyline([
      GlyphVertex(4, 7),
      GlyphVertex(20, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(9.5, 7),
      GlyphVertex(9.5, 4.5),
      GlyphVertex(14.5, 4.5),
      GlyphVertex(14.5, 7),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(10, 11),
      GlyphVertex(10, 16),
    ], role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(14, 11),
      GlyphVertex(14, 16),
    ], role: GlyphRole.line),
  ]);
}

/// 底部悬浮玻璃 dock（三 tab）。
class AppDock extends StatelessWidget {
  const AppDock({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationDock(
      selectedIndex: selectedIndex,
      onSelected: onSelected,
      destinations: const [
        NavigationDockDestination(glyph: AppGlyphs.search, label: '查词'),
        NavigationDockDestination(glyph: AppGlyphs.book, label: '生词本'),
        NavigationDockDestination(glyph: AppGlyphs.clock, label: '历史'),
      ],
    );
  }
}

/// 悬浮胶囊搜索框。
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SearchField(
      controller: controller,
      hintText: '输入英文单词',
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}

/// 小玻璃图标按钮（发音、收藏等）。
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.glyph,
    required this.onPressed,
    this.tooltip,
    this.selected = false,
  });

  final Glyph glyph;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: GlyphIcon(
        glyph,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}
