// Obliczenia wydzielone z StageCalc (ProjectTotalsService i PowerCalculationService) bez zmiany wyników.
// Jedyna różnica: pozycja bez prądu i bez mocy jest liczona jako 0 A, ale zgłaszana w `unknownItemIds` (StageCalc ma zawsze liczby).
import 'calc_input.dart';
import 'power_models.dart';

const nearLimitLoadFactor = 0.9;

enum LoadState { ok, nearLimit, overloaded, noLimit }

extension LoadStateJson on LoadState {
  String toJson() => switch (this) {
    LoadState.ok => 'ok',
    LoadState.nearLimit => 'near-limit',
    LoadState.overloaded => 'overloaded',
    LoadState.noLimit => 'no-limit',
  };
}

LoadState loadState(double loadA, double limitA) {
  if (limitA <= 0) return LoadState.noLimit;
  if (loadA > limitA) return LoadState.overloaded;
  if (loadA >= limitA * nearLimitLoadFactor) return LoadState.nearLimit;
  return LoadState.ok;
}

double _maxPhase(PowerPhaseLoad l) => [l.l1A, l.l2A, l.l3A].reduce((a, b) => a > b ? a : b);

class GroupTotals {
  const GroupTotals({
    required this.powerW,
    required this.currentA,
    required this.weightKg,
    this.unknownCurrentItemIds = const [],
    this.unknownPowerItemIds = const [],
    this.unknownWeightItemIds = const [],
  });

  final double powerW;
  final double currentA;
  final double weightKg;
  final List<String> unknownCurrentItemIds;
  final List<String> unknownPowerItemIds;
  final List<String> unknownWeightItemIds;
}

class OutletLoad {
  const OutletLoad({required this.outletId, required this.load, required this.maxCurrentA});
  final String outletId;
  final PowerPhaseLoad load;
  final double maxCurrentA;
  double get maxLoadedPhaseA => _maxPhase(load);
  bool get hasLoad => maxLoadedPhaseA > 0;
  LoadState get state => loadState(maxLoadedPhaseA, maxCurrentA);
}

class DistroLoad {
  const DistroLoad({required this.distroId, required this.load, required this.inputMaxCurrentA});
  final String distroId;
  final PowerPhaseLoad load;
  final double inputMaxCurrentA;
  double get maxLoadedPhaseA => _maxPhase(load);
  LoadState get state => loadState(maxLoadedPhaseA, inputMaxCurrentA);
  LoadState phaseState(PowerPhase phase) => switch (phase) {
    PowerPhase.l1 => loadState(load.l1A, inputMaxCurrentA),
    PowerPhase.l2 => loadState(load.l2A, inputMaxCurrentA),
    PowerPhase.l3 => loadState(load.l3A, inputMaxCurrentA),
    PowerPhase.all => state,
  };
}

class ProjectLoads {
  const ProjectLoads({required this.outletLoads, required this.distroLoads});
  final Map<String, OutletLoad> outletLoads;
  final Map<String, DistroLoad> distroLoads;
}

class PowerEngine {
  const PowerEngine();

  /// ProjectTotalsService.calculateGroup
  GroupTotals groupTotals(CalcGroup group) {
    var powerW = 0.0, currentA = 0.0, weightKg = 0.0;
    final noCurrent = <String>[], noPower = <String>[], noWeight = <String>[];
    for (final item in group.items) {
      final c = item.effectiveCurrentA;
      if (c == null)
        noCurrent.add(item.id);
      else
        currentA += c * item.quantity;
      if (item.powerW == null)
        noPower.add(item.id);
      else
        powerW += item.powerW! * item.quantity;
      if (item.weightKg == null)
        noWeight.add(item.id);
      else
        weightKg += item.weightKg! * item.quantity;
    }
    return GroupTotals(
      powerW: powerW,
      currentA: currentA,
      weightKg: weightKg,
      unknownCurrentItemIds: noCurrent,
      unknownPowerItemIds: noPower,
      unknownWeightItemIds: noWeight,
    );
  }

