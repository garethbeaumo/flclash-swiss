import 'dart:io';

import 'package:test/test.dart';

const _entryPoints = ['lib/main.dart'];

/// Types, and the top level names a file publishes alongside them — the
/// `final appPath = AppPath()` singleton pattern is how most of `lib/common`
/// is actually consumed.
final _declaration = RegExp(
  r'^(?:abstract |sealed |final |base |mixin )*'
  r'(?:(?:class|enum|mixin)\s+([A-Za-z]\w*)'
  r'|(?:final|const)\s+(?:[\w<>,\s\[\]?]+\s+)?([a-z]\w*)\s*=)',
  multiLine: true,
);

Iterable<File> _dartFiles() sync* {
  for (final root in ['lib', 'test', 'tool', 'plugins']) {
    final directory = Directory(root);
    if (!directory.existsSync()) {
      fail('$root no longer exists; update this test.');
    }
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      yield entity;
    }
  }
}

bool _isBarrel(String source) {
  final lines = source
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty && !line.startsWith('//'));
  return lines.isNotEmpty &&
      lines.every(
        (line) => line.startsWith('export ') || line.startsWith('import '),
      );
}

void main() {
  test('every file under lib declares something used outside itself', () {
    // Generated code counts as a consumer but never as a declarer: a riverpod
    // notifier is reached through the provider its annotation generates.
    final declarations = <String, Set<String>>{};
    final firstFile = <String, String>{};
    final sharedNames = <String>{};
    final identifier = RegExp(r'\b[A-Za-z]\w*\b');
    for (final file in _dartFiles()) {
      final path = file.uri.path;
      final source = file.readAsStringSync();
      if (_isBarrel(source)) continue;
      for (final match in identifier.allMatches(source)) {
        final name = match[0]!;
        if (firstFile.putIfAbsent(name, () => path) != path) {
          sharedNames.add(name);
        }
      }
      if (!path.startsWith('lib/') ||
          path.startsWith('lib/l10n/') ||
          path.contains('/generated/') ||
          path.endsWith('.g.dart') ||
          path.endsWith('.freezed.dart') ||
          _entryPoints.contains(path)) {
        continue;
      }
      final names = _declaration
          .allMatches(source)
          .map((match) => match.group(1) ?? match.group(2)!)
          .toSet();
      if (names.isNotEmpty) declarations[path] = names;
    }

    final orphans = [
      for (final MapEntry(key: path, value: names) in declarations.entries)
        if (!names.any(sharedNames.contains))
          '$path — no external reference to ${names.join(', ')}.',
    ];
    expect(orphans, isEmpty, reason: orphans.join('\n'));
  });
}
