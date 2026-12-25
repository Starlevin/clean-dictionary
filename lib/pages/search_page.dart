import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_name.dart';
import '../data/attachments.dart';
import '../data/dictionary.dart';
import '../data/greeting.dart';
import '../data/input_router.dart';
import '../design_tokens.dart';
import '../models/word_entry.dart';
import '../providers/providers.dart';
import '../widgets/components.dart';
import '../widgets/glass.dart';
import '../widgets/word_row.dart';
import 'appearance_lab_page.dart';
import 'attachment_panel.dart';
import 'learn_page.dart';
import 'settings_page.dart';
import 'translate_page.dart';

/// 查词首页（简洁版）：问候短句 + 输入框为视觉中心 + 最多四个快捷入口，
/// 最近查询折叠；开始输入切换为紧凑查词布局
/// （实时联想/汉英结果/短语入口）。全部离线。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, required this.onOpenTab});

  /// 切换底部 tab（0 查词 / 1 生词本 / 2 历史）。
  final ValueChanged<int> onOpenTab;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();

  /// 物理回车直接提交（单词/短语/中文/长句均按路由），
  /// Shift+回车换行（长句逐词对照的换行路径保留）；
  /// 中文 IME 组词中不拦截，回车先确认组词。
  /// 多行 TextField 默认回车只换行不触发 onSubmitted，
  /// 故在焦点层拦截；不触碰 EditableText 本身，
  /// 首字键盘修复（稳定 key）不受影响。
  late final _focusNode = FocusNode(onKeyEvent: _onKeyEvent);

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    final composing = _controller.value.composing;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isShiftPressed) {
      // Shift+回车换行（长句逐词对照输入路径）：亲自在光标处
      // 插入换行，不依赖平台文本编辑快捷键是否绑定。
      final value = _controller.value;
      final selection = value.selection;
      final start = selection.isValid ? selection.start : value.text.length;
      final end = selection.isValid ? selection.end : value.text.length;
      final text = value.text.replaceRange(start, end, '\n');
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: start + 1),
      );
      setState(() => _query = text);
      return KeyEventResult.handled;
    }
    final dict = ref.read(dictionaryProvider).value;
    if (dict == null || _query.trim().isEmpty) {
      return KeyEventResult.ignored;
    }
    _submit(dict, _query);
    return KeyEventResult.handled;
  }

  String _query = '';
  InputMode _mode = InputMode.auto;

  /// 最近查询默认显示最近三条，点标题可折叠。
  bool _recentExpanded = true;

  /// 输入框附件（图片/文档/剪贴板文本），缩略图可删除。
  final _attachments = <Attachment>[];

  /// 查词 / 翻译左右滑动面板（有道式手感）：0 查词、1 翻译。
  /// 顶部胶囊点按与手指滑动同一 PageController，跟手切换，
  /// 不再点翻译打开新界面。两页 KeepAlive 保活，滑回查词时
  /// 输入框/焦点/滚动位置不重建（首字键盘修复不回退）。
  final _pageController = PageController();
  int _page = 0;

  /// 长句提交带入翻译面板的文本。
  String? _translateSeed;

  void _goPage(int page) {
    if (_page == page) return;
    final speed = ref.read(appearanceStateProvider).config.animationSpeed;
    _pageController.animateToPage(
      page,
      duration: Duration(milliseconds: (320 / speed).round()),
      curve: Curves.easeOutCubic,
    );
  }

  /// 已提交但未命中的查询（与新查询绑定常驻展示，不只弹短提示；
  /// 输入一变即清，不让旧状态冒充当前输入的结果）。
  String? _submittedMiss;

  /// 手动方向偏好（空输入时显示）；有输入时按文字自动识别，
  /// 方向标签与结果一致（中文输入必显示中→英）。
  bool _zhToEn = false;

  bool get _effectiveZhToEn {
    final q = _query.trim();
    if (RegExp(r'[\u4e00-\u9fff]').hasMatch(q)) return true;
    if (RegExp(r'[A-Za-z]').hasMatch(q)) return false;
    return _zhToEn;
  }

  /// 列表底部留白：底栏+安全区由 HomePage 经 MediaQuery.padding
  /// 下发（悬浮 Dock 时含 Dock 高度与边距），再加一段间距，
  /// 滚到底最后一行完整露出、不被底栏截住。
  double _listBottom(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + AppSpace.xl;

  /// 滚动位置保留：进详情再返回，恢复搜索词与列表滚动位置。
  final _idleScroll = ScrollController();
  final _typingScroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _idleScroll.dispose();
    _typingScroll.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool get _idle => _query.trim().isEmpty;

  /// 提交：按智能路由分发（手动模式优先）。
  void _submit(Dictionary dict, String raw) {
    final q = raw.trim();
    if (_attachments.isNotEmpty && q.isEmpty) {
      _submitAttachments(dict);
      return;
    }
    if (q.isEmpty) return;
    final kind = InputRouter.resolve(q, _mode);
    _focusNode.unfocus();
    switch (kind) {
      case InputKind.word:
        final (entry, _) = dict.lookup(q);
        if (entry != null) {
          setState(() => _submittedMiss = null);
          openWord(context, ref, entry, queryForm: q);
        } else {
          // 未命中常驻横幅与本次查询绑定（见 _suggestions），
          // 不只靠短提示；焦点保留可直接改拼写。
          setState(() => _submittedMiss = q);
          _focusNode.requestFocus();
        }
      case InputKind.phrase || InputKind.sentence:
        // 短语有词库条目直达详情；无条目进逐词对照页并明确提示。
        final phraseEntry = dict.lookupPhrase(q);
        if (phraseEntry != null) {
          openWord(context, ref, phraseEntry);
        } else {
          // 长句/无条目短语：滑到翻译面板逐词对照，不打开新界面。
          setState(() => _translateSeed = q);
          _goPage(1);
        }
      case InputKind.chinese:
        // 汉英结果已在下方实时列表展示，无需跳转。
        break;
      case InputKind.empty:
        break;
    }
  }

  /// 「+」附件面板：底部弹出真实相册（最近图片/相册切换/多选），
  /// 顶部拍照/本地文件/剪贴板。选后缩略图进输入框可删除。
  Future<void> _attachFile() async {
    _focusNode.unfocus();
    final picked = await showAttachmentPanel(context);
    if (picked == null || picked.isEmpty || !mounted) return;
    // 剪贴板文本直接填入输入框确认；图片/文档进附件条。
    final rest = <Attachment>[];
    for (final a in picked) {
      if (a.kind == AttachmentKind.clipboardText && a.text != null) {
        final clipped = a.text!.length > 4000
            ? a.text!.substring(0, 4000)
            : a.text!;
        setState(() {
          _controller.text = clipped;
          _query = clipped;
        });
      } else {
        rest.add(a);
      }
    }
    if (rest.isNotEmpty) setState(() => _attachments.addAll(rest));
  }

  /// 带附件提交：文档做本地文本提取+词汇分析；
  /// 图片本地 OCR 尚未实现（离线引擎未随包），明确说明，不假装识词。
  void _submitAttachments(Dictionary dict) {
    final docs = _attachments.where((a) => a.text != null).toList();
    final images = _attachments.where((a) => a.isImage).toList();
    if (docs.isNotEmpty) {
      final text = docs.map((a) => a.text!).join('\n\n');
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _DocumentVocabPage(
            title: docs.first.name,
            text: text,
            dict: dict,
          ),
        ),
      );
      return;
    }
    if (images.isNotEmpty) {
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('图片识词'),
          content: const Text(
            '本地 OCR 尚未实现（离线识别引擎未随包提供），'
            '不会假装识别。可改用文档/剪贴板文本附件做本地词汇分析。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dictAsync = ref.watch(dictionaryProvider);
    return Scaffold(
      // 键盘 inset 由外层 HomePage Scaffold 统一收缩；内层再收缩
      // 会双重扣高、把候选列表挤没，故关闭。
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.sm,
                AppSpace.pageMargin,
                0,
              ),
              child: _topBar(context),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (page) {
                  setState(() => _page = page);
                  // 滑到翻译时收起查词键盘；滑回不抢焦，
                  // 用户点输入框再继续（焦点连接不反复重建）。
                  if (page == 1) _focusNode.unfocus();
                },
                children: [
                  _KeepAlive(
                    child: dictAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => const Center(
                        child: EmptyState(
                          icon: Icons.error_outline,
                          text: '词库加载失败，请重新打开应用',
                        ),
                      ),
                      data: (dict) => _body(context, dict),
                    ),
                  ),
                  _KeepAlive(child: TranslatePane(initialText: _translateSeed)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _classic =>
      ref.watch(homeLayoutProvider).preset == HomePreset.classic;

  /// 顶栏：有道式顶部标签切换（选中加粗 + 有道红短下划线），
  /// 左右为清爽的侧边栏与设置图标；非经典预设保留胶囊样式。
  Widget _topBar(BuildContext context) {
    final p = Palette.of(context);
    if (_classic) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            AppIconButton(
              icon: Icons.menu,
              tooltip: '侧边栏',
              color: p.textPrimary,
              onPressed: () => _showSidebar(context),
            ),
            const Spacer(),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _underlineTab(
                  context,
                  '查词',
                  selected: _page == 0,
                  onTap: () => _goPage(0),
                ),
                const SizedBox(width: 28),
                _underlineTab(
                  context,
                  '翻译',
                  selected: _page == 1,
                  onTap: () => _goPage(1),
                ),
              ],
            ),
            const Spacer(),
            AppIconButton(
              icon: Icons.settings_outlined,
              tooltip: '设置',
              color: p.textPrimary,
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
            ),
          ],
        ),
      );
    }
    return Row(
      children: [
        GlassIconButton(
          icon: Icons.menu,
          tooltip: '侧边栏',
          size: 48,
          iconSize: 22,
          onPressed: () => _showSidebar(context),
        ),
        const Spacer(),
        GlassSurface(
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _segmentPill(
                  context,
                  '查词',
                  selected: _page == 0,
                  onTap: () => _goPage(0),
                ),
                _segmentPill(
                  context,
                  '翻译',
                  selected: _page == 1,
                  onTap: () => _goPage(1),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        GlassIconButton(
          icon: Icons.settings_outlined,
          tooltip: '设置',
          size: 48,
          iconSize: 22,
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
        ),
      ],
    );
  }

  /// 有道式顶部下划线标签：选中文字加粗 + 底部品牌红短圆角横条。
  Widget _underlineTab(
    BuildContext context,
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = Palette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: selected ? 18 : 17,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? p.textPrimary : p.textSecondary,
              ),
            ),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 20 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: p.brand,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentPill(
    BuildContext context,
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = Palette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.surfaceAlt : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? p.textPrimary : p.textSecondary,
          ),
        ),
      ),
    );
  }

  /// 顶部侧边栏：从左侧滑入（生词本/历史/外观/设置）。
  void _showSidebar(BuildContext context) {
    final p = Palette.of(context);
    final items = <(IconData, String, VoidCallback)>[
      (Icons.bookmark_border, '生词本', () => widget.onOpenTab(1)),
      (Icons.history, '查词历史', () => widget.onOpenTab(2)),
      (
        Icons.palette_outlined,
        '外观与个性化',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AppearanceLabPage())),
      ),
      (
        Icons.settings_outlined,
        '设置',
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
      ),
    ];
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '侧边栏',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogContext, _, _) {
        return Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: p.surface,
            child: SafeArea(
              child: SizedBox(
                width: 280,
                height: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Text(
                        kAppName,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    for (final (icon, label, action) in items)
                      ListTile(
                        leading: Icon(icon),
                        title: Text(label),
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          action();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, animation, _, child) {
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        );
      },
    );
  }

  /// 首页空态问候短句：紧凑有道工具节奏，输入时整区让位给候选。
  Widget _greetingHeader(BuildContext context) {
    final p = Palette.of(context);
    final greetingOn = ref.watch(greetingEnabledProvider).value ?? true;
    if (!greetingOn) return const SizedBox(height: 12);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          _classic ? 18 : 48,
          AppSpace.pageMargin,
          _classic ? 8 : 20,
        ),
        child: Text(
          localGreeting(DateTime.now()),
          style: TextStyle(
            fontSize: _classic ? 21 : 25,
            fontWeight: FontWeight.w600,
            height: 1.35,
            letterSpacing: -0.2,
            color: p.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Dictionary dict) {
    // 关键（0.11.3 装机阻断）：空态品牌区在首字输入时移除，
    // Column 子项必须全部带稳定 key。无 key 时子项按位置匹配，
    // 输入框子树立即被重挂载，EditableText 的系统输入连接断开
    // （mServedInputConnection 变 null），逐字输入只剩首字。
    // keyed 后空态→联想→清空全程同一 EditableText，焦点/光标/
    // 选择区/中文组词不断，不靠反复抢焦兜底。
    return Column(
      children: [
        if (_idle)
          KeyedSubtree(
            key: const ValueKey('greeting-header'),
            child: _greetingHeader(context),
          ),
        Padding(
          key: const ValueKey('smart-input'),
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            0,
          ),
          child: _smartInput(context, dict),
        ),
        Expanded(
          key: const ValueKey('home-content'),
          child: _idle
              ? _idleContent(context, dict)
              : _typingContent(context, dict),
        ),
      ],
    );
  }

  /// 统一智能输入框：搜索层液态玻璃容器，内含附件/模式/提交。
  Widget _smartInput(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    final classic = _classic;
    return GlassSurface(
      // 搜索层玻璃恒 thick：首字输入时不翻转样式，避免玻璃窗格
      // 在输入连接建立瞬间重建（与上方 key 稳定化共同保连接）。
      thick: true,
      borderRadius: BorderRadius.circular(classic ? 18 : 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AttachmentStrip(
            attachments: _attachments,
            onRemove: (i) => setState(() => _attachments.removeAt(i)),
          ),
          if (classic)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
              child: Row(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _zhToEn = !_effectiveZhToEn),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _effectiveZhToEn ? '中 → 英' : '英 → 中',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.swap_horiz,
                          size: 18,
                          color: p.brand,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _modeSelector(context),
                ],
              ),
            ),
          TextField(
            key: const ValueKey('home-search-field'),
            controller: _controller,
            focusNode: _focusNode,
            minLines: 1,
            maxLines: 6,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (v) => setState(() {
              _query = v;
              if (_submittedMiss != null && v.trim() != _submittedMiss) {
                _submittedMiss = null;
              }
            }),
            onSubmitted: (v) => _submit(dict, v),
            style: AppType.body.copyWith(color: p.textPrimary),
            cursorColor: p.brand,
            decoration: InputDecoration(
              hintText: _effectiveZhToEn ? '输入中文，查对应英文' : '输入单词或短语',
              hintStyle: AppType.body.copyWith(color: p.textTertiary),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              children: [
                if (classic)
                  GestureDetector(
                    key: const ValueKey('attach-button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _attachFile,
                    child: Semantics(
                      button: true,
                      label: '添加图片或文件',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, size: 22, color: p.textSecondary),
                            const SizedBox(width: 2),
                            Text(
                              '附件',
                              style: AppType.caption.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  AppIconButton(
                    icon: Icons.attach_file,
                    tooltip: '添加图片或文件',
                    onPressed: _attachFile,
                  ),
                if (!classic) _modeSelector(context),
                const Spacer(),
                if (!_idle)
                  AppIconButton(
                    key: const ValueKey('clear-input'),
                    icon: Icons.close,
                    tooltip: '清空输入',
                    onPressed: () {
                      _controller.clear();
                      setState(() {
                        _query = '';
                        _submittedMiss = null;
                      });
                      _focusNode.requestFocus();
                    },
                  ),
                // 查词框用放大镜（实时候选在下方，点按直达精确
                // 词条）；箭头提交只留给翻译框，两种输入一眼分开。
                if (classic)
                  Material(
                    color: p.brand,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const ValueKey('search-submit-button'),
                      customBorder: const CircleBorder(),
                      onTap: (_idle && _attachments.isEmpty)
                          ? null
                          : () => _submit(dict, _query),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(Icons.search, size: 22, color: p.onBrand),
                      ),
                    ),
                  )
                else
                  GlassIconButton(
                    key: const ValueKey('search-submit-button'),
                    icon: Icons.search,
                    tooltip: '查词',
                    color: _idle ? p.textTertiary : p.brand,
                    size: 40,
                    iconSize: 20,
                    onPressed: (_idle && _attachments.isEmpty)
                        ? null
                        : () => _submit(dict, _query),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSelector(BuildContext context) {
    final p = Palette.of(context);
    return PopupMenuButton<InputMode>(
      tooltip: '输入模式',
      initialValue: _mode,
      onSelected: (mode) => setState(() => _mode = mode),
      itemBuilder: (_) => [
        for (final mode in InputMode.values)
          PopupMenuItem(value: mode, child: Text(mode.label)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _mode.label,
              style: AppType.caption.copyWith(color: p.textSecondary),
            ),
            Icon(Icons.expand_more, size: 16, color: p.textSecondary),
          ],
        ),
      ),
    );
  }

  /// 空闲状态（简洁版）：只剩最多四个快捷入口 + 折叠的最近查询，
  /// 按布局配置的顺序/显隐渲染；问候与输入框在上方。
  Widget _idleContent(BuildContext context, Dictionary dict) {
    final layout = ref.watch(homeLayoutProvider);
    final modules = <Widget>[];
    for (final module in layout.visibleModules) {
      final widget = switch (module.id) {
        HomeModuleId.quickActions => _quickActions(context, dict, layout),
        HomeModuleId.recent => _recentModule(context, dict, layout),
        _ => null,
      };
      if (widget != null) modules.add(widget);
    }
    return ListView(
      controller: _idleScroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: _classic ? 16 : 28,
        bottom: _listBottom(context),
      ),
      children: [
        for (var i = 0; i < modules.length; i++) ...[
          if (i > 0) SizedBox(height: _classic ? 16 : 36),
          modules[i],
        ],
      ],
    );
  }

  Widget? _recentModule(
    BuildContext context,
    Dictionary dict,
    HomeLayoutConfig layout,
  ) {
    if (layout.recentCount <= 0) return null;
    final history = ref.watch(historyProvider).value ?? const <String>[];
    final recent = <WordEntry>[
      for (final w in history.take(layout.recentCount))
        if (dict.lookup(w).$1 != null) dict.lookup(w).$1!,
    ];
    if (recent.isEmpty) return null;
    final p = Palette.of(context);
    final header = InkWell(
      onTap: () => setState(() => _recentExpanded = !_recentExpanded),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _classic ? AppSpace.lg : AppSpace.pageMargin,
          vertical: 10,
        ),
        child: Row(
          children: [
            if (_classic) ...[
              Container(
                width: 3,
                height: 14,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: p.brand,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
            Text(
              '最近查询',
              style: AppType.secondary.copyWith(
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            GestureDetector(
              key: const ValueKey('recent-all'),
              onTap: () => widget.onOpenTab(2),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Text(
                  '全部',
                  style: AppType.caption.copyWith(color: p.brand),
                ),
              ),
            ),
            Icon(
              _recentExpanded ? Icons.expand_less : Icons.expand_more,
              size: 20,
              color: p.textTertiary,
            ),
          ],
        ),
      ),
    );
    final items = recent.take(3).toList();
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        if (_recentExpanded)
          for (var i = 0; i < items.length; i++)
            // 不用横滑删除：会抢首页左右滑动切换翻译的手势；
            // 长按删除保留。
            GestureDetector(
              key: ValueKey('recent-${items[i].word}'),
              onLongPress: () => _confirmRemoveRecent(items[i]),
              child: WordRow(
                entry: items[i],
                compact: true,
                showDivider: !_classic || i < items.length - 1,
              ),
            ),
      ],
    );
    if (!_classic) return content;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  /// 输入状态：紧凑专业查词布局，按路由类型展示实时结果。
  Widget _typingContent(BuildContext context, Dictionary dict) {
    final kind = InputRouter.resolve(_query, _mode);
    return switch (kind) {
      InputKind.chinese => _chineseResults(context, dict),
      InputKind.sentence => _routeCard(
        context,
        icon: Icons.translate_outlined,
        title: '英文长句',
        subtitle: '离线逐词对照（非机器翻译，不生成整句译文）',
        actionLabel: '滑到翻译',
        onAction: () => _submit(dict, _query),
      ),
      _ => _suggestions(
        context,
        dict,
        showPhraseEntry: kind == InputKind.phrase,
      ),
    };
  }

  Widget _routeCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final p = Palette.of(context);
    return ListView(
      controller: _typingScroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.lg,
        AppSpace.pageMargin,
        _listBottom(context),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          // 无描边：卡面填充与背景的明度差已足够区分。
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: p.brand),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body.copyWith(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppType.caption.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              FilledButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ],
    );
  }

  /// 汉英结果：CC-CEDICT 完整索引优先（中文词头+拼音+英文义，
  /// 同形多义全列），其次 ECDICT 中文释义反查的英文词条。
  Widget _chineseResults(BuildContext context, Dictionary dict) {
    final p = Palette.of(context);
    final cedict = ref.watch(cedictProvider).value;
    final cedictHits = cedict?.search(_query) ?? const [];
    final hits = dict.searchChinese(_query);
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.md,
        AppSpace.pageMargin,
        AppSpace.sm,
      ),
      child: Text(
        text,
        style: AppType.caption.copyWith(
          color: p.textTertiary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return ListView(
      controller: _typingScroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: AppSpace.sm, bottom: _listBottom(context)),
      children: [
        if (cedictHits.isEmpty && hits.isEmpty)
          EmptyState(
            icon: Icons.search_off_outlined,
            text: '词库中没有「${_query.trim()}」对应的英文词',
          ),
        if (cedictHits.isNotEmpty) ...[
          header('汉英 · CC-CEDICT'),
          for (final e in cedictHits)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpace.pageMargin,
                vertical: 2,
              ),
              title: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: e.simplified,
                      style: AppType.body.copyWith(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (e.traditional != e.simplified)
                      TextSpan(
                        text: '（${e.traditional}）',
                        style: AppType.secondary.copyWith(
                          color: p.textTertiary,
                        ),
                      ),
                    TextSpan(
                      text: '  ${e.pinyinMarks}',
                      style: AppType.secondary.copyWith(color: p.brand),
                    ),
                  ],
                ),
              ),
              subtitle: Text(
                e.senses,
                style: AppType.secondary.copyWith(color: p.textSecondary),
              ),
              onTap: () {
                // 义项首词若是词库英文词条，点进详情。
                final first = e.senses
                    .split(RegExp(r'[;,(]'))
                    .first
                    .trim()
                    .toLowerCase();
                final (target, _) = dict.lookup(first);
                if (target != null) openWord(context, ref, target);
              },
            ),
        ],
        if (hits.isNotEmpty) ...[
          header('英文词条 · ECDICT 释义反查'),
          for (final e in hits) WordRow(entry: e),
        ],
      ],
    );
  }

  /// 实时联想；无前缀命中时给拼写相近建议。
  Widget _suggestions(
    BuildContext context,
    Dictionary dict, {
    bool showPhraseEntry = false,
  }) {
    final trimmed = _query.trim();
    final firstWord = trimmed.split(RegExp(r'\s+')).first;
    // 短语输入先按完整短语前缀联想（词库含 730 条短语条目），
    // 无短语命中再回退首词联想。
    final phraseHits = showPhraseEntry ? dict.suggest(trimmed) : const [];
    final hits = phraseHits.isNotEmpty ? phraseHits : dict.suggest(firstWord);
    final exactPhrase = showPhraseEntry ? dict.lookupPhrase(trimmed) : null;
    final p = Palette.of(context);
    final miss = _submittedMiss;
    return ListView(
      controller: _typingScroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: AppSpace.sm, bottom: _listBottom(context)),
      children: [
        if (miss != null && miss == trimmed)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              AppSpace.sm,
              AppSpace.pageMargin,
              AppSpace.sm,
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.search_off_outlined,
                    size: 22,
                    color: p.textTertiary,
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '离线词库未收录「$miss」',
                          style: AppType.body.copyWith(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '下方是联想/近拼建议，不是「$miss」的释义。改拼写后重新提交。',
                          style: AppType.caption.copyWith(
                            color: p.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (showPhraseEntry && exactPhrase == null)
          ListTile(
            leading: const Icon(Icons.translate_outlined),
            title: Text('词库无「$trimmed」短语条目，逐词对照'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _submit(dict, _query),
          ),
        if (hits.isNotEmpty)
          if (_classic)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.pageMargin,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < hits.length; i++)
                      WordRow(
                        entry: hits[i],
                        showDivider: i < hits.length - 1,
                        queryForm: _lemmaQueryForm(dict, hits[i]),
                      ),
                  ],
                ),
              ),
            )
          else
            for (final e in hits)
              WordRow(
                entry: e,
                // 词形还原命中（如查 cats 出 cat）带上原词形，
                // 详情页才能播 cats 真人音而非 cat。
                queryForm: _lemmaQueryForm(dict, e),
              )
        else ...[
          EmptyState(
            icon: Icons.search_off_outlined,
            text: dict.similar(firstWord).isEmpty
                ? '没有找到「$firstWord」'
                : '没有找到「$firstWord」，你是不是想查：',
          ),
          for (final e in dict.similar(firstWord)) WordRow(entry: e),
        ],
      ],
    );
  }

  /// 当前查询经词形还原命中 [e] 时返回原查询词形，否则 null。
  String? _lemmaQueryForm(Dictionary dict, WordEntry e) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty || q == e.word) return null;
    final (entry, viaLemma) = dict.lookup(q);
    return viaLemma && entry?.word == e.word ? q : null;
  }

  void _openRandom(Dictionary dict) {
    final pool = dict.entries.where((e) => e.phonetic != null).toList();
    final entry = pool[Random().nextInt(pool.length)];
    openWord(context, ref, entry);
  }

  /// 快捷入口：有道词典经典柔和彩色圆形徽章 + 白底圆角卡片包裹，
  /// 按 HomeLayoutConfig.quickActions 的 id 与顺序渲染，均为真实功能。
  Widget? _quickActions(
    BuildContext context,
    Dictionary dict,
    HomeLayoutConfig layout,
  ) {
    final p = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    (Color, Color) badgeColors(String id) => switch (id) {
      QuickActionIds.translate => (
        isDark ? const Color(0xFFFF6B63) : const Color(0xFFC8261D),
        isDark ? const Color(0xFF361D1C) : const Color(0xFFFDECEB),
      ),
      QuickActionIds.learn => (
        isDark ? const Color(0xFFFFA94D) : const Color(0xFFE67E22),
        isDark ? const Color(0xFF352616) : const Color(0xFFFEF3E6),
      ),
      QuickActionIds.randomWord => (
        isDark ? const Color(0xFF66B2FF) : const Color(0xFF2B7DE9),
        isDark ? const Color(0xFF17273B) : const Color(0xFFEBF3FD),
      ),
      QuickActionIds.favorites => (
        isDark ? const Color(0xFF4CD693) : const Color(0xFF1E9E60),
        isDark ? const Color(0xFF162F24) : const Color(0xFFE8F7EF),
      ),
      QuickActionIds.history => (
        isDark ? const Color(0xFFA992FF) : const Color(0xFF7B5CD6),
        isDark ? const Color(0xFF251F38) : const Color(0xFFF2EEFC),
      ),
      QuickActionIds.appearance => (
        isDark ? const Color(0xFF4FD1C5) : const Color(0xFF0D9488),
        isDark ? const Color(0xFF152E2C) : const Color(0xFFE6F7F5),
      ),
      _ => (p.textPrimary, p.surfaceAlt),
    };
    (IconData, VoidCallback)? actionFor(String id) => switch (id) {
      QuickActionIds.translate => (Icons.translate_outlined, () => _goPage(1)),
      QuickActionIds.randomWord => (Icons.shuffle, () => _openRandom(dict)),
      QuickActionIds.learn => (
        Icons.school_outlined,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const LearnPage())),
      ),
      QuickActionIds.favorites => (
        Icons.bookmark_border,
        () => widget.onOpenTab(1),
      ),
      QuickActionIds.history => (Icons.history, () => widget.onOpenTab(2)),
      QuickActionIds.appearance => (
        Icons.palette_outlined,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AppearanceLabPage())),
      ),
      QuickActionIds.settings => (
        Icons.grid_view_outlined,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
      ),
      _ => null,
    };
    final classic = layout.preset == HomePreset.classic;
    const classicLabels = {
      QuickActionIds.learn: '背单词',
      QuickActionIds.history: '查词历史',
    };
    final items = <(String, IconData, String, VoidCallback)>[
      for (final id in layout.quickActions)
        if (actionFor(id) != null)
          (
            id,
            actionFor(id)!.$1,
            (classic ? classicLabels[id] : null) ??
                QuickActionIds.labelsZh[id] ??
                id,
            actionFor(id)!.$2,
          ),
    ];
    if (items.isEmpty) return null;
    final grid = LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / 4;
        return Wrap(
          runSpacing: AppSpace.lg,
          children: [
            for (final (id, icon, label, onTap) in items)
              SizedBox(
                width: itemWidth,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: classic ? badgeColors(id).$2 : p.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          icon,
                          size: 24,
                          color: classic ? badgeColors(id).$1 : p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      // 窄屏/大字号允许两行完整显示，不截短。
                      Text(
                        label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (!classic) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
        child: grid,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: grid,
      ),
    );
  }

  void _confirmRemoveRecent(WordEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline, color: AppColors.danger),
          title: Text('删除「${entry.word}」这条历史'),
          onTap: () {
            ref.read(historyProvider.notifier).remove(entry.word);
            Navigator.of(sheetContext).pop();
          },
        ),
      ),
    );
  }
}