  /// PowerCalculationService.calculateGroupLoad
  PowerPhaseLoad groupLoad({
    required CalcGroup group,
    required PowerPhase outletPhase,
    Set<PowerPhase> selectedPhases = const {PowerPhase.l1},
    int sharedConnectionCount = 1,
  }) {
    final currentA = groupTotals(group).currentA / sharedConnectionCount.clamp(1, 9999);
    if (outletPhase == PowerPhase.l1) return PowerPhaseLoad(l1A: currentA);
    if (outletPhase == PowerPhase.l2) return PowerPhaseLoad(l2A: currentA);
    if (outletPhase == PowerPhase.l3) return PowerPhaseLoad(l3A: currentA);
    if (group.powerProfile == ProjectGroupPowerProfile.threePhaseSymmetric) {
      final perPhase = currentA / 3;
      return PowerPhaseLoad(l1A: perPhase, l2A: perPhase, l3A: perPhase);
    }
    final phases = selectedPhases.isEmpty ? {PowerPhase.l1} : selectedPhases;
    final perPhase = currentA / phases.length;
    return PowerPhaseLoad(
      l1A: phases.contains(PowerPhase.l1) ? perPhase : 0,
      l2A: phases.contains(PowerPhase.l2) ? perPhase : 0,
      l3A: phases.contains(PowerPhase.l3) ? perPhase : 0,
    );
  }

  /// PowerCalculationService.calculateProjectLoads
  ProjectLoads projectLoads(CalcInput input) {
    final outletLoads = <String, OutletLoad>{};
    final distroLoads = <String, DistroLoad>{};
    final groupConnectionCounts = <String, int>{};
    final distrosById = {for (final d in input.distros) d.id: d};
    for (final c in input.connections) {
      final g = c.targetGroupId;
      if (g == null) continue;
      groupConnectionCounts[g] = (groupConnectionCounts[g] ?? 0) + 1;
    }
    for (final distro in input.distros) {
      final load = _distroLoad(input, distro, distrosById, outletLoads, groupConnectionCounts, const {});
      distroLoads[distro.id] = DistroLoad(distroId: distro.id, load: load, inputMaxCurrentA: inputMaxCurrentA(distro));
    }
    return ProjectLoads(outletLoads: outletLoads, distroLoads: distroLoads);
  }

  PowerPhaseLoad _distroLoad(
    CalcInput input,
    CalcDistro distro,
    Map<String, CalcDistro> distrosById,
    Map<String, OutletLoad> outletLoads,
    Map<String, int> groupConnectionCounts,
    Set<String> visited,
  ) {
    if (visited.contains(distro.id)) return const PowerPhaseLoad();
    final nextVisited = {...visited, distro.id};
    var distroLoad = const PowerPhaseLoad();
    for (final outlet in distro.outlets) {
      var outletLoad = const PowerPhaseLoad();
      for (final c in input.connections.where((x) => x.sourceOutletId == outlet.id)) {
        if (c.targetGroupId != null) {
          final group = input.groups.where((g) => g.id == c.targetGroupId).firstOrNull;
          if (group != null) {
            outletLoad += groupLoad(
              group: group,
              outletPhase: outlet.phase,
              selectedPhases: c.selectedPhases.toSet(),
              sharedConnectionCount: groupConnectionCounts[c.targetGroupId] ?? 1,
            );
          }
        }
        if (c.targetDistroId != null) {
          final child = distrosById[c.targetDistroId];
          if (child != null) {
            final childLoad = _distroLoad(input, child, distrosById, outletLoads, groupConnectionCounts, nextVisited);
            outletLoad += _ontoOutletPhase(childLoad, outlet.phase);
          }
        }
      }
      outletLoads[outlet.id] = OutletLoad(outletId: outlet.id, load: outletLoad, maxCurrentA: outlet.maxCurrentA);
      distroLoad += outletLoad;
    }
    return distroLoad;
  }

  /// Limit wejścia: ręczny, z typu złącza wejścia, albo suma prądów gniazd.
  double inputMaxCurrentA(CalcDistro distro) {
    final manual = distro.manualInputMaxCurrentA;
    if (manual != null) return manual;
    final connector = ConnectorTypes.findById(distro.inputConnectorTypeId);
    if (connector != null) return connector.maxCurrentA;
    return distro.outlets.fold<double>(0, (s, o) => s + o.maxCurrentA);
  }

  PowerPhaseLoad _ontoOutletPhase(PowerPhaseLoad child, PowerPhase phase) => switch (phase) {
    PowerPhase.all => child,
    PowerPhase.l1 => PowerPhaseLoad(l1A: child.totalA),
    PowerPhase.l2 => PowerPhaseLoad(l2A: child.totalA),
    PowerPhase.l3 => PowerPhaseLoad(l3A: child.totalA),
  };
}
