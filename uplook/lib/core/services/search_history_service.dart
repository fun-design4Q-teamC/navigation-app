import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/search_history_entry.dart';

/// 最近の検索履歴を端末内へ保存する。
class SearchHistoryService {
  const SearchHistoryService();

  static const _prefsKey = 'recent_place_searches_v1';
  static const maxItems = 10;

  Future<List<SearchHistoryEntry>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return const [];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }
      return [
        for (final item in decoded)
          if (item is Map)
            SearchHistoryEntry.fromJson(Map<String, Object?>.from(item)),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<SearchHistoryEntry>> add(SearchHistoryEntry entry) async {
    final current = await load();
    final next = [
      entry,
      for (final item in current)
        if (item.placeId != entry.placeId) item,
    ].take(maxItems).toList();
    await _save(next);
    return next;
  }

  Future<List<SearchHistoryEntry>> remove(String placeId) async {
    final next = [
      for (final item in await load())
        if (item.placeId != placeId) item,
    ];
    await _save(next);
    return next;
  }

  Future<List<SearchHistoryEntry>> clear() async {
    await _save(const []);
    return const [];
  }

  Future<void> _save(List<SearchHistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }
}
