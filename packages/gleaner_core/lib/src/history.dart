import 'dart:convert';

import 'models.dart';
import 'persistence.dart';
import 'store.dart';

final class HistoryEntry {
  HistoryEntry(
    this.videoSummary,
    DateTime reapedAt,
    Iterable<String> savedPaths,
  ) : reapedAt = reapedAt.toUtc(),
      savedPaths = List.unmodifiable(savedPaths);

  final VideoSummary videoSummary;
  final DateTime reapedAt;
  final List<String> savedPaths;

  factory HistoryEntry._fromJson(Map<String, dynamic> json) => HistoryEntry(
    videoSummaryFromJson(json['videoSummary'] as Map<String, dynamic>),
    DateTime.parse(json['reapedAt'] as String),
    (json['savedPaths'] as List).cast<String>(),
  );

  Map<String, Object?> _toJson() => {
    'videoSummary': videoSummaryToJson(videoSummary),
    'reapedAt': reapedAt.toIso8601String(),
    'savedPaths': savedPaths,
  };
}

final class ReapHistory {
  ReapHistory(this._store);

  static const _key = 'history.v1';
  static const _limit = 200;
  final KeyValueStore _store;
  final _operations = StoreOperations();
  List<HistoryEntry> _entries = const [];
  bool _loaded = false;

  List<HistoryEntry> get entries => _entries;

  bool contains(String videoId) =>
      _entries.any((entry) => entry.videoSummary.id == videoId);

  Future<void> load() => _operations.run(_load);

  Future<void> _load() async {
    if (_loaded) return;
    final saved = await _store.read(_key);
    if (saved != null) {
      _entries = List.unmodifiable(
        (jsonDecode(saved) as List)
            .cast<Map<String, dynamic>>()
            .take(_limit)
            .map(HistoryEntry._fromJson),
      );
    }
    _loaded = true;
  }

  Future<void> add(HistoryEntry entry) => _operations.run(() async {
    await _load();
    final entries = [..._entries];
    final index = entries.indexWhere(
      (existing) => !existing.reapedAt.isAfter(entry.reapedAt),
    );
    entries.insert(index == -1 ? entries.length : index, entry);
    if (entries.length > _limit) entries.removeLast();
    await _store.write(
      _key,
      jsonEncode(entries.map((e) => e._toJson()).toList()),
    );
    _entries = List.unmodifiable(entries);
  });
}
