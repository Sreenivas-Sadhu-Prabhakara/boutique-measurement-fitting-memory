import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import 'book_repository.dart';

/// Holds the one book the app shows and writes every change to the phone.
/// All the rules live in `lib/domain`; this only decides when to save.
class BookStore extends ChangeNotifier {
  BookStore(this._repository) : book = _repository.load() {
    _saveError = _repository.loadError;
  }

  final BookRepository _repository;
  Book book;

  String? _saveError;
  String? get saveError => _saveError;
  bool get isPersistent => _repository.isPersistent;

  int _sequence = 0;

  /// Unique within one phone's book: the clock plus a counter.
  String newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  /// Applies [change] to the book, then stores it.
  Future<void> mutate(void Function(Book book) change) async {
    change(book);
    notifyListeners();
    final ok = await _repository.save(book);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Empties the book on this phone. There is no other copy.
  Future<void> deleteEverything() async {
    await _repository.clear();
    book = Book();
    notifyListeners();
  }
}
