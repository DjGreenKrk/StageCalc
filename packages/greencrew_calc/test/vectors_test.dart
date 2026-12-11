// Wspólne wektory testowe: te same pliki uruchamia StageWire (Vitest) na silniku skompilowanym do JavaScript.
import 'dart:convert';
import 'dart:io';

import 'package:greencrew_calc/greencrew_calc.dart';
import 'package:test/test.dart';

void main() {
  final files = Directory('test-vectors').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('są wektory testowe', () => expect(files, isNotEmpty));

  for (final f in files) {
    final v = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    test('${f.uri.pathSegments.last}: ${v['description']}', () {
      // przez JSON, jak w StageWire: liczby porównywane wartościami, nie typem int/double
      final actual = jsonDecode(jsonEncode(calculate(v['input'] as Map)));
      expect(actual, equals(v['expected']));
    });
  }
}
