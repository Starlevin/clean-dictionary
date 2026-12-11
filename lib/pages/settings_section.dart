import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../providers/providers.dart';

/// 设置区（放在历史页底部）：发音偏好 + 数据来源说明。
class SettingsSection extends ConsumerWidget {
  const SettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '设置',
            style: AppTextStyle.footnote
                .of(context, emphasized: true)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '发音优先',
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: scheme.onSurface),
                ),
              ),
              SegmentedControl<bool>(
                segments: const [(false, '美音'), (true, '英音')],
                value: preferUk,
                onChanged: (v) => ref.read(preferUkProvider.notifier).set(v),
              ),
            ],
          ),
          const SizedBox(height: 36),
          Text(
            '关于',
            style: AppTextStyle.footnote
                .of(context, emphasized: true)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Text(
            '离线词库来自开源项目 ECDICT（MIT License），'
            '发音与例句由 dictionaryapi.dev 在线补充，'
            '界面使用 FlClash 作者 chen08209 的 prism_ui（GPL-3.0）。',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: scheme.onSurfaceVariant, height: 1.6),
          ),
        ],
      ),
    );
  }
}
