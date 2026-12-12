import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';

/// 设置页：发音偏好、清除历史、关于。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final dictCount = ref.watch(dictionaryProvider).value?.entries.length;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          _groupTitle(context, '发音'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '发音优先',
                        style: AppType.body.copyWith(color: p.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '点发音按钮时优先播放的口音',
                        style: AppType.caption.copyWith(color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('美音')),
                    ButtonSegment(value: true, label: Text('英音')),
                  ],
                  selected: {preferUk},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      ref.read(preferUkProvider.notifier).set(s.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sectionGap),
          _groupTitle(context, '液态玻璃'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '玻璃效果',
                        style: AppType.body.copyWith(color: p.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '关闭更省电，极致为完整折射渲染',
                        style: AppType.caption.copyWith(color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<GlassQuality>(
                  segments: const [
                    ButtonSegment(value: GlassQuality.off, label: Text('关闭')),
                    ButtonSegment(
                      value: GlassQuality.standard,
                      label: Text('标准'),
                    ),
                    ButtonSegment(value: GlassQuality.ultra, label: Text('极致')),
                  ],
                  selected: {
                    ref.watch(glassQualityProvider).value ??
                        GlassQuality.standard,
                  },
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      ref.read(glassQualityProvider.notifier).set(s.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sectionGap),
          _groupTitle(context, '数据'),
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(
              '清除查词历史',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            onTap: () async {
              await ref.read(historyProvider.notifier).clear();
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('查词历史已清除')));
              }
            },
          ),
          if (dictCount != null)
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(
                '离线词库',
                style: AppType.body.copyWith(color: p.textPrimary),
              ),
              subtitle: Text(
                '共 $dictCount 词，无网络也可查词',
                style: AppType.caption.copyWith(color: p.textSecondary),
              ),
            ),
          const SizedBox(height: AppSpace.sectionGap),
          _groupTitle(context, '关于'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: Text(
              'Lexisle 是一款离线优先的英汉词典。离线词库来自开源项目 '
              'ECDICT（MIT License），发音、例句与同义词由 '
              'dictionaryapi.dev 在线补充，离线时自动隐藏。'
              '液态玻璃界面来自 FlClash 作者 chen08209 的 prism_ui（GPL-3.0）。',
              style: AppType.secondary.copyWith(
                color: p.textSecondary,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupTitle(BuildContext context, String text) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.lg,
        AppSpace.pageMargin,
        AppSpace.md,
      ),
      child: Text(
        text,
        style: AppType.caption.copyWith(
          color: p.textTertiary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
