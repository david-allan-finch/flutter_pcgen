// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.persistence.SourceFileLoader

import 'dart:io' show File, Platform;

import 'package:logging/logging.dart';
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/armor_prof.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/shield_prof.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_check.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/armor_prof.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart' hide Campaign, CampaignSourceEntry;
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_task.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/persistence/lst/bio_set_loader.dart';
import 'package:flutter_pcgen/src/persistence/persistence_layer_exception.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/source_format.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/companion_mod_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/feat_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/global_modifier_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_qualifier.dart';
import 'package:flutter_pcgen/src/persistence/lst/kit_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';

/// Loads source data files for a selected set of campaigns into the game data
/// context. Orchestrates all the type-specific loaders in dependency order.
class SourceFileLoader extends PCGenTask {
  // Loaders keyed by their FILE_* list-key name.
  // Values may be LstObjectFileLoader or LstLineFileLoader — called via
  // duck-typed loadLstFiles(LoadContext, List<CampaignSourceEntry>).
  late final Map<String, dynamic> _loaders;

  // Per-filetype lists of source entries collected from selected campaigns.
  final Map<String, List<dynamic>> _fileLists = {};

  // License / OGL text accumulation (FP-192e: filled by collectLicenses,
  // as Java readPccFiles)
  final StringBuffer _sec15 = StringBuffer();
  final StringBuffer _licensesToDisplay = StringBuffer();
  final StringBuffer _matureCampaigns = StringBuffer();
  final List<CampaignSourceEntry> _licenseFiles = [];

  bool _showLicensed = true;
  bool _showMature = false;
  bool _showOGL = false;

  final List<Campaign> _selectedCampaigns;
  final GameMode _selectedGame;
  DataSet? _dataset;
  late final BioSetLoader _bioLoader;

  final UIDelegate _uiDelegate;

  SourceFileLoader(UIDelegate delegate, Iterable<Campaign> campaigns,
      String gameModeNamed)
      : _uiDelegate = delegate,
        _selectedCampaigns = campaigns.toList(),
        _selectedGame = SystemCollections.getGameModeNamed(gameModeNamed) ??
            GameMode(gameModeNamed) {
    // FP-128: the data's BIOSET files, merged as Java's BioSetLoader into
    // the game mode's bio set; here into a copy, kept on the DataSet.
    _bioLoader = BioSetLoader(_selectedGame.getBioSet().copy());
    _loaders = {
      'FILE_BIO_SET':          _bioLoader,
      'FILE_CLASS':            PCClassLoader(),
      'FILE_ABILITY':          AbilityLoader(),
      'FILE_FEAT':             FeatLoader(),
      'FILE_KIT':              KitLoader(),
      'FILE_COMPANION_MOD':    CompanionModLoader(),
      'FILE_ABILITYCATEGORY':  AbilityCategoryLoader(),
      'FILE_ABILITY_CATEGORY': AbilityCategoryLoader(),
      'FILE_STAT':             GenericLoader<PCStat>(() => PCStat()),
      'FILE_SAVE':             GenericLoader<PCCheck>(() => PCCheck()),
      // FP-84: the data's sizes (3.5e rsrd__size.lst), for their BONUS:SKILL.
      'FILE_SIZE':             GenericLoader<SizeAdjustment>(() => SizeAdjustment()),
      'FILE_ALIGNMENT':        GenericLoader<PCAlignment>(() => PCAlignment()),
      'FILE_RACE':             GenericLoader<Race>(() => Race()),
      'FILE_SKILL':            GenericLoader<Skill>(() => Skill()),
      'FILE_DEITY':            GenericLoader<Deity>(() => Deity()),
      'FILE_DOMAIN':           GenericLoader<Domain>(() => Domain()),
      'FILE_SPELL':            GenericLoader<Spell>(() => Spell()),
      'FILE_LANGUAGE':         GenericLoader<Language>(() => Language()),
      'FILE_TEMPLATE':         GenericLoader<PCTemplate>(() => PCTemplate()),
      'FILE_EQUIP':            GenericLoader<Equipment>(() => Equipment()),
      // FP-22: EQMODs of their own type, so an EQMOD never replaces an item
      // of the same name (Java EquipmentModifier).
      'FILE_EQUIP_MOD':        GenericLoader<EqModEquipment>(() => EqModEquipment()),
      'FILE_WEAPON_PROF':      GenericLoader<WeaponProf>(() => WeaponProf()),
      'FILE_ARMOR_PROF':       GenericLoader<ArmorProf>(() => ArmorProf()),
      'FILE_SHIELD_PROF':      GenericLoader<ShieldProf>(() => ShieldProf()),
      'FILE_GLOBALMOD':        GlobalModifierLoader(),
    };
  }

