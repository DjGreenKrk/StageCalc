# Kontrakt silnika obliczeń `greencrew_calc`

Wejście `greencrew-calc-input/1` i wynik `greencrew-calc-result/1` to JSON. Ten sam kontrakt obsługują StageCalc (Dart) i StageWire (JavaScript z `dart compile js`).
Wersja: `format` = `nazwa/GŁÓWNA[.poboczna]`. Silnik przyjmuje każdą wersję poboczną `1.x` i odrzuca inną wersję główną (wynik z polem `error`). Zmiana znaczenia pola albo usunięcie pola podnosi wersję główną; nowe pole opcjonalne podnosi poboczną.

## Wejście `greencrew-calc-input/1`

```json
{
  "format": "greencrew-calc-input/1",
  "groups": [{ "id": "g1", "name": "Światło", "powerProfile": "singlePhase | threePhaseSymmetric",
               "items": [{ "id": "i1", "name": "Wash", "quantity": 3, "powerW": 1150, "currentA": null, "weightKg": 12.5 }] }],
  "distros": [{ "id": "R1", "name": "Rozdzielnica", "inputConnectorTypeId": "cee_32a_5p", "manualInputMaxCurrentA": null,
                "outlets": [{ "id": "o1", "name": "L1", "connectorTypeId": "schuko_16a", "phase": "l1 | l2 | l3 | all", "maxCurrentA": 16 }] }],
  "connections": [{ "id": "k1", "sourceOutletId": "o1", "targetGroupId": "g1", "targetDistroId": null, "selectedPhases": ["l1"] }]
}
```

- Pozycja: prąd jednej sztuki `currentA` [A]; bez niego prąd = `powerW` / 230 V. Bez obu: brak danych (liczone jako 0 A, ale wymienione w `unknown.currentItemIds`, nigdy jako 0 W w opisie). `quantity` domyślnie 1.
- Połączenie: dokładnie jedno z `targetGroupId` i `targetDistroId`. `selectedPhases` dotyczy gniazda `all` i grupy jednofazowej (domyślnie `["l1"]`).
- Grupa podłączona do N gniazd dzieli prąd przez N.
- Limit wejścia rozdzielnicy: `manualInputMaxCurrentA`, inaczej prąd typu złącza `inputConnectorTypeId` (lista `ConnectorTypes`), inaczej suma `maxCurrentA` gniazd.
- Rozdzielnica podrzędna na gnieździe jednofazowym obciąża w całości fazę tego gniazda; na gnieździe `all` przenosi rozkład L1/L2/L3 1:1. Cykl rozdzielnic jest przerywany.
- Błędy danych (brak ID, zła faza, wisząca referencja, ujemna liczba) dają wynik z `error` i bez obliczeń.

## Wynik `greencrew-calc-result/1`

```json
{
  "format": "greencrew-calc-result/1", "engineVersion": "0.1.0", "voltageV": 230,
  "totals": { "powerW": 4370, "currentA": 42, "weightKg": 55.5 },
  "groups": { "g1": { "powerW": 3450, "currentA": 15, "weightKg": 37.5, "unknownCurrentItemIds": [] } },
  "outlets": { "o1": { "l1A": 12, "l2A": 0, "l3A": 0, "maxCurrentA": 16, "state": "ok | near-limit | overloaded | no-limit" } },
  "distros": { "R1": { "l1A": 17, "l2A": 20, "l3A": 5, "inputMaxCurrentA": 32, "state": "ok", "phaseStates": { "l1": "ok", "l2": "ok", "l3": "ok" } } },
  "unknown": { "currentItemIds": [], "powerItemIds": [], "weightItemIds": [] },
  "disclaimer": "Wyniki pomocnicze. Nie zastępują pomiarów, protokołu ani odbioru instalacji przez uprawnioną osobę."
}
```

- Prądy w amperach, zaokrąglone do 1e-6. Stan: `overloaded` gdy obciążenie > limit, `near-limit` gdy ≥ 90% limitu, `no-limit` gdy limit ≤ 0.
- Błąd: `{ "format": "greencrew-calc-result/1", "engineVersion": "…", "error": "opis" }`.

## Użycie

- Dart: `calculate(jsonMap)` albo `PowerEngine` na klasach `CalcInput`.
- JavaScript: po załadowaniu `greencrew_calc.js` funkcja `globalThis.greencrewCalc(tekstJson)` zwraca tekst JSON wyniku, `globalThis.greencrewCalcVersion` to wersja silnika.
- Wektory testowe: `test-vectors/*.json` (`description`, `input`, `expected`). Przeliczenie: `dart run tool/update_vectors.dart` (tylko świadomie, z opisem różnic). Budowa JS: `dart run tool/build_js.dart` → `build/greencrew_calc.js` i `build/greencrew_calc.json` (wersja, SHA-256).
