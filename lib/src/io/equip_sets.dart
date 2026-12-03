// FP-45: the character's equipment sets, as Java's EquipSet list.
//
// Every EQUIPSET line of a .pcg is kept in `data['equipSets']`, in file order,
// as read (`raw`), and written back unchanged; CALCEQUIPSET (`calcEquipSet`)
// picks the active set. The rest of the port reads the active set through
// `equippedSlots`, `carriedItems` and `containerContents`, which are built from
// it on load and on a switch. When those change (the equip tab edits them), the
// active set's lines are made again from them on save or switch, as before
// FP-45; the other sets are never touched.
//
// Java: pcgen.core.character.EquipSet, PCGVer2Parser.parseEquipSetLine,
// PCGVer2Creator.appendEquipmentSetLines, EquipSetLoopDirective.

import 'dart:convert';

/// The equipment-set model kept in a character's data map.
class EquipSets {
  EquipSets._();

  static const String rootId = '0';

  /// One EQUIPSET line's value (after "EQUIPSET:") as an entry. `slot` is the
  /// set or location name (Java EquipSet name), `raw` the line as read.
  static Map<String, dynamic> parseLine(String value) {
    final parts = value.split('|');
    final e = <String, dynamic>{'slot': parts.first.trim(), 'raw': value};
    var useTemp = false;
    for (final part in parts.skip(1)) {
      final c = part.indexOf(':');
      if (c < 0) continue;
      final tag = part.substring(0, c).toUpperCase(), v = part.substring(c + 1);
      switch (tag) {
        case 'ID': e['id'] = v.trim();
        case 'VALUE': e['value'] = v.trim();
        case 'QUANTITY': e['qty'] = v.trim();
        case 'NOTE': e['note'] = v;
        case 'USETEMPMODS': useTemp = v.endsWith('Y');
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
    final b = StringBuffer('${e['slot']}|ID:${e['id']}');
    final value = e['value'] as String? ?? '';
    if (value.isNotEmpty) b.write('|VALUE:$value|QUANTITY:${e['qty'] ?? '1.0'}');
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
    final gear = [
      for (final g in (data['gear'] as List?) ?? const [])
        if (g is Map) '${g['name']}*${g['qty']}'
    ]..sort();
    return jsonEncode({
      'eq': {for (final k in (eq.keys.map((k) => '$k').toList()..sort())) k: '${eq[k]}'},
      'carried': carried,
      'cont': {for (final k in (cont.keys.map((k) => '$k').toList()..sort())) k: '${cont[k]}'},
      'gear': gear,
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
      final esSlot = (ourSlot != null && ourSlot != 'Carried') ? _slotToEquipsetName(ourSlot) : 'Equipped';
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

  /// If the equipped state changed since the active set was built, the
  /// active set's own lines (not its top line) are made again from it.
  static void foldActive(Map data) {
    if (entries(data).isEmpty || !activeChanged(data)) return;
    final id = activeId(data);
    final list = entries(data);
    final at = list.indexWhere((e) => e['id'] == id);
    final kept = [for (final e in list) if (!_inSet(e['id'] as String? ?? '', id) || e['id'] == id) e];
    final made = fromState(data, id);
    if (at < 0) {
      kept.addAll(made);
    } else {
      final top = kept.indexWhere((e) => e['id'] == id);
      kept.insertAll(top + 1, made);
    }
    data['equipSets'] = kept;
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
    foldActive(copy); // on a copy: saving changes nothing in the character
    return ([for (final e in entries(copy)) format(e)], activeId(copy));
  }

  /// Make [setId] the active set (Java setCalcEquipSetId): the current set
  /// keeps its changes, and the equipped state is built from [setId].
  static void switchTo(Map<String, dynamic> data, String setId) {
    ensureSets(data);
    foldActive(data);
    data['calcEquipSet'] = setId;
    data['equippedSlots'] = <String, String>{};
    data['carriedItems'] = <String>[];
    data['containerContents'] = <String, List<String>>{};
    _resolve(data, _resolvable(entries(data)), setId);
    markBaseline(data);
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
    bool rightRingUsed = false;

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
        final slot = _equipsetSlotToSlot(esSlot, rightRingUsed);
        if (slot == 'Carried') {
          // Multiple items can be carried — store in list, not single-value map.
          if (!carried.contains(gearKey)) carried.add(gearKey);
        } else if (slot != null) {
          if (slot == 'Ring (Right)') rightRingUsed = true;
          eq[slot] = gearKey;
        }
        // Items with 'Equipped' slot that aren't body slots go to Carried
        // (slot == 'Carried' handled above)
      } else {
        // Nested item → inside a container.  Record in containerContents.
        // The slot name IS the container's item name (e.g. "Glove of Storing").
        (cont[esSlot] ??= []).add(value);

        // If the container is in a hand-type slot, a weapon inside it is the
        // effective equipped weapon for that slot.
        final parentId = esId.substring(0, esId.lastIndexOf('.'));
        final parentEntry = idToEntry[parentId];
        if (parentEntry != null) {
          final parentSlot = _equipsetSlotToSlot(parentEntry['slot'] ?? '', rightRingUsed);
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

  static String? _equipsetSlotToSlot(String slot, bool rightRingUsed) {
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
      case 'fingers':        return rightRingUsed ? 'Ring (Right)' : 'Ring (Left)';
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
  static String _slotToEquipsetName(String slot) {
    switch (slot) {
      case 'Primary Hand':  return 'Primary Hand';
      case 'Off Hand':      return 'Secondary Hand';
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
      default:              return 'Carried';
    }
  }

}
