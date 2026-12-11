import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../models/word_entry.dart';
import '../pages/detail_page.dart';
import '../providers/providers.dart';

/// 打开单词详情，并记入查词历史。
void openWord(BuildContext context, WidgetRef ref, WordEntry entry) {
  ref.read(historyProvider.notifier).record(entry.word);
  Navigator.of(
    context,
  ).push(FadePageRoute(builder: (_) => DetailPage(entry: entry)));
}

/// 联想 / 生词本 / 历史共用的一行。
class WordRow extends ConsumerWidget {
  const WordRow({super.key, required this.entry, this.trailing});

  final WordEntry entry;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colorScheme;
    return PressRegion(
      onTap: () => openWord(context, ref, entry),
      child: ListRow(
        title: Text(entry.word),
        subtitle: Text(
          entry.briefSense,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        trailing: trailing,
      ),
    );
  }
}

/// 空状态文案（克制，不堆插图）。
class EmptyHint extends StatelessWidget {
  const EmptyHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 32),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTextStyle.subheadline
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
