import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../providers/providers.dart';
import 'appearance_widgets.dart';

/// 首页编辑模式：模块拖拽排序/显隐、快捷入口勾选排序（最多四个）、
/// 最近数量、默认启动页、密度。
/// 所有改动立即生效（返回首页即可见），防抖落盘由 Provider 负责。
class HomeLayoutEditorPage extends ConsumerStatefulWidget {
  const HomeLayoutEditorPage({super.key});

  @override
  ConsumerState<HomeLayoutEditorPage> createState() =>
      _HomeLayoutEditorPageState();
}

class _HomeLayoutEditorPageState extends ConsumerState<HomeLayoutEditorPage> {

  /// 快捷入口编辑顺序（已选在前按当前顺序，未选按默认顺序补后）。
  late List<String> _qaOrder;
  late Set<String> _qaSelected;

  static const _moduleMeta = <HomeModuleId, (IconData, String, String)>{
    HomeModuleId.quickActions: (Icons.grid_view_outlined, '快捷入口', '翻译/学习等入口，最多四个'),
    HomeModuleId.recent: (Icons.history, '最近查询', '折叠的查词历史列表'),
  };

  @override
  void initState() {
    super.initState();
    final layout = ref.read(homeLayoutProvider);
    _qaSelected = {...layout.quickActions}
      ..remove(QuickActionIds.aiChat)
      ..remove(QuickActionIds.prompts);
    _qaOrder = [
      ..._qaSelected,
      for (final id in QuickActionIds.all)
        if (id != QuickActionIds.aiChat &&
            id != QuickActionIds.prompts &&
            !_qaSelected.contains(id))
          id,
    ];
  }

  static bool _editableModule(HomeModuleId id) =>
      id == HomeModuleId.quickActions || id == HomeModuleId.recent;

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
                // 已下线模块不在编辑器展示。
                itemCount: layout.modules
                    .where((m) => _editableModule(m.id))
                    .length,
                onReorder: (oldIndex, newIndex) {
                  final modules = [
                    for (final m in layout.modules)
                      if (_editableModule(m.id)) m,
                  ];
                  if (newIndex > oldIndex) newIndex--;
                  modules.insert(newIndex, modules.removeAt(oldIndex));
                  _update(
                    (l) => l.copyWith(
                      modules: [
                        ...modules,
                        for (final m in layout.modules)
                          if (!_editableModule(m.id))
                            m.copyWith(visible: false),
                      ],
                    ),
                  );
                },
                itemBuilder: (context, i) {
                  final module = [
                    for (final m in layout.modules)
                      if (_editableModule(m.id)) m,
                  ][i];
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
                            final modules = [
                              for (final m in layout.modules)
                                m.id == module.id
                                    ? m.copyWith(visible: v)
                                    : m,
                            ];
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
            subtitle: '勾选显示的入口，拖动调整顺序（至少一个、最多四个）。',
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
                        if (v == true && _qaSelected.length >= 4) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('快捷入口最多四个')),
                          );
                          return;
                        }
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
