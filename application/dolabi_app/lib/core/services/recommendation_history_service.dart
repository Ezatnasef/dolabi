import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum RecommendationFeedback {
  viewed,
  liked,
  disliked,
  selected,
  worn,
  rejected,
}

class RecommendationHistoryEntry {
  const RecommendationHistoryEntry({
    required this.signature,
    required this.itemIds,
    required this.occasion,
    required this.reason,
    required this.createdAt,
    this.shownCount = 1,
    this.feedback,
    this.rating,
  });

  final String signature;
  final List<int> itemIds;
  final String occasion;
  final String reason;
  final DateTime createdAt;
  final int shownCount;
  final RecommendationFeedback? feedback;
  final int? rating;

  Map<String, Object?> toJson() => {
    'signature': signature,
    'item_ids': itemIds,
    'occasion': occasion,
    'reason': reason,
    'created_at': createdAt.toIso8601String(),
    'shown_count': shownCount,
    'feedback': feedback?.name,
    'rating': rating,
  };

  factory RecommendationHistoryEntry.fromJson(Map<String, dynamic> json) =>
      RecommendationHistoryEntry(
        signature: json['signature'] as String,
        itemIds: (json['item_ids'] as List<Object?>).cast<int>(),
        occasion: json['occasion'] as String,
        reason: json['reason'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        shownCount: (json['shown_count'] as int?) ?? 1,
        feedback: json['feedback'] == null
            ? null
            : RecommendationFeedback.values.byName(json['feedback'] as String),
        rating: json['rating'] as int?,
      );
}

class RecommendationHistoryService {
  RecommendationHistoryService({
    required this.preferences,
    required this.client,
    this.accountId,
  });

  static const _legacyStorageKey = 'dolabi_recommendation_history';
  static const maxLocalEntries = 100;

  final SharedPreferences preferences;
  final SupabaseClient? client;
  final String? accountId;

  String get _storageKey =>
      accountId == null ? _legacyStorageKey : '${_legacyStorageKey}_$accountId';

  List<RecommendationHistoryEntry> get entries {
    final raw = preferences.getStringList(_storageKey) ?? const [];
    return raw
        .map(
          (value) => RecommendationHistoryEntry.fromJson(
            jsonDecode(value) as Map<String, dynamic>,
          ),
        )
        .toList(growable: false);
  }

  Future<void> recordShown({
    required List<int> itemIds,
    required String occasion,
    required String reason,
  }) async {
    final signature = _signature(itemIds);
    final previous = entries.where((value) => value.signature == signature);
    final existing = previous.isEmpty ? null : previous.first;
    final entry = RecommendationHistoryEntry(
      signature: signature,
      itemIds: [...itemIds]..sort(),
      occasion: occasion,
      reason: reason,
      createdAt: DateTime.now(),
      shownCount: (existing?.shownCount ?? 0) + 1,
      feedback: existing?.feedback,
      rating: existing?.rating,
    );
    final current = entries
        .where((value) => value.signature != signature)
        .toList();
    current.insert(0, entry);
    await _saveLocal(current);
    await _upsertRemote(entry);
  }

  Future<void> recordFeedback(
    List<int> itemIds,
    RecommendationFeedback feedback, {
    int? rating,
  }) async {
    if (rating != null && (rating < 1 || rating > 5)) {
      throw ArgumentError.value(rating, 'rating', 'must be between 1 and 5');
    }
    final signature = _signature(itemIds);
    final current = entries;
    final index = current.indexWhere((value) => value.signature == signature);
    final existing = index >= 0
        ? current[index]
        : RecommendationHistoryEntry(
            signature: signature,
            itemIds: [...itemIds]..sort(),
            occasion: 'unknown',
            reason: '',
            createdAt: DateTime.now(),
          );
    final updated = RecommendationHistoryEntry(
      signature: existing.signature,
      itemIds: existing.itemIds,
      occasion: existing.occasion,
      reason: existing.reason,
      createdAt: existing.createdAt,
      shownCount: existing.shownCount,
      feedback: feedback,
      rating: rating ?? existing.rating,
    );
    final next = [...current];
    if (index >= 0) {
      next[index] = updated;
    } else {
      next.insert(0, updated);
    }
    await _saveLocal(next);
    await _upsertRemote(updated);
  }

  bool shouldAvoid(
    String signature, {
    Duration window = const Duration(days: 3),
  }) {
    final cutoff = DateTime.now().subtract(window);
    return entries.any(
      (entry) =>
          entry.signature == signature &&
          (entry.shownCount >= 3 ||
              (entry.createdAt.isAfter(cutoff) &&
                  (entry.feedback == RecommendationFeedback.rejected ||
                      entry.feedback == RecommendationFeedback.disliked))),
    );
  }

  int repetitionCount(String signature) => entries
      .firstWhere(
        (entry) => entry.signature == signature,
        orElse: () => RecommendationHistoryEntry(
          signature: signature,
          itemIds: const [],
          occasion: 'unknown',
          reason: '',
          createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        ),
      )
      .shownCount;

  Future<void> clearAll() async {
    await preferences.remove(_storageKey);
    final userId = _authenticatedUserId;
    final remote = client;
    if (userId != null && remote != null) {
      await remote
          .from('recommendation_history')
          .delete()
          .eq('user_id', userId);
    }
  }

  static String signatureFor(List<int> itemIds) => _signature(itemIds);

  static String _signature(List<int> itemIds) =>
      ([...itemIds]..sort()).join(',');

  Future<void> _saveLocal(List<RecommendationHistoryEntry> values) async {
    await preferences.setStringList(
      _storageKey,
      values
          .take(maxLocalEntries)
          .map((value) => jsonEncode(value.toJson()))
          .toList(),
    );
  }

  Future<void> _upsertRemote(RecommendationHistoryEntry entry) async {
    final userId = _authenticatedUserId;
    final remote = client;
    if (userId == null || remote == null) return;
    await remote.from('recommendation_history').upsert({
      'user_id': userId,
      'signature': entry.signature,
      'item_ids': entry.itemIds,
      'occasion': entry.occasion,
      'reason': entry.reason,
      'feedback': entry.feedback?.name,
      'rating': entry.rating,
      'last_seen_at': entry.createdAt.toIso8601String(),
      'shown_count': entry.shownCount,
    }, onConflict: 'user_id,signature');
  }

  String? get _authenticatedUserId {
    final currentUserId = client?.auth.currentUser?.id;
    return currentUserId == accountId ? accountId : null;
  }
}
