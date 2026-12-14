import '../app_name.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/import_export.dart';
import '../data/platform_files.dart';
import '../data/pronunciation.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import 'appearance_lab_page.dart';

/// 设置页：发音偏好、清除历史、关于。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final preferUk = ref.watch(preferUkProvider).value ?? false;
    final dictCount = ref.watch(dictionaryProvider).value?.entries.length;
    final ttsAvailability = ref.watch(ttsVoiceAvailabilityProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          _groupTitle(context, '外观'),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(
              '外观与个性化',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '预设、主题色、壁纸、液态玻璃、导航、字体与首页布局',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AppearanceLabPage()),
            ),
          ),
          const SizedBox(height: AppSpace.sectionGap),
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
                        '本机 TTS 离线音色（英 en-GB / 美 en-US），点发音按钮时优先的口音',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              AppSpace.sm,
              AppSpace.pageMargin,
              0,
            ),
            child: Text(
              ttsAvailability.when(
                data: (a) => a == null
                    ? '离线音色状态未知（无法查询本机 TTS 引擎）'
                    : '离线音色：英音 en-GB ${a.uk ? '可用' : '缺失'} · '
                          '美音 en-US ${a.us ? '可用' : '缺失'}'
                          '（需联网的音色不使用，缺失时不以另一口音冒充）',
                loading: () => '离线音色状态查询中…',
                error: (_, _) => '离线音色状态未知（查询失败）',
              ),
              style: AppType.caption.copyWith(color: p.textTertiary),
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
          _groupTitle(context, '首页'),
          SwitchListTile(
            secondary: const Icon(Icons.waving_hand_outlined),
            title: Text(
              '本地问候',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '按当地时间显示一句问候，纯本地生成，不联网',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            value: ref.watch(greetingEnabledProvider).value ?? true,
            onChanged: (v) => ref.read(greetingEnabledProvider.notifier).set(v),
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
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: Text(
              '导入生词本（CSV / TXT）',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '通用格式解析，有道导出的 CSV/TXT 可尝试导入',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            onTap: () => _importFavorites(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(
              '导出数据备份（JSON）',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '生词本 + 历史 + 设置',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            onTap: () => _exportBackup(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.restore_outlined),
            title: Text(
              '恢复数据备份（JSON）',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            onTap: () => _restoreBackup(context, ref),
          ),
          const SizedBox(height: AppSpace.sectionGap),
          _groupTitle(context, '关于'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: Text(
              'Lexisle $kAppVersion：离线英汉/汉英词典，无广告、'
              '无会员、无需登录，查词不联网。\n\n'
              '数据与许可：\n'
              '· 词库 ECDICT（skywind3000/ECDICT，MIT License，保留版权与'
              '许可声明；其数据为多源汇编）。\n'
              '· 汉英词库 CC-CEDICT 完整索引 125,571 条：CC-CEDICT, maintained '
              'by the CC-CEDICT community, published by MDBG. Referenced '
              'work: CEDICT © 1997, 1998 Paul Andrew Denisowski. '
              '出处 https://www.mdbg.net/chinese/dictionary?page=cc-cedict ，'
              '许可 CC BY-SA 4.0 https://creativecommons.org/licenses/by-sa/4.0/ 。'
              '本索引为全量条目（去量词段、义项合并、gzip TSV 存储），为改编数据，'
              '沿用 CC BY-SA 4.0。英文词条反查来自 ECDICT。\n'
              '· 例句为本项目手写原创双语例句；Tatoeba（CC BY 2.0 FR）'
              '子集待后续引入并署名。\n'
              '· 英美音标差异表为手工核对，参照 Wiktionary（CC BY-SA）'
              '核对；表外词只显示单一音标。\n'
              '· 发音：33 段随包真人录音（21 拼写、11 词英美双口音）（Wikimedia Commons / Lingua Libre，'
              '逐条署名见下方「真人录音署名与许可」）优先，缺音退本机离线 '
              'TTS 合成（en-GB / en-US），按钮标明真人/TTS/缺失，无在线录音。\n'
              '· 英英释义截断修复 2,693 条来自 Princeton WordNet 3.0 '
              '（完整许可证随包 assets/LICENSE-WORDNET-3.0.txt）；'
              'bank 金融义、record 动词义及高频功能词核心简明义为本项目自编，'
              '非 WordNet。\n'
              '· 日常/学术直查补齐（online、internet、app、VPN、AI、'
              'log in 等 28 组）为本项目自编精校简明义与例句，单一音标'
              '未区分英美，无考试标签。\n'
              '· 本地 OCR 尚未实现（离线引擎未随包），不假装识词；'
              '文档附件可本地提取文本与词汇。\n'
              '· 界面库 prism_ui（GPL-3.0），本项目整体 GPL-3.0。\n\n'
              '暂未支持：划词查询、本地 OCR。',
              style: AppType.secondary.copyWith(
                color: p.textSecondary,
                height: 1.6,
              ),
            ),
          ),
          ExpansionTile(
            title: Text(
              '真人录音署名与许可（33 段）',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '逐条作者 / 许可 / 来源 / 修改说明，离线可读；'
              '完整清单随包 assets/audio/manifest.json 与 NOTICE.txt',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.pageMargin,
                ),
                child: SelectableText(
                  [
                    for (final c in kHumanAudioClips)
                      '${c.word}${c.pos != null ? ' (${c.pos})' : ''} · '
                          '${c.uk ? 'en-GB' : 'en-US'} · ${c.credit} · '
                          '${c.license}'
                          '${c.licenseUrl.isNotEmpty ? ' ${c.licenseUrl}' : ''}\n'
                          '来源 ${c.source}\n'
                          '修改：${c.modifications}',
                  ].join('\n\n'),
                  style: AppType.caption.copyWith(
                    color: p.textSecondary,
                    height: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _importFavorites(BuildContext context, WidgetRef ref) async {
    final picked = await PlatformFiles.pickTextFile();
    if (picked == null || !context.mounted) return;
    final result = parseImport(picked.content, fileName: picked.name);
    final added = await ref
        .read(favoritesProvider.notifier)
        .merge(result.words);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '导入完成：解析 ${result.words.length} 词，新增 $added 词，'
            '跳过 ${result.skippedRows} 行',
          ),
        ),
      );
    }
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final storage = await ref.read(storageProvider.future);
    final backup = BackupData(
      favorites: storage.favorites,
      history: storage.history,
      preferUk: storage.preferUk,
      glassQuality: storage.glassQuality,
    );
    final ok = await PlatformFiles.saveTextFile(
      'lexisle-backup.json',
      backup.encode(),
    );
    if (!ok && context.mounted) {
      await PlatformFiles.shareText(backup.encode());
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final picked = await PlatformFiles.pickTextFile();
    if (picked == null || !context.mounted) return;
    final backup = BackupData.tryDecode(picked.content);
    if (backup == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('备份文件无法解析')));
      return;
    }
    final storage = await ref.read(storageProvider.future);
    await storage.restoreBackup(
      favorites: backup.favorites,
      history: backup.history,
      preferUk: backup.preferUk,
      glassQuality: backup.glassQuality,
    );
    await ref.read(favoritesProvider.notifier).reload();
    await ref.read(historyProvider.notifier).reload();
    await ref.read(preferUkProvider.notifier).set(backup.preferUk);
    await ref
        .read(glassQualityProvider.notifier)
        .set(GlassQuality.values[backup.glassQuality]);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已恢复：生词 ${backup.favorites.length} 个，'
            '历史 ${backup.history.length} 条',
          ),
        ),
      );
    }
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
