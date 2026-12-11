import 'package:greencrew_calc/greencrew_calc.dart';
import 'package:test/test.dart';

void main() {
  const engine = PowerEngine();

  test('rozdzielnica 32 A 3F: obciążenia policzone ręcznie', () {
    final r = calculate({
      'format': 'greencrew-calc-input/1',
      'groups': [
        {
          'id': 'light',
          'powerProfile': 'threePhaseSymmetric',
          'items': [
            {'id': 'w', 'quantity': 3, 'powerW': 1150},
          ],
        },
        {
          'id': 'audio',
          'items': [
            {'id': 'a', 'quantity': 2, 'currentA': 4},
          ],
        },
      ],
      'distros': [
        {
          'id': 'R1',
          'inputConnectorTypeId': 'cee_32a_5p',
          'outlets': [
            {'id': 'l1', 'phase': 'l1', 'maxCurrentA': 16},
            {'id': '3f', 'phase': 'all', 'maxCurrentA': 32},
          ],
        },
        {
          'id': 'R2',
          'inputConnectorTypeId': 'cee_16a_5p',
          'outlets': [
            {'id': 'c2', 'phase': 'l2', 'maxCurrentA': 16},
          ],
        },
      ],
      'connections': [
        {'id': '1', 'sourceOutletId': '3f', 'targetGroupId': 'light'},
        {'id': '2', 'sourceOutletId': 'l1', 'targetDistroId': 'R2'},
        {'id': '3', 'sourceOutletId': 'c2', 'targetGroupId': 'audio'},
      ],
    });
    final distros = r['distros'] as Map;
    // 3 × 1150 W / 230 V = 15 A → 5 A na fazę; 8 A z R2 (L2) przeniesione na L1 gniazda zasilającego
    expect(distros['R1'], containsPair('l1A', 13.0));
    expect(distros['R1'], containsPair('l2A', 5.0));
    expect(distros['R1'], containsPair('l3A', 5.0));
    expect(distros['R2'], containsPair('l2A', 8.0));
    expect((r['totals'] as Map)['currentA'], 23.0);
    expect(r['disclaimer'], calcDisclaimer);
  });

  test('pozycja bez mocy i prądu: brak danych, nie 0 W', () {
    final t = engine.groupTotals(
      const CalcGroup(
        id: 'g',
        items: [
          CalcItem(id: 'x'),
          CalcItem(id: 'y', powerW: 460),
        ],
      ),
    );
    expect(t.currentA, 2);
    expect(t.unknownCurrentItemIds, ['x']);
    expect(t.unknownPowerItemIds, ['x']);
  });

  test('cykl rozdzielnic nie zapętla obliczeń', () {
    const input = CalcInput(
      distros: [
        CalcDistro(
          id: 'A',
          outlets: [CalcOutlet(id: 'a', phase: PowerPhase.l1, maxCurrentA: 16)],
        ),
        CalcDistro(
          id: 'B',
          outlets: [CalcOutlet(id: 'b', phase: PowerPhase.l1, maxCurrentA: 16)],
        ),
      ],
      connections: [
        CalcConnection(id: '1', sourceOutletId: 'a', targetDistroId: 'B'),
        CalcConnection(id: '2', sourceOutletId: 'b', targetDistroId: 'A'),
      ],
    );
    expect(engine.projectLoads(input).distroLoads.keys, ['A', 'B']);
  });

  test('błędy kontraktu zwracają error zamiast wyjątku', () {
    expect(calculate({'format': 'inny/1'})['error'], contains('greencrew-calc-input/1'));
    expect(
      calculate({
        'format': 'greencrew-calc-input/1',
        'distros': [
          {
            'id': 'D',
            'outlets': [
              {'id': 'o', 'phase': 'l4'},
            ],
          },
        ],
      })['error'],
      contains('faza'),
    );
    expect(calculate({'format': 'greencrew-calc-input/1.3'})['error'], isNull); // wersja poboczna 1.x jest przyjmowana
  });
}
