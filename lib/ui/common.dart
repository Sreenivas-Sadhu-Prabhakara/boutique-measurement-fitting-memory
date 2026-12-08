import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/book_store.dart';
import '../domain/dates.dart';

/// The one brand colour: a deep tailor's-chalk rose.
const Color accent = Color(0xFF9F1239);

/// Hands the book down the tree and rebuilds what reads it when it changes.
class BookScope extends InheritedNotifier<BookStore> {
  const BookScope({
    required BookStore super.notifier,
    required super.child,
    this.today,
    super.key,
  });

  final DateTime? today;

  static BookStore of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<BookScope>()?.notifier;
    assert(s != null, 'No BookScope above this widget');
    return s!;
  }

  static DateTime todayOf(BuildContext context) => dateOnly(
    context.getInheritedWidgetOfExactType<BookScope>()?.today ?? DateTime.now(),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Puts [text] on the clipboard for the tailor to paste into their own chat
/// app or notes. The app itself never sends anything.
Future<void> copyText(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, '$what copied');
}

/// Asks for one line of text. Null if cancelled.
Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String? hint,
  TextInputType? keyboard,
  String? Function(String)? validate,
  int maxLines = 1,
}) {
  final controller = TextEditingController(text: initial);
  String? error;
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void submit() {
          final e = validate?.call(controller.text);
          if (e != null) {
            setState(() => error = e);
            return;
          }
          Navigator.pop(context, controller.text.trim());
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: keyboard,
            maxLines: maxLines,
            decoration: InputDecoration(hintText: hint, errorText: error),
            onSubmitted: maxLines == 1 ? (_) => submit() : null,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: submit, child: const Text('OK')),
          ],
        );
      },
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String yes = 'Yes',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?trailing,
      ],
    ),
  );
}
