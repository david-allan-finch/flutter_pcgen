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

// FP-45: the character's equipment sets, as Java's EquipSet list.
//
// Every EQUIPSET line of a .pcg is kept in `data['equipSets']`, in file order,
// as read (`raw`), and written back unchanged; CALCEQUIPSET (`calcEquipSet`)
// picks the active set. The rest of the port reads the active set through
// `equippedSlots`, `carriedItems` and `containerContents`, which are built from
// it on load and on a switch. When those change (the equip tab edits them), the
// set's lines are made again from them on save, as before FP-45; the other sets
// are never touched. A switch keeps an edited set's state in memory
// (`equipSetEdits`) until save, so switching back gives it back exactly.
// Gear (buying, quantities) is not part of a set's state (review F2).
//
// Java: pcgen.core.character.EquipSet, PCGVer2Parser.parseEquipSetLine,
// PCGVer2Creator.appendEquipmentSetLines, EquipSetLoopDirective.

import 'dart:convert';

import 'package:flutter_pcgen/src/io/entity_encoder.dart';

/// The equipment-set model kept in a character's data map.
class EquipSets {
  EquipSets._();

  static const String rootId = '0';

  /// One EQUIPSET line's value (after "EQUIPSET:") as an entry. `slot` is the
  /// set or location name (Java EquipSet name), `raw` the line as read.
  static Map<String, dynamic> parseLine(String value) {
    final parts = value.split('|');
    // Java PCGVer2Parser decodes the name and the value (EntityEncoder).
    final e = <String, dynamic>{'slot': EntityEncoder.decode(parts.first.trim()), 'raw': value};
    var useTemp = false;
    for (final part in parts.skip(1)) {
      final c = part.indexOf(':');
      if (c < 0) continue;
      final tag = part.substring(0, c).toUpperCase(), v = part.substring(c + 1);
      switch (tag) {
        case 'ID': e['id'] = v.trim();
        case 'VALUE': e['value'] = EntityEncoder.decode(v.trim());
        case 'QUANTITY': e['qty'] = v.trim();
        case 'NOTE': e['note'] = v;
        case 'USETEMPMODS': useTemp = v.trim() == 'Y';
      }
    }
    e['useTempMods'] = useTemp;
    return e;
  }

  /// The line value for [e]: as read, or in Java's form for a new entry
  /// (PCGVer2Creator.appendEquipmentSetLines).
  static String format(Map e) {
    final raw = e['raw'];
    if (raw is String) return raw;
    // Java writes the name and the value through EntityEncoder.encode.
    final b = StringBuffer('${EntityEncoder.encode(e['slot'] as String?)}|ID:${e['id']}');
    final value = e['value'] as String? ?? '';
    if (value.isNotEmpty) {
      b.write('|VALUE:${EntityEncoder.encode(value)}|QUANTITY:${e['qty'] ?? '1.0'}');
    }
    final note = e['note'] as String? ?? '';
    if (note.isNotEmpty) b.write('|NOTE:$note');
    if (e['useTempMods'] == true) b.write('|USETEMPMODS:Y');
    return b.toString();
  }

  static String parentOf(String id) {
    final i = id.lastIndexOf('.');
    return i < 0 ? '' : id.substring(0, i);
  }

  static bool isTopLevel(String id) => parentOf(id) == rootId;

  static bool _inSet(String id, String setId) => id == setId || id.startsWith('$setId.');

