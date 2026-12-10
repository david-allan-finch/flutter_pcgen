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
// Translation of pcgen.gui2.tabs.EquipInfoTab

// Shows carried gear and allows assigning items to body slots.

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_set_facade_impl.dart';

// Standard 3.5e / Pathfinder body slots in display order.
const _kSlots = [
  'Head',
  'Eyes',
  'Neck',
  'Shoulders',
  'Back',
  'Armor',
  'Torso',
  'Arms',
  'Hands',
  'Ring (Left)',
  'Ring (Right)',
  'Belt',
  'Primary Hand',
  'Off Hand',
  'Feet',
  'Ammunition',
];

// Each slot's shown name (the slots above are ids, kept in the save).
const _kSlotNames = <String, String>{
  'Head': 'fp_equip_slotHead',
  'Eyes': 'fp_equip_slotEyes',
  'Neck': 'fp_equip_slotNeck',
  'Shoulders': 'fp_equip_slotShoulders',
  'Back': 'fp_equip_slotBack',
  'Armor': 'fp_equip_slotArmor',
  'Torso': 'fp_equip_slotTorso',
  'Arms': 'fp_equip_slotArms',
  'Hands': 'fp_equip_slotHands',
  'Ring (Left)': 'fp_equip_slotRingLeft',
  'Ring (Right)': 'fp_equip_slotRingRight',
  'Belt': 'fp_equip_slotBelt',
  'Primary Hand': 'fp_equip_slotPrimaryHand',
  'Off Hand': 'fp_equip_slotOffHand',
  'Feet': 'fp_equip_slotFeet',
  'Ammunition': 'fp_equip_slotAmmunition',
};

String _slotName(String slot) => _kSlotNames.containsKey(slot) ? tr(_kSlotNames[slot]!) : slot;

// Which item TYPEs can go in which slots (used for soft validation hints only).
const _kSlotTypes = <String, List<String>>{
  'Head':         ['Headgear', 'Helm', 'Hat'],
  'Eyes':         ['Eyegear', 'Goggles', 'Lens'],
  'Neck':         ['Amulet', 'Necklace', 'Collar'],
  'Shoulders':    ['Pauldron', 'Shoulder'],
  'Back':         ['Cloak', 'Cape', 'Wing'],
  'Armor':        ['Armor', 'Light Armor', 'Medium Armor', 'Heavy Armor'],
  'Torso':        ['Shirt', 'Vest', 'Robe'],
  'Arms':         ['Bracer', 'Bracers', 'Armband'],
  'Hands':        ['Gloves', 'Gauntlets', 'Glove'],
  'Ring (Left)':  ['Ring'],
  'Ring (Right)': ['Ring'],
  'Belt':         ['Belt', 'Girdle'],
  'Primary Hand': ['Weapon', 'Melee Weapon', 'Ranged Weapon', 'Shield'],
  'Off Hand':     ['Weapon', 'Shield', 'Buckler'],
  'Feet':         ['Boot', 'Boots', 'Sandal', 'Shoe'],
  'Ammunition':   ['Ammunition', 'Arrow', 'Bolt', 'Bullet'],
};

class EquipInfoTab extends StatefulWidget {
  const EquipInfoTab({super.key});

  @override
  State<EquipInfoTab> createState() => EquipInfoTabState();
}

class EquipInfoTabState extends State<EquipInfoTab> {

