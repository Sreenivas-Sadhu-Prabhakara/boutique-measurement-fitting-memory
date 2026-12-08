import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/common.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // If the phone will not give the app storage, it still opens and works for
  // the session, and the home screen says nothing will be kept.
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }
  runApp(SukatApp(store: BookStore(repository)));
}

class SukatApp extends StatefulWidget {
  const SukatApp({required this.store, this.today, super.key});

  final BookStore store;

  /// Fixed date for tests; the real app uses the phone's date.
  final DateTime? today;

  @override
  State<SukatApp> createState() => _SukatAppState();
}

class _SukatAppState extends State<SukatApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: b),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );
    return BookScope(
      notifier: widget.store,
      today: widget.today,
      child: MaterialApp(
        title: 'Sukat',
        debugShowCheckedModeBanner: false,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: const HomeScreen(),
      ),
    );
  }
}