  static List<Map<String, dynamic>> entries(Map data) =>
      ((data['equipSets'] as List?) ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();

  /// The top-level sets (Java: parent id "0"), in file order.
  static List<Map<String, dynamic>> topLevel(Map data) =>
      [for (final e in entries(data)) if (isTopLevel(e['id'] as String? ?? '')) e];

  static String activeId(Map data) => data['calcEquipSet'] as String? ?? '0.1';

  /// The equipped state the rest of the port reads, as one comparable string.
  static String signature(Map data) {
    final eq = (data['equippedSlots'] as Map?) ?? const {};
    final carried = [...((data['carriedItems'] as List?) ?? const []).map((e) => '$e')]..sort();
    final cont = (data['containerContents'] as Map?) ?? const {};
    return jsonEncode({
      'eq': {for (final k in (eq.keys.map((k) => '$k').toList()..sort())) k: '${eq[k]}'},
      'carried': carried,
      'cont': {for (final k in (cont.keys.map((k) => '$k').toList()..sort())) k: '${cont[k]}'},
    });
  }

  /// Remember the equipped state as built from the active set.
  static void markBaseline(Map data) => data['equipSetBaseline'] = signature(data);

  static bool activeChanged(Map data) => data['equipSetBaseline'] != signature(data);

  /// After a full read: remember the file's sets and build the active set.
  static void afterRead(Map<String, dynamic> data, List<Map<String, dynamic>> read, String calcId) {
    data['equipSets'] = read;
    data['calcEquipSet'] = calcId;
    _resolve(data, _resolvable(read), calcId);
  }

  static List<Map<String, String>> _resolvable(List<Map<String, dynamic>> list) => [
        for (final e in list)
          if ((e['value'] as String? ?? '').isNotEmpty)
            {'slot': e['slot'] as String? ?? '', 'id': e['id'] as String? ?? '', 'value': e['value'] as String}
      ];

  /// The active set's lines made from the equipped state (the port's writer
  /// before FP-45): every gear item outside a container is in the set, at its
  /// slot or as "Equipped"; container contents are nested below it.
  static List<Map<String, dynamic>> fromState(Map data, String setId) {
    final gear = data['gear'] as List? ?? [];
    final equippedSlots = data['equippedSlots'] as Map? ?? {};
    final containerConts = (data['containerContents'] as Map? ?? {});
    final keyToSlot = <String, String>{};
    equippedSlots.forEach((slot, key) {
      if (key is String && key.isNotEmpty) keyToSlot[key] = slot as String;
    });
    final nameToGear = <String, Map>{};
    for (final item in gear) {
      if (item is! Map) continue;
      final n = item['name'] as String? ?? '';
      if (n.isNotEmpty) nameToGear[n] = item;
    }
    final insideContainer = <String>{};
    for (final e in containerConts.entries) {
      final contents = e.value;
      if (contents is List) {
        for (final n in contents) {
          if (n is String) insideContainer.add(n);
        }
      }
    }
    final out = <Map<String, dynamic>>[];
    var esIdx = 1;
    final containerTopIdx = <String, int>{};
    for (final item in gear) {
      if (item is! Map) continue;
      final name = item['name'] as String? ?? '';
      final key = item['key'] as String? ?? '';
      final qty = (item['qty'] as num?)?.toInt() ?? 1;
      if (name.isEmpty || insideContainer.contains(name)) continue;
      final ourSlot = keyToSlot[key];
      final esSlot = (ourSlot != null && ourSlot != 'Carried')
          ? _slotToEquipsetName(ourSlot, both: keyToSlot.containsValue('Secondary Hand'))
          : 'Equipped';
      out.add({
        'slot': esSlot,
        'id': '$setId.${esIdx.toString().padLeft(2, '0')}',
        'value': name,
        'qty': '$qty.0',
        'useTempMods': true,
      });
      if (containerConts.containsKey(name)) containerTopIdx[name] = esIdx;
      esIdx++;
    }
    for (final e in containerConts.entries) {
      final containerName = e.key as String;
      final contents = e.value;
      if (contents is! List) continue;
      final parentIdx = containerTopIdx[containerName];
      if (parentIdx == null) continue;
      var subIdx = 1;
      for (final itemName in contents) {
        if (itemName is! String) continue;
        final qty = (nameToGear[itemName]?['qty'] as num?)?.toInt() ?? 1;
        out.add({
          'slot': containerName,
          'id': '$setId.${parentIdx.toString().padLeft(2, '0')}.${subIdx.toString().padLeft(2, '0')}',
          'value': itemName,
          'qty': '$qty.0',
          'useTempMods': true,
        });
        subIdx++;
      }
    }
    return out;
  }

  /// A character with no set lines (new, or from an old file) gets the
  /// port's default set, made from its equipped state.
  static void ensureSets(Map data) {
    if (entries(data).isNotEmpty) return;
    data['equipSets'] = <Map<String, dynamic>>[
      {'slot': 'Default Set', 'id': '0.1', 'useTempMods': true},
      ...fromState(data, '0.1'),
    ];
    data['calcEquipSet'] = '0.1';
    markBaseline(data);
  }

  static const _stateKeys = ['equippedSlots', 'carriedItems', 'containerContents', 'equippedOther'];

  /// A deep copy of the equipped state, with the baseline it is compared to.
  static Map<String, dynamic> _copyState(Map data) => {
        for (final k in _stateKeys) k: jsonDecode(jsonEncode(data[k] ?? (k == 'carriedItems' || k == 'equippedOther' ? [] : {}))),
        'equipSetBaseline': data['equipSetBaseline'],
      };

  static void _putState(Map data, Map state) {
    data['equippedSlots'] = Map<String, String>.from(state['equippedSlots'] as Map);
    data['carriedItems'] = List<String>.from(state['carriedItems'] as List);
    data['equippedOther'] = List<String>.from(state['equippedOther'] as List? ?? const []); // FP-75
    data['containerContents'] = <String, List<String>>{
      for (final e in (state['containerContents'] as Map).entries) '${e.key}': List<String>.from(e.value as List)
    };
    data['equipSetBaseline'] = state['equipSetBaseline'];
  }

  /// Unsaved edits of sets that are not active: set id -> state.
  static Map<String, dynamic> _edits(Map data) =>
      ((data['equipSetEdits'] as Map?) ?? const {}).cast<String, dynamic>();

  /// The lines of set [id] (not its top line) made again from [state].
  static void _foldSet(Map data, String id, Map state) {
    final list = entries(data);
    final kept = [for (final e in list) if (!_inSet(e['id'] as String? ?? '', id) || e['id'] == id) e];
    final top = kept.indexWhere((e) => e['id'] == id);
    if (top < 0) return; // no such set (any more)
    kept.insertAll(top + 1, _syncLines(data, id, state));
    data['equipSets'] = kept;
  }

  /// The equipped state as one comparable string (lists sorted).
  static String _norm(Map state) {
    final eq = (state['equippedSlots'] as Map?) ?? const {};
    final cont = (state['containerContents'] as Map?) ?? const {};
    return jsonEncode({
      'eq': {for (final k in (eq.keys.map((k) => '$k').toList()..sort())) k: '${eq[k]}'},
      'carried': ({...((state['carriedItems'] as List?) ?? const []).map((e) => '$e')}.toList()..sort()),
      'cont': {
        for (final k in (cont.keys.map((k) => '$k').toList()..sort()))
          k: ([...((cont[k] as List?) ?? const []).map((e) => '$e')]..sort())
      },
    });
  }

  /// The state set [id]'s [lines] give, as the active set (see [_resolve]).
  static String _stateOf(Map data, String id, List<Map<String, dynamic>> lines) {
    final temp = <String, dynamic>{
      'gear': data['gear'],
      'equippedSlots': <String, String>{},
      'carriedItems': <String>[],
      'containerContents': <String, List<String>>{},
    };
    _resolve(temp, _resolvable(lines), id);
    return _norm(temp);
  }

  static int _maxChild(List<Map<String, dynamic>> lines, String parent) {
    var max = 0;
    for (final e in lines) {
      final lid = e['id'] as String? ?? '';
      if (parentOf(lid) != parent) continue;
      final n = int.tryParse(lid.substring(parent.length + 1)) ?? 0;
      if (n > max) max = n;
    }
    return max;
  }

  /// Set [id]'s lines (not its top line) brought in line with [state], the
  /// edited equipped state (review W2). A line that still holds is kept as it
  /// is: id, note, quantity, field order. A line that no longer holds is
  /// dropped with what it contains; a line whose location the port does not
  /// model (e.g. "Not Carried") always stays. What is missing gets a new line
  /// with the next free id, as Java's getNewChildId. If the result does not
  /// give [state] back exactly, the set is made again from [state] as before
  /// FP-45 ([fromState]).
  static List<Map<String, dynamic>> _syncLines(Map data, String id, Map state) {
    final lines = [
      for (final e in entries(data))
        if (_inSet(e['id'] as String? ?? '', id) && e['id'] != id) e
    ];
    final wanted = _norm(state);
    if (_stateOf(data, id, lines) == wanted) return lines;

    final gear = [for (final g in (data['gear'] as List?) ?? const []) if (g is Map) g];
    final nameToKey = <String, String>{
      for (final g in gear)
        if ((g['name'] as String? ?? '').isNotEmpty && (g['key'] as String? ?? '').isNotEmpty)
          (g['name'] as String).toLowerCase(): g['key'] as String
    };
    final keyToGear = <String, Map>{
      for (final g in gear)
        if ((g['key'] as String? ?? '').isNotEmpty) g['key'] as String: g
    };
    final eq = ((state['equippedSlots'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v'));
    final carried = {...((state['carriedItems'] as List?) ?? const []).map((e) => '$e')};
    final cont = ((state['containerContents'] as Map?) ?? const {})
        .map((k, v) => MapEntry('$k', [...((v as List?) ?? const []).map((e) => '$e')]));

    // 1. Keep the lines that still hold.
    final kept = <Map<String, dynamic>>[];
    final dropped = <String>[];
    var leftRingUsed = false;
    for (final e in lines) {
      final lid = e['id'] as String? ?? '';
      if (dropped.any((d) => lid.startsWith('$d.'))) continue;
      final value = e['value'] as String? ?? '';
      if (value.isEmpty) {
        kept.add(e);
        continue;
      }
      final key = nameToKey[value.toLowerCase()] ?? value;
      final depth = '.'.allMatches(lid.substring(id.length + 1)).length;
      bool holds;
      if (depth == 0) {
        final slot = _equipsetSlotToSlot(e['slot'] as String? ?? '', leftRingUsed);
        if (slot == 'Carried') {
          holds = carried.contains(key);
        } else if (slot != null) {
          if (slot == 'Ring (Left)') leftRingUsed = true;
          holds = eq[slot] == key;
        } else {
          holds = true; // a location the port does not model: kept
        }
      } else {
        holds = (cont[e['slot'] as String? ?? ''] ?? const []).contains(value);
      }
      if (holds) {
        kept.add(e);
      } else {
        dropped.add(lid);
      }
    }

    // 2. Add what is missing.
    final temp = <String, dynamic>{
      'gear': data['gear'],
      'equippedSlots': <String, String>{},
      'carriedItems': <String>[],
      'containerContents': <String, List<String>>{},
    };
    _resolve(temp, _resolvable(kept), id);
    final haveEq = (temp['equippedSlots'] as Map).cast<String, String>();
    final haveCarried = (temp['carriedItems'] as List).cast<String>().toSet();
    final haveCont = (temp['containerContents'] as Map).cast<String, List<String>>();
    Map<String, dynamic> line(String slot, String lid, String key) {
      final g = keyToGear[key];
      return {
        'slot': slot,
        'id': lid,
        'value': (g?['name'] as String?) ?? key,
        'qty': '${(g?['qty'] as num?)?.toInt() ?? 1}.0',
        'useTempMods': true,
      };
    }

    for (final s in eq.entries) {
      if (haveEq[s.key] == s.value) continue;
      kept.add(line(_slotToEquipsetName(s.key, both: eq.containsKey('Secondary Hand')),
          '$id.${_maxChild(kept, id) + 1}', s.value));
    }
    for (final k in carried) {
      if (haveCarried.contains(k)) continue;
      kept.add(line('Carried', '$id.${_maxChild(kept, id) + 1}', k));
    }
    for (final c in cont.entries) {
      final have = [...(haveCont[c.key] ?? const <String>[])];
      for (final item in c.value) {
        if (have.remove(item)) continue;
        final holder = kept.where((e) =>
            parentOf(e['id'] as String? ?? '') == id &&
            (e['value'] as String? ?? '').toLowerCase() == c.key.toLowerCase());
        if (holder.isEmpty) return fromState({...data, ...state}, id);
        final hid = holder.first['id'] as String;
        final n = line(c.key, '$hid.${_maxChild(kept, hid) + 1}', nameToKey[item.toLowerCase()] ?? item);
        n['value'] = item;
        kept.add(n);
      }
    }

    // 3. It must give the edited state back exactly; else as before FP-45.
    if (_stateOf(data, id, kept) != wanted) return fromState({...data, ...state}, id);
    return kept;
  }

  /// The active set's lines as they stand now, unsaved edits included.
  static List<Map<String, dynamic>> activeLines(Map data) {
    final copy = Map<String, dynamic>.from(data);
    foldActive(copy);
    final id = activeId(copy);
    return [
      for (final e in entries(copy))
        if (_inSet(e['id'] as String? ?? '', id) && e['id'] != id) e
    ];
  }

  /// The weight the character carries, as Java's TotalWeightFacet: every
  /// item line of the active set at its line's quantity, containers with
  /// what they hold, nothing under a "Not Carried" line (review W1). Null
  /// when the character has no set lines.
  ///
  /// FP-105, with [info] (an item line's value to what its data says):
  /// - what a container holds weighs nothing when its CONTAINS starts with
  ///   '*' (constant weight: Bag of Holding, Handy Haversack), and its
  ///   percentage with "n%" (Java getContainedWeight), at every depth;
  /// - a container that holds something counts its own weight once, whatever
  ///   its quantity (Java: getWeightAsDouble + getContainedWeight);
  /// - with [firstClothingFree] (Java: the game mode's CLOTHINGENCUMBRANCE
  ///   rule off), the first equipped top-level CLOTHING item counts one
  ///   fewer (Java TotalWeightFacet, Feature #437410).
  static double? carriedWeight(Map data,
      {({bool constant, int reduce, bool clothing})? Function(String value)? info,
      bool firstClothingFree = false}) {
    if (entries(data).isEmpty) return null;
    final id = activeId(data);
    final perUnit = <String, double>{
      for (final g in (data['gear'] as List?) ?? const [])
        if (g is Map && (g['name'] as String? ?? '').isNotEmpty)
          (g['name'] as String).toLowerCase(): (g['weight'] as num?)?.toDouble() ?? 0
    };
    final lines = activeLines(data);
    final notCarried = [
      for (final e in lines)
        if (parentOf(e['id'] as String? ?? '') == id &&
            (e['slot'] as String? ?? '').startsWith('Not Carried'))
          e['id'] as String
    ];
    final byId = {for (final e in lines) e['id'] as String? ?? '': e};
    // The share of an item's weight its containers let through.
    double factorOf(String lid) {
      var f = 1.0;
      for (var p = parentOf(lid); p != id && p.isNotEmpty; p = parentOf(p)) {
        final pv = byId[p]?['value'] as String? ?? '';
        final i = pv.isEmpty ? null : info?.call(pv);
        if (i == null) continue;
        if (i.constant) return 0;
        if (i.reduce != 0) f *= i.reduce / 100;
      }
      return f;
    }

    var clothingFree = firstClothingFree && info != null;
    var total = 0.0;
    for (final e in lines) {
      final lid = e['id'] as String? ?? '';
      if (notCarried.any((n) => lid == n || lid.startsWith('$n.'))) continue;
      final value = e['value'] as String? ?? '';
      if (value.isEmpty) continue;
      var qty = double.tryParse('${e['qty'] ?? '1'}') ?? 1;
      final holds = lines.any((c) => (c['id'] as String? ?? '').startsWith('$lid.'));
      if (holds && info != null) qty = 1;
      if (clothingFree &&
          parentOf(lid) == id &&
          !holds &&
          !(e['slot'] as String? ?? '').startsWith('Carried') &&
          (info!(value)?.clothing ?? false)) {
        clothingFree = false;
        qty = qty - 1 < 0 ? 0 : qty - 1;
      }
      total += (perUnit[value.toLowerCase()] ?? 0) * qty * factorOf(lid);
    }
    return total;
  }

  /// If the equipped state changed since the active set was built, the
  /// active set's own lines (not its top line) are made again from it.
  static void foldActive(Map data) {
    if (entries(data).isEmpty || !activeChanged(data)) return;
    _foldSet(data, activeId(data), data);
    markBaseline(data);
  }

  /// The EQUIPSET line values to save, then the CALCEQUIPSET id.
  static (List<String>, String) linesForSave(Map data) {
    final copy = Map<String, dynamic>.from(data);
    if (entries(copy).isEmpty) {
      return (
        [
          'Default Set|ID:0.1|USETEMPMODS:Y',
          ...fromState(data, '0.1').map(format),
        ],
        '0.1'
      );
    }
    // On a copy: saving changes nothing in the character.
    foldActive(copy);
    for (final e in _edits(copy).entries) {
      _foldSet(copy, e.key, e.value as Map);
    }
    return ([for (final e in entries(copy)) format(e)], activeId(copy));
  }

  /// Make [setId] the active set (Java setCalcEquipSetId). The current set's
  /// unsaved edits are kept in memory as they are (review F1: not folded
  /// through the lossy line form), and [setId]'s own unsaved edits, if any,
  /// come back exactly; else its state is built from its lines.
  static void switchTo(Map<String, dynamic> data, String setId) {
    ensureSets(data);
    final edits = Map<String, dynamic>.from(_edits(data));
    final current = activeId(data);
    if (activeChanged(data)) {
      edits[current] = _copyState(data);
    } else {
      edits.remove(current);
    }
    data['calcEquipSet'] = setId;
    final back = edits.remove(setId);
    data['equipSetEdits'] = edits;
    if (back is Map) {
      _putState(data, back);
      return;
    }
    data['equippedSlots'] = <String, String>{};
    data['carriedItems'] = <String>[];
    data['equippedOther'] = <String>[]; // FP-75
    data['containerContents'] = <String, List<String>>{};
    _resolve(data, _resolvable(entries(data)), setId);
    markBaseline(data);
  }

  /// Everything a switch can change, to put back after a loop.
  static Map<String, dynamic> snapshot(Map data) => {
        ..._copyState(data),
        'equipSets': jsonDecode(jsonEncode(data['equipSets'] ?? [])),
        'calcEquipSet': data['calcEquipSet'],
        'equipSetEdits': jsonDecode(jsonEncode(data['equipSetEdits'] ?? {})),
      };

  static void restore(Map data, Map snap) {
    _putState(data, snap);
    data['equipSets'] = [for (final e in snap['equipSets'] as List) (e as Map).cast<String, dynamic>()];
    if (snap['calcEquipSet'] == null) {
      data.remove('calcEquipSet');
    } else {
      data['calcEquipSet'] = snap['calcEquipSet'];
    }
    data['equipSetEdits'] = (snap['equipSetEdits'] as Map).cast<String, dynamic>();
  }

  /// A new, empty top-level set (Java createEquipmentSet: the next child id
  /// of the root); returns its id.
  static String add(Map data, String name) {
    ensureSets(data);
    var max = 0;
    for (final e in topLevel(data)) {
      final n = int.tryParse((e['id'] as String).substring(2)) ?? 0;
      if (n > max) max = n;
    }
    final id = '0.${max + 1}';
    data['equipSets'] = [...entries(data), {'slot': name, 'id': id, 'useTempMods': true}];
    return id;
  }

  /// Remove a top-level set and everything in it.
  static void remove(Map data, String setId) {
    data['equipSets'] = [for (final e in entries(data)) if (!_inSet(e['id'] as String? ?? '', setId)) e];
    data['equipSetEdits'] = Map<String, dynamic>.from(_edits(data))..remove(setId);
  }

  /// Rename a top-level set: its line is written in Java's form from then on.
  static void rename(Map data, String setId, String name) {
    for (final e in entries(data)) {
      if (e['id'] == setId) {
        e['slot'] = name;
        e.remove('raw');
      }
    }
  }

  /// Convert collected EQUIPSET entries into equippedSlots and containerContents.
  ///
  /// Java PCGen uses a tree-structured equipment set where:
  ///   Direct children of the root set → body-slot items
  ///   Children of a body-slot item   → contents of that container
  ///
  /// Example:
  ///   EQUIPSET:Hands|ID:0.1.58|VALUE:Glove of Storing      → equippedSlots['Hands']
  ///   EQUIPSET:Glove of Storing|ID:0.1.58.01|VALUE:Diamond Lance → containerContents['Glove of Storing'] += [Diamond Lance]
  static void _resolve(Map<String, dynamic> data,
      List<Map<String, String>> sets, String activeId) {
    if (sets.isEmpty) return;
    final gear = data['gear'] as List? ?? [];
    // name (lower) → item key
    final nameToGearKey = <String, String>{};
    for (final item in gear) {
      if (item is Map) {
        final n = (item['name'] as String? ?? '').toLowerCase();
        final k = item['key'] as String? ?? '';
        if (n.isNotEmpty && k.isNotEmpty) nameToGearKey[n] = k;
      }
    }

    // Build ID → entry map for parent-chain lookups
    final idToEntry = <String, Map<String, String>>{};
    for (final entry in sets) {
      final id = entry['id'] ?? '';
      if (id.isNotEmpty) idToEntry[id] = entry;
    }

    final eq      = (data['equippedSlots'] ??= <String, String>{}) as Map;
    final carried = (data['carriedItems']  ??= <String>[])         as List;
    final cont    = (data['containerContents'] ??= <String, List<String>>{}) as Map<String, List<String>>;
    bool leftRingUsed = false;

    for (final entry in sets) {
      final esId    = entry['id']    ?? '';
      final esSlot  = entry['slot']  ?? '';
      final value   = entry['value'] ?? '';
      if (value.isEmpty || !esId.startsWith('$activeId.')) continue;

      final gearKey = nameToGearKey[value.toLowerCase()] ?? value;

      // Determine depth: count dots beyond the active ID prefix
      final suffix    = esId.substring(activeId.length + 1); // e.g. "58.01"
      final depth     = '.'.allMatches(suffix).length;       // 0 = direct child, 1 = container content

      if (depth == 0) {
        // Direct child of active set → body slot
        final slot = _equipsetSlotToSlot(esSlot, leftRingUsed);
        // FP-75: Java's location "Equipped" is worn without a body slot
        // (EquipmentLocation.EQUIPPED_NEITHER, e.g. an Ioun Stone): its
        // bonuses count. The port lists it with the carried items for the
        // screen, and keeps it in equippedOther for the bonuses.
        // FP-94: any other location is a body slot of the game mode (Java
        // EquipSet.equipItem: only "Carried" and "Not Carried" are not
        // worn), e.g. Pathfinder's "Headband" and "Ring", which the port has
        // no slot for. Such an item is worn: kept with equippedOther for its
        // bonuses and listed with the carried items, as "Equipped".
        final lower = esSlot.trim().toLowerCase();
        final otherSlot = slot == null && lower.isNotEmpty && !lower.startsWith('not carried');
        if (lower.startsWith('equipped') || otherSlot) {
          final other = (data['equippedOther'] ??= <String>[]) as List;
          if (!other.contains(gearKey)) other.add(gearKey);
        }
        if (slot == 'Carried' || otherSlot) {
          // Multiple items can be carried — store in list, not single-value map.
          if (!carried.contains(gearKey)) carried.add(gearKey);
        } else if (slot != null) {
          if (slot == 'Ring (Left)') leftRingUsed = true;
          if (slot == 'Off Hand' && eq.containsKey('Off Hand')) {
            // FP-155: Java's "Shield" and "Secondary Hand" are two
            // locations (EquipSet.equipItem wears both: a rogue's buckler
            // and her off-hand dagger). The port has one Off Hand, so the
            // later item replaced the first and the buckler's AC and check
            // penalty were lost. The item from "Shield" keeps the Off Hand;
            // the other goes to Secondary Hand, an off-hand weapon slot.
            if (lower == 'shield') {
              eq['Secondary Hand'] = eq['Off Hand']!;
              eq['Off Hand'] = gearKey;
            } else {
              eq['Secondary Hand'] = gearKey;
            }
          } else {
            eq[slot] = gearKey;
          }
        }
        // Items with 'Equipped' slot that aren't body slots go to Carried
        // (slot == 'Carried' handled above)
      } else {
        // Nested item → inside a container.  Record in containerContents.
        // The slot name IS the container's item name (e.g. "Glove of Storing").
        (cont[esSlot] ??= []).add(value);

        // FP-94: a contained item is never worn, whatever the location of
        // the set it sits under: Java's EquipSet.equipItem gives it the
        // location (EQUIPPED_NEITHER under "Equipped") with equip = false,
        // so its bonuses do not count (a spare saves item kept in
        // a bag at "Equipped").

        // If the container is in a hand-type slot, a weapon inside it is the
        // effective equipped weapon for that slot.
        final parentId = esId.substring(0, esId.lastIndexOf('.'));
        final parentEntry = idToEntry[parentId];
        if (parentEntry != null) {
          final parentSlot = _equipsetSlotToSlot(parentEntry['slot'] ?? '', leftRingUsed);
          if (parentSlot == 'Hands' || parentSlot == 'Primary Hand') {
            // Weapon inside a hand-slot container → treat as Primary Hand weapon
            // only if no explicit Primary Hand item is already set.
            if (!eq.containsKey('Primary Hand')) {
              eq['Primary Hand'] = gearKey;
            }
          }
        }
      }
    }
  }

  static String? _equipsetSlotToSlot(String slot, bool leftRingUsed) {
    switch (slot.toLowerCase()) {
      case 'primary hand':   return 'Primary Hand';
      case 'both hands':     return 'Primary Hand';
      case 'secondary hand':
      case 'off hand':       return 'Off Hand';
      case 'shield':         return 'Off Hand';
      case 'head':           return 'Head';
      case 'eyes':           return 'Eyes';
      case 'neck':           return 'Neck';
      case 'shoulders':      return 'Shoulders';
      case 'back':           return 'Back';
      case 'body':
      case 'armor':          return 'Armor';
      case 'torso':
      case 'clothing':       return 'Torso';
      case 'arms':           return 'Arms';
      case 'hands':          return 'Hands';
      // The first ring goes left, the next right (before FP-45 review a
      // second ring took the left hand again and the first was lost).
      case 'ring':           // Pathfinder's name for the finger slot (FP-94)
      case 'fingers':        return leftRingUsed ? 'Ring (Right)' : 'Ring (Left)';
      case 'ring (left)':    return 'Ring (Left)';
      case 'ring (right)':   return 'Ring (Right)';
      case 'waist':
      case 'belt':           return 'Belt';
      case 'foot':
      case 'feet':           return 'Feet';
      case 'ammunition':     return 'Ammunition';
      case 'natural-primary':   return 'Natural-Primary';
      case 'natural-secondary': return 'Natural-Secondary';
      case 'equipped':
      case 'carried':        return 'Carried';
      default:               return null; // container or unknown
    }
  }

  /// Convert our slot name to the Java PCGen EQUIPSET slot name.
  /// FP-155: with [both] (an item in Secondary Hand too) the Off Hand item
  /// is the shield, written at Java's "Shield" location so both read back.
  static String _slotToEquipsetName(String slot, {bool both = false}) {
    switch (slot) {
      case 'Primary Hand':  return 'Primary Hand';
      case 'Off Hand':      return both ? 'Shield' : 'Secondary Hand';
      case 'Secondary Hand': return 'Secondary Hand';
      case 'Head':          return 'Head';
      case 'Eyes':          return 'Eyes';
      case 'Neck':          return 'Neck';
      case 'Shoulders':     return 'Shoulders';
      case 'Back':          return 'Back';
      case 'Armor':         return 'Body';
      case 'Torso':         return 'Clothing';
      case 'Arms':          return 'Arms';
      case 'Hands':         return 'Hands';
      case 'Ring (Left)':   return 'Fingers';
      case 'Ring (Right)':  return 'Fingers';
      case 'Belt':          return 'Waist';
      case 'Feet':          return 'Feet';
      case 'Ammunition':    return 'Ammunition';
      case 'Natural-Primary':   return 'Natural-Primary';
      case 'Natural-Secondary': return 'Natural-Secondary';
      default:              return 'Carried';
    }
  }

}
