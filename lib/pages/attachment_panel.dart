import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/attachments.dart';
import '../design_tokens.dart';

/// 「+」附件面板：底部弹出，默认最近图片（真实 MediaStore），
/// 顶部拍照/本地文件/剪贴板快捷入口，四列圆角缩略图，
/// 可切相册、单选多选、预览、取消、确认；上滑展开、
/// 下滑/返回键关闭。无权限时明确引导，不用占位图模拟。
Future<List<Attachment>?> showAttachmentPanel(
  BuildContext context, {
  AttachmentChannel channel = const NativeAttachmentChannel(),
}) {
  return showModalBottomSheet<List<Attachment>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AttachmentPanel(channel: channel),
  );
}

class AttachmentPanel extends StatefulWidget {
  const AttachmentPanel({
    super.key,
    this.channel = const NativeAttachmentChannel(),
  });

  final AttachmentChannel channel;

  @override
  State<AttachmentPanel> createState() => _AttachmentPanelState();
}

class _AttachmentPanelState extends State<AttachmentPanel> {
  static const _pageSize = 60;

  String _permission = 'unknown';
  List<AlbumInfo> _albums = const [];
  String? _albumId; // null = 最近图片
  String _albumName = '最近图片';
  final _images = <GalleryImage>[];
  final _selected = <String>{};
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  final _scroll = ScrollController();
  final _thumbCache = <String, Uint8List?>{};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _init();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    var perm = await widget.channel.mediaPermission();
    if (perm == 'denied') {
      perm = await widget.channel.requestMediaPermission();
    }
    if (!mounted) return;
    setState(() => _permission = perm);
    if (perm == 'granted' || perm == 'limited') {
      _albums = await widget.channel.listAlbums();
      await _loadPage(reset: true);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadPage({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _images.clear();
        _hasMore = true;
        _error = null;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }
    final page = await widget.channel.listImages(
      _albumId,
      _images.length,
      _pageSize,
    );
    if (!mounted) return;
    setState(() {
      _images.addAll(page);
      _hasMore = page.length >= _pageSize;
      _loading = false;
      _loadingMore = false;
    });
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      _loadPage();
    }
  }

  Future<Uint8List?> _thumb(String uri) async {
    if (_thumbCache.containsKey(uri)) return _thumbCache[uri];
    final bytes = await widget.channel.thumbnail(uri, 256);
    _thumbCache[uri] = bytes;
    return bytes;
  }

  Future<void> _confirm() async {
    final result = <Attachment>[];
    for (final uri in _selected) {
      final path = await widget.channel.copyImageToCache(uri);
      if (path == null) continue;
      final name = _images
          .where((e) => e.uri == uri)
          .map((e) => e.name)
          .firstOrNull;
      result.add(
        Attachment(
          kind: AttachmentKind.image,
          name: name ?? '图片',
          path: path,
        ),
      );
    }
    if (!mounted) return;
    if (result.isEmpty) {
      setState(() => _error = '所选图片读取失败，请重试或换一张。');
      return;
    }
    Navigator.of(context).pop(result);
  }

  Future<void> _capture() async {
    final path = await widget.channel.capturePhoto();
    if (!mounted || path == null) return;
    Navigator.of(context).pop([
      Attachment(kind: AttachmentKind.image, name: '拍照', path: path),
    ]);
  }

  Future<void> _pickDocument() async {
    final doc = await widget.channel.pickDocument();
    if (!mounted || doc == null) return;
    Navigator.of(context).pop([doc]);
  }