/// PageView 保活：查词/翻译两页滑走不销毁，滑回时输入框、
/// 焦点连接与滚动位置都在（首字键盘修复不回退）。
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// 文档词汇分析页（经典模式本地）：抽取文本高频词，
/// 点词进离线词条；不编造释义。
class _DocumentVocabPage extends ConsumerWidget {
  const _DocumentVocabPage({
    required this.title,
    required this.text,
    required this.dict,
  });

  final String title;
  final String text;
  final Dictionary dict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final vocab = extractVocabulary(text);
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(
            '本地文本提取 · ${text.length} 字符 · 高频词 ${vocab.length} 个（点词查离线释义）',
            style: AppType.caption.copyWith(color: p.textTertiary),
          ),
          const SizedBox(height: 16),
          if (vocab.isEmpty)
            Text('未抽取到英文词汇。', style: TextStyle(color: p.textSecondary))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (word, count) in vocab)
                  ActionChip(
                    label: Text('$word · $count'),
                    onPressed: () {
                      final (entry, _) = dict.lookup(word);
                      if (entry != null) {
                        openWord(context, ref, entry, queryForm: word);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('「$word」未收录于离线词库')),
                        );
                      }
                    },
                  ),
              ],
            ),
          const SizedBox(height: 24),
          Text(
            '原文预览',
            style: TextStyle(fontWeight: FontWeight.w600, color: p.textPrimary),
          ),
          const SizedBox(height: 8),
          SelectableText(
            text.length > 3000 ? '${text.substring(0, 3000)}…' : text,
            style: TextStyle(color: p.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }
}
