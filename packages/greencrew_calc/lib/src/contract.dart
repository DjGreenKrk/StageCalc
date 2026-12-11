// Kontrakt danych `greencrew-calc-input/1` → `greencrew-calc-result/1` (opis: CALC-CONTRACT.md w katalogu pakietu).
// Wspólny dla StageCalc (Dart) i StageWire (ten sam kod skompilowany do JavaScript).
import 'calc_input.dart';
import 'power_engine.dart';
import 'power_models.dart';

const inputFormat = 'greencrew-calc-input/1';
const resultFormat = 'greencrew-calc-result/1';
const engineVersion = '0.1.0';
const calcDisclaimer =
    'Wyniki pomocnicze. Nie zastępują pomiarów, protokołu ani odbioru instalacji przez uprawnioną osobę.';

class ContractError implements Exception {
  ContractError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Numer wersji głównej formatu `nazwa/N`; nieznana wersja główna jest odrzucana.
int _major(Object? format, String name) {
  if (format is! String || !format.startsWith('$name/')) {
    throw ContractError('format: oczekiwano "$name/1", jest ${format ?? 'brak'}');
  }
  final major = int.tryParse(format.substring(name.length + 1).split('.').first);
  if (major == null) throw ContractError('format: nieczytelna wersja "$format"');
  return major;
}

String _str(Map m, String k, String at) {
  final v = m[k];
  if (v is! String || v.isEmpty) throw ContractError('$at.$k: wymagany niepusty tekst');
  return v;
}

String? _optStr(Map m, String k) => m[k] is String && (m[k] as String).isNotEmpty ? m[k] as String : null;

double? _optNum(Map m, String k, String at, {bool nonNegative = true}) {
  final v = m[k];
  if (v == null) return null;
  if (v is! num || !v.isFinite || (nonNegative && v < 0)) throw ContractError('$at.$k: liczba ≥ 0');
  return v.toDouble();
}

PowerPhase _phase(Object? v, String at) {
  if (v is! String || !PowerPhase.values.any((p) => p.name == v)) throw ContractError('$at: faza l1, l2, l3 albo all');
  return PowerPhaseJson.fromJson(v);
}

List<Map> _list(Map m, String k) {
  final v = m[k];
  if (v == null) return const [];
  if (v is! List || v.any((e) => e is! Map)) throw ContractError('$k: lista obiektów');
  return v.cast<Map>();
}

CalcInput parseInput(Map json) {
  if (_major(json['format'], 'greencrew-calc-input') != 1) {
    throw ContractError('format: nieobsługiwana wersja główna ${json['format']} (obsługiwana: $inputFormat)');
  }
  final groups = <CalcGroup>[];
  for (final (i, g) in _list(json, 'groups').indexed) {
    final at = 'groups[$i]';
    final profile = g['powerProfile'] ?? 'singlePhase';
    if (profile != 'singlePhase' && profile != 'threePhaseSymmetric')
      throw ContractError('$at.powerProfile: singlePhase albo threePhaseSymmetric');
    groups.add(
      CalcGroup(
        id: _str(g, 'id', at),
        name: _optStr(g, 'name') ?? '',
        powerProfile: ProjectGroupPowerProfileJson.fromJson(profile as String),
        items: [
          for (final (j, it) in _list(g, 'items').indexed)
            CalcItem(
              id: _str(it, 'id', '$at.items[$j]'),
              name: _optStr(it, 'name') ?? '',
              quantity: _optNum(it, 'quantity', '$at.items[$j]') ?? 1,
              powerW: _optNum(it, 'powerW', '$at.items[$j]'),
              currentA: _optNum(it, 'currentA', '$at.items[$j]'),
              weightKg: _optNum(it, 'weightKg', '$at.items[$j]'),
            ),
        ],
      ),
    );
  }
  final distros = <CalcDistro>[];
  for (final (i, d) in _list(json, 'distros').indexed) {
    final at = 'distros[$i]';
    distros.add(
      CalcDistro(
        id: _str(d, 'id', at),
        name: _optStr(d, 'name') ?? '',
        inputConnectorTypeId: _optStr(d, 'inputConnectorTypeId'),
        manualInputMaxCurrentA: _optNum(d, 'manualInputMaxCurrentA', at),
        outlets: [
          for (final (j, o) in _list(d, 'outlets').indexed)
            CalcOutlet(
              id: _str(o, 'id', '$at.outlets[$j]'),
              name: _optStr(o, 'name') ?? '',
              connectorTypeId: _optStr(o, 'connectorTypeId'),
              phase: _phase(o['phase'], '$at.outlets[$j].phase'),
              maxCurrentA: _optNum(o, 'maxCurrentA', '$at.outlets[$j]') ?? 0,
            ),
        ],
      ),
    );
  }
  final connections = <CalcConnection>[];
  for (final (i, c) in _list(json, 'connections').indexed) {
    final at = 'connections[$i]';
    final g = _optStr(c, 'targetGroupId'), d = _optStr(c, 'targetDistroId');
    if ((g == null) == (d == null)) throw ContractError('$at: dokładnie jedno z targetGroupId i targetDistroId');
    final ph = c['selectedPhases'];
    connections.add(
      CalcConnection(
        id: _str(c, 'id', at),
        sourceOutletId: _str(c, 'sourceOutletId', at),
        targetGroupId: g,
        targetDistroId: d,
        selectedPhases: ph == null
            ? const [PowerPhase.l1]
            : ph is List
            ? [for (final p in ph) _phase(p, '$at.selectedPhases')]
            : throw ContractError('$at.selectedPhases: lista faz'),
      ),
    );
  }
  // referencje
  final outletIds = {
    for (final d in distros)
      for (final o in d.outlets) o.id,
  };
  final groupIds = {for (final g in groups) g.id}, distroIds = {for (final d in distros) d.id};
  for (final (i, c) in connections.indexed) {
    if (!outletIds.contains(c.sourceOutletId))
      throw ContractError('connections[$i].sourceOutletId: brak gniazda ${c.sourceOutletId}');
    if (c.targetGroupId != null && !groupIds.contains(c.targetGroupId))
      throw ContractError('connections[$i].targetGroupId: brak grupy ${c.targetGroupId}');
    if (c.targetDistroId != null && !distroIds.contains(c.targetDistroId))
      throw ContractError('connections[$i].targetDistroId: brak rozdzielnicy ${c.targetDistroId}');
  }
  return CalcInput(groups: groups, distros: distros, connections: connections);
}

/// Zaokrąglenie do 1e-6, żeby wynik JSON był identyczny w Dart VM i JavaScript.
double _r(double v) => (v * 1e6).roundToDouble() / 1e6;
Map<String, Object> _phases(PowerPhaseLoad l) => {'l1A': _r(l.l1A), 'l2A': _r(l.l2A), 'l3A': _r(l.l3A)};

/// Obliczenie wg kontraktu: JSON wejścia → JSON wyniku. Błąd danych: `{format, error}` zamiast wyjątku.
Map<String, Object?> calculate(Map json, {String? generatedAt}) {
  final CalcInput input;
  try {
    input = parseInput(json);
  } on ContractError catch (e) {
    return {'format': resultFormat, 'engineVersion': engineVersion, 'error': e.message};
  }
  const engine = PowerEngine();
  final loads = engine.projectLoads(input);
  var powerW = 0.0, currentA = 0.0, weightKg = 0.0;
  final unknownCurrent = <String>[], unknownPower = <String>[], unknownWeight = <String>[];
  final groups = <String, Object>{};
  for (final g in input.groups) {
    final t = engine.groupTotals(g);
    powerW += t.powerW;
    currentA += t.currentA;
    weightKg += t.weightKg;
    unknownCurrent.addAll(t.unknownCurrentItemIds);
    unknownPower.addAll(t.unknownPowerItemIds);
    unknownWeight.addAll(t.unknownWeightItemIds);
    groups[g.id] = {
      'powerW': _r(t.powerW),
      'currentA': _r(t.currentA),
      'weightKg': _r(t.weightKg),
      if (t.unknownCurrentItemIds.isNotEmpty) 'unknownCurrentItemIds': t.unknownCurrentItemIds,
    };
  }
  return {
    'format': resultFormat,
    'engineVersion': engineVersion,
    'voltageV': calcVoltageV,
    'totals': {'powerW': _r(powerW), 'currentA': _r(currentA), 'weightKg': _r(weightKg)},
    'groups': groups,
    'outlets': {
      for (final o in loads.outletLoads.values)
        o.outletId: {..._phases(o.load), 'maxCurrentA': _r(o.maxCurrentA), 'state': o.state.toJson()},
    },
    'distros': {
      for (final d in loads.distroLoads.values)
        d.distroId: {
          ..._phases(d.load),
          'inputMaxCurrentA': _r(d.inputMaxCurrentA),
          'state': d.state.toJson(),
          'phaseStates': {
            for (final p in const [PowerPhase.l1, PowerPhase.l2, PowerPhase.l3]) p.name: d.phaseState(p).toJson(),
          },
        },
    },
    'unknown': {'currentItemIds': unknownCurrent, 'powerItemIds': unknownPower, 'weightItemIds': unknownWeight},
    'disclaimer': calcDisclaimer,
    if (generatedAt != null) 'generatedAt': generatedAt,
  };
}