  @override
  String getMessage() => LanguageBundle.getString('in_taskLoadSources');

  // Load problems logged while the sources load (FP-5).
  final List<String> _loadErrors = [];

  /// The warnings and errors logged during the last [run].
  List<String> getLoadErrors() => List.unmodifiable(_loadErrors);

  @override
  Future<void> run() async {
    // As Java's LoadHandler: every PCGen log record of warning level or
    // above during the load is a load error, and the user is told.
    final sub = Logger.root.onRecord
        .where((r) => r.loggerName == 'PCGen' && r.level >= Level.WARNING)
        .listen((r) => _loadErrors.add(r.message));
    try {
      // Java SourceFileLoader.run: the selected game mode becomes the
      // current one, with its unit set (FP-186).
      SettingsHandler.setGame(_selectedGame.getName());
      collectLicenses();
      await _loadCampaigns();
    } on PersistenceLayerException catch (e) {
      _uiDelegate.showErrorMessage(appDisplayName, 'Failed to load sources: $e');
    } finally {
      await sub.cancel();
    }
    if (_loadErrors.isNotEmpty) {
      _uiDelegate.showErrorMessage(appDisplayName, loadErrorSummary(_loadErrors));
    }
  }

  /// The message shown after a load that logged [errors]: the first
  /// [shown] of them, and how many more there are in the log.
  static String loadErrorSummary(List<String> errors, {int shown = 15}) {
    final b = StringBuffer(errors.length == 1
        ? '1 problem while loading sources:'
        : '${errors.length} problems while loading sources:');
    for (final e in errors.take(shown)) {
      b.write('\n\n$e');
    }
    if (errors.length > shown) {
      b.write('\n\n...and ${errors.length - shown} more, see the log.');
    }
    return b.toString();
  }

