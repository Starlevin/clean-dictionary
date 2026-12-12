import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_config_store.dart';
import '../ai/ai_models.dart';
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

/// 快捷提示词（内置 + 自定义，持久化）。
class PromptsNotifier extends AsyncNotifier<List<PromptTemplate>> {
  @override
  Future<List<PromptTemplate>> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.prompts;
  }

  Future<void> save(List<PromptTemplate> prompts) async {
    final storage = await ref.read(storageProvider.future);
    // 重新编号 sortOrder，保证顺序稳定。
    final renumbered = [
      for (var i = 0; i < prompts.length; i++)
        prompts[i].copyWith(sortOrder: i),
    ];
    await storage.savePrompts(renumbered);
    state = AsyncData(renumbered);
  }
}

final promptsProvider =
    AsyncNotifierProvider<PromptsNotifier, List<PromptTemplate>>(
      PromptsNotifier.new,
    );

/// AI 配置列表 + 默认配置（Key 在安全存储，不在此处）。
class AiConfigsState {
  const AiConfigsState({required this.configs, required this.defaultId});
  final List<AiConfig> configs;
  final String? defaultId;

  AiConfig? get defaultConfig {
    for (final c in configs) {
      if (c.id == defaultId) return c;
    }
    return configs.isEmpty ? null : configs.first;
  }

  AiConfig? byId(String? id) {
    if (id == null) return defaultConfig;
    for (final c in configs) {
      if (c.id == id) return c;
    }
    return defaultConfig;
  }
}

class AiConfigsNotifier extends AsyncNotifier<AiConfigsState> {
  @override
  Future<AiConfigsState> build() async {
    final storage = await ref.watch(storageProvider.future);
    return AiConfigsState(
      configs: storage.aiConfigs,
      defaultId: storage.defaultAiConfigId,
    );
  }

  Future<void> save(List<AiConfig> configs, {String? defaultId}) async {
    final storage = await ref.read(storageProvider.future);
    await storage.saveAiConfigs(configs);
    await storage.setDefaultAiConfigId(defaultId);
    state = AsyncData(AiConfigsState(configs: configs, defaultId: defaultId));
  }
}

final aiConfigsProvider =
    AsyncNotifierProvider<AiConfigsNotifier, AiConfigsState>(
      AiConfigsNotifier.new,
    );

final aiKeyStoreProvider = Provider<AiKeyStore>((ref) => AiKeyStore());

/// AI 会话历史（本地持久化，最近在前）。
class ConversationsNotifier extends AsyncNotifier<List<Conversation>> {
  @override
  Future<List<Conversation>> build() async {
    final storage = await ref.watch(storageProvider.future);
    return storage.conversations;
  }

  Future<void> upsert(Conversation conversation) async {
    final storage = await ref.read(storageProvider.future);
    final list = [...(state.value ?? storage.conversations)];
    final index = list.indexWhere((c) => c.id == conversation.id);
    if (index >= 0) {
      list[index] = conversation;
    } else {
      list.insert(0, conversation);
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await storage.saveConversations(list);
    state = AsyncData(list);
  }

  Future<void> remove(String id) async {
    final storage = await ref.read(storageProvider.future);
    final list = [...(state.value ?? storage.conversations)]
      ..removeWhere((c) => c.id == id);
    await storage.saveConversations(list);
    state = AsyncData(list);
  }
}

final conversationsProvider =
    AsyncNotifierProvider<ConversationsNotifier, List<Conversation>>(
      ConversationsNotifier.new,
    );
