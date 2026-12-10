// Copyright 2006 (C) Aaron Divinsky <boomer70@yahoo.com>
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
// Translation of pcgen.core.Description

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/concrete_prereq_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/io/entity_encoder.dart';

/// What [Description.getDescription] needs from the character (Java passes
/// the PlayerCharacter and the object list): the PRE judge, the object's
/// output name, its chosen associations, and variable values.
abstract interface class DescriptionContext {
  /// Whether one PRE token (e.g. `PREVARGTEQ:AuraGoodLVL,2`) passes.
  bool passesPre(String preText);

  /// Java sampleObject.getOutputName().
  String get outputName;

  /// Java getAssociationExportList for the object(s), in their order.
  List<String> get choices;

  /// Java getVariableValue(var, ...).intValue().
  int variableValue(String formula);
}

/// Represents a generic description field (Java pcgen.core.Description).
///
/// Supports one or more prerequisites and variable substitution on the
/// description string itself. Variable substitution replaces %# with the
/// #th variable in the variable list. The PREs are kept as their LST text
/// and judged through [DescriptionContext.passesPre] (the port's PRE
/// judge), not as Prerequisite objects.
class Description extends ConcretePrereqObject {
  final List<String> _components = [];
  List<String>? _variables;
  final List<String> _preTexts = [];

  /// FP-143: the variables, in order (Java theVariables).
  List<String> get variables => List.unmodifiable(_variables ?? const <String>[]);

  /// FP-143: the text with each %n replaced by [value] of the n-th
  /// variable (a missing one is left out; Java getDescription after
  /// qualifies). [value] gives Java's per-variable text (%NAME, %CHOICE,
  /// %LIST, a "literal", or a formula's whole number).
  String resolve(String Function(String variable) value) {
    final buf = StringBuffer();
    for (final comp in _components) {
      if (comp.startsWith(_varMarker)) {
        final indStr = comp.substring(_varMarker.length);
        final clean = indStr.startsWith('{') ? indStr.substring(1, indStr.length - 1) : indStr;
        final ind = int.tryParse(clean);
        if (ind == null || _variables == null || ind < 1 || ind > _variables!.length) continue;
        buf.write(value(_variables![ind - 1]));
      } else {
        buf.write(comp);
      }
    }
    return buf.toString();
  }

  static const String _varName = '%NAME';
  static const String _varChoice = '%CHOICE';
  static const String _varList = '%LIST';
  static const String _varFeats = '%FEAT=';
  static const String _varMarker = r'$$VAR:';

  /// Construct a Description from a description string (Java's
  /// constructor: text, `%n` and `%{n}` placeholders, `%%`).
  Description(String aString) {
    int currentInd = 0;
    int percentInd;

    while ((percentInd = aString.indexOf('%', currentInd)) != -1) {
      final preText = aString.substring(currentInd, percentInd);
      if (preText.isNotEmpty) {
        _components.add(preText);
      }

      if (percentInd == aString.length - 1) {
        _components.add('%');
        return;
      }

      if (aString[percentInd + 1] == '{') {
        // Bracketed placeholder: %{N}. Java throws on a missing "}"; the
        // port keeps the rest as text.
        final closeIdx = aString.indexOf('}', percentInd + 1);
        if (closeIdx < 0) {
          currentInd = percentInd;
          break;
        }
        currentInd = closeIdx + 1;
        final replacement = aString.substring(percentInd + 1, currentInd);
        _components.add(_varMarker + replacement);
      } else if (aString[percentInd + 1] == '%') {
        // Escaped percent: %%
        currentInd = percentInd + 2;
        _components.add('%');
      } else {
        // Unbracketed numeric placeholder: %N
        currentInd = percentInd + 1;
        while (currentInd < aString.length) {
          final c = aString.codeUnitAt(currentInd);
          if (c >= 48 && c <= 57) {
            currentInd++;
          } else {
            break;
          }
        }
        if (currentInd > percentInd + 1) {
          _components.add(_varMarker + aString.substring(percentInd + 1, currentInd));
        } else {
          _components.add('%');
        }
      }
    }

    _components.add(aString.substring(currentInd));
  }

