import 'package:greencrew_calc/greencrew_calc.dart' as calc;

import '../entities/project_models.dart';
import 'power_calculation_service.dart' show calcGroupOf;

class ProjectTotalsService {
  const ProjectTotalsService();

  ProjectTotals calculate(Project project) {
    var powerW = 0.0;
    var currentA = 0.0;
    var weightKg = 0.0;

    for (final group in project.groups) {
      final groupTotals = calculateGroup(group);
      powerW += groupTotals.powerW;
      currentA += groupTotals.currentA;
      weightKg += groupTotals.weightKg;
    }

    return ProjectTotals(
      powerW: powerW,
      currentA: currentA,
      weightKg: weightKg,
    );
  }

  /// Sumy grupy liczy wspólny silnik `greencrew_calc` (ADR-040).
  ProjectTotals calculateGroup(ProjectGroup group) {
    final totals = const calc.PowerEngine().groupTotals(calcGroupOf(group));
    return ProjectTotals(
      powerW: totals.powerW,
      currentA: totals.currentA,
      weightKg: totals.weightKg,
    );
  }
}
