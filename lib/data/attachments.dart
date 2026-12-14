
import 'package:flutter/services.dart';

/// 附件（图片/文档）数据层：全部走原生通道（MediaStore 相册、
/// 系统相机、文档选择器），无第三方插件、无静态占位图。
/// 非 Android / 通道不可用时返回空或 null，UI 如实提示。

enum AttachmentKind { image, document, clipboardText }

class Attachment {
  const Attachment({
    required this.kind,
    required this.name,
    this.path,
    this.text,
    this.mime,
  });

  final AttachmentKind kind;
  final String name;

  /// 应用缓存内的本地路径（图片/文档）；剪贴板文本为 null。
  final String? path;

  /// 文档抽取文本 / 剪贴板文本。
  final String? text;
  final String? mime;

  bool get isImage => kind == AttachmentKind.image;
}

class AlbumInfo {
  const AlbumInfo({required this.id, required this.name, required this.count});
  final String id;
  final String name;
  final int count;
}

class GalleryImage {
  const GalleryImage({
    required this.uri,
    required this.name,
    this.width = 0,
    this.height = 0,
  });
  final String uri;
  final String name;
  final int width;
  final int height;
}

/// 可注入的通道接口，便于宿主测试模拟系统边界。
abstract interface class AttachmentChannel {
  Future<String> mediaPermission();
  Future<String> requestMediaPermission();
  Future<List<AlbumInfo>> listAlbums();
  Future<List<GalleryImage>> listImages(String? albumId, int offset, int limit);
  Future<Uint8List?> thumbnail(String uri, int size);
  Future<String?> copyImageToCache(String uri);
  Future<String?> capturePhoto();
  Future<Attachment?> pickDocument();
  Future<bool> openAppSettings();
}

class NativeAttachmentChannel implements AttachmentChannel {
  const NativeAttachmentChannel();
  static const _channel = MethodChannel('lexisle/platform');

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String> mediaPermission() async =>
      await _call<String>('mediaPermission') ?? 'denied';

  @override
  Future<String> requestMediaPermission() async =>
      await _call<String>('requestMediaPermission') ?? 'denied';

  @override
  Future<List<AlbumInfo>> listAlbums() async {
    final raw = await _call<List<dynamic>>('listAlbums');
    if (raw == null) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          AlbumInfo(
            id: '${e['id']}',
            name: '${e['name']}',
            count: (e['count'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  @override
  Future<List<GalleryImage>> listImages(
    String? albumId,
    int offset,
    int limit,
  ) async {
    final raw = await _call<List<dynamic>>('listImages', {
      'albumId': albumId,
      'offset': offset,
      'limit': limit,
    });
    if (raw == null) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          GalleryImage(
            uri: '${e['uri']}',
            name: '${e['name']}',
            width: (e['width'] as num?)?.toInt() ?? 0,
            height: (e['height'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  @override
  Future<Uint8List?> thumbnail(String uri, int size) =>
      _call<Uint8List>('imageThumbnail', {'uri': uri, 'size': size});

  @override
  Future<String?> copyImageToCache(String uri) =>
      _call<String>('copyImageToCache', {'uri': uri});

  @override
  Future<String?> capturePhoto() => _call<String>('capturePhoto');

  @override
  Future<Attachment?> pickDocument() async {
    final raw = await _call<Map<dynamic, dynamic>>('pickDocument');
    if (raw == null) return null;
    return Attachment(
      kind: AttachmentKind.document,
      name: '${raw['name'] ?? '文档'}',
      path: raw['path'] as String?,
      text: raw['text'] as String?,
      mime: raw['mime'] as String?,
    );
  }

  @override
  Future<bool> openAppSettings() async =>
      await _call<bool>('openAppSettings') ?? false;
}

/// 文档词汇分析（本地）：抽取英文词频，过滤停用词，
/// 给出可点查的高频词。不编造释义，释义走离线词库。
List<(String, int)> extractVocabulary(String text, {int limit = 40}) {
  const stop = {
    'the', 'a', 'an', 'and', 'or', 'but', 'if', 'of', 'to', 'in', 'on',
    'at', 'for', 'with', 'as', 'by', 'is', 'are', 'was', 'were', 'be',
    'been', 'it', 'its', 'this', 'that', 'these', 'those', 'i', 'you',
    'he', 'she', 'we', 'they', 'my', 'your', 'his', 'her', 'our',
    'their', 'me', 'him', 'us', 'them', 'not', 'no', 'yes', 'do',
    'does', 'did', 'have', 'has', 'had', 'will', 'would', 'can',
    'could', 'should', 'may', 'might', 'must', 'from', 'into', 'than',
    'then', 'so', 'such', 'when', 'where', 'which', 'who', 'what',
    'how', 'all', 'any', 'each', 'other', 'some', 'more', 'most',
    'also', 'very', 'just', 'about', 'over', 'after', 'before',
  };
  final counts = <String, int>{};
  for (final m in RegExp(r"[A-Za-z][A-Za-z'-]{1,}").allMatches(text)) {
    final w = m.group(0)!.toLowerCase().replaceAll(RegExp(r"^'+|'+$"), '');
    if (w.length < 3 || stop.contains(w)) continue;
    counts[w] = (counts[w] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  return [for (final e in sorted.take(limit)) (e.key, e.value)];
}