  /// Java ListKey.DESCRIPTION.
  static final ListKey<dynamic> listKey = ListKey.getConstant<dynamic>('DESCRIPTION');

  /// The DESC entries of [obj], in load order.
  static List<Description> of(CDOMObject obj) =>
      obj.getSafeListFor<dynamic>(listKey).whereType<Description>().toList();

  static bool _looksLikePre(String t) => t.startsWith('PRE') || t.startsWith('!PRE');

  /// The PRE kinds Java 798 has a parser for (plugin/pretokens/parser,
  /// each kindsHandled()).
  static const _javaPreKinds = {
    'ABILITY', 'AGESET', 'AGESETEQ', 'AGESETGT', 'AGESETGTEQ', 'AGESETLT', 'AGESETLTEQ', 'AGESETNEQ', //
    'ALIGN', 'ARMORTYPE', 'ATT', 'BASESIZE', 'BASESIZEEQ', 'BASESIZEGT', 'BASESIZEGTEQ', 'BASESIZELT', //
    'BASESIZELTEQ', 'BASESIZENEQ', 'BIRTHPLACE', 'CAMPAIGN', 'CHARACTERTYPE', 'CHECK', 'CHECKBASE', 'CITY', //
    'CLASS', 'CLASSLEVELMAX', 'CSKILL', 'DEITY', 'DEITYALIGN', 'DEITYDOMAIN', 'DOMAIN', 'DR', 'EQUIP', //
    'EQUIPBOTH', 'EQUIPPRIMARY', 'EQUIPSECONDARY', 'EQUIPTWOWEAPON', 'FACT', 'FACTSET', 'FEAT', 'GENDER', //
    'HANDS', 'HANDSEQ', 'HANDSGT', 'HANDSGTEQ', 'HANDSLT', 'HANDSLTEQ', 'HANDSNEQ', 'HD', 'HDSILENT', 'HP', //
    'ITEM', 'KIT', 'LANG', 'LANGUAGE', 'LEGS', 'LEGSEQ', 'LEGSGT', 'LEGSGTEQ', 'LEGSLT', 'LEGSLTEQ', //
    'LEGSNEQ', 'LEVEL', 'LEVELMAX', 'MOVE', 'MULT', 'PCLEVEL', 'POINTBUYMETHOD', 'PRE', 'PROFWITHARMOR', //
    'PROFWITHSHIELD', 'RACE', 'REACH', 'REACHEQ', 'REACHGT', 'REACHGTEQ', 'REACHLT', 'REACHLTEQ', 'REACHNEQ', //
    'REGION', 'RULE', 'SA', 'SIZE', 'SIZEEQ', 'SIZEGT', 'SIZEGTEQ', 'SIZELT', 'SIZELTEQ', 'SIZENEQ', 'SKILL', //
    'SKILLMULT', 'SKILLSIT', 'SKILLTOT', 'SPELL', 'SPELLBOOK', 'SPELLCAST', 'SPELLDESCRIPTOR', 'SPELLSCHOOL', //
    'SPELLSCHOOLSUB', 'SPELLTYPE', 'SR', 'SREQ', 'SRGT', 'SRGTEQ', 'SRLT', 'SRLTEQ', 'SRNEQ', 'STAT', //
    'STATEQ', 'STATGT', 'STATGTEQ', 'STATLT', 'STATLTEQ', 'STATNEQ', 'SUBCLASS', 'TEMPLATE', 'TEXT', //
    'TOTALAB', 'TYPE', 'UATT', 'VAR', 'VAREQ', 'VARGT', 'VARGTEQ', 'VARLT', 'VARLTEQ', 'VARNEQ', 'VISION', //
    'WEAPONPROF', 'WIELD',
  };

