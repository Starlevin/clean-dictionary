import 'package:flutter/services.dart';

/// 平台文件能力（Android 原生 Intent，无第三方插件）：
/// - pickTextFile：系统文件选择器（ACTION_OPEN_DOCUMENT）读文本文件
/// - saveTextFile：系统保存对话框（ACTION_CREATE_DOCUMENT）写文本文件
/// - shareText：系统分享
/// - pickWallpaperImage：系统图片选择器，复制到应用目录返回路径
/// 语音识别入口已隐藏：无法确认本机离线识别，不向联网识别服务派发。
///
/// 非 Android / 通道不可用时返回 null，调用方给出提示，不假装成功。
class PickedTextFile {
  const PickedTextFile({required this.name, required this.content});
  final String name;
  final String content;
}

abstract final class PlatformFiles {
  static const _channel = MethodChannel('lexisle/platform');

  static Future<PickedTextFile?> pickTextFile() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickTextFile',
      );
      if (result == null) return null;
      return PickedTextFile(
        name: result['name'] as String? ?? '',
        content: result['content'] as String? ?? '',
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// 保存文本文件；返回 true 表示用户已选位置并写入成功。
  static Future<bool> saveTextFile(String name, String content) async {
    try {
      final ok = await _channel.invokeMethod<bool>('saveTextFile', {
        'name': name,
        'content': content,
      });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> shareText(String text) async {
    try {
      await _channel.invokeMethod<void>('shareText', {'text': text});
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// 系统图片选择器选壁纸：原生侧把图片复制到应用目录，
  /// 返回应用内绝对路径；用户取消或平台不支持时返回 null。
  static Future<String?> pickWallpaperImage() async {
    try {
      return await _channel.invokeMethod<String>('pickImage');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
