// Buduje silnik do JavaScript dla StageWire: build/greencrew_calc.js + build/greencrew_calc.json (wersja, SHA-256).
// dart run tool/build_js.dart
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:greencrew_calc/greencrew_calc.dart' show engineVersion;

Future<void> main() async {
  Directory('build').createSync(recursive: true);
  final r = await Process.run(Platform.resolvedExecutable, [
    'compile',
    'js',
    '-O2',
    '--no-source-maps',
    '-o',
    'build/greencrew_calc.js',
    'bin/greencrew_calc_js.dart',
  ]);
  stdout.write(r.stdout);
  stderr.write(r.stderr);
  if (r.exitCode != 0) exit(r.exitCode);
  for (final f in ['build/greencrew_calc.js.deps']) {
    if (File(f).existsSync()) File(f).deleteSync();
  }
  final bytes = File('build/greencrew_calc.js').readAsBytesSync();
  final meta = {
    'engineVersion': engineVersion,
    'sha256': sha256.convert(bytes).toString(),
    'bytes': bytes.length,
    'dartSdk': Platform.version.split(' ').first,
  };
  File('build/greencrew_calc.json').writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(meta)}\n');
  stdout.writeln(jsonEncode(meta));
}