  Future<void> _loadCampaigns() async {
    _collectFileEntries();

    final total = _fileLists.values.fold(0, (sum, list) => sum + list.length);
    setMaximum(total);

    // Each game mode keeps its own context (so 3.5e and PF2e never pollute each
    // other). Within a single load call we always reset so the selected campaigns
    // are the sole source of truth — previously loaded campaigns for this mode
    // are cleared. Characters sharing the same game mode reuse the same context
    // without reloading.
    _selectedGame.setModeContext(RuntimeLoadContext());

    LoadContext context;
    try {
      context = _selectedGame.getModeContext();
    } catch (_) {
      return;
    }

    // FP-143 part 4: the game mode's code controls some tokens read (Java
    // ControlUtilities.hasControlToken on the load context).
    GenericLoader.edrControlled = _selectedGame.hasCodeControl('EDR');

    // Load in dependency order matching Java SourceFileLoader
    await _loadFileType('FILE_DATACTRL', context);
    await _loadFileType('FILE_VARIABLE', context);
    await _loadFileType('FILE_DYNAMIC', context);
    // FP-198a: as Java (SourceFileLoader 798: 536-545), with no GLOBALMODIFIER
    // file in the sources, the default game mode's
    // compatibilityGlobalModifier.lst (`MODIFY:Face|SET|5,0|PRIORITY=5`, the
    // face before a race's FACE). Before, none: a race with no FACE had 0 ft.
    if ((_fileLists['FILE_GLOBALMOD'] ?? const []).isEmpty) {
      final sep = Platform.pathSeparator;
      final df = File('${ConfigurationSettings.getSystemsDir()}${sep}gameModes${sep}default${sep}compatibilityGlobalModifier.lst');
      if (df.existsSync()) {
        final c = Campaign()..setName('Default Global Modifier File');
        _fileLists['FILE_GLOBALMOD'] = [CampaignSourceEntry(c, df.uri.toString())];
      }
    }
    await _loadFileType('FILE_GLOBALMOD', context);
    await _loadFileType('FILE_TABLE', context);

    await _loadFileType('FILE_STAT', context);
    await _loadFileType('FILE_SAVE', context);
    await _loadFileType('FILE_ALIGNMENT', context);
    await _loadFileType('FILE_BIO_SET', context);
    await _loadFileType('FILE_SIZE', context);

    await _loadFileType('FILE_RACE', context);
    await _loadFileType('FILE_CLASS', context);
    await _loadFileType('FILE_COMPANION_MOD', context);
    await _loadFileType('FILE_SKILL', context);
    await _loadFileType('FILE_ABILITY_CATEGORY', context);
    await _loadFileType('FILE_ABILITY', context);
    await _loadFileType('FILE_FEAT', context);
    await _loadFileType('FILE_TEMPLATE', context);
    await _loadFileType('FILE_DEITY', context);
    await _loadFileType('FILE_DOMAIN', context);
    await _loadFileType('FILE_SPELL', context);
    await _loadFileType('FILE_LANGUAGE', context);
    await _loadFileType('FILE_WEAPON_PROF', context);
    // FP-167a: as Java's SourceFileLoader, right after the weapon
    // proficiencies: when the data has no "Unarmed Strike", one is made, of
    // TYPE Simple, so a TYPE=Simple grant (and every proficiency list) has it.
    _addUnarmedStrikeProf(context);
    await _loadFileType('FILE_ARMOR_PROF', context);
    await _loadFileType('FILE_SHIELD_PROF', context);
    await _loadFileType('FILE_EQUIP', context);
    await _loadFileType('FILE_EQUIP_MOD', context);
    await _loadFileType('FILE_KIT', context);

    // Java: classLoader.loadSubLines(context) after every file type.
    (_loaders['FILE_CLASS'] as PCClassLoader).loadSubLines(context);

    _dataset = DataSet()
      ..gameModeStr = _selectedGame.getName()
      ..gameModeKey = _selectedGame.getGameModeKey()
      ..bioSet = _bioLoader.bioSet
      ..campaigns.addAll(_selectedCampaigns)
      ..globalModifies.addAll((_loaders['FILE_GLOBALMOD'] as GlobalModifierLoader).modifies);
    // FP-158: the game mode's categories, then the data's (Java
    // gameMode.getAllAbilityCategories).
    for (final k in _selectedGame.abilityCategoryKeys) {
      final c = AbilityCategory.get(k);
      if (c != null && !_dataset!.abilityCategories.contains(c)) _dataset!.abilityCategories.add(c);
    }
    for (final k in ['FILE_ABILITYCATEGORY', 'FILE_ABILITY_CATEGORY']) {
      for (final c in (_loaders[k] as AbilityCategoryLoader).loaded) {
        if (!_dataset!.abilityCategories.contains(c)) _dataset!.abilityCategories.add(c);
      }
    }
    // FP-156 D3: the DEITY channel's default (DEFAULTVARIABLEVALUE:DEITY|x
    // in the data controls; "None" in 3.5e and Pathfinder). The rest of the
    // data control files is not ported (no FILE_DATACTRL loader).
    for (final e in (_fileLists['FILE_DATACTRL'] ?? const []).cast<CampaignSourceEntry>()) {
      try {
        final text = await LstFileLoader.readFromURI(e.getURI());
        for (final l in (text ?? '').split(RegExp(LstFileLoader.lineSeparatorRegexp))) {
          final m = RegExp(r'^DEFAULTVARIABLEVALUE:DEITY\|([^\t]+)').firstMatch(l.trim());
          if (m != null) _dataset!.defaultDeityKey = m.group(1)!.trim();
        }
      } catch (_) {/* unreadable: no default, as before */}
    }

    // Extract registered objects from the reference context into the DataSet.
    final ref = context.getReferenceContext();
    _dataset!.races   .addAll(ref.getAllConstructed<Race>(Race));
    _dataset!.classes .addAll(ref.getAllConstructed<PCClass>(PCClass));
    // FP-143 part 4: Java's token process step (PreracetypeToken.process).
    for (final cls in _dataset!.classes) {
      applyClassPreRaceType(cls, _selectedGame);
    }
    _dataset!.skills  .addAll(ref.getAllConstructed<Skill>(Skill));
    _dataset!.stats   .addAll(ref.getAllConstructed<PCStat>(PCStat));
    _dataset!.checks  .addAll(ref.getAllConstructed<PCCheck>(PCCheck));
    _dataset!.sizeAdjustments.addAll(ref.getAllConstructed<SizeAdjustment>(SizeAdjustment)); // FP-84
    _dataset!.alignments.addAll(ref.getAllConstructed<PCAlignment>(PCAlignment));
    _dataset!.deities .addAll(ref.getAllConstructed<Deity>(Deity));
    // FP-63: the companion mods were read but not kept.
    _dataset!.companionMods.addAll(ref.getAllConstructed<CompanionMod>(CompanionMod));
    // FP-85: the WEAPONPROF / ARMORPROF / SHIELDPROF files were read but
    // not kept, so a TYPE= proficiency grant had nothing to give.
    _dataset!.weaponProfs.addAll(ref.getAllConstructed<WeaponProf>(WeaponProf));
    _dataset!.armorProfs.addAll(ref.getAllConstructed<ArmorProf>(ArmorProf));
    _dataset!.shieldProfs.addAll(ref.getAllConstructed<ShieldProf>(ShieldProf));
    _dataset!.domains .addAll(ref.getAllConstructed<Domain>(Domain));
    _dataset!.languages.addAll(ref.getAllConstructed<Language>(Language));
    _dataset!.templates.addAll(ref.getAllConstructed<PCTemplate>(PCTemplate));
    _dataset!.equipment.addAll(ref.getAllConstructed<Equipment>(Equipment));
    // EQMODs after the items, so a lookup by key finds the item first (FP-22).
    _dataset!.equipment.addAll(ref.getAllConstructed<EqModEquipment>(EqModEquipment));
    _dataset!.spells   .addAll(ref.getAllConstructed<Spell>(Spell));
    // FP-116 added the weapon proficiencies here a second time; FP-167a:
    // once, above, so each is in the list once.
    for (final ability in ref.getAllConstructed<Ability>(Ability)) {
      _dataset!.addAbilityFlat(ability);
    }
    // FP-158: a category abilities were made in but neither the game mode
    // nor the data declared (a game mode made in a test, the built-in FEAT)
    // is listed too, after the declared ones.
    for (final c in _dataset!.abilities.keys) {
      if (!_dataset!.abilityCategories.contains(c)) _dataset!.abilityCategories.add(c);
    }

    final allAbilities = _dataset!.getAllAbilities();
    print('DataSet populated: ${_dataset!.races.length} races, '
        '${_dataset!.classes.length} classes, '
        '${_dataset!.skills.length} skills, '
        '${_dataset!.stats.length} stats, '
        '${_dataset!.spells.length} spells, '
        '${allAbilities.length} abilities/feats');
  }

