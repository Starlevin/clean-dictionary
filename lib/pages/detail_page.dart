import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_scope.dart';
import '../data/examples.dart';
import '../data/input_router.dart';
import '../data/platform_files.dart';
import '../data/pronunciation.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import 'chinese_results_page.dart';
import 'not_found_page.dart';
import 'translate_page.dart';

/// 单词详情：核心释义首屏，英美音标/双语例句/词形/英英分区展示。
/// 发音：随包真人录音优先（按词形+口音+词性精确匹配），
/// 缺音退本机离线 TTS（英 en-GB / 美 en-US），按钮标明类型。
/// 顶部紧凑搜索栏可直接再查（替换当前页）。
class DetailPage extends ConsumerStatefulWidget {
  const DetailPage({super.key, required this.entry, this.queryForm});

  final WordEntry entry;

  /// 用户原查询词形（如查 cats 命中 cat 词条时为 cats）；
  /// 发音按词形本身匹配，cats 播 cats 真人音，不退回 cat。
  final String? queryForm;

  /// 实际发音的词形：原查询词形优先，否则词条词。
  String get pronounceForm {
    final raw = queryForm?.trim().replaceAll(RegExp(r'[’‘`´]'), "'");
    if (raw == null || raw.isEmpty) return entry.word;
    // 全大写缩写（WHO/US/IT）保留大小写：小写化会变成普通词，
    // 多出「查询词形 who」提示且发音误读成 who/it/us；
    // 保留后与缩写词条一致，TTS 逐字母读。
    if (raw.length >= 2 && raw == raw.toUpperCase()) return raw;
    final lower = raw.toLowerCase();
    // 别名/大小写变体与词条等价（vpn→VPN、e-mail→email、
    // qr code→QR code）：发音读词条词，不多出「查询词形」提示。
    const aliases = {
      'e-mail',
      'globalisation',
      'qr-code',
      'log-in',
      'sign-in',
      'sign-up',
      'log-out',
    };
    if (lower == entry.word.toLowerCase() || aliases.contains(lower)) {
      return entry.word;
    }
    return lower;
  }

