// Copyright 2002 (C) Thomas Behr <ravenlock@gmx.de>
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
// Translation of pcgen.system.LanguageBundle

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/legacy_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';

/// Provides localised strings from the language files `assets/lang/<code>.json`
/// (made by `tool/lang_convert.dart` from Java's LanguageBundle*.properties).
///
/// FP-175a: as Java's `ResourceBundle.getBundle("pcgen.lang.LanguageBundle")`
/// with the chosen locale as the default: a key is looked up in the chosen
/// language's file, then in the base file (English); a key in neither gives
/// Java's `"<key> not defined."`.
final class LanguageBundle {
  LanguageBundle._();

  /// Java's LanguageBundle.KEY_PREFIX: a value starting with it is a key.
  static const String keyPrefix = 'in_';

  /// The language codes that have a file under assets/lang.
  static const List<String> languageFiles = ['en', 'de', 'es', 'fr', 'it', 'ja', 'pt'];

  static Map<String, String> _chosen = const {};
  static Map<String, String> _base = const {};
  static String _code = 'en';

  /// The language code whose file is in use (`en` when English or none).
  static String get languageCode => _code;

  /// Sets the chosen language's texts and the base (English) texts.
  static void setBundles(Map<String, String> chosen, Map<String, String> base, {String code = 'en'}) {
    _chosen = Map.unmodifiable(chosen);
    _base = Map.unmodifiable(base);
    _code = code;
  }

  /// FP-194 (JB-29): corrections to Java's own translated texts, by
  /// language; they replace the text of Java's file. Java's Summary shows
  /// `in_sumStatTotalLabel` + `in_sumStatTotal` formatted with the total
  /// (CharacterFacadeImpl.java 2737-2738); English has "Ability Points
  /// Used: " and "{0}". German translated `in_sumStatTotal` as a label,
  /// "Attribute Gesamt:", with no {0} and no label of its own, so Java's
  /// German Summary reads "Ability Points Used: Attribute Gesamt:" with no
  /// number; Portuguese has the English "Stat Total:" there, the same bug.
  /// The port puts the German words in the label and the number in the
  /// value.
  static const Map<String, Map<String, String>> javaTextFixes = {
    'de': {'in_sumStatTotalLabel': 'Attribute Gesamt: ', 'in_sumStatTotal': '{0}'},
    'pt': {'in_sumStatTotal': '{0}'},
  };

  /// [javaTexts] (Java's file for [code]) with [javaTextFixes] applied, but
  /// only while Java's file still has the bug: its `in_sumStatTotal` has no
  /// {0}. A corrected Java file is then used as it is, its label included
  /// (FP-194 review N3).
  static Map<String, String> withJavaTextFixes(String code, Map<String, String> javaTexts) {
    final fix = javaTextFixes[code];
    if (fix == null || (javaTexts['in_sumStatTotal'] ?? '{0}').contains('{0}')) return javaTexts;
    return {...javaTexts, ...fix};
  }

  /// The old single-map form: [bundle] as the base, no chosen language.
  static void setBundle(Map<String, String> bundle) => setBundles(const {}, bundle);

  /// Empties the bundle (tests).
  static void clear() => setBundles(const {}, const {});

  /// Whether any text is loaded.
  static bool get isLoaded => _base.isNotEmpty || _chosen.isNotEmpty;

  /// The language file code for the settings' [language] (and
  /// [systemLanguage] for Java's "system" choice or none).
  ///
  /// Java's LanguagePanel stores French as "fre" and German as "ger", which
  /// no bundle file matches, so Java shows English for them (JB-23); the
  /// port reads them as fr and de. Java's "system" choice (language
  /// "system", country "SYSTEM") matches no file either; the port reads it
  /// as the system's language, as Java's default settings do.
  static String fileCodeFor(String? language, {String? systemLanguage}) {
    var l = (language ?? '').trim().toLowerCase();
    if (l.isEmpty || l == 'system') l = (systemLanguage ?? '').toLowerCase();
    l = switch (l) { 'fre' || 'fra' => 'fr', 'ger' || 'deu' => 'de', _ => l };
    return languageFiles.contains(l) ? l : 'en';
  }

  /// The system's language code from [Platform.localeName] (`en_US` -> `en`).
  static String systemLanguage() {
    final m = RegExp(r'^[A-Za-z]+').firstMatch(Platform.localeName);
    return m?.group(0)?.toLowerCase() ?? 'en';
  }

  /// Loads the language the settings choose (Java Main.configureUI, then
  /// LanguageBundle.init) from [assets]. A file that cannot be read gives
  /// no texts.
  /// At start (Java Main.loadProperties, configureUI, LanguageBundle.init):
  /// reads the settings file, then loads the language it chooses. So a
  /// choice made in Preferences applies at the next start.
  static Future<void> start({AssetBundle? assets}) async {
    try {
      await ConfigurationSettings.load();
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings file could not be read ($e)');
    }
    try {
      await LegacySettings.load(); // FP-186
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings file ${LegacySettings.fileName} could not be read ($e)');
    }
    try {
      await PCGenSettings.load(); // FP-192e
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings file ${PCGenSettings.fileName} could not be read ($e)');
    }
    await init(assets: assets);
  }