  /// Whether Java's PreParserFactory.parse (798: 117) gets past its own
  /// checks for [pre]: a ':' (128) and a kind with a parser (151); an empty
  /// value is refused too (the kind parsers fail on it). The kind parsers'
  /// other syntax checks are not ported.
  static bool parsablePre(String pre) {
    final t = pre.startsWith('!') ? pre.substring(1) : pre;
    final colon = t.indexOf(':');
    if (!t.startsWith('PRE') || colon < 3 || colon == t.length - 1) return false;
    return _javaPreKinds.contains(t.substring(3, colon).toUpperCase());
  }

  /// Java DescLst.parseTokenWithSeparator for `DESC:[value]` on [obj].
  /// `.CLEAR` removes every entry; `.CLEAR.x` removes those whose LST text
  /// matches the pattern x; otherwise the text (decoded), then the `|` parts
  /// before the first PRE as variables, then the PREs, become one more
  /// entry. A value Java rejects (only a PRE, a non-PRE after a PRE, a
  /// middle `.CLEAR`, unbalanced parentheses) adds nothing. Returns whether
  /// the token was accepted.
  static bool applyLstToken(CDOMObject obj, String value) {
    if (value == '.CLEAR') {
      obj.removeListFor<dynamic>(listKey);
      return true;
    }
    if (value.startsWith('.CLEAR.')) {
      final pattern = value.substring(7);
      RegExp re;
      try {
        re = RegExp(pattern);
      } on FormatException {
        re = RegExp(RegExp.escape(pattern));
      }
      for (final d in of(obj)) {
        if (re.hasMatch(d.toString())) obj.removeFromListFor<dynamic>(listKey, d);
      }
      return true;
    }
    // FP-143: each refusal is logged, as Java's ParseResult.Fail.
    bool fail(String why) {
      PCGenLogging.lstError('DESC: $why: $value');
      return false;
    }

    // StringTokenizer: empty parts are skipped.
    final toks = value.split('|').where((t) => t.isNotEmpty).toList();
    if (toks.isEmpty) return fail('empty');
    if (_looksLikePre(toks.first)) return fail('only a PRExxx');
    final text = EntityEncoder.decode(toks.first);
    var depth = 0;
    for (final c in text.split('')) {
      if (c == '(') depth++;
      if (c == ')' && --depth < 0) return fail('unbalanced brackets');
    }
    if (depth != 0) return fail('unbalanced brackets');
    final d = Description(text);
    var i = 1;
    for (; i < toks.length && !_looksLikePre(toks[i]); i++) {
      if (toks[i] == '.CLEAR') return fail('.CLEAR as a middle token');
      d.addVariable(toks[i]);
    }
    for (; i < toks.length; i++) {
      // FP-180 R1 (review N3): a PRE Java cannot parse fails the whole DESC
      // (DescLst 118: getPrerequisite null, "Did you put Abilities after
      // the PRExxx").
      if (!_looksLikePre(toks[i])) return fail('a variable after the PRExxx');
      if (!parsablePre(toks[i])) return fail('a PRExxx Java cannot parse');
      d.addPrereqText(toks[i]);
    }
    obj.addToListFor<dynamic>(listKey, d);
    return true;
  }

  /// Adds a variable to use in variable substitution.
  void addVariable(String aVariable) {
    _variables ??= [];
    _variables!.add(aVariable);
  }

  /// Adds a PRE token, as its LST text (Java addPrerequisite).
  void addPrereqText(String preText) => _preTexts.add(preText);

  /// The PRE tokens, as their LST text.
  List<String> get prereqTexts => List.unmodifiable(_preTexts);

  /// Java ConcretePrereqObject.qualifies: no PREs, or every PRE passes.
  bool qualifiesIn(DescriptionContext ctx) => _preTexts.every(ctx.passesPre);

  /// Java Description.getDescription: '' unless [qualifiesIn], else the
  /// text with its variables filled by [fill].
  String getDescription(DescriptionContext ctx) => qualifiesIn(ctx) ? fill(ctx) : '';

