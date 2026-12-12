import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// 外观实验室与首页编辑共用的设置控件。
/// 全部样式来自 design_tokens；滑杆拖动即回调，配置立即生效。

/// 分组：标题 + 说明 + 卡片内容。
class LabSection extends StatelessWidget {
  const LabSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.sectionGap,
        AppSpace.pageMargin,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppType.sectionTitle.copyWith(color: p.textPrimary),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.sm,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.divider),
            ),
            // Material 透明层：让卡片内 ListTile 的水波纹可见。
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 滑杆行：标签 + 当前值 + Slider。拖动实时回调（实时预览）。
class LabSlider extends StatelessWidget {
  const LabSlider({
    super.key,
    required this.label,
    required this.value,
    required this.range,
    required this.onChanged,
    this.format,
    this.hint,
  });

  final String label;
  final double value;
  final ({double min, double max}) range;

  /// null 表示禁用（灰显）。
  final ValueChanged<double>? onChanged;
  final String Function(double value)? format;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final enabled = onChanged != null;
    final clamped = value.clamp(range.min, range.max).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppType.bodySmall.copyWith(
                    color: enabled ? p.textPrimary : p.textTertiary,
                  ),
                ),
              ),
              Text(
                format?.call(clamped) ?? clamped.toStringAsFixed(2),
                style: AppType.caption.copyWith(color: p.textSecondary),
              ),
            ],
          ),
          if (hint != null)
            Text(hint!, style: AppType.caption.copyWith(color: p.textTertiary)),
          Slider(
            value: clamped,
            min: range.min,
            max: range.max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// 单选 chips 行（可横向滚动，避免窄屏溢出）。
class LabChips<T> extends StatelessWidget {
  const LabChips({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.hint,
  });

  final String label;
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppType.bodySmall.copyWith(color: p.textPrimary)),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(hint!, style: AppType.caption.copyWith(color: p.textTertiary)),
          ],
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final (value, text) in options)
                ChoiceChip(
                  label: Text(text),
                  selected: value == selected,
                  showCheckmark: false,
                  onSelected: (_) => onSelected(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 开关行。
class LabSwitch extends StatelessWidget {
  const LabSwitch({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppType.bodySmall.copyWith(color: p.textPrimary),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppType.caption.copyWith(color: p.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// 颜色色板：null 表示「默认/跟随」（斜线圆），其余为 ARGB int。
class LabColorSwatches extends StatelessWidget {
  const LabColorSwatches({
    super.key,
    required this.label,
    required this.colors,
    required this.selected,
    required this.onSelected,
    this.nullLabel = '默认',
    this.hint,
  });

  final String label;
  final List<int?> colors;
  final int? selected;
  final ValueChanged<int?> onSelected;
  final String nullLabel;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppType.bodySmall.copyWith(color: p.textPrimary)),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(hint!, style: AppType.caption.copyWith(color: p.textTertiary)),
          ],
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            children: [
              for (final color in colors)
                GestureDetector(
                  onTap: () => onSelected(color),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color == null ? p.surfaceAlt : Color(color),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: color == selected ? p.brand : p.divider,
                            width: color == selected ? 2.5 : 1,
                          ),
                        ),
                        child: color == null
                            ? Icon(
                                Icons.block_outlined,
                                size: 18,
                                color: p.textTertiary,
                              )
                            : color == selected
                            ? Icon(
                                Icons.check,
                                size: 18,
                                color: Color(color).computeLuminance() > 0.5
                                    ? Colors.black54
                                    : Colors.white,
                              )
                            : null,
                      ),
                      if (color == null) ...[
                        const SizedBox(height: 2),
                        Text(
                          nullLabel,
                          style: AppType.caption.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 分组内分隔线。
class LabDivider extends StatelessWidget {
  const LabDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, color: Palette.of(context).divider);
  }
}