  void setCharacter(dynamic character) => setState(() {});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentCharacter,
      builder: (context, character, _) {
        if (character == null) {
          return Center(child: Text(tr('fp_equip_noCharacterSelected')));
        }
        final gear     = _getGear(character);
        final equipped = _getEquipped(character);
        final carried  = _getCarried(character);
        return Column(
          children: [
            _buildSetBar(character),
            const Divider(height: 1),
            Expanded(
              child: Row(
                children: [
                  // Left: gear list (all items, shows equipped status)
                  SizedBox(
                    width: 240,
                    child: _buildGearPanel(character, gear, equipped, carried),
                  ),
                  const VerticalDivider(width: 1),
                  // Right: body slots + carried containers
                  Expanded(child: _buildSlotsPanel(character, gear, equipped, carried)),
                ],
              ),
            ),
            const Divider(height: 1),
            _buildFooter(character, gear),
          ],
        );
      },
    );
  }

  // ---- Equipment set chooser (FP-45) ----------------------------------------

  /// The character's equipment sets, as in its file; choosing one makes it the
  /// active set (equipped items, AC, weapons and bonuses come from it).
  Widget _buildSetBar(dynamic character) {
    if (character is! CharacterFacadeImpl) return const SizedBox.shrink();
    final sets = character.getEquipmentSets().cast<EquipmentSetFacadeImpl>();
    final active = character.getEquippedItems() as EquipmentSetFacadeImpl;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(children: [
        Text(tr('in_equipSetLabel'), style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 8),
        DropdownButton<EquipmentSetFacadeImpl>(
          key: const ValueKey('equip_set_chooser'),
          value: active,
          isDense: true,
          items: [
            for (final s in sets) DropdownMenuItem(value: s, child: Text(s.getName())),
          ],
          onChanged: (s) {
            if (s == null) return;
            character.setActiveEquipmentSet(s); // notifies the character's listeners
            setState(() {});
          },
        ),
        // Add, rename and remove a set, as Java's equipment set tab (FP-45).
        IconButton(
          key: const ValueKey('equip_set_add'),
          tooltip: tr('fp_equip_addASet'),
          icon: const Icon(Icons.add, size: 18),
          onPressed: () async {
            final name = await _askSetName(tr('fp_equip_newSetTitle'), '');
            if (name == null) return;
            character.addEquipmentSet(name);
            final added = character.getEquipmentSets().cast<EquipmentSetFacadeImpl>().last;
            character.setActiveEquipmentSet(added);
            setState(() {});
          },
        ),
        IconButton(
          key: const ValueKey('equip_set_rename'),
          tooltip: tr('fp_equip_renameThisSet'),
          icon: const Icon(Icons.edit, size: 18),
          onPressed: () async {
            final name = await _askSetName(tr('fp_equip_renameSetTitle'), active.getName());
            if (name == null || name == active.getName()) return;
            active.setName(name);
            setState(() {});
          },
        ),
        IconButton(
          key: const ValueKey('equip_set_remove'),
          tooltip: tr('fp_equip_removeThisSet'),
          icon: const Icon(Icons.delete_outline, size: 18),
          // The last set cannot be removed.
          onPressed: sets.length <= 1
              ? null
              : () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(tr('fp_equip_removeEquipmentSet')),
                      content: Text(tr('fp_equip_removeSetMessage', [active.getName()])),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(buttonText('in_cancel'))),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('in_remove'))),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  character.removeEquipmentSet(active);
                  setState(() {});
                },
        ),
      ]),
    );
  }

  /// Asks for a set name; null when cancelled or empty.
  Future<String?> _askSetName(String title, String initial) async {
    final ctl = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          key: const ValueKey('equip_set_name'),
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(labelText: tr('fp_equip_name')),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(buttonText('in_cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: Text(buttonText('in_ok'))),
        ],
      ),
    );
    // ctl is not disposed here: the dialog still uses it while it closes.
    final t = name?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  // ---- Left panel: carried gear --------------------------------------------

  Widget _buildGearPanel(
      dynamic character, List<Map<String, dynamic>> gear,
      Map<String, String> equipped, List<String> carriedKeys) {
    final slotKeys    = equipped.values.toSet();
    final carriedSet  = carriedKeys.toSet();
    final allUsedKeys = {...slotKeys, ...carriedSet};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(tr('fp_equip_gear'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
              SizedBox(width: 32, child: Text(tr('in_equipQuantityAbbrev'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey))),
            ],
          ),
        ),
        const Divider(height: 1),
        if (gear.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                tr('fp_equip_noGear'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              itemCount: gear.length,
              itemBuilder: (context, i) {
                final item = gear[i];
                final name = item['name'] as String? ?? tr('fp_inv_unknown');
                final qty  = item['qty']  as int?    ?? 1;
                final key  = item['key']  as String? ?? '';
                final isCarried  = carriedSet.contains(key);
                final isSlotted  = slotKeys.contains(key);
                final isEquipped = isCarried || isSlotted;
                final slotLabels = equipped.entries
                    .where((e) => e.value == key)
                    .map((e) => _slotName(e.key))
                    .toList();
                final subtitle = isCarried
                    ? tr('EquipLocation.Carried')
                    : isSlotted
                        ? slotLabels.join(', ')
                        : null;
                return ListTile(
                  dense: true,
                  tileColor: isEquipped ? Colors.green.withValues(alpha: 0.05) : null,
                  title: Text(name, style: const TextStyle(fontSize: 12)),
                  subtitle: subtitle != null
                      ? Text(subtitle,
                          style: const TextStyle(fontSize: 10, color: Colors.green))
                      : Text(tr('fp_equip_tapToEquip'),
                          style: const TextStyle(fontSize: 10, color: Colors.grey,
                              fontStyle: FontStyle.italic)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (isEquipped)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.check_circle_outline, size: 13, color: Colors.green),
                      ),
                    Text('×$qty', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                  onTap: () => _pickSlotForItem(character, item, equipped),
                );
              },
            ),
          ),
      ],
    );
  }

  // ---- Right panel: slots --------------------------------------------------

  Widget _buildSlotsPanel(
      dynamic character, List<Map<String, dynamic>> gear,
      Map<String, String> equipped, List<String> carriedKeys) {
    // Container contents (bags, pouches, gloves of storing, etc.)
    Map<String, List<String>> containers = {};
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final raw = data['containerContents'] as Map? ?? {};
      for (final e in raw.entries) {
        final k = e.key as String? ?? '';
        final v = e.value;
        if (k.isNotEmpty && v is List) {
          containers[k] = v.cast<String>();
        }
      }
    } catch (_) {}

    // Track which containers were shown inside a body slot (to avoid duplication).
    final shownContainers = <String>{};

    // Build a list: slot rows + container sections
    final items = <Widget>[];
    for (final slot in _kSlots) {
      final equippedKey = equipped[slot];
      final equippedName = equippedKey != null ? _gearNameForKey(gear, equippedKey) : null;
      items.add(_buildSlotRow(character, slot, equippedName, equippedKey, gear));

      // If this slot has an equipped item that is a container, show its contents
      if (equippedName != null && containers.containsKey(equippedName)) {
        final contents = containers[equippedName]!;
        if (contents.isNotEmpty) {
          items.add(_buildContainerContents(equippedName, contents));
        }
        shownContainers.add(equippedName);
      }
    }

    // Carried items section (bags, wands, potions, etc. in carriedItems list)
    if (carriedKeys.isNotEmpty) {
      items.add(const SizedBox(height: 8));
      items.add(Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(tr('fp_equip_carriedEquipped'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      ));
      // Build name lookup from gear
      final keyToName = <String, String>{};
      for (final g in gear) { keyToName[g['key'] as String? ?? ''] = g['name'] as String? ?? ''; }

      for (final key in carriedKeys) {
        final name = keyToName[key] ?? key;
        final contents = containers[name];
        final isContainer = contents != null && contents.isNotEmpty;
        items.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            children: [
              Icon(isContainer ? Icons.backpack : Icons.inventory_2_outlined,
                  size: 13, color: Colors.brown.shade400),
              const SizedBox(width: 6),
              Expanded(child: Text(name,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
              // Uncarry button
              InkWell(
                onTap: () => _uncarryItem(character, key),
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.close, size: 12, color: Colors.red),
                ),
              ),
            ],
          ),
        ));
        if (isContainer && !shownContainers.contains(name)) {
          items.add(_buildContainerContents(name, contents));
        }
      }
      // Add button to carry a new item
      items.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: TextButton.icon(
          style: TextButton.styleFrom(padding: const EdgeInsets.all(4)),
          icon: const Icon(Icons.add, size: 14),
          label: Text(tr('fp_equip_carryItem2'), style: const TextStyle(fontSize: 11)),
          onPressed: () => _pickCarriedItem(character, gear, carriedKeys),
        ),
      ));
    } else {
      // No carried items yet — show an add button
      items.add(const SizedBox(height: 8));
      items.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: TextButton.icon(
          style: TextButton.styleFrom(padding: const EdgeInsets.all(4)),
          icon: const Icon(Icons.add, size: 14),
          label: Text(tr('fp_equip_carryItem2'), style: const TextStyle(fontSize: 11)),
          onPressed: () => _pickCarriedItem(character, gear, carriedKeys),
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(tr('fp_equip_equipmentSlots'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: items,
          ),
        ),
      ],
    );
  }

  Widget _buildContainerContents(String containerName, List<String> contents) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...contents.map((item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(children: [
              const Icon(Icons.subdirectory_arrow_right, size: 12, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(child: Text(item,
                  style: const TextStyle(fontSize: 11, color: Colors.grey))),
            ]),
          )),
        ],
      ),
    );
  }

  Widget _buildSlotRow(dynamic character, String slot, String? equippedName,
      String? equippedKey, List<Map<String, dynamic>> gear) {
    final isOccupied = equippedName != null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(_slotName(slot),
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12,
                    color: Colors.grey.shade700)),
          ),
          Expanded(
            child: InkWell(
              // Tapping any slot opens a picker of all carried gear
              onTap: gear.isEmpty ? null : () => _pickItemForSlot(character, slot, gear),
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isOccupied
                        ? Colors.green.shade300
                        : gear.isEmpty ? Colors.grey.shade200 : Colors.grey.shade400,
                  ),
                  borderRadius: BorderRadius.circular(4),
                  color: isOccupied ? Colors.green.withOpacity(0.07) : null,
                ),
                child: Text(
                  equippedName ?? (gear.isEmpty ? '—' : tr('fp_equip_tapToEquipSlot')),
                  style: TextStyle(
                    fontSize: 12,
                    color: isOccupied ? Colors.black87 : Colors.grey.shade500,
                    fontStyle: isOccupied ? FontStyle.normal : FontStyle.italic,
                  ),
                ),
              ),
            ),
          ),
          if (isOccupied)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: InkWell(
                onTap: () => _unequipSlot(character, slot),
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 14, color: Colors.red),
                ),
              ),
            )
          else
            const SizedBox(width: 22),
        ],
      ),
    );
  }

  /// Tap an item → pick which slot to equip it to.
  Future<void> _pickSlotForItem(dynamic character, Map<String, dynamic> item,
      Map<String, String> equipped) async {
    final name = item['name'] as String? ?? tr('fp_inv_unknown');
    final key  = item['key']  as String? ?? '';

    // Look up item TYPE list from dataset to filter compatible slots
    final dataset = loadedDataSet.value;
    final itemTypes = <String>[];
    if (dataset != null) {
      try {
        final dsItem = dataset.equipment
            .where((e) => e.getKeyName() == key)
            .firstOrNull;
        if (dsItem != null) {
          final tl = dsItem.getSafeListFor(
              ListKey.getConstant<String>('TYPE')) as List?;
          if (tl != null) {
            for (final t in tl) { if (t is String) itemTypes.add(t.toLowerCase()); }
          }
        }
      } catch (_) {}
    }

    // Determine which slots are compatible based on _kSlotTypes
    bool slotCompatible(String slot) {
      if (itemTypes.isEmpty) return true; // unknown type — show all
      final allowed = _kSlotTypes[slot];
      if (allowed == null) return false;
      return allowed.any((t) => itemTypes.contains(t.toLowerCase()));
    }

    final compatibleSlots = _kSlots.where(slotCompatible).toList();
    final offerSlots = compatibleSlots.isEmpty ? _kSlots.toList() : compatibleSlots;

    // Offer compatible slots; mark occupied ones
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(tr('fp_equip_equip0To', [name]), style: const TextStyle(fontSize: 15)),
        children: [
          ...offerSlots.map((slot) {
            final occupant = equipped[slot];
            final isSelf = occupant == key;
            final isFull = occupant != null && !isSelf;
            return SimpleDialogOption(
              onPressed: isFull ? null : () => Navigator.pop(context, slot),
              child: Row(children: [
                Expanded(child: Text(_slotName(slot),
                    style: TextStyle(fontSize: 13,
                        color: isFull ? Colors.grey : null))),
                if (isSelf)
                  Text(tr('fp_equip_equipped'),
                      style: const TextStyle(fontSize: 11, color: Colors.green)),
                if (isFull && !isSelf)
                  Text('($occupant)',
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ]),
            );
          }),
          if (equipped.values.contains(key))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, '__unequip__'),
              child: Text(tr('fp_equip_unequip'),
                  style: const TextStyle(fontSize: 13, color: Colors.red)),
            ),
        ],
      ),
    );
    if (picked == null) return;
    if (picked == '__unequip__') {
      // Remove from body slot and move to carriedItems (FP-22: through the
      // facade, which rebuilds the bonuses).
      if (character is CharacterFacadeImpl) {
        character.unequipItem(key, carry: true);
        currentCharacter.notifyListeners();
        setState(() {});
      }
    } else {
      _equipToSlot(character, picked, item);
    }
  }

  Future<void> _pickItemForSlot(dynamic character, String slot,
      List<Map<String, dynamic>> gear) async {
    // Filter gear to items compatible with this slot via dataset TYPE lookup.
    final allowedTypes = _kSlotTypes[slot];
    final dataset = loadedDataSet.value;

    List<Map<String, dynamic>> compatible;
    if (allowedTypes == null || allowedTypes.isEmpty || dataset == null) {
      compatible = gear;
    } else {
      final allowedLower = allowedTypes.map((t) => t.toLowerCase()).toSet();
      compatible = gear.where((item) {
        final key      = item['key']      as String? ?? '';
        final baseItem = item['baseItem'] as String? ?? '';
        // Look up dataset item by key, then baseItem fallback.
        // Use a loop instead of .firstOrNull because extensions aren't
        // visible at runtime when the iterable is typed as dynamic.
        final equipment = ((dataset as dynamic).equipment as List<dynamic>?) ?? <dynamic>[];
        dynamic dsItem = _findFirst(equipment, (e) => (e as dynamic).getKeyName() == key);
        dsItem ??= _findFirst(equipment, (e) => (e as dynamic).getKeyName() == baseItem);
        if (dsItem == null) return true; // unknown item — show anyway
        final types = <String>[];
        try {
          final tl = (dsItem as dynamic).getSafeListFor(
              ListKey.getConstant<dynamic>('TYPE')) as List?;
          if (tl != null) {
            for (final t in tl) { if (t is String) types.add(t.toLowerCase()); }
          }
        } catch (_) {}
        if (types.isEmpty) return true; // no type info — show anyway
        return types.any(allowedLower.contains);
      }).toList();
      // If nothing matched, fall back to full list so slot is never unusable.
      if (compatible.isEmpty) compatible = gear;
    }

    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(tr('fp_equip_equipTo0', [_slotName(slot)]), style: const TextStyle(fontSize: 15)),
        children: compatible.map((item) {
          final name = item['name'] as String? ?? tr('fp_inv_unknown');
          final qty  = item['qty']  as int?    ?? 1;
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, item),
            child: Row(children: [
              Expanded(child: Text(name, style: const TextStyle(fontSize: 13))),
              Text('×$qty', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          );
        }).toList(),
      ),
    );
    if (picked != null) _equipToSlot(character, slot, picked);
  }

  // ---- Footer: weight + load -----------------------------------------------

  Widget _buildFooter(dynamic character, List<Map<String, dynamic>> gear) {
    // The weight carried in the active equipment set (FP-45 review W1); for
    // another facade, every gear item at its quantity.
    double totalWeight = 0;
    if (character is CharacterFacadeImpl) {
      totalWeight = character.getCarriedWeight();
    } else {
      for (final item in gear) {
        final wt = (item['weight'] as num?)?.toDouble() ?? 0.0;
        final qty = (item['qty'] as num?)?.toInt() ?? 1;
        totalWeight += wt * qty;
      }
    }

    // Light/Medium/Heavy load thresholds for STR score (3.5e table, STR 10).
    // We use a simplified version; a real implementation would read STR score.
    int strScore = 10;
    try {
      // Try to read STR from character if possible
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final scores = data['statScores'] as Map?;
      if (scores != null) {
        final str = scores['STR'];
        if (str is num) strScore = str.toInt();
      }
    } catch (_) {}

    final light  = _lightLoad(strScore);
    final medium = _mediumLoad(strScore);
    final heavy  = _heavyLoad(strScore);

    String loadCategory;
    Color loadColor;
    if (totalWeight <= light) {
      loadCategory = tr('fp_equip_loadLight');
      loadColor = Colors.green.shade700;
    } else if (totalWeight <= medium) {
      loadCategory = tr('fp_equip_loadMedium');
      loadColor = Colors.orange.shade700;
    } else if (totalWeight <= heavy) {
      loadCategory = tr('fp_equip_loadHeavy');
      loadColor = Colors.red.shade700;
    } else {
      loadCategory = tr('fp_equip_loadOverloaded');
      loadColor = Colors.red.shade900;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Text(tr('fp_equip_totalWeight'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          Text(tr('fp_equip_0Lb', [totalWeight.toStringAsFixed(1)]),
              style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 16),
          Text('${tr('in_equipLoadLabel')} ',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          Text(loadCategory,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: loadColor)),
          const SizedBox(width: 12),
          Text(
            tr('fp_equip_light0LbMedium1', [light, medium, heavy]),
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  // ---- Encumbrance thresholds (3.5e table) ---------------------------------

  // 3.5e light load by STR: max carry = STR × 10 lb; thresholds are ×1/3 and ×2/3
  int _lightLoad(int str)  => (str * 10 / 3).floor();
  int _mediumLoad(int str) => (str * 10 * 2 / 3).floor();
  int _heavyLoad(int str)  => str * 10;

  // ---- Data helpers --------------------------------------------------------

  List<Map<String, dynamic>> _getGear(dynamic character) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final gear = data['gear'];
      if (gear is List) return gear.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  // equipped: slot → itemKey
  Map<String, String> _getEquipped(dynamic character) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final eq = data['equippedSlots'];
      if (eq is Map) return eq.cast<String, String>();
    } catch (_) {}
    return {};
  }

  // Extension methods (e.g. firstOrNull) are not visible at runtime on dynamic
  // values. Use this loop-based helper for any dynamic iterable lookup.
  static dynamic _findFirst(List<dynamic> list, bool Function(dynamic) test) {
    for (final item in list) { if (test(item)) return item; }
    return null;
  }

  String? _gearNameForKey(List<Map<String, dynamic>> gear, String key) {
    try {
      return gear.firstWhere((g) => g['key'] == key)['name'] as String?;
    } catch (_) {
      return key; // fall back to key if item not found in current gear list
    }
  }

  // FP-22: every change goes through the facade, which rebuilds the bonuses.
  void _equipToSlot(dynamic character, String slot, Map<String, dynamic> item) {
    if (character is! CharacterFacadeImpl) return;
    character.equipItem(slot, item['key'] as String? ?? '');
    currentCharacter.notifyListeners();
    setState(() {});
  }

  void _unequipSlot(dynamic character, String slot) {
    if (character is! CharacterFacadeImpl) return;
    character.unequipSlot(slot);
    currentCharacter.notifyListeners();
    setState(() {});
  }

  // ---- Carried items helpers -----------------------------------------------

  List<String> _getCarried(dynamic character) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final ci = data['carriedItems'];
      if (ci is List) return ci.cast<String>();
    } catch (_) {}
    return [];
  }

  void _uncarryItem(dynamic character, String key) {
    if (character is! CharacterFacadeImpl) return;
    character.uncarryItem(key);
    currentCharacter.notifyListeners();
    setState(() {});
  }

  Future<void> _pickCarriedItem(dynamic character,
      List<Map<String, dynamic>> gear, List<String> currentCarried) async {
    final carriedSet = currentCarried.toSet();
    final available = gear.where((g) {
      final k = g['key'] as String? ?? '';
      return k.isNotEmpty && !carriedSet.contains(k);
    }).toList();
    if (available.isEmpty) return;

    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(tr('fp_equip_carryItem'), style: const TextStyle(fontSize: 15)),
        children: available.map((item) {
          final name = item['name'] as String? ?? '';
          final qty  = item['qty']  as int?    ?? 1;
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, item),
            child: Row(children: [
              Expanded(child: Text(name, style: const TextStyle(fontSize: 13))),
              Text('×$qty', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          );
        }).toList(),
      ),
    );
    if (picked == null || character is! CharacterFacadeImpl) return;
    final key = picked['key'] as String? ?? '';
    if (key.isEmpty) return;
    character.carryItem(key);
    currentCharacter.notifyListeners();
    setState(() {});
  }
}
