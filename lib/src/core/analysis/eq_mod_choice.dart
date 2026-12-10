// Copyright 2026 (C) William de'Lara
//
// This library is free software; you can redistribute it and/or modify it under
// the terms of the GNU Lesser General Public License as published by the Free
// Software Foundation; either version 2.1 of the License, or (at your option)
// any later version.
//
// This library is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
// details.
//
// You should have received a copy of the GNU Lesser General Public License
// along with this library; if not, write to the Free Software Foundation, Inc.,
// 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
//
// Based on PCGen (pcgen.org)

// FP-159 phase 2: the choice an equipment modifier asks for when the
// customiser adds it, as Java's EquipmentChoice (built by
// EquipmentChoiceDriver.buildEquipmentChoice) and EquipmentChoiceDriver
// .setChoice, for the kinds the purchase step handles: NUMBER, STRING,
// STATBONUS, SKILLBONUS, SKILL and (phase 2b) EQUIPMENT, ABILITY and FEAT.
// EQBUILDER.SPELL has its own step (the spell); EQBUILDER.EQTYPE and
// NOCHOICE are not handled here ([EqModChoice.parse] gives null).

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

  static const kinds = {'NUMBER', 'STRING', 'STATBONUS', 'SKILLBONUS', 'SKILL', 'EQUIPMENT', 'ABILITY', 'FEAT'};

  /// Java SignedInteger.toString: "+N" above 0, "0", "-N".
  static String signed(int n) => n > 0 ? '+$n' : '$n';

  /// Java Delta.parseInt: a leading '+' is dropped.
  static int? _delta(String s) => int.tryParse(s.startsWith('+') ? s.substring(1) : s);

  /// [choiceString] is the modifier's CHOOSE as written ("STATBONUS|MIN=-6|
  /// MAX=6|TITLE=Ability"). [stats] are the stat keys and [skills] the
  /// skills (key and types), both in the data's order. Phase 2b:
  /// [equipment] are the items (name and types) and [abilities] the
  /// abilities a choice may list (key, category and types; Java lists only
  /// those with the default visibility and no CHOOSE of their own). Null
  /// for a kind not handled here.
  static EqModChoice? parse(String choiceString,
      {List<String> stats = const [],
      List<(String, List<String>)> skills = const [],
      List<(String, List<String>)> equipment = const [],
      List<(String, String, List<String>)> abilities = const []}) {
    final all = choiceString.split('|');
    final kind = all.first.trim().toUpperCase();
    if (!kinds.contains(kind)) return null;
    // EquipmentChoice ~543: ABILITY names its category next; FEAT is FEAT.
    final category = kind == 'ABILITY' ? (all.length > 1 ? all[1].trim() : '') : 'FEAT';
    final parts = kind == 'ABILITY' ? [all.first, ...all.skip(2)] : all;
    final typeFilters = <String>[];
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
      } else if ((up.startsWith('TYPE=') || up.startsWith('TYPE.')) &&
          (kind == 'EQUIPMENT' || kind == 'ABILITY' || kind == 'FEAT')) {
        typeFilters.add(t.substring(5));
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
        // FP-198c: a set for the "already there" test; on a list it took
        // minutes for MAGIC_COST's 1..1000000 (rsrd_equipmods.lst 558).
        final opts = [...bare];
        if (min < max || (min == max && min != 0)) {
          final have = opts.toSet();
          for (final n in range(dropZero: skipZero, sign: !noSign)) {
            if (have.add(n)) opts.add(n);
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
      case 'EQUIPMENT':
        // addSelectableEquipment: the items of each TYPE=x, by name, then
        // the names written.
        final opts = <String>[];
        for (final ty in typeFilters) {
          for (final (name, types) in equipment) {
            if (types.any((x) => x.toUpperCase() == ty.toUpperCase()) && !opts.contains(name)) opts.add(name);
          }
        }
        for (final b in bare) {
          if (!opts.contains(b)) opts.add(b);
        }
        return EqModChoice(kind, title, opts, const []);
      case 'ABILITY':
      case 'FEAT':
        // addSelectableAbilities: the category's abilities of each TYPE=x
        // (ALL: every one), by key, then the names written.
        final opts = <String>[];
        for (final ty in typeFilters) {
          for (final (key, cat, types) in abilities) {
            if (cat.toUpperCase() != category.toUpperCase()) continue;
            if ((ty.toUpperCase() == 'ALL' || types.any((x) => x.toUpperCase() == ty.toUpperCase())) &&
                !opts.contains(key)) {
              opts.add(key);
            }
          }
        }
        for (final b in bare) {
          if (!opts.contains(b)) opts.add(b);
        }
        return EqModChoice(kind, title, opts, const []);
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
