import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../models/word_entry.dart';

/// 在线补充：dictionaryapi.dev 的发音音频、例句、同义词。
/// 任何失败都返回 null，界面静默隐藏，不打扰查词。
class OnlineApi {
  OnlineApi()
    : _dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );

  final Dio _dio;
  final Map<String, OnlineEntry?> _cache = {};

  Future<OnlineEntry?> fetch(String word) async {
    if (_cache.containsKey(word)) return _cache[word];
    try {
      final resp = await _dio.get<dynamic>(
        'https://api.dictionaryapi.dev/api/v2/entries/en/$word',
      );
      final data = resp.data;
      if (data is! List || data.isEmpty) return _cache[word] = null;
      String? audioUk, audioUs, phoneticUk, phoneticUs;
      final examples = <String>[];
      final synonyms = <String>{};
      final antonyms = <String>{};
      for (final entry in data.cast<Map<String, dynamic>>()) {
        for (final p
            in (entry['phonetics'] as List? ?? [])
                .cast<Map<String, dynamic>>()) {
          final audio = p['audio'] as String? ?? '';
          final text = p['text'] as String? ?? '';
          if (audio.contains('-uk')) {
            audioUk ??= audio;
            if (text.isNotEmpty) phoneticUk ??= text;
          } else if (audio.contains('-us')) {
            audioUs ??= audio;
            if (text.isNotEmpty) phoneticUs ??= text;
          } else if (audio.isNotEmpty) {
            audioUs ??= audio;
            if (text.isNotEmpty) phoneticUs ??= text;
          }
        }
        for (final meaning
            in (entry['meanings'] as List? ?? [])
                .cast<Map<String, dynamic>>()) {
          for (final s in (meaning['synonyms'] as List? ?? [])) {
            synonyms.add(s as String);
          }
          for (final s in (meaning['antonyms'] as List? ?? [])) {
            antonyms.add(s as String);
          }
          for (final def
              in (meaning['definitions'] as List? ?? [])
                  .cast<Map<String, dynamic>>()) {
            final example = def['example'] as String?;
            if (example != null && example.isNotEmpty && examples.length < 4) {
              if (!examples.contains(example)) examples.add(example);
            }
            for (final s in (def['synonyms'] as List? ?? [])) {
              synonyms.add(s as String);
            }
            for (final s in (def['antonyms'] as List? ?? [])) {
              antonyms.add(s as String);
            }
          }
        }
      }
      final result = OnlineEntry(
        audioUk: audioUk,
        audioUs: audioUs,
        phoneticUk: phoneticUk,
        phoneticUs: phoneticUs,
        examples: examples,
        synonyms: synonyms.take(10).toList(),
        antonyms: antonyms.take(10).toList(),
      );
      return _cache[word] = result.isEmpty ? null : result;
    } catch (_) {
      return _cache[word] = null;
    }
  }
}

/// 发音：优先在线真人音频，失败用系统 TTS 兜底。
class Pronouncer {
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();

  Future<void> speak(
    String word, {
    required bool preferUk,
    OnlineEntry? online,
  }) async {
    final url = preferUk
        ? (online?.audioUk ?? online?.audioUs)
        : (online?.audioUs ?? online?.audioUk);
    if (url != null) {
      try {
        await _player.stop();
        await _player.play(UrlSource(url));
        return;
      } catch (_) {
        // 落到 TTS
      }
    }
    try {
      await _tts.setLanguage(preferUk ? 'en-GB' : 'en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.speak(word);
    } catch (_) {
      // 无 TTS 引擎时静默
    }
  }
}
