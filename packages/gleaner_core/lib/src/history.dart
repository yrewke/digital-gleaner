import 'dart:convert';

import 'models.dart';
import 'persistence.dart';
import 'store.dart';

/// A saved record of a reaped video.
final class HistoryEntry {
  /// Stores the reap time in UTC and copies the saved paths.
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

/// Persistent history of recently reaped videos.
final class ReapHistory {
  /// Uses the supplied store for the local reap history.
  ReapHistory(this._store);

  static const _key = 'history.v1';
  static const _limit = 200;
  final KeyValueStore _store;
  final _operations = StoreOperations();
  List<HistoryEntry> _entries = const [];
  bool _loaded = false;

  /// The loaded history entries, newest first.
  List<HistoryEntry> get entries => _entries;

  /// Returns whether the loaded history contains the video ID.
  bool contains(String videoId) =>
      _entries.any((entry) => entry.videoSummary.id == videoId);

  /// Loads the saved history once.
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

  /// Inserts and persists an entry, keeping the newest 200.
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
