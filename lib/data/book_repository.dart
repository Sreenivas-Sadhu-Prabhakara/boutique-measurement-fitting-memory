import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole book as one JSON document in the phone's own
/// storage. There is no server and no sync; nothing here opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that will not give the app storage: the app still runs, and
  /// says it cannot keep anything.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'sukat.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or corrupt document opens as an empty book, and [loadError]
  /// says so; the corrupt text is kept under a backup key, never overwritten.
  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book();
    try {
      return Book.fromJson(jsonDecode(raw));
    } on Object {
      loadError = 'The saved book could not be read. A copy was kept.';
      _prefs?.setString('$storageKey.corrupt', raw);
      return Book();
    }
  }

  String? loadError;

  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
