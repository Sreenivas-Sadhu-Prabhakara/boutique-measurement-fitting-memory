import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` is all the business logic and must run without a device;
/// and nothing anywhere in the app may reach the network.
void main() {
  test('no file in lib/domain imports Flutter or a plugin', () {
    const banned = [
      'package:flutter',
      'dart:ui',
      'dart:io',
      'package:shared_preferences',
    ];
    final offences = <String>[];
    for (final f in Directory('lib/domain').listSync().whereType<File>()) {
      for (final line in f.readAsLinesSync()) {
        if (!line.startsWith('import ')) continue;
        for (final b in banned) {
          if (line.contains(b)) offences.add('${f.path}: $line');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('no file in lib makes a network call', () {
    const banned = [
      'package:http',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
    ];
    final offences = <String>[];
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      for (final b in banned) {
        if (src.contains(b)) offences.add('${f.path}: $b');
      }
    }
    expect(offences, isEmpty);
  });
}