  Future<void> _clipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      setState(() => _error = '剪贴板里没有文本。');
      return;
    }
    Navigator.of(context).pop([
      Attachment(
        kind: AttachmentKind.clipboardText,
        name: '剪贴板文本',
        text: text,
      ),
    ]);
  }

  void _preview(GalleryImage image) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FutureBuilder<Uint8List?>(
              future: widget.channel.thumbnail(image.uri, 1024),
              builder: (_, snap) {
                if (snap.data == null) {
                  return const SizedBox(
                    height: 240,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return Image.memory(snap.data!, fit: BoxFit.contain);
              },
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      image.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('关闭'),
                  ),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        if (!_selected.remove(image.uri)) {
                          _selected.add(image.uri);
                        }
                      });
                      Navigator.of(dialogContext).pop();
                    },
                    child: Text(_selected.contains(image.uri) ? '取消选择' : '选择'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.35,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.divider,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              _header(context),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),
              Expanded(child: _body(context, scrollController)),
              _footer(context),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final p = Palette.of(context);
    Widget shortcut(IconData icon, String label, VoidCallback onTap) {
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: p.textPrimary),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 12, color: p.textSecondary)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PopupMenuButton<String?>(
                tooltip: '切换相册',
                onSelected: (id) {
                  setState(() {
                    _albumId = id;
                    _albumName = id == null
                        ? '最近图片'
                        : _albums
                              .where((a) => a.id == id)
                              .map((a) => a.name)
                              .firstOrNull ??
                              '相册';
                  });
                  _loadPage(reset: true);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: null, child: Text('最近图片')),
                  for (final a in _albums)
                    PopupMenuItem(
                      value: a.id,
                      child: Text('${a.name}（${a.count}）'),
                    ),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _albumName,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    Icon(Icons.expand_more, color: p.textSecondary),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Row(
            children: [
              shortcut(Icons.photo_camera_outlined, '拍照', _capture),
              shortcut(Icons.folder_open_outlined, '本地文件', _pickDocument),
              shortcut(Icons.content_paste_outlined, '剪贴板', _clipboard),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, ScrollController sheetScroll) {
    final p = Palette.of(context);
    if (_permission == 'denied') {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.photo_library_outlined, size: 40, color: p.textTertiary),
              const SizedBox(height: 12),
              Text(
                '还没有相册权限，无法显示最近图片。\n拍照、本地文件和剪贴板仍可使用。',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  await widget.channel.openAppSettings();
                },
                child: const Text('去系统设置开启'),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_images.isEmpty) {
      return Center(
        child: Text('这个相册里还没有图片', style: TextStyle(color: p.textSecondary)),
      );
    }
    return GridView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: _images.length + (_loadingMore ? 4 : 0),
      itemBuilder: (context, index) {
        if (index >= _images.length) {
          return const Center(child: CircularProgressIndicator());
        }
        final image = _images[index];
        final selected = _selected.contains(image.uri);
        return GestureDetector(
          onTap: () => setState(() {
            if (!_selected.remove(image.uri)) _selected.add(image.uri);
          }),
          onLongPress: () => _preview(image),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: FutureBuilder<Uint8List?>(
                  future: _thumb(image.uri),
                  builder: (_, snap) {
                    if (snap.data == null) {
                      return ColoredBox(
                        color: p.surfaceAlt,
                        child: Icon(
                          Icons.image_outlined,
                          color: p.textTertiary,
                        ),
                      );
                    }
                    return Image.memory(snap.data!, fit: BoxFit.cover);
                  },
                ),
              ),
              if (selected)
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.brand, width: 3),
                  ),
                ),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => _preview(image),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? p.brand
                          : Colors.black.withValues(alpha: 0.35),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: selected
                        ? Icon(Icons.check, size: 15, color: p.onBrand)
                        : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _footer(BuildContext context) {
    final p = Palette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Text(
              _selected.isEmpty ? '未选择' : '已选 ${_selected.length} 张',
              style: TextStyle(color: p.textSecondary),
            ),
            const Spacer(),
            if (_selected.isNotEmpty)
              TextButton(
                onPressed: () => setState(_selected.clear),
                child: const Text('取消选择'),
              ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _selected.isEmpty ? null : _confirm,
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 输入框内附件缩略图条（可删除）。
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({
    super.key,
    required this.attachments,
    required this.onRemove,
  });

  final List<Attachment> attachments;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final p = Palette.of(context);
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        itemCount: attachments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final a = attachments[i];
          return Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: a.isImage && a.path != null
                      ? Image.file(File(a.path!), fit: BoxFit.cover)
                      : ColoredBox(
                          color: p.surfaceAlt,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                a.kind == AttachmentKind.clipboardText
                                    ? Icons.content_paste
                                    : Icons.description_outlined,
                                size: 22,
                                color: p.textSecondary,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Text(
                                  a.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: GestureDetector(
                  onTap: () => onRemove(i),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.55),
                    ),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
