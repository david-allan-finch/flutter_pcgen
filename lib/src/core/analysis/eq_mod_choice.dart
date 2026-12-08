// FP-159 phase 2: the choice an equipment modifier asks for when the
// customiser adds it, as Java's EquipmentChoice (built by
// EquipmentChoiceDriver.buildEquipmentChoice) and EquipmentChoiceDriver
// .setChoice, for the kinds the purchase step handles: NUMBER, STRING,
// STATBONUS, SKILLBONUS and SKILL. EQBUILDER.*, ABILITY, FEAT,
// WEAPONPROFICIENCY, EQUIPMENT, USERINPUT and NOCHOICE are not handled
// here ([EqModChoice.parse] gives null).

/// One modifier's choice: the first list, and for STATBONUS and SKILLBONUS
/// a second list of signed numbers. The chosen value is kept as Java's
/// association: the first entry, or "first|number" after a second step.
class EqModChoice {
  /// The CHOOSE kind (NUMBER, STRING, STATBONUS, SKILLBONUS, SKILL).
  final String kind;

  /// TITLE=, else the kind (EquipmentChoice ~519, ~646).
  final String title;

  /// What the chooser lists first, in Java's order.
  final List<String> options;

  /// The second step (setChoice ~111): MIN to MAX by INCREMENT, without
  /// 0, as signed numbers. Empty when MIN is not below MAX.
  final List<String> numbers;

  const EqModChoice(this.kind, this.title, this.options, this.numbers);

  static const kinds = {'NUMBER', 'STRING', 'STATBONUS', 'SKILLBONUS', 'SKILL'};

  /// Java SignedInteger.toString: "+N" above 0, "0", "-N".
  static String signed(int n) => n > 0 ? '+$n' : '$n';

  /// Java Delta.parseInt: a leading '+' is dropped.
  static int? _delta(String s) => int.tryParse(s.startsWith('+') ? s.substring(1) : s);

  /// [choiceString] is the modifier's CHOOSE as written ("STATBONUS|MIN=-6|
  /// MAX=6|TITLE=Ability"). [stats] are the stat keys and [skills] the
  /// skills (key and types), both in the data's order. Null for a kind not
  /// handled here.
  static EqModChoice? parse(String choiceString,
      {List<String> stats = const [], List<(String, List<String>)> skills = const []}) {
    final parts = choiceString.split('|');
    final kind = parts.first.trim().toUpperCase();
    if (!kinds.contains(kind)) return null;
    var title = '';
    var min = 0, max = 0, inc = 1;
    var skipZero = false, noSign = false;
    final bare = <String>[];
    final skillTypes = <String>[];
    for (final raw in parts.skip(1)) {
      final t = raw.trim();
      final up = t.toUpperCase();
      if (up.startsWith('TITLE=')) {
        title = t.substring(6);
      } else if (up.startsWith('MIN=')) {
        min = _delta(t.substring(4)) ?? min;
      } else if (up.startsWith('MAX=')) {
        max = _delta(t.substring(4)) ?? max;
      } else if (up.startsWith('INCREMENT=')) {
        inc = (_delta(t.substring(10)) ?? 1).clamp(1, 1 << 30);
      } else if (up == 'SKIPZERO') {
        skipZero = true;
      } else if (up == 'NOSIGN') {
        noSign = true;
      } else if (up == 'MULTIPLE') {
        // Duplicates allowed; one pick here, so nothing to do.
      } else if ((up.startsWith('TYPE=') || up.startsWith('TYPE.')) && (kind == 'SKILL' || kind == 'SKILLBONUS')) {
        skillTypes.add(t.substring(5));
      } else if (t.isNotEmpty && !bare.contains(t)) {
        bare.add(t);
      }
    }
    if (title.isEmpty) title = parts.first.trim();

    List<String> skillsOfTypes() => [
          for (final (key, types) in skills)
            if (skillTypes.any((st) =>
                st.toUpperCase() == 'ALL' || types.any((x) => x.toUpperCase() == st.toUpperCase())))
              key,
        ];

    List<String> range({required bool dropZero, required bool sign}) => [
          for (var j = min; j <= max; j += inc)
            if (!(dropZero && j == 0)) sign ? signed(j) : '$j',
        ];

    switch (kind) {
      case 'NUMBER':
        // EquipmentChoice ~657: MIN..MAX, or the numbers as written.
        final opts = [...bare];
        if (min < max || (min == max && min != 0)) {
          for (final n in range(dropZero: skipZero, sign: !noSign)) {
            if (!opts.contains(n)) opts.add(n);
          }
        }
        return EqModChoice(kind, title, opts, const []);
      case 'STRING':
        return EqModChoice(kind, title, bare, const []);
      case 'STATBONUS':
        // ~570: every stat, unless entries are written.
        final opts = bare.isNotEmpty ? bare : [...stats];
        return EqModChoice(kind, title, opts, min < max ? range(dropZero: true, sign: true) : const []);
      case 'SKILLBONUS':
        // ~571: every skill, or those of TYPE=x.
        final opts = [...bare, ...(skillTypes.isNotEmpty ? skillsOfTypes() : bare.isEmpty ? [for (final (k, _) in skills) k] : const <String>[])];
        return EqModChoice(kind, title, opts, min < max ? range(dropZero: true, sign: true) : const []);
      case 'SKILL':
        // ~391: TYPE=x (ALL: every skill) and the names written. Without
        // either the list is empty, as Java's.
        return EqModChoice(kind, title, [...skillsOfTypes(), ...bare], const []);
    }
    return null;
  }

  /// Java's association for [first] and, after a second step, [number]:
  /// "STR|+2"; else [first].
  String association(String first, [String? number]) =>
      numbers.isEmpty || number == null ? first : '$first|$number';

  /// Whether [value] is an association this choice can give.
  bool accepts(String value) {
    if (numbers.isEmpty) return options.contains(value);
    final i = value.lastIndexOf('|');
    return i > 0 && options.contains(value.substring(0, i)) && numbers.contains(value.substring(i + 1));
  }
}