  /// Collects all file-type entries from the selected campaigns.
  ///
  /// Sub-campaign file lists are already merged into parent campaigns by
  /// [CampaignLoader.initRecursivePccFiles], so a flat iteration suffices.
  void _collectFileEntries() {
    _fileLists.clear();
    final allKeys = [
      ...CampaignLoader.objectFileListKeys,
      ...CampaignLoader.otherFileListKeys,
    ];
    final seen = <String>{};
    for (final campaign in _selectedCampaigns) {
      final campaignKey = campaign.getKeyName();
      if (!seen.add(campaignKey)) continue;
      for (final lk in allKeys) {
        // Java addQualifiedSources: a file line whose PRExxx fail (e.g.
        // `|PRECAMPAIGN:1,INCLUDES=Advanced Player's Guide` without that
        // book chosen) is not loaded (FP-51).
        final entries = <CampaignSourceEntry>[];
        for (final cse in campaign.getSafeListFor<CampaignSourceEntry>(lk)) {
          if (CampaignSourceQualifier.passes(cse, _selectedCampaigns, _selectedGame)) {
            entries.add(cse);
          } else {
            LoadDropReport.made('PCC file line skipped (its PRExxx fail)', cse.getURI().split('/').last);
          }
        }
        if (entries.isNotEmpty) {
          _fileLists.putIfAbsent(lk.toString(), () => []).addAll(entries);
        }
      }
    }
  }

  /// FP-167a: Java SourceFileLoader.loadCampaigns: `silentlyGetConstructedCDOMObject(WeaponProf, "Unarmed Strike")`,
  /// and when there is none a WeaponProf named by Equipment.UnarmedStrike
  /// ("Unarmed Strike"), key "Unarmed Strike", TYPE Simple, imported.
  static void _addUnarmedStrikeProf(LoadContext context) {
    const key = 'Unarmed Strike';
    final ref = context.getReferenceContext();
    final have = ref.getAllConstructed<WeaponProf>(WeaponProf).any((w) => w.getKeyName().toLowerCase() == key.toLowerCase());
    if (have) return;
    final wp = WeaponProf()
      ..setName(key)
      ..setKeyName(key)
      ..addToListFor(ListKey.getConstant<String>('TYPE'), 'Simple');
    ref.register<WeaponProf>(wp);
  }

