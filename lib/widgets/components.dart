import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'glass.dart';

/// 共用组件：全部样式来自 design_tokens，页面不另定义。

/// 区块标题（17/600）+ 可选右侧文字按钮。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppType.sectionTitle.copyWith(color: p.textPrimary),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: p.brand,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// 小标签：考试标签 / 同义词 / 反义词。圆角 8，中性底，不做胶囊堆叠。
class InfoTag extends StatelessWidget {
  const InfoTag({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
      ),
      child: Text(
        label,
        style: AppType.caption.copyWith(color: p.textSecondary),
      ),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
        child: box,
      ),
    );
  }
}

/// 44×44 线性图标按钮。
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return IconButton(
      icon: Icon(icon, size: AppSpace.icon),
      tooltip: tooltip,
      color: color ?? p.textSecondary,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
    );
  }
}

/// 空 / 错误状态：图标 + 一行说明，无插画堆砌。
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: p.textTertiary),
          const SizedBox(height: AppSpace.md),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppType.secondary.copyWith(
              color: p.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// 查词搜索框：真液态玻璃容器，高 54、圆角 27，聚焦时玻璃加厚。
class WordSearchField extends StatefulWidget {
  const WordSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    this.autofocus = false,
    this.height = 54,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final bool autofocus;
  final double height;

  @override
  State<WordSearchField> createState() => _WordSearchFieldState();
}

class _WordSearchFieldState extends State<WordSearchField> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AnimatedScale(
      scale: _focused ? 1.01 : 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: GlassSurface(
        thick: _focused,
        borderRadius: BorderRadius.circular(widget.height / 2),
        child: SizedBox(
          height: widget.height,
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            style: AppType.body.copyWith(color: p.textPrimary),
            cursorColor: p.brand,
            decoration: InputDecoration(
              hintText: '输入单词、短语或句子',
              hintStyle: AppType.body.copyWith(color: p.textTertiary),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              prefixIcon: Icon(Icons.search, size: 22, color: p.textTertiary),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: widget.controller,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    icon: Icon(Icons.close, size: 20, color: p.textTertiary),
                    tooltip: '清空输入',
                    onPressed: () {
                      widget.controller.clear();
                      widget.onChanged('');
                      widget.focusNode.requestFocus();
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
