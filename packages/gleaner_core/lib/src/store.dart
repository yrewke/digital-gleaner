/// Stores and retrieves strings by key.
abstract interface class KeyValueStore {
  /// Reads a value by key, or returns null when absent.
  Future<String?> read(String key);
  /// Stores a value under the given key.
  Future<void> write(String key, String value);
  /// Deletes the value for the given key.
  Future<void> delete(String key);
}

/// An in-memory implementation of key-value storage.
final class MemoryStore implements KeyValueStore {
  final _values = <String, String>{};

  /// Reads a value by key, or returns null when absent.
  @override
  Future<String?> read(String key) async => _values[key];

  /// Stores a value under the given key.
  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  /// Deletes the value for the given key.
  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}
