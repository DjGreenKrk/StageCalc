// Punkt wejścia dla `dart compile js`: globalThis.greencrewCalc(jsonWejścia) → jsonWyniku (oba jako tekst JSON).
// Budowa: dart run tool/build_js.dart (zapisuje build/greencrew_calc.js z wersją i SHA-256).
import 'dart:convert';
import 'dart:js_interop';

import 'package:greencrew_calc/greencrew_calc.dart';

@JS('greencrewCalc')
external set _greencrewCalc(JSFunction f);

@JS('greencrewCalcVersion')
external set _greencrewCalcVersion(JSString v);

String _calc(String input) {
  final Object? json;
  try {
    json = jsonDecode(input);
  } on FormatException catch (e) {
    return jsonEncode({
      'format': resultFormat,
      'engineVersion': engineVersion,
      'error': 'Niepoprawny JSON: ${e.message}',
    });
  }
  if (json is! Map)
    return jsonEncode({
      'format': resultFormat,
      'engineVersion': engineVersion,
      'error': 'Wejście nie jest obiektem JSON',
    });
  return jsonEncode(calculate(json));
}

void main() {
  _greencrewCalc = ((JSString s) => _calc(s.toDart).toJS).toJS;
  _greencrewCalcVersion = engineVersion.toJS;
}