  static Future<void> init({AssetBundle? assets}) async {
    final bundle = assets ?? rootBundle;
    final code = fileCodeFor(ConfigurationSettings.getLanguage(), systemLanguage: systemLanguage());
    Future<Map<String, String>> load(String c) async {
      try {
        final m = jsonDecode(await bundle.loadString('assets/lang/$c.json')) as Map<String, dynamic>;
        return {for (final e in m.entries) e.key: e.value as String};
      } catch (_) {
        return const {};
      }
    }

    final base = {...await load('en'), ...await load('port/en')};
    final chosen = code == 'en' ? const <String, String>{} : {...withJavaTextFixes(code, await load(code)), ...await load('port/$code')};
    setBundles(chosen, base, code: code);
  }

  /// FP-175b: the port's own texts (keys starting with [portKeyPrefix]) are
  /// in `assets/lang/port/<code>.json`, beside Java's files, which
  /// `tool/lang_convert.dart` makes. They are read with Java's; a port key
  /// never names a Java key.
  static const String portKeyPrefix = 'fp_';

  /// Reads the English texts (Java's and the port's) from the files under
  /// [langDir] (the project's `assets/lang`), for tests and tools that run
  /// without the app's asset bundle.
  static void initEnglishFromFiles(String langDir) {
    Map<String, String> read(String path) {
      final f = File(path);
      if (!f.existsSync()) return const {};
      final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return {for (final e in m.entries) e.key: e.value as String};
    }

    setBundles(const {}, {...read('$langDir/en.json'), ...read('$langDir/port/en.json')});
  }

  /// Java getString: the text of [key]. With [args], as
  /// [getFormattedString].
  static String getString(String key, [List<Object>? args]) {
    if (args != null && args.isNotEmpty) return getFormattedString(key, args);
    return _chosen[key] ?? _base[key] ?? '$key not defined.';
  }

  /// Java ResourceBundle.containsKey: whether a loaded file has [key].
  static bool containsKey(String key) => _chosen.containsKey(key) || _base.containsKey(key);

  /// Java getFormattedString: [key]'s text through `MessageFormat.format`
  /// when there are [args], else the text as it is.
  static String getFormattedString(String key, [List<Object?> args = const []]) {
    final s = _chosen[key] ?? _base[key] ?? '$key not defined.';
    return args.isEmpty ? s : messageFormat(s, args, languageCode: _code);
  }

  /// Java getMnemonic: the first character of [key]'s text, else
  /// [defaultChar].
  static int getMnemonic(String key, [String defaultChar = '']) {
    final s = getString(key);
    if (s.isEmpty) return defaultChar.isEmpty ? 0 : defaultChar.codeUnitAt(0);
    return s.codeUnitAt(0);
  }

  /// Java getPrettyMultiplier.
  static String getPrettyMultiplier(double d) {
    if (d == 0.25) return getString('in_multQuarter');
    if (d == 0.5) return getString('in_multHalf');
    if (d == 0.75) return getString('in_multThreeQuarter');
    return messageFormat(getString('in_multiply'), [d], languageCode: _code);
  }

  /// [value]'s text when it starts with `in_`, else [value] itself: Java
  /// reads such game-mode values from LanguageBundle (TabInfo,
  /// AbilityCategory, DisplayLocationToken, SimplePrefixLoader, PaperInfo).
  static String resolve(String value) => value.startsWith(keyPrefix) ? getString(value) : value;

  /// java.text.MessageFormat.format for the patterns Java's bundle uses:
  /// `{n}` is argument n; a single quote starts or ends quoted text (taken as
  /// written) and `''` is one quote. A number is written as Java's
  /// NumberFormat for the language writes it (grouped, at most three
  /// decimals); null as "null".
  static String messageFormat(String pattern, List<Object?> args, {String languageCode = 'en'}) {
    final out = StringBuffer();
    var inQuote = false;
    for (var i = 0; i < pattern.length; i++) {
      final c = pattern[i];
      if (c == "'") {
        if (i + 1 < pattern.length && pattern[i + 1] == "'") {
          out.write("'");
          i++;
        } else {
          inQuote = !inQuote;
        }
        continue;
      }
      if (!inQuote && c == '{') {
        final end = pattern.indexOf('}', i);
        final n = end > i ? int.tryParse(pattern.substring(i + 1, end).split(',').first.trim()) : null;
        if (n == null) throw ArgumentError('Unmatched braces in the pattern.');
        out.write(n < args.length ? _formatArg(args[n], languageCode) : '{$n}');
        i = end;
        continue;
      }
      out.write(c);
    }
    return out.toString();
  }

  static String _formatArg(Object? a, String code) {
    if (a == null) return 'null';
    if (a is! num) return a.toString();
    final (group, decimal) = switch (code) {
      'de' || 'es' || 'it' || 'pt' => ('.', ','),
      'fr' => (' ', ','),
      _ => (',', '.'),
    };
    final abs = a.abs();
    var whole = abs is int ? '$abs' : abs.toStringAsFixed(3);
    var frac = '';
    if (whole.contains('.')) {
      final parts = whole.split('.');
      whole = parts[0];
      frac = parts[1].replaceFirst(RegExp(r'0+$'), '');
    }
    final b = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) b.write(group);
      b.write(whole[i]);
    }
    return '${a < 0 ? '-' : ''}$b${frac.isEmpty ? '' : '$decimal$frac'}';
  }
}