  Future<void> _loadFileType(String listKeyName, LoadContext context) async {
    final rawEntries = _fileLists[listKeyName];
    if (rawEntries == null || rawEntries.isEmpty) return;

    final entries = rawEntries.cast<CampaignSourceEntry>();
    final loader = _loaders[listKeyName];

    if (loader != null) {
      try {
        await loader.loadLstFiles(context, entries);
      } catch (e) {
        print('SourceFileLoader: error loading $listKeyName: $e');
      }
    }

    setProgress(getProgress() + entries.length);
  }

  // ---------------------------------------------------------------------------
  // Public accessors
  // ---------------------------------------------------------------------------

  String getOGL() => _sec15.toString();
  String getLicenses() => _licensesToDisplay.toString();
  String getMatureInfo() => _matureCampaigns.toString();

  /// Java getOtherLicenses (SourceFileLoader.java:255-271): the text of each
  /// licence file (campaign LICENSE:FILE=); an unreadable one is left out.
  Future<List<String>> getOtherLicenses() async {
    final out = <String>[];
    for (final cse in _licenseFiles) {
      try {
        final s = await LstFileLoader.readFromURI(cse.getURI());
        if (s != null) out.add(s);
      } catch (e) {
        // ignore: avoid_print
        print('Could not read license at ${cse.getURI()}: $e');
      }
    }
    return out;
  }

  bool hasOGLCampaign() => _showOGL;
  bool hasLicensedCampaign() => _showLicensed;
  bool hasMatureCampaign() => _showMature;

  /// FP-192e: Java readPccFiles (SourceFileLoader.java:896-941) over the
  /// selected campaigns in Java's order (sortCampaignsByRank 877-880: rank,
  /// highest first, stable): the Section 15 lines (COPYRIGHT) of each, the
  /// OGL / licensed / mature flags, licence texts and files, and the mature
  /// sources. Java clears the licence files first (462). Called by [run];
  /// public for tests.
  void collectLicenses() {
    _licenseFiles.clear();
    final order = {for (var i = 0; i < _selectedCampaigns.length; i++) _selectedCampaigns[i]: i};
    final byRank = List.of(_selectedCampaigns)
      ..sort((a, b) {
        final r = b.getSafeInt(IntegerKey.campaignRank) - a.getSafeInt(IntegerKey.campaignRank);
        return r != 0 ? r : order[a]! - order[b]!;
      });
    for (final campaign in byRank) {
      final copyright = campaign.getListFor<String>(ListKey.getConstant<String>('COPYRIGHT'));
      if (copyright != null && copyright.isNotEmpty) {
        _sec15.write('<br><b>Source Material:</b>');
        // Java SourceFormat.getFormattedString(campaign, LONG, true): a Java
        // Campaign is its own SOURCE_CAMPAIGN (Campaign.java:47), so the
        // publisher comes first: "<PUBNAMELONG> - <SOURCELONG>".
        final pub = SourceFormat.long_.getPublisher(campaign);
        final src = SourceFormat.long_.getField(campaign) ?? '';
        _sec15.write(pub.trim().isNotEmpty ? '$pub - $src' : src);
        _sec15.write('<br>');
        _sec15.write('<b>Section 15 Entry in Source Material:</b><br>');
        for (final license in copyright) {
          _sec15.write(license);
          _sec15.write('<br>');
        }
      }
      bool flag(String k) => campaign.getObject(CDOMObjectKey.getConstant<bool>(k)) ?? false;
      _showOGL |= flag('IS_OGL');
      _showLicensed |= flag('IS_LICENSED');
      if (flag('IS_LICENSED')) {
        // Java appends the list itself (List.toString, "[a, b]": JB-27);
        // the port writes each text on its own line, as the Section 15 lines.
        for (final l in campaign.getSafeListFor<String>(ListKey.getConstant<String>('LICENSE'))) {
          _licensesToDisplay..write(l)..write('<br>');
        }
        _licenseFiles.addAll(campaign.getSafeListFor<CampaignSourceEntry>(
            ListKey.getConstant<CampaignSourceEntry>('LICENSE_FILE')));
      }
      _showMature |= flag('IS_MATURE');
      if (flag('IS_MATURE')) {
        _matureCampaigns.write('${SourceFormat.long_.getField(campaign) ?? ''} '
            '(${campaign.getSafeString(StringKey.pubNameLong)})<br>');
      }
    }
  }

  DataSet? getDataSetFacade() => _dataset;

  List<Campaign> getCampaigns() => List.unmodifiable(_selectedCampaigns);
}
