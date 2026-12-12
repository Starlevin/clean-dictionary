import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/dictionary.dart';
import '../data/online_api.dart';
import '../data/storage.dart';
import '../models/word_entry.dart';

/// 离线词库（启动时加载 assets）。
final dictionaryProvider = FutureProvider<Dictionary>(
  (ref) => Dictionary.load(),
);

/// 本地存储。
final storageProvider = FutureProvider<Storage>((ref) => Storage.open());

final onlineApiProvider = Provider<OnlineApi>((ref) => OnlineApi());
final pronouncerProvider = Provider<Pronouncer>((ref) => Pronouncer());

/// 在线补充信息，按词缓存；失败为 null。
final onlineEntryProvider = FutureProvider.family<OnlineEntry?, String>((
  ref,
  word,
) {
  return ref.watch(onlineApiProvider).fetch(word);
});

/// 生词本（单词列表，最近收藏在前）。
class FavoritesNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.favorites;
  }

  Future<void> toggle(String word) async {
    final storage = await ref.read(storageProvider.future);
    state = AsyncData(await storage.toggleFavorite(word));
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
    final storage = await ref.read(storageProvider.future);
    state = AsyncData(await storage.addHistory(word));
  }

  Future<void> remove(String word) async {
    final storage = await ref.read(storageProvider.future);
    state = AsyncData(await storage.removeHistory(word));
  }

  Future<void> clear() async {
    final storage = await ref.read(storageProvider.future);
    await storage.clearHistory();
    state = const AsyncData([]);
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

/// 液态玻璃档位：关闭（轻量原生表面）/ 标准 / 极致。
enum GlassQuality { off, standard, ultra }

class GlassQualityNotifier extends AsyncNotifier<GlassQuality> {
  @override
  Future<GlassQuality> build() async {
    final storage = await ref.watch(storageProvider.future);
    return GlassQuality.values[storage.glassQuality.clamp(0, 2)];
  }

  Future<void> set(GlassQuality value) async {
    final storage = await ref.read(storageProvider.future);
    await storage.setGlassQuality(value.index);
    state = AsyncData(value);
  }
}

final glassQualityProvider =
    AsyncNotifierProvider<GlassQualityNotifier, GlassQuality>(
      GlassQualityNotifier.new,
    );
