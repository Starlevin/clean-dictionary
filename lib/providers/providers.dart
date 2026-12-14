import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../appearance/appearance_config.dart';
import '../appearance/appearance_provider.dart';
import '../data/cedict.dart';
import '../data/dictionary.dart';
import '../data/pronunciation.dart';
import '../data/storage.dart';

export '../appearance/appearance_config.dart';
export '../appearance/appearance_provider.dart';

/// 离线词库（启动时加载 assets）。
final dictionaryProvider = FutureProvider<Dictionary>(
  (ref) => Dictionary.load(),
);

/// CC-CEDICT 汉英完整索引（125,571 条，后台 isolate 解析，汉英查询优先用它）。
final cedictProvider = FutureProvider<Cedict>((ref) => Cedict.load());

/// 本地存储。
final storageProvider = FutureProvider<Storage>((ref) => Storage.open());

/// 本机 TTS 发音（en-GB / en-US 离线音色），无在线音频。
final pronouncerProvider = Provider<Pronouncer>((ref) => Pronouncer());

/// en-GB / en-US 离线音色可用性；null = 未知（通道不可用）。
/// 无对应音色时界面标明缺失，不用同一音色冒充两种口音。
final ttsVoiceAvailabilityProvider = FutureProvider<TtsVoiceAvailability?>(
  (ref) => ref.watch(pronouncerProvider).voiceAvailability(),
);

/// 生词本（单词列表，最近收藏在前）。
class FavoritesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.favorites;
  }

  Future<void> toggle(String word) async {
    // 落盘异常不冒泡成未捕获异步错误（点击退出防御）。
    try {
      final storage = await ref.read(storageProvider.future);
      state = AsyncData(await storage.toggleFavorite(word));
    } catch (_) {}
  }

  /// 导入合并，返回实际新增数量。
  Future<int> merge(List<String> words) async {
    final storage = await ref.read(storageProvider.future);
    final added = await storage.mergeFavorites(words);
    state = AsyncData(storage.favorites);
    return added;
  }

  Future<void> reload() async {
    final storage = await ref.read(storageProvider.future);
    state = AsyncData(storage.favorites);
  }
}

final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, List<String>>(
      FavoritesNotifier.new,
    );

/// 查词历史（最近在前，上限 100）。
class HistoryNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.history;
  }

  Future<void> record(String word) async {
    try {
      final storage = await ref.read(storageProvider.future);
      state = AsyncData(await storage.addHistory(word));
    } catch (_) {}
  }

  Future<void> remove(String word) async {
    try {
      final storage = await ref.read(storageProvider.future);
      state = AsyncData(await storage.removeHistory(word));
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      final storage = await ref.read(storageProvider.future);
      await storage.clearHistory();
      state = const AsyncData([]);
    } catch (_) {}
  }

  Future<void> reload() async {
    final storage = await ref.read(storageProvider.future);
    state = AsyncData(storage.history);
  }
}

final historyProvider = AsyncNotifierProvider<HistoryNotifier, List<String>>(
  HistoryNotifier.new,
);

/// 英音优先开关。
class PreferUkNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.preferUk;
  }

  Future<void> set(bool value) async {
    final storage = await ref.read(storageProvider.future);
    await storage.setPreferUk(value);
    state = AsyncData(value);
  }
}

final preferUkProvider = AsyncNotifierProvider<PreferUkNotifier, bool>(
  PreferUkNotifier.new,
);

/// 首页本地问候开关（默认开，纯本地生成）。
class GreetingEnabledNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.greetingEnabled;
  }

  Future<void> set(bool value) async {
    final storage = await ref.read(storageProvider.future);
    await storage.setGreetingEnabled(value);
    state = AsyncData(value);
  }
}

final greetingEnabledProvider =
    AsyncNotifierProvider<GreetingEnabledNotifier, bool>(
      GreetingEnabledNotifier.new,
    );

/// 液态玻璃档位：关闭（轻量原生表面）/ 标准 / 极致。
/// 第四阶段起是 appearanceProvider.glassTier 的兼容视图：
/// off->off、light/standard->standard、high/custom->ultra；
/// 设置页旧三档开关与备份恢复经此写入外观配置。
enum GlassQuality { off, standard, ultra }

class GlassQualityNotifier extends AsyncNotifier<GlassQuality> {
  @override
  Future<GlassQuality> build() async {
    final appearance = await ref.watch(appearanceProvider.future);
    return switch (appearance.config.glassTier) {
      GlassTier.off => GlassQuality.off,
      GlassTier.light || GlassTier.standard => GlassQuality.standard,
      GlassTier.high || GlassTier.custom => GlassQuality.ultra,
    };
  }

  Future<void> set(GlassQuality value) async {
    // 等外观状态加载完再改，避免覆盖尚未读出的持久化配置。
    await ref.read(appearanceProvider.future);
    ref
        .read(appearanceProvider.notifier)
        .updateConfig(
          (c) => c.copyWith(
            glassTier: switch (value) {
              GlassQuality.off => GlassTier.off,
              GlassQuality.standard => GlassTier.standard,
              GlassQuality.ultra => GlassTier.high,
            },
          ),
        );
  }
}

final glassQualityProvider =
    AsyncNotifierProvider<GlassQualityNotifier, GlassQuality>(
      GlassQualityNotifier.new,
    );
