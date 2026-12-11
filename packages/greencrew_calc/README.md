# greencrew_calc

Wspólny silnik obliczeń zasilania GreenCrew Tools: obciążenia faz L1/L2/L3 gniazd i rozdzielnic (z rozdzielnicami podrzędnymi), limity wejścia i sumy grup.
Czysty Dart, bez Fluttera. Używają go StageCalc (bezpośrednio) i StageWire (skompilowany do JavaScript). Decyzja: `docs/DECISIONS.md` ADR-040.

```
dart pub get
dart test                    # testy i wspólne wektory
dart run tool/build_js.dart  # build/greencrew_calc.js dla StageWire
```

Kontrakt danych: [CALC-CONTRACT.md](CALC-CONTRACT.md).
