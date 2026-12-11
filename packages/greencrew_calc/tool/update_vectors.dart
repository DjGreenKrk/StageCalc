// Przelicza pola "expected" w test-vectors/*.json. Uruchamiaj tylko świadomie (zmiana wyników = osobny PR z opisem różnic).
// dart run tool/update_vectors.dart
import 'dart:convert';
import 'dart:io';

import 'package:greencrew_calc/greencrew_calc.dart';

void main() {
  final files = Directory('test-vectors').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final v = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    v['expected'] = calculate(v['input'] as Map);
    f.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(v)}\n');
    stdout.writeln('${f.path}: ${(v['expected'] as Map)['error'] ?? 'ok'}');
  }
}
