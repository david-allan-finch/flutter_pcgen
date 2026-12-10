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

// Simple text-format character sheet export.
// Produces a readable plaintext summary suitable for printing or pasting.

import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';

class CharacterTextExport {
  static String export(CharacterFacadeImpl character) {
    final buf = StringBuffer();
    final data = character.toJson();

    _line(buf, '=' * 60);
    _line(buf, 'CHARACTER SHEET');
    _line(buf, '=' * 60);
    _line(buf, '');

    // Identity
    _line(buf, 'Name:      ${character.getName()}');
    _line(buf, 'Player:    ${character.getPlayersName()}');
    final raceRef = character.getRaceRef();
    final race = raceRef.get();
    _line(buf, 'Race:      ${(race as dynamic)?.getDisplayName() ?? "(none)"}');
    _line(buf, 'Alignment: ${character.getAlignmentKey()}');
    _line(buf, 'Deity:     ${character.getDeityKey()}');
    _line(buf, 'Classes:   ${character.getClassLevelSummary()}');
    _line(buf, 'Total Level: ${character.getTotalCharacterLevel()}');
    _line(buf, 'XP:        ${character.getXP()}');
    _line(buf, 'HP:        ${character.getHP()} / ${character.getMaxHP()}');
    _line(buf, '');

    // Ability scores
    _line(buf, '-' * 30);
    _line(buf, 'ABILITY SCORES');
    _line(buf, '-' * 30);
    final statScores = data['statScores'] as Map? ?? {};
    const statOrder = ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'];
    for (final key in statOrder) {
      final score = (statScores[key] as num?)?.toInt() ?? 10;
      final mod = ((score - 10) / 2).floor();
      final modStr = mod >= 0 ? '+$mod' : '$mod';
      buf.writeln('  ${key.padRight(5)} $score ($modStr)');
    }
    _line(buf, '');

    // Saving throws
    _line(buf, '-' * 30);
    _line(buf, 'SAVING THROWS');
    _line(buf, '-' * 30);
    _line(buf, '  Fortitude: ${character.getFortSave()}');
    _line(buf, '  Reflex:    ${character.getRefSave()}');
    _line(buf, '  Will:      ${character.getWillSave()}');
    _line(buf, '');

    // Combat
    _line(buf, '-' * 30);
    _line(buf, 'COMBAT');
    _line(buf, '-' * 30);
    final dexScore = (statScores['DEX'] as num?)?.toInt() ?? 10;
    final dexMod = ((dexScore - 10) / 2).floor();
    // FP-87: the character's own base attack bonus and its attacks, as the
    // export's ATTACK.MELEE. Before, 3/4 of the levels for every class.
    final babStr = character.getAttackString('MELEE') ?? '+0';
    _line(buf, '  AC:         ${10 + dexMod}');
    _line(buf, '  BAB:        $babStr');
    _line(buf, '  Initiative: ${dexMod >= 0 ? "+$dexMod" : "$dexMod"}');
    _line(buf, '');

    // Skills
    final skillRanks = data['skillRanks'] as Map?;
    if (skillRanks != null && skillRanks.isNotEmpty) {
      _line(buf, '-' * 30);
      _line(buf, 'SKILLS (with ranks)');
      _line(buf, '-' * 30);
      final entries = skillRanks.entries
          .where((e) => (e.value as num? ?? 0) > 0)
          .toList()
        ..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
      for (final e in entries) {
        buf.writeln('  ${e.key.toString().padRight(30)} ${e.value}');
      }
      _line(buf, '');
    }

    // Feats
    final selectedAbilities = data['selectedAbilities'] as Map?;
    if (selectedAbilities != null) {
      final feats = (selectedAbilities['FEAT'] as List?)?.cast<String>() ?? [];
      if (feats.isNotEmpty) {
        _line(buf, '-' * 30);
        _line(buf, 'FEATS');
        _line(buf, '-' * 30);
        for (final f in feats) {
          buf.writeln('  • ${_displayAbility(f)}');
        }
        _line(buf, '');
      }
    }

    // Domains
    final domains = character.getSelectedDomainKeys();
    if (domains.isNotEmpty) {
      _line(buf, 'DOMAINS: ${domains.join(", ")}');
      _line(buf, '');
    }

    // Templates
    final templates = character.getAppliedTemplateKeys();
    if (templates.isNotEmpty) {
      _line(buf, 'TEMPLATES: ${templates.join(", ")}');
      _line(buf, '');
    }

    // Gear
    final gear = (data['gear'] as List?)?.cast<Map>() ?? [];
    if (gear.isNotEmpty) {
      _line(buf, '-' * 30);
      _line(buf, 'GEAR');
      _line(buf, '-' * 30);
      for (final item in gear) {
        buf.writeln('  • ${item["name"]} ×${item["qty"] ?? 1}');
      }
      _line(buf, '');
    }

    // Biography
    final bio = character.getBiography();
    if (bio.isNotEmpty) {
      _line(buf, '-' * 30);
      _line(buf, 'BIOGRAPHY');
      _line(buf, '-' * 30);
      _line(buf, bio);
      _line(buf, '');
    }

    // Notes
    final notes = character.getNotes();
    if (notes.isNotEmpty) {
      _line(buf, '-' * 30);
      _line(buf, 'NOTES');
      _line(buf, '-' * 30);
      _line(buf, notes);
      _line(buf, '');
    }

    _line(buf, '=' * 60);
    return buf.toString();
  }

  static void _line(StringBuffer buf, String text) => buf.writeln(text);

  static String _displayAbility(String stored) {
    final sep = stored.indexOf('|');
    if (sep < 0) return stored;
    return '${stored.substring(0, sep)} (${stored.substring(sep + 1)})';
  }
}
