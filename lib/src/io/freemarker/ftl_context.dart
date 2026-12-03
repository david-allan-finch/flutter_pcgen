// Evaluation context passed to the FTL engine.
// Provides variable storage and the PCGen token API (pcstring/pcvar/pcboolean).

abstract class FtlContext {
  final Map<String, dynamic> vars = {};

  /// Evaluate a PCGen export string token (e.g. "NAME", "STAT.0.SCORE").
  String pcstring(String token);

  /// Evaluate a PCGen numeric variable (e.g. "STR", "COUNT[CLASSES]").
  double pcvar(String token);

  /// Evaluate a PCGen boolean (e.g. "WEAPON.0.ISRANGED").
  bool pcboolean(String token);

  /// Java EquipSetLoopDirective: run [body] once per top-level equipment set
  /// (parent id "0"), with that set made the one calculations use, then put
  /// the previous set back. Returns false when this context cannot switch
  /// sets; the engine then reports a STUB and runs [body] once, for the
  /// current set (FP-9).
  bool forEachEquipSet(void Function() body) => false;
}
