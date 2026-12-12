import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import 'appearance_widgets.dart';

/// 首页编辑模式：模块拖拽排序/显隐、快捷入口勾选排序、
/// 每日一词大小、最近数量、欢迎语、默认启动页、密度。
/// 所有改动立即生效（返回首页即可见），防抖落盘由 Provider 负责。
class HomeLayoutEditorPage extends ConsumerStatefulWidget {
  const HomeLayoutEditorPage({super.key});

  @override
  ConsumerState<HomeLayoutEditorPage> createState() =>
      _HomeLayoutEditorPageState();
}

class _HomeLayoutEditorPageState extends ConsumerState<HomeLayoutEditorPage> {
  late final TextEditingController _welcomeController;

  /// 快捷入口编辑顺序（已选在前按当前顺序，未选按默认顺序补后）。
  late List<String> _qaOrder;
  late Set<String> _qaSelected;

  static const _moduleMeta = <HomeModuleId, (IconData, String, String)>{
    HomeModuleId.welcome: (Icons.waving_hand_outlined, '欢迎语', '首页大标题文案'),
    HomeModuleId.prompts: (Icons.bolt_outlined, '快捷提示词', '收藏优先显示 4 个'),
    HomeModuleId.quickActions: (Icons.grid_view_outlined, '快捷入口', '翻译/学习等入口'),
    HomeModuleId.dailyWord: (Icons.calendar_today_outlined, '每日一词', '当天推荐单词卡'),
    HomeModuleId.recent: (Icons.history, '最近查询', '查词历史列表'),
    HomeModuleId.progress: (Icons.insights_outlined, '学习进度', '生词/历史/词库统计'),
  };

  @override
  void initState() {
    super.initState();
    final layout = ref.read(homeLayoutProvider);
    _welcomeController = TextEditingController(text: layout.welcomeText);
    _qaSelected = {...layout.quickActions};
    _qaOrder = [
      ...layout.quickActions,
      for (final id in QuickActionIds.all)
        if (!_qaSelected.contains(id)) id,
    ];
  }

  @override
  void dispose() {
    _welcomeController.dispose();
    super.dispose();
  }

  void _update(HomeLayoutConfig Function(HomeLayoutConfig) update) {
    ref.read(appearanceProvider.notifier).updateHomeLayout(update);
  }

  void _pushQuickActions() {
    final selected = [
      for (final id in _qaOrder)
        if (_qaSelected.contains(id)) id,
    ];
    // 至少保留一个入口（配置层空列表会回退默认，这里直接阻止取消最后一个）。
    if (selected.isEmpty) return;
    _update((l) => l.copyWith(quickActions: selected));
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final layout = ref.watch(homeLayoutProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('编辑首页布局')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          LabSection(
            title: '首页模块',
            subtitle: '拖动排序，开关控制显隐；查词输入框始终在首页顶部。',
            children: [
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: layout.modules.length,
                onReorder: (oldIndex, newIndex) {
                  final modules = [...layout.modules];
                  if (newIndex > oldIndex) newIndex--;
                  modules.insert(newIndex, modules.removeAt(oldIndex));
                  _update((l) => l.copyWith(modules: modules));
                },
                itemBuilder: (context, i) {
                  final module = layout.modules[i];
                  final (icon, label, desc) = _moduleMeta[module.id]!;
                  return ListTile(
                    key: ValueKey(module.id),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon, color: p.brand),
                    title: Text(
                      label,
                      style: AppType.bodySmall.copyWith(color: p.textPrimary),
                    ),
                    subtitle: Text(
                      desc,
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: module.visible,
                          onChanged: (v) {
                            final modules = [...layout.modules];
                            modules[i] = module.copyWith(visible: v);
                            _update((l) => l.copyWith(modules: modules));
                          },
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: Icon(Icons.drag_handle, color: p.textTertiary),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          LabSection(
            title: '快捷入口',
            subtitle: '勾选显示的入口，拖动调整顺序（至少保留一个）。',
            children: [
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _qaOrder.length,
                onReorder: (oldIndex, newIndex) {
                  setState(() {
                    if (newIndex > oldIndex) newIndex--;
                    _qaOrder.insert(newIndex, _qaOrder.removeAt(oldIndex));
                  });
                  _pushQuickActions();
                },
                itemBuilder: (context, i) {
                  final id = _qaOrder[i];
                  final checked = _qaSelected.contains(id);
                  return ListTile(
                    key: ValueKey('qa-$id'),
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                      value: checked,
                      onChanged: (v) {
                        if (v == false && _qaSelected.length <= 1) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('至少保留一个快捷入口')),
                          );
                          return;
                        }
                        setState(() {
                          if (v == true) {
                            _qaSelected.add(id);
                          } else {
                            _qaSelected.remove(id);
                          }
                        });
                        _pushQuickActions();
                      },
                    ),
                    title: Text(
                      QuickActionIds.labelsZh[id] ?? id,
                      style: AppType.bodySmall.copyWith(
                        color: checked ? p.textPrimary : p.textTertiary,
                      ),
                    ),
                    trailing: ReorderableDragStartListener(
                      index: i,
                      child: Icon(Icons.drag_handle, color: p.textTertiary),
                    ),
                  );
                },
              ),
            ],
          ),
          LabSection(
            title: '模块细节',
            children: [
              LabChips<DailyWordSize>(
                label: '每日一词大小',
                options: const [
                  (DailyWordSize.small, '小'),
                  (DailyWordSize.medium, '中'),
                  (DailyWordSize.large, '大'),
                ],
                selected: layout.dailyWordSize,
                onSelected: (v) => _update((l) => l.copyWith(dailyWordSize: v)),
              ),
              const LabDivider(),
              LabSlider(
                label: '最近查询数量',
                value: layout.recentCount.toDouble(),
                range: (
                  min: AppearanceRanges.recentCount.min.toDouble(),
                  max: AppearanceRanges.recentCount.max.toDouble(),
                ),
                format: (v) => '${v.round()} 条',
                onChanged: (v) =>
                    _update((l) => l.copyWith(recentCount: v.round())),
              ),
              const LabDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '欢迎语',
                      style: AppType.bodySmall.copyWith(color: p.textPrimary),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextField(
                      controller: _welcomeController,
                      maxLength: 60,
                      decoration: const InputDecoration(
                        hintText: '想查什么？',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                      onChanged: (v) {
                        if (v.trim().isNotEmpty) {
                          _update((l) => l.copyWith(welcomeText: v));
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          LabSection(
            title: '启动与密度',
            children: [
              LabChips<int>(
                label: '默认启动页',
                hint: '下次打开应用时先显示的页面。',
                options: const [(0, '查词'), (1, '生词本'), (2, '历史')],
                selected: layout.defaultTab,
                onSelected: (v) => _update((l) => l.copyWith(defaultTab: v)),
              ),
              const LabDivider(),
              LabChips<UiDensity>(
                label: '界面密度',
                options: const [
                  (UiDensity.compact, '紧凑'),
                  (UiDensity.standard, '标准'),
                  (UiDensity.comfortable, '舒适'),
                ],
                selected: layout.density,
                onSelected: (v) => _update((l) => l.copyWith(density: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
