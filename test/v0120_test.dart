
import 'package:clean_dictionary/data/attachments.dart';
import 'package:clean_dictionary/pages/attachment_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.12.0：附件面板（模拟系统边界）、文档词汇。
class FakeChannel implements AttachmentChannel {
  String permission = 'granted';
  final selectedCopies = <String>[];

  @override
  Future<String> mediaPermission() async => permission;
  @override
  Future<String> requestMediaPermission() async => permission;
  @override
  Future<List<AlbumInfo>> listAlbums() async => const [
    AlbumInfo(id: 'a1', name: '相机', count: 3),
  ];
  @override
  Future<List<GalleryImage>> listImages(
    String? albumId,
    int offset,
    int limit,
  ) async {
    if (offset > 0) return const [];
    return const [
      GalleryImage(uri: 'content://1', name: 'a.jpg'),
      GalleryImage(uri: 'content://2', name: 'b.jpg'),
      GalleryImage(uri: 'content://3', name: 'c.jpg'),
    ];
  }

  @override
  Future<Uint8List?> thumbnail(String uri, int size) async =>
      Uint8List.fromList(const [
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00,
        0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
        0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
        0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
        0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4,
        0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60,
        0x82,
      ]);
  @override
  Future<String?> copyImageToCache(String uri) async {
    selectedCopies.add(uri);
    return '/tmp/${uri.split('/').last}.jpg';
  }

  @override
  Future<String?> capturePhoto() async => '/tmp/capture.jpg';
  @override
  Future<Attachment?> pickDocument() async => const Attachment(
    kind: AttachmentKind.document,
    name: 'notes.txt',
    path: '/tmp/notes.txt',
    text: 'apple banana apple',
  );
  @override
  Future<bool> openAppSettings() async => true;
}

void main() {
  test('文档词汇抽取过滤停用词按频次排序', () {
    final vocab = extractVocabulary(
      'The apple and the banana. Apple pie, banana bread, apple!',
    );
    expect(vocab.first, ('apple', 3));
    expect(vocab.map((e) => e.$1), contains('banana'));
    expect(vocab.map((e) => e.$1), isNot(contains('the')));
  });

  testWidgets('附件面板：最近图片多选确认返回附件', (tester) async {
    final channel = FakeChannel();
    List<Attachment>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                result = await showAttachmentPanel(context, channel: channel);
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('最近图片'), findsOneWidget);
    expect(find.text('拍照'), findsOneWidget);
    expect(find.text('本地文件'), findsOneWidget);
    expect(find.text('剪贴板'), findsOneWidget);
    // 点选两张（网格前两个格子）。
    final cells = find.descendant(
      of: find.byType(GridView),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(cells.at(0));
    await tester.pump();
    await tester.tap(cells.at(2));
    await tester.pump();
    expect(find.text('已选 2 张'), findsOneWidget);
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    expect(result, hasLength(2));
    expect(channel.selectedCopies, hasLength(2));
  });

  testWidgets('附件面板：无权限明确引导不占位', (tester) async {
    final channel = FakeChannel()..permission = 'denied';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showAttachmentPanel(context, channel: channel),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有相册权限'), findsOneWidget);
    expect(find.text('去系统设置开启'), findsOneWidget);
  });

}
