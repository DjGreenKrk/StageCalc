import 'package:greencrew_calc/greencrew_calc.dart' as calc;

import '../entities/power_models.dart';
import '../entities/project_models.dart';
import 'project_totals_service.dart';

const _nearLimitLoadFactor = 0.9;

/// Obliczenia obciążeń wykonuje wspólny silnik `greencrew_calc` (ADR-040); ta klasa
/// tłumaczy model projektu aplikacji na dane wejściowe silnika i zachowuje dotychczasowe API.
class PowerCalculationService {
  const PowerCalculationService([
    this._totalsService = const ProjectTotalsService(),
  ]);

  // Zachowane dla zgodności konstruktora; sumy grup liczy silnik.
  // ignore: unused_field
  final ProjectTotalsService _totalsService;

  static const _engine = calc.PowerEngine();

  PowerPhaseLoad calculateGroupLoad({
    required ProjectGroup group,
    required PowerPhase outletPhase,
    Set<PowerPhase> selectedPhases = const {PowerPhase.l1},
    int sharedConnectionCount = 1,
  }) {
    return _engine.groupLoad(
      group: calcGroupOf(group),
      outletPhase: outletPhase,
      selectedPhases: selectedPhases,
      sharedConnectionCount: sharedConnectionCount,
    );
  }

  ProjectPowerLoad calculateProjectLoads(Project project) {
    final loads = _engine.projectLoads(calcInputOf(project));
    return ProjectPowerLoad(
      outletLoads: {
        for (final o in loads.outletLoads.values)
          o.outletId: OutletPowerLoad(
            outletId: o.outletId,
            load: o.load,
            maxCurrentA: o.maxCurrentA,
          ),
      },
      distroLoads: {
        for (final d in loads.distroLoads.values)
          d.distroId: DistroPowerLoad(
            distroId: d.distroId,
            load: d.load,
            inputMaxCurrentA: d.inputMaxCurrentA,
          ),
      },
    );
  }
}

/// Grupa projektu jako dane silnika (prąd i moc z migawek pozycji, jak dotąd).
calc.CalcGroup calcGroupOf(ProjectGroup group) {
  return calc.CalcGroup(
    id: group.id,
    name: group.name,
    powerProfile: group.powerProfile,
    items: [
      for (final item in group.items)
        calc.CalcItem(
          id: item.id,
          name: item.nameSnapshot,
          quantity: item.quantity,
          powerW: item.powerWSnapshot,
          currentA: item.currentASnapshot,
          weightKg: item.weightKgSnapshot,
        ),
    ],
  );
}

/// Projekt jako dane wejściowe silnika (`greencrew-calc-input/1` po serializacji).
calc.CalcInput calcInputOf(Project project) {
  return calc.CalcInput(
    groups: [for (final g in project.groups) calcGroupOf(g)],
    distros: [
      for (final d in project.distros)
        calc.CalcDistro(
          id: d.id,
          name: d.name,
          inputConnectorTypeId: d.inputConnectorTypeId,
          manualInputMaxCurrentA: d.manualInputMaxCurrentA,
          outlets: [
            for (final o in d.outlets)
              calc.CalcOutlet(
                id: o.id,
                name: o.name,
                connectorTypeId: o.connectorTypeId,
                phase: o.phase,
                maxCurrentA: o.maxCurrentA,
              ),
          ],
        ),
    ],
    connections: [
      for (final c in project.connections)
        calc.CalcConnection(
          id: c.id,
          sourceOutletId: c.sourceOutletId,
          targetGroupId: c.targetGroupId,
          targetDistroId: c.targetDistroId,
          selectedPhases: c.selectedPhases,
        ),
    ],
  );
}

class ProjectPowerLoad {
  const ProjectPowerLoad({
    required this.outletLoads,
    required this.distroLoads,
  });

  final Map<String, OutletPowerLoad> outletLoads;
  final Map<String, DistroPowerLoad> distroLoads;

  Map<String, PowerPhaseLoad> get distroPhaseLoads {
    return distroLoads.map(
      (distroId, distroLoad) => MapEntry(distroId, distroLoad.load),
    );
  }
}

class DistroPowerLoad {
  const DistroPowerLoad({
    required this.distroId,
    required this.load,
    required this.inputMaxCurrentA,
  });

  final String distroId;
  final PowerPhaseLoad load;
  final double inputMaxCurrentA;

  double get maxLoadedPhaseA {
    return [load.l1A, load.l2A, load.l3A].reduce((a, b) => a > b ? a : b);
  }

  bool get isInputOverloaded =>
      inputMaxCurrentA > 0 && maxLoadedPhaseA > inputMaxCurrentA;

  bool get isInputNearLimit =>
      inputMaxCurrentA > 0 &&
      !isInputOverloaded &&
      maxLoadedPhaseA >= inputMaxCurrentA * _nearLimitLoadFactor;

  bool isPhaseOverloaded(PowerPhase phase) {
    if (inputMaxCurrentA <= 0) {
      return false;
    }

    return switch (phase) {
      PowerPhase.l1 => load.l1A > inputMaxCurrentA,
      PowerPhase.l2 => load.l2A > inputMaxCurrentA,
      PowerPhase.l3 => load.l3A > inputMaxCurrentA,
      PowerPhase.all => maxLoadedPhaseA > inputMaxCurrentA,
    };
  }

  bool isPhaseNearLimit(PowerPhase phase) {
    if (inputMaxCurrentA <= 0 || isPhaseOverloaded(phase)) {
      return false;
    }

    return switch (phase) {
      PowerPhase.l1 => load.l1A >= inputMaxCurrentA * _nearLimitLoadFactor,
      PowerPhase.l2 => load.l2A >= inputMaxCurrentA * _nearLimitLoadFactor,
      PowerPhase.l3 => load.l3A >= inputMaxCurrentA * _nearLimitLoadFactor,
      PowerPhase.all =>
        maxLoadedPhaseA >= inputMaxCurrentA * _nearLimitLoadFactor,
    };
  }
}

class OutletPowerLoad {
  const OutletPowerLoad({
    required this.outletId,
    required this.load,
    required this.maxCurrentA,
  });

  final String outletId;
  final PowerPhaseLoad load;
  final double maxCurrentA;

  double get maxLoadedPhaseA {
    return [load.l1A, load.l2A, load.l3A].reduce((a, b) => a > b ? a : b);
  }

  bool get hasLoad => maxLoadedPhaseA > 0;

  bool get isOverloaded => maxCurrentA > 0 && maxLoadedPhaseA > maxCurrentA;

  bool get isNearLimit =>
      maxCurrentA > 0 &&
      !isOverloaded &&
      maxLoadedPhaseA >= maxCurrentA * _nearLimitLoadFactor;
}
