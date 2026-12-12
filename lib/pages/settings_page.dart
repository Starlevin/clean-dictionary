import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/import_export.dart';
import '../data/platform_files.dart';
import '../design_tokens.dart';
import '../providers/providers.dart';
import 'ai_settings_page.dart';
import 'appearance_lab_page.dart';
import 'prompt_manager_page.dart';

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
          _groupTitle(context, 'AI 助手'),
          ListTile(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: Text(
              'AI 服务（BYOK）',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '配置 OpenAI 兼容接口 / Claude / Gemini，未配置不影响查词',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const AiSettingsPage())),
          ),
          ListTile(
            leading: const Icon(Icons.bolt_outlined),
            title: Text(
              '快捷提示词',
              style: AppType.body.copyWith(color: p.textPrimary),
            ),
            subtitle: Text(
              '自定义、收藏、排序与默认模型',
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PromptManagerPage()),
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
              '生词本 + 历史 + 设置，不含 API Key',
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
              'Lexisle 是一款离线优先的英汉词典。离线词库来自开源项目 '
              'ECDICT（MIT License），发音、例句与同义词由 '
              'dictionaryapi.dev 在线补充，离线时自动隐藏。'
              '液态玻璃界面来自 FlClash 作者 chen08209 的 prism_ui（GPL-3.0）。'
              '无广告、无会员弹窗、无需登录，打开即可离线查词。'
              '暂未支持：划词查询、拍照翻译。',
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