  @override
  ConsumerState<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends ConsumerState<DetailPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _showEnglish = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 顶部再查与首页统一中英识别/路由：中文落汉英结果页
  /// （苹果=水果/公司两义全列），英文单词直达详情，短语先查
  /// 条目、无条目逐词对照，长句逐词对照；查不到明确反馈，
  /// 不静默停留在旧词条装作新结果。
  Future<void> _searchAgain(String rawInput) async {
    final raw = rawInput.trim();
    if (raw.isEmpty) return;
    // 等词库 future 而非读 .value：详情页本身不 watch 词库，
    // .value 可能仍为空导致提交被静默吞掉（停在旧词条）。
    final dict = await ref.read(dictionaryProvider.future);
    if (!mounted) return;
    final kind = InputRouter.resolve(raw, InputMode.auto);
    _focusNode.unfocus();
    switch (kind) {
      case InputKind.chinese:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ChineseResultsPage(query: raw)),
        );
      case InputKind.word:
        final (entry, _) = dict.lookup(raw);
        if (entry == null) {
          // 未命中落到与新查询绑定的未收录页，不在旧词条上
          // 只弹短提示让旧义伪装新结果（0.11.4 装机收口）。
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => NotFoundPage(query: raw)));
          return;
        }
        final form = (raw.length >= 2 && raw == raw.toUpperCase())
            ? raw
            : raw.toLowerCase();
        if (entry.word == widget.entry.word && form == widget.pronounceForm) {
          return;
        }
        ref.read(historyProvider.notifier).record(entry.word);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => DetailPage(entry: entry, queryForm: form),
          ),
        );
      case InputKind.phrase || InputKind.sentence:
        final phraseEntry = dict.lookupPhrase(raw);
        if (phraseEntry != null) {
          ref.read(historyProvider.notifier).record(phraseEntry.word);
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => DetailPage(entry: phraseEntry)),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => TranslatePage(initialText: raw)),
          );
        }
      case InputKind.empty:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final p = Palette.of(context);
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFavorite = favorites.contains(entry.word);

    final scope = AppearanceScope.maybeOf(context);
    // 详情背景：solid 用独立纯色；wallpaper 透明透出壁纸层；
    // follow 用主题脚手架背景（null）。
    final detailBg = switch (scope?.config.detailBackground) {
      DetailBackground.solid => scope!.detailBackgroundColor,
      DetailBackground.wallpaper => Colors.transparent,
      _ => null,
    };
    return Scaffold(
      backgroundColor: detailBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top + 64,
              ),
              child: _content(context, entry),
            ),
          ),
          // 顶部浮动玻璃工具栏：返回 / 再查搜索 / 收藏 / 分享。
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpace.sm,
            left: AppSpace.pageMargin,
            right: AppSpace.pageMargin,
            child: Row(
              children: [
                GlassIconButton(
                  icon: Icons.arrow_back,
                  tooltip: '返回',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: WordSearchField(
                    controller: _controller,
                    focusNode: _focusNode,
                    height: 44,
                    onChanged: (_) {},
                    onSubmitted: _searchAgain,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                GlassIconButton(
                  icon: isFavorite ? Icons.bookmark : Icons.bookmark_border,
                  tooltip: isFavorite ? '移出生词本' : '加入生词本',
                  color: isFavorite ? p.brand : p.textSecondary,
                  onPressed: () =>
                      ref.read(favoritesProvider.notifier).toggle(entry.word),
                ),
                const SizedBox(width: AppSpace.sm),
                GlassIconButton(
                  icon: Icons.share_outlined,
                  tooltip: '分享',
                  onPressed: () => _share(entry),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _share(WordEntry entry) async {
    final text =
        '${entry.word}'
        '${entry.phonetic != null ? ' /${entry.phonetic}/' : ''}\n'
        '${entry.briefSense}\n— Lexisle';
    // 原生分享异常（PlatformException 等）绝不能冒泡成未捕获
    // 异步错误——用户实机反馈详情点击退出应用，此前这里只捕
    // MissingPluginException。失败退复制到剪贴板并提示。
    final ok = await PlatformFiles.shareText(text);
    if (!ok) {
      await _copy(text, '分享不可用，已复制到剪贴板');
    }
  }

  Widget _content(BuildContext context, WordEntry entry) {
    final p = Palette.of(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.lg,
        AppSpace.pageMargin,
        AppSpace.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _wordTitle(context, entry),
        const SizedBox(height: AppSpace.md),
        _phonetics(context, entry),
        // 考试标签只展示词库分类并注明不代表考纲；词频排名数字
        // 来源未区分（自编 frq 与 ECDICT frq/bnc 混排），不展示，
        // frq 仅供内部排序。无依据标签已在管线层清除（46 键）。
        if (entry.tagLabels.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: [
              for (final label in entry.tagLabels)
                InfoTag(label: label, pill: true),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            '考试标签为词库分类，不代表考纲',
            style: AppType.caption.copyWith(color: p.textTertiary),
          ),
        ],
        const SizedBox(height: AppSpace.lg),
        // 核心释义区：有道式纯白圆角卡片包裹。
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            AppSpace.md,
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: _section(context, '释义', topPadding: 0)),
                  IconButton(
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    tooltip: '复制释义',
                    color: p.textSecondary,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () =>
                        _copy('${entry.word}\n${entry.translation}', '释义已复制'),
                  ),
                ],
              ),
              // 核心释义，按词性分组。
              for (var i = 0; i < entry.senseGroups.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(
                        entry.senseGroups[i].$1.isEmpty
                            ? ''
                            : '${entry.senseGroups[i].$1}.',
                        style: AppType.pos.copyWith(
                          color: p.brand,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        entry.senseGroups[i].$2.join('；'),
                        style: AppType.body.copyWith(
                          color: p.textPrimary,
                          height:
                              AppearanceScope.maybeOf(
                                context,
                              )?.config.lineHeight ??
                              1.5,
                        ),
                      ),
                    ),
                  ],
                ),
                // 释义条目间距由外观配置 definitionSpacing 决定（末项不垫）。
                if (i < entry.senseGroups.length - 1)
                  SizedBox(
                    height:
                        AppearanceScope.maybeOf(
                          context,
                        )?.config.definitionSpacing ??
                        AppSpace.sm,
                  ),
              ],
            ],
          ),
        ),
        // 例句绑定词条：无例句直接隐藏整区，不挂其他词的例句。
        if (examplesFor(entry.word).isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              AppSpace.md,
              AppSpace.lg,
              AppSpace.md,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section(context, '例句', topPadding: 0),
                for (var i = 0; i < examplesFor(entry.word).length; i++) ...[
                  Text(
                    examplesFor(entry.word)[i].en,
                    style:
                        AppearanceScope.maybeOf(context)?.enStyle(
                          AppType.body.copyWith(
                            color: p.textPrimary,
                            height: 1.5,
                          ),
                        ) ??
                        AppType.body.copyWith(
                          color: p.textPrimary,
                          height: 1.5,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    examplesFor(entry.word)[i].zh,
                    style: AppType.secondary.copyWith(
                      color: p.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  if (i < examplesFor(entry.word).length - 1)
                    const SizedBox(height: AppSpace.sm),
                ],
              ],
            ),
          ),
        ],
        if (entry.exchangeForms.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              AppSpace.md,
              AppSpace.lg,
              AppSpace.md,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section(context, '词形变化', topPadding: 0),
                Wrap(
                  spacing: AppSpace.lg,
                  runSpacing: AppSpace.sm,
                  children: [
                    for (final (name, form) in entry.exchangeForms)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '$name ',
                              style: AppType.caption.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                            TextSpan(
                              text: form,
                              style: AppType.bodySmall.copyWith(
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (entry.definition != null) ...[
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.sm,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => setState(() => _showEnglish = !_showEnglish),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Row(
                      children: [
                        Container(
                          width: 3,
                          height: 14,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: p.brand,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Text(
                          '英英释义',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _showEnglish ? '收起' : '展开',
                          style: TextStyle(fontSize: 14, color: p.brand),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showEnglish) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    entry.definition!,
                    style:
                        AppearanceScope.maybeOf(context)?.enStyle(
                          AppType.bodySmall.copyWith(
                            color: p.textSecondary,
                            height: 1.6,
                          ),
                        ) ??
                        AppType.bodySmall.copyWith(
                          color: p.textSecondary,
                          height: 1.6,
                        ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// 词头标题：长词（最长单词段 > 11 字母，如 simultaneously 在
  /// 360dp/字号 1.3 下）复制键移到标题下方、标题独占整行，
  /// 字号随长度微降但 textScaler 仍生效（不禁用无障碍缩放），
  /// 完整可读、不在词中间拆行。短词保持标题+复制键同行。
  Widget _wordTitle(BuildContext context, WordEntry entry) {
    final p = Palette.of(context);
    final baseStyle =
        AppearanceScope.maybeOf(
          context,
        )?.wordStyle(AppType.wordTitle.copyWith(color: p.textPrimary)) ??
        AppType.wordTitle.copyWith(color: p.textPrimary);
    final longestToken = entry.word
        .split(RegExp(r'[\s\-]'))
        .fold(0, (m, t) => t.length > m ? t.length : m);
    final copyButton = IconButton(
      icon: const Icon(Icons.copy_outlined, size: 20),
      tooltip: '复制单词',
      color: p.textSecondary,
      onPressed: () => _copy(entry.word, '单词已复制'),
    );
    if (longestToken <= 11) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(entry.word, softWrap: true, style: baseStyle)),
          copyButton,
        ],
      );
    }
    final baseSize = baseStyle.fontSize ?? AppType.wordTitle.fontSize!;
    // 按实际可用宽度与当前 textScaler 测量拟合：字号只降到整词
    // 一行放得下为止（下限 14），缩放仍生效、不拆词中间。
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        var size = baseSize * (11 / longestToken).clamp(0.6, 1.0);
        for (var i = 0; i < 4; i++) {
          final painter = TextPainter(
            text: TextSpan(
              text: entry.word,
              style: baseStyle.copyWith(fontSize: size),
            ),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          if (painter.width <= constraints.maxWidth || size <= 14) break;
          size = (size * constraints.maxWidth / painter.width * 0.98).clamp(
            14.0,
            baseSize,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.word,
              softWrap: true,
              style: baseStyle.copyWith(fontSize: size),
            ),
            Align(alignment: Alignment.centerLeft, child: copyButton),
          ],
        );
      },
    );
  }

  Future<void> _copy(String text, String message) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('复制失败')));
      }
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// 音标区（有道式层级）：英 /…/ 🔊 英音·真人/TTS · 美 /…/ 🔊 美音·真人/TTS。
  /// 差异表内的词显示真实英美对照（词性分读分行，record 名/动分开配音）；
  /// 表外词只显示词库单一音标并注明未区分，不冒充双口音；
  /// 音标缺失明确标注。发音按原查询词形匹配真人录音，
  /// 缺音退同口音离线 TTS，按钮标明真人/TTS/缺失，不冒充。
  Widget _phonetics(BuildContext context, WordEntry entry) {
    final p = Palette.of(context);
    final availability = ref.watch(ttsVoiceAvailabilityProvider).value;
    final form = widget.pronounceForm;

    Widget pronounceButton(String label, bool uk, {String? pos}) {
      final clip = humanClipFor(form, uk: uk, pos: pos);
      // 无真人录音且已知无对应离线 TTS 音色：标缺失，不发声、不冒充。
      final missing =
          clip == null && availability != null && !availability.forUk(uk);
      final kindLabel = clip != null
          ? '$label·真人'
          : missing
          ? '$label·缺失'
          : '$label·TTS';
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              missing ? Icons.volume_off_outlined : Icons.volume_up_outlined,
              size: 21,
            ),
            tooltip: missing
                ? '$label无真人录音且本机无离线音色'
                : clip != null
                ? '$label真人录音（$form）'
                : '$label TTS 发音（$form）',
            color: missing ? p.textTertiary : p.brand,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
            padding: EdgeInsets.zero,
            onPressed: () async {
              if (missing) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('无$label真人录音，本机也无$label离线音色，未发声')),
                );
                return;
              }
              final result = await ref
                  .read(pronouncerProvider)
                  .pronounce(form, uk: uk, pos: pos);
              if (!context.mounted) return;
              if (result.status == SpeakStatus.missing) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('无$label真人录音，本机也无$label离线音色，未发声')),
                );
              } else if (result.status == SpeakStatus.error) {
                // 有音色但播放失败（setVoice/speak 报错），明确提示。
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('本机发音失败')));
              } else if (result.status == SpeakStatus.unavailable) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('本机发音不可用')));
              }
            },
          ),
          Text(
            kindLabel,
            style: TextStyle(
              fontSize: 14,
              color: missing ? p.textTertiary : p.brand,
            ),
          ),
        ],
      );
    }

    Widget ipaText(String text) =>
        Text(text, style: TextStyle(fontSize: 16, color: p.textPrimary));

    // 词形查询（如 cats -> cat）时注明发音读的是查询词形本身。
    final formNote = form != entry.word
        ? Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '查询词形 $form，发音读词形本身',
              style: AppType.caption.copyWith(color: p.textTertiary),
            ),
          )
        : null;

    // 词性标签 -> 录音匹配词性（record n./v. 分开）。
    String? posOf(String? posLabel) => switch (posLabel) {
      'n.' => 'noun',
      'v.' => 'verb',
      _ => null,
    };

    // 每组口音（音标+播放按钮+类型）是不可拆分单元：整组一起换行，
    // 不出现美音音标在上行、按钮掉到下行的拆分（tomato 已复现）。
    Widget accentGroup(String ipa, String label, bool uk, {String? pos}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ipaText('/$ipa/'),
        const SizedBox(width: 2),
        pronounceButton(label, uk, pos: pos),
      ],
    );

    final variants = ipaVariantsFor(entry.word);
    if (variants != null && form == entry.word) {
      // 词性标识 chip：英/美每组各带一份（record 名/动），
      // 换行后美音组也不丢名/动标识；定宽使两组视觉排齐。
      Widget posChip(String label) => Container(
        width: 52,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: p.brandSoft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.brand,
          ),
        ),
      );
      String posName(String? posLabel) => switch (posLabel) {
        'n.' => '名词',
        'v.' => '动词',
        _ => posLabel ?? '',
      };
      Widget posGroup(String ipa, String label, bool uk, IpaVariant v) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (v.posLabel != null) ...[
            posChip(posName(v.posLabel)),
            const SizedBox(width: 8),
          ],
          accentGroup(ipa, label, uk, pos: posOf(v.posLabel)),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final v in variants)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Wrap(
                spacing: 14,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  posGroup(v.uk, '英音', true, v),
                  posGroup(v.us, '美音', false, v),
                ],
              ),
            ),
          // record 英音无真人录音：系统合成并用上下文消歧，
          // 重音未真机核验，如实标注不虚报。
          if (entry.word == 'record')
            Text(
              // 按实际可用性显示：无英音离线音色时按钮标缺失，
              // 这里不得再说「已由系统合成」。
              availability == null
                  ? '英音无真人录音'
                  : availability.forUk(true)
                  ? '英音为系统合成，已用上下文消歧（the record / to record），重音未真机核验'
                  : '英音无真人录音，本机也无英音离线音色，未发声',
              style: AppType.caption.copyWith(color: p.textTertiary),
            ),
        ],
      );
    }
    if (entry.phonetic == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?formNote,
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '音标缺失',
                style: TextStyle(fontSize: 15, color: p.textTertiary),
              ),
              pronounceButton('英音', true),
              pronounceButton('美音', false),
            ],
          ),
        ],
      );
    }
    // 单一音标过长时音标独占一行、按钮整行跟随，避免整组溢出右缘；
    // 常规长度音标与英音按钮同组不拆行。
    final longIpa = entry.phonetic!.length > 11;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?formNote,
        if (longIpa) ...[
          ipaText('/${entry.phonetic}/'),
          Wrap(
            spacing: 14,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              pronounceButton('英音', true),
              pronounceButton('美音', false),
            ],
          ),
        ] else
          Wrap(
            spacing: 14,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ipaText('/${entry.phonetic}/'),
                  const SizedBox(width: 2),
                  pronounceButton('英音', true),
                ],
              ),
              pronounceButton('美音', false),
            ],
          ),
        const SizedBox(height: 2),
        Text(
          '离线词库单一音标，未区分英美读法',
          style: AppType.caption.copyWith(color: p.textTertiary),
        ),
      ],
    );
  }

  Widget _section(
    BuildContext context,
    String title, {
    double topPadding = AppSpace.sectionGap,
  }) {
    final p = Palette.of(context);
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: AppSpace.md),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 3,
            height: 14,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: p.brand,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
