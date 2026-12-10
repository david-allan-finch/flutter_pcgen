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

// FP-194 (FP-175 follow-up):
//   1. A port text (fp_ key) whose English is the English of a Java key that
//      Java's files translate is shown in English in every language. Where
//      Java shows that text in the same kind of place, the port now uses
//      Java's key; the others are kept, each with its reason below.
//   2. Java's German in_sumStatTotal has no {0} (JB-29), so Java's German
//      Summary shows no number; the port's shows it.
//   3. The check: a new fp_ text that repeats a translated Java key fails
//      here until it uses Java's key or gets a reason.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart' show rollButtonText;
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, String> _read(String path) =>
    {for (final e in (jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>).entries) e.key: e.value as String};

/// As the FP-175 ac-check compared them: the mnemonic mark, spaces and a
/// last colon ignored, and case.
String _norm(String s) {
  var t = s.replaceAll('&', '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.endsWith(':')) t = t.substring(0, t.length - 1).trim();
  return t.toLowerCase();
}

/// The fp_ texts kept although a translated Java key has the same English:
/// Java shows that key in another kind of place, or nowhere like it.
const kept = <String, String>{
  'fp_advanced': 'FP-192d\'s data sets screen section for PCGen\'s latest data and the way back, the port\'s own; in_advanced is the gui3 source dialog\'s Advanced tab (AdvancedSourceSelection.fxml 19), which picks single sources',
  'fp_archiveExportTab': 'the character archive screen is the port\'s own; in_mnuFileExport is the File menu / toolbar Export',
  'fp_abil_remaining': 'Java\'s ability category table hard-codes "Remaining" (CategoryTableModel 82-85); in_iskRemain is the Skills tab',
  'fp_abil_total': 'Java\'s ability category table hard-codes "Total" (CategoryTableModel 82-85)',
  'fp_abil_category': 'Java\'s ability category table hard-codes "Category" (CategoryTableModel 82-85)',
  'fp_hist_abilities': 'the build history tab is the port\'s own',
  'fp_hist_skills': 'the build history tab is the port\'s own',
  'fp_hist_class': 'the build history tab is the port\'s own',
  'fp_hist_race': 'the build history tab is the port\'s own',
  'fp_comp_companions': 'a heading inside the Companions tab, which Java does not have; the tab\'s title is the game mode\'s TAB name (FP-175b2)',
  'fp_desc_notes': 'Java\'s Description tab has no fixed Notes page (its pages are Biography, Portrait, Campaign Histories and added ones)',
  'fp_desc_appearance': 'in_Prefs_appearance is the Preferences Appearance page; the port\'s is a Description sub-tab',
  'fp_equip_name': 'the port\'s equipment set name field; in_nameLabel is a table column head (EquipInfoTab 271)',
  'fp_skill_c': '"C" (class skill); the Java keys with that text are mnemonics',
  'fp_skill_skill': 'a column head; Java\'s Skills tab column is in_Name, and in_iskSkill is a temporary bonus target type',
  'fp_skill_type': 'a column head for the skill\'s cost type; Java\'s type keys are info labels or other tabs\' columns',
  'fp_spell_level': 'the port\'s "add spell manually" dialog; Java has none',
  'fp_spell_class': 'the port\'s "add spell manually" dialog; Java has none',
  'fp_spell_spellName': 'the port\'s "add spell manually" dialog; in_spellName ("Spell Name: ") is the equipment SpellChoicePanel',
  'fp_spell_other': 'the spells of no class; in_other is an equipment location and a source group',
  'fp_spell_available': 'a spells sub-tab; Java\'s spells sub-tabs are in_InfoKnown/Prepared/Spellbooks, and in_available is a chooser list',
  'fp_spell_effect': 'a spell info row; Java\'s spell info has no Effect row, and in_itmInfoLabelTextEffect is the temporary bonus info',
  'fp_sum_xp2': 'Spell.Components.Experience is a spell component name',
  'fp_sum_total': 'Java\'s Summary stat table hard-codes its column heads (StatTableModel 151-176)',
  'fp_sum_other': 'Java\'s Summary stat table hard-codes its column heads (StatTableModel 151-176)',
  'fp_sum_race': 'Java\'s Summary stat table hard-codes its column heads ("Race Adj", StatTableModel 169)',
  'fp_sum_vision': 'Java\'s Summary has no vision; in_vision is the Race tab\'s info',
  'fp_temp_category': 'in_rndNameCategory is the random name dialog, Prerequisite.category a message part',
  'fp_sum_classes': 'Java\'s Summary has no class list; in_clClass is the Class tab\'s name and info',
  'fp_sum_initiative': 'Java\'s Summary has no initiative; in_plugin_initiative is the Initiative plugin\'s name',
  'fp_tpl_status': 'in_infStatus / in_src_status are a source\'s status',
  'fp_inv_key': 'Prerequisite.key is a message part ("key")',
  'fp_inv_unknown': 'in_genderUnknown is the gender "Unknown"',
  'fp_equip_loadMedium': 'in_Prefs_sdMedium is the source display "Medium"; the port\'s is the load',
  'fp_firstRunChoose': 'in_closeOptChoose is an option of the close dialog; the port\'s is a folder dialog button',
  'fp_locationDefaults': 'in_Prefs_defaults is the Preferences Defaults page; the port\'s is a button',
};

/// The fp_ keys replaced by Java's (FP-194), with where Java shows it.
const replaced = <String, String>{
  // Java's ability info has in_InfoDescription (Gui2InfoFactory 547), HTML
  // with {0}, no plain heading; in_descrip is Java's plain "Description"
  // (the spell info's, 1602). R1 N2: the citation.
  'fp_abil_description': 'in_descrip',
  'fp_class_class': 'in_class', // ClassInfoTab 647: the class level table's Class column
  'fp_class_qualified': 'in_igQualFilter', // ClassInfoTab 126
  'fp_race_qualified': 'in_igQualFilter', // RaceInfoTab's filter
  'fp_comp_areYouSureYouWant': 'in_companionConfirmRemovalMsg', // CompanionInfoTab 580
  'fp_equip_qty': 'in_equipQuantityAbbrev', // EquipInfoTab 289
  'fp_buy_cost': 'in_Prefs_cost', // R1 N1: the stat point-buy cost, as Java's purchase mode table (gui3 PurchaseMode.fxml 44)
  'fp_skill_class': 'in_classString', // SkillInfoTab 131: the class skills filter
  'fp_spell_description': 'in_descrip', // Gui2InfoFactory 1602: the spell info's Description
  'fp_sum_alignment': 'in_sumAlignment', // SummaryInfoTab 573
  'fp_sum_roll': 'in_sumGenerate_Rolls', // SummaryInfoTab 345
  'fp_temp_target': 'in_itmTarget', // TempBonusInfoTab 411, 419
  'fp_equip_carried': 'EquipLocation.Carried', // EquipmentLocation 130
  'fp_equip_equipmentSet': 'in_equipSetLabel', // R1 N5: EquipInfoTab 221 (English "Equip Set:", Java's)
};

/// R1 N4: replaced although no language translates Java's key: the other
/// half of the Roll button (SummaryInfoTab 1283-1287).
const replacedUntranslated = <String, String>{'fp_sum_set2': 'in_sumGenerate_Set', 'fp_sum_set': 'in_sumGenerate_Set'};

void main() {
  const dir = 'assets/lang';
  final port = _read('$dir/port/en.json');
  final en = _read('$dir/en.json');
  final others = [for (final c in ['de', 'es', 'fr', 'it', 'ja', 'pt']) _read('$dir/$c.json')];

  /// fp_ key -> the translated Java keys with its English.
  Map<String, List<String>> repeats() {
    final byText = <String, List<String>>{};
    en.forEach((k, v) => (byText[_norm(v)] ??= []).add(k));
    return {
      for (final e in port.entries)
        if (e.key.startsWith('fp_'))
          if ([for (final j in byText[_norm(e.value)] ?? const <String>[]) if (others.any((o) => o.containsKey(j))) j]
              case final js when js.isNotEmpty)
            e.key: js,
    };
  }

  test('3: every fp_ text that repeats a translated Java key has a reason', () {
    final found = repeats();
    expect(found.keys.where((k) => !kept.containsKey(k)).toList(), isEmpty,
        reason: "use Java's key where Java shows it in the same place, or add a reason to `kept`: "
            '${found.entries.where((e) => !kept.containsKey(e.key)).map((e) => '${e.key} ~ ${e.value.join('/')}').join('; ')}');
    expect(kept.keys.where((k) => !found.containsKey(k)).toList(), isEmpty, reason: 'a kept key no longer repeats one: drop it from `kept`');
  });

  test('1: the replaced texts use Java\'s keys, which are translated', () {
    for (final e in replaced.entries) {
      expect(port.containsKey(e.key), isFalse, reason: '${e.key} is gone');
      expect(en.containsKey(e.value), isTrue, reason: e.value);
      expect(others.where((o) => o.containsKey(e.value)), isNotEmpty, reason: '${e.value} has a translation');
      expect(_norm(en[e.value]!), isNotEmpty);
    }
    for (final e in replacedUntranslated.entries) {
      expect([port.containsKey(e.key), en.containsKey(e.value)], [false, true], reason: e.key);
    }
    // The port's code names no replaced key any more.
    final lib = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    final left = [
      for (final f in lib)
        for (final k in [...replaced.keys, ...replacedUntranslated.keys])
          if (f.readAsStringSync().contains("'$k'")) '$k in ${f.path}',
    ];
    expect(left, isEmpty);
    // ...and each Java key that replaced one is used.
    final code = [for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) if (f.path.endsWith('.dart')) f.readAsStringSync()].join('\n');
    expect([for (final k in {...replaced.values, ...replacedUntranslated.values}) if (!code.contains("tr('$k'")) k], isEmpty);
  });

  group('2: the Summary stat total line (JB-29)', () {
    tearDown(() {
      LanguageBundle.clear();
      ConfigurationSettings.reset();
    });

    test('the app (LanguageBundle.init from its assets) applies the fix', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      ConfigurationSettings.reset();
      ConfigurationSettings.setLanguage('ger');
      await LanguageBundle.init();
      expect(LanguageBundle.languageCode, 'de');
      expect(LanguageBundle.getString('in_sumStatTotalLabel') + LanguageBundle.getFormattedString('in_sumStatTotal', ['72']),
          'Attribute Gesamt: 72');
    });
    String line(String code) {
      LanguageBundle.setBundles(LanguageBundle.withJavaTextFixes(code, _read('$dir/$code.json')), {...en, ...port}, code: code);
      return LanguageBundle.getString('in_sumStatTotalLabel') + LanguageBundle.getFormattedString('in_sumStatTotal', ['72']);
    }

    test('German shows its number, with its own words as the label', () {
      expect(line('de'), 'Attribute Gesamt: 72');
      LanguageBundle.setBundles(_read('$dir/de.json'), {...en, ...port}, code: 'de');
      expect(LanguageBundle.getString('in_sumStatTotalLabel') + LanguageBundle.getFormattedString('in_sumStatTotal', ['72']),
          'Ability Points Used: Attribute Gesamt:', reason: "Java's file as it is: no number");
    });

    test('R1 N3: a Java file with the {0} is used as it is, its label included', () {
      final fixedJava = {..._read('$dir/de.json'), 'in_sumStatTotalLabel': 'Punkte: ', 'in_sumStatTotal': 'Gesamt {0}'};
      expect(LanguageBundle.withJavaTextFixes('de', fixedJava), fixedJava);
      final fixedPt = {..._read('$dir/pt.json'), 'in_sumStatTotal': 'Total {0}'};
      expect(LanguageBundle.withJavaTextFixes('pt', fixedPt), fixedPt);
    });

    test('Portuguese (the same bug) shows its number; the others as Java', () {
      expect(line('pt'), 'Ability Points Used: 72');
      expect(line('es'), 'Puntos Usados: 72');
      expect(line('fr'), '${_read('$dir/fr.json')['in_sumStatTotalLabel']}72', reason: 'its own label (with a no-break space)');
      expect(line('en'), 'Ability Points Used: 72');
    });
  });

  test("R1 N4: the Roll button says Java's Set for the code 'SET', in any language", () {
    LanguageBundle.setBundles({'in_sumGenerate_Set': 'Fijar', 'in_sumGenerate_Rolls': 'Tirar'}, {...en, ...port}, code: 'es');
    addTearDown(LanguageBundle.clear);
    expect([rollButtonText('SET'), rollButtonText('ROLL'), rollButtonText('')], ['Fijar', 'Tirar', 'Tirar']);
  });
}