  /// The text with each `%n` replaced (Java getDescription's loop): %NAME is
  /// the output name, %CHOICE the first choice, %LIST every choice sorted
  /// and joined with " and " for two, else ", "; "quoted" is the text in the
  /// quotes; anything else is the variable's value. A `%n` past the last
  /// variable is left out. %FEAT= (no data uses it) gives ''.
  /// [choiceVar] false reads %CHOICE as a variable, as Java's Aspect does
  /// (Aspect.getAspectText has no %CHOICE).
  String fill(DescriptionContext ctx, {bool choiceVar = true}) {
    final buf = StringBuffer();
    for (final comp in _components) {
      if (!comp.startsWith(_varMarker)) {
        buf.write(comp);
        continue;
      }
      final indStr = comp.substring(_varMarker.length);
      // Java parses only the digits form; the port also reads {N}.
      final cleanInd = indStr.startsWith('{') ? indStr.substring(1, indStr.length - 1) : indStr;
      final ind = int.tryParse(cleanInd);
      if (ind == null || ind < 1 || _variables == null || ind > _variables!.length) {
        continue;
      }
      final varValue = _variables![ind - 1];
      if (varValue == _varName) {
        buf.write(ctx.outputName);
      } else if (choiceVar && varValue == _varChoice) {
        final c = ctx.choices;
        if (c.isNotEmpty) buf.write(c.first);
      } else if (varValue == _varList) {
        final assocList = [...ctx.choices]..sort();
        buf.write(assocList.join(assocList.length == 2 ? ' and ' : ', '));
      } else if (varValue.startsWith(_varFeats)) {
        // Java lists the named feats' descriptions; no data uses it.
      } else if (varValue.startsWith('"')) {
        buf.write(varValue.length >= 2 ? varValue.substring(1, varValue.length - 1) : '');
      } else {
        buf.write(ctx.variableValue(varValue));
      }
    }
    return buf.toString();
  }

  /// FP-143: an object's descriptions shown without a character (a data
  /// browser): every entry, its PREs not judged; %NAME is [name], a
  /// "literal" its text, other variables left out. Joined with a space, as
  /// Java's PlayerCharacter.getDescription.
  static String plainText(List<Description> list, String name) => [
        for (final d in list)
          d.resolve((v) => v == _varName
              ? name
              : (v.length > 1 && v.startsWith('"') && v.endsWith('"'))
                  ? v.substring(1, v.length - 1)
                  : ''),
      ].where((s) => s.isNotEmpty).join(' ');

  /// Gets the Description tag in PCC/LST format.
  String getPCCText() {
    final buf = StringBuffer();
    for (final str in _components) {
      if (str.startsWith(_varMarker)) {
        final indStr = str.substring(_varMarker.length);
        final cleanInd = indStr.startsWith('{')
            ? indStr.substring(1, indStr.length - 1)
            : indStr;
        buf.write('%');
        buf.write(cleanInd);
      } else if (str == '%') {
        buf.write('%%');
      } else {
        buf.write(str);
      }
    }
    if (_variables != null) {
      for (final v in _variables!) {
        buf.write('|');
        buf.write(v);
      }
    }
    for (final p in _preTexts) {
      buf.write('|');
      buf.write(p);
    }
    return buf.toString();
  }

  @override
  String toString() => getPCCText();

  @override
  int get hashCode =>
      _components.length +
      7 * getPrerequisiteCount() +
      7 * _preTexts.length +
      31 * (_variables?.length ?? 0);

  @override
  bool operator ==(Object o) {
    if (identical(this, o)) return true;
    if (o is! Description) return false;
    if (_variables == null && o._variables != null) return false;
    if (_variables != null && o._variables == null) return false;
    if (!_listEquals(_components, o._components)) return false;
    if (_variables != null && !_listEquals(_variables!, o._variables!)) return false;
    return _listEquals(_preTexts, o._preTexts);
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
