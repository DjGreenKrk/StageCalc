// Dane wejściowe silnika: zwykłe klasy bez zależności od Fluttera, Drift i PocketBase.
// Odpowiadają polom modelu projektu StageCalc, których używają ProjectTotalsService i PowerCalculationService.
import 'power_models.dart';

class CalcItem {
  const CalcItem({required this.id, this.name = '', this.quantity = 1, this.powerW, this.currentA, this.weightKg});

  final String id;
  final String name;
  final double quantity;

  /// Moc jednej sztuki [W]; `null` = nieznana.
  final double? powerW;

  /// Prąd jednej sztuki [A]; `null` = z mocy przy 230 V, a bez mocy nieznany.
  final double? currentA;

  /// Masa jednej sztuki [kg]; `null` = nieznana.
  final double? weightKg;

  /// Prąd użyty w obliczeniach: podany, albo z mocy przy 230 V. `null` = brak danych (nie 0 A).
  double? get effectiveCurrentA => currentA ?? (powerW == null ? null : powerW! / calcVoltageV);
}

class CalcGroup {
  const CalcGroup({
    required this.id,
    this.name = '',
    this.powerProfile = ProjectGroupPowerProfile.singlePhase,
    this.items = const [],
  });

  final String id;
  final String name;
  final ProjectGroupPowerProfile powerProfile;
  final List<CalcItem> items;
}

class CalcOutlet {
  const CalcOutlet({
    required this.id,
    this.name = '',
    this.connectorTypeId,
    required this.phase,
    required this.maxCurrentA,
  });

  final String id;
  final String name;
  final String? connectorTypeId;
  final PowerPhase phase;
  final double maxCurrentA;
}

class CalcDistro {
  const CalcDistro({
    required this.id,
    this.name = '',
    this.inputConnectorTypeId,
    this.manualInputMaxCurrentA,
    this.outlets = const [],
  });

  final String id;
  final String name;
  final String? inputConnectorTypeId;
  final double? manualInputMaxCurrentA;
  final List<CalcOutlet> outlets;
}

class CalcConnection {
  const CalcConnection({
    required this.id,
    required this.sourceOutletId,
    this.targetGroupId,
    this.targetDistroId,
    this.selectedPhases = const [PowerPhase.l1],
  });

  final String id;
  final String sourceOutletId;
  final String? targetGroupId;
  final String? targetDistroId;
  final List<PowerPhase> selectedPhases;
}

class CalcInput {
  const CalcInput({this.groups = const [], this.distros = const [], this.connections = const []});

  final List<CalcGroup> groups;
  final List<CalcDistro> distros;
  final List<CalcConnection> connections;
}
