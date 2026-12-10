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
// Translation of pcgen.gui2.tabs.DomainInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';

class DomainInfoTab extends StatefulWidget {
  const DomainInfoTab({super.key});

  @override
  State<DomainInfoTab> createState() => DomainInfoTabState();
}

class DomainInfoTabState extends State<DomainInfoTab> {
  dynamic _character;
  Deity? _selectedDeity;
  final TextEditingController _search = TextEditingController();

  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DataSet?>(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        return ValueListenableBuilder(
          valueListenable: currentCharacter,
          builder: (context, character, _) {
            final deities = dataset?.deities ?? const <Deity>[];
            final domains = dataset?.domains ?? const <Domain>[];
            return _buildContent(character, deities, domains);
          },
        );
      },
    );
  }

  static bool _hasDataDefault(List<Deity> deities) {
    final def = (loadedDataSet.value?.defaultDeityKey ?? '').toUpperCase();
    return def.isNotEmpty && deities.any((d) => d.getKeyName().toUpperCase() == def);
  }

  Widget _buildContent(dynamic character, List<Deity> deities, List<Domain> domains) {
    final selectedDomainKeys = character != null ? _getDomainKeys(character) : const <String>[];
    final query = _search.text.trim().toLowerCase();
    // FP-146: Java's list (CharacterFacadeImpl.buildAvailableDomainsList):
    // the deity's domains, the classes' DOMAIN and ADDDOMAINS, and the
    // character's own; not every domain in the data. The facade decides.
    final available = character is CharacterFacadeImpl
        ? character.availableDomains()
        : const <({Domain domain, List<ParsedPrereq> prereqs})>[];
    final qualified = <Domain, bool>{
      for (final e in available) e.domain: (character as CharacterFacadeImpl).isDomainQualified(e),
    };
    final listed = [for (final e in available) e.domain];
    final filtered = query.isEmpty
        ? listed
        : listed.where((d) => d.getDisplayName().toLowerCase().contains(query)).toList();
    final remaining = character is CharacterFacadeImpl ? character.remainingDomains() : 0;

    // Current deity key
    String deityKey = '';
    try { deityKey = (character as dynamic).getDeityKey() as String? ?? ''; } catch (_) {}
    // FP-156 D3: the deity Java shows: the character's, else the DEITY
    // channel's default (None), also for a file's deity not in the sources.
    if (character is CharacterFacade) {
      final eff = character.effectiveDeity();
      if (eff != null) deityKey = eff.getKeyName();
    }

    return Column(
      children: [
        // Deity selector
        if (deities.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Text(tr('in_domDeityLabel'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    // Guard: set to null if the key isn't found in the list
                    value: deityKey.isEmpty ||
                            !deities.any((d) => d.getKeyName() == deityKey)
                        ? null
                        : deityKey,
                    hint: deityKey.isNotEmpty &&
                            !deities.any((d) => d.getKeyName() == deityKey)
                        ? Text(deityKey, overflow: TextOverflow.ellipsis)
                        : Text(tr('fp_dom_selectDeity')),
                    items: [
                      // FP-156 review N1: the port's own "(None)" only when
                      // the data has no DEITY default (Java lists the data's
                      // deities only; RSRD's default is the deity None).
                      if (!_hasDataDefault(deities))
                        DropdownMenuItem(value: '', child: Text(tr('fp_dom_none'))),
                      // FP-153 point 5: red when Java's LegalDeityFacet
                      // would not allow it.
                      ...deities.map((d) => DropdownMenuItem(
                            value: d.getKeyName(),
                            child: Text(d.getDisplayName(),
                                style: character is CharacterFacadeImpl && !character.canSelectDeity(d)
                                    ? const TextStyle(color: Colors.red)
                                    : null),
                          )),
                    ],
                    onChanged: character == null
                        ? null
                        : (v) {
                            final d = deities.where((x) => x.getKeyName() == v).firstOrNull;
                            if (character is CharacterFacadeImpl && d != null) {
                              // Java setDeity: only a deity canSelectDeity allows.
                              if (!character.selectDeity(d)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(tr('fp_dom_0CannotBeSelected', [d.getDisplayName()]))));
                              }
                            } else {
                              try { (character as dynamic).setDeityKey(v ?? ''); } catch (_) {}
                            }
                            currentCharacter.notifyListeners();
                            setState(() {});
                          },
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 1),
        // Domain search
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('fp_dom_filterDomains'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        // Domain list (left) + selected (right)
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text(tr('fp_dom_availableDomains0Remaining1', [filtered.length, remaining]),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(child: Text(tr('fp_dom_noDomainsAvailableDeityClass')))
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (context, i) {
                                final domain = filtered[i];
                                final isSelected = selectedDomainKeys.contains(domain.getKeyName());
                                return ListTile(
                                  dense: true,
                                  title: Text(domain.getDisplayName(),
                                      style: TextStyle(
                                          fontSize: 12,
                                          // Java: an unqualified domain is shown, and refused on add.
                                          color: qualified[domain] == false ? Colors.red : null)),
                                  tileColor: isSelected ? Colors.green.withOpacity(0.07) : null,
                                  trailing: isSelected
                                      ? const Icon(Icons.check_circle, color: Colors.green, size: 16)
                                      : null,
                                  onTap: character == null
                                      ? null
                                      : () {
                                          if (isSelected) {
                                            _removeDomain(character, domain.getKeyName());
                                          } else {
                                            _addDomain(character, domain.getKeyName());
                                          }
                                        },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text(tr('fp_dom_selectedDomains0', [selectedDomainKeys.length]),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                    Expanded(
                      child: selectedDomainKeys.isEmpty
                          ? Center(
                              child: Text(tr('fp_dom_noDomainsSelected'),
                                  style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)))
                          : ListView.builder(
                              itemCount: selectedDomainKeys.length,
                              itemBuilder: (context, i) {
                                final key = selectedDomainKeys[i];
                                final domain = domains
                                    .where((d) => d.getKeyName() == key)
                                    .firstOrNull;
                                // Domain spells from character data
                                Map<String, String> spellMap = {};
                                try {
                                  final data = (character as dynamic).toJson() as Map;
                                  final ds = (data['domainSpells'] as Map?)?[key];
                                  if (ds is Map) {
                                    spellMap = ds.map((k, v) => MapEntry(k.toString(), v.toString()));
                                  }
                                } catch (_) {}
                                return ExpansionTile(
                                  tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                                  title: Text(domain?.getDisplayName() ?? key,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                    if (character != null)
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline,
                                            size: 16, color: Colors.red),
                                        onPressed: () => _removeDomain(character, key),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    const Icon(Icons.expand_more, size: 16),
                                  ]),
                                  children: [
                                    Builder(builder: (_) {
                                      String? desc;
                                      try { desc = (domain as dynamic).getDescription() as String?; } catch (_) {}
                                      if (desc == null || desc.isEmpty) return const SizedBox.shrink();
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                        child: Text(desc,
                                            style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                                      );
                                    }),
                                    if (spellMap.isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 12, top: 4),
                                        child: Text(tr('fp_dom_domainSpells'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                      ),
                                      for (final e in (spellMap.entries.toList()
                                          ..sort((a, b) => (int.tryParse(a.key) ?? 0).compareTo(int.tryParse(b.key) ?? 0))))
                                        Padding(
                                          padding: const EdgeInsets.only(left: 16, bottom: 2),
                                          child: Text('${e.key}: ${e.value}',
                                              style: const TextStyle(fontSize: 11)),
                                        ),
                                    ],
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<String> _getDomainKeys(dynamic character) {
    try { return (character as dynamic).getSelectedDomainKeys() as List<String>? ?? []; }
    catch (_) { return []; }
  }

  /// FP-146: Java CharacterFacadeImpl.addDomain: refused (with Java's
  /// message) when not qualified or no slot is left.
  void _addDomain(dynamic character, String key) {
    if (character is! CharacterFacadeImpl) return;
    final err = character.chooseDomain(key);
    if (err != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    currentCharacter.notifyListeners();
    setState(() {});
  }

  void _removeDomain(dynamic character, String key) {
    // FP-156 D2: Java removeDomain (the list keeps the domain, unticked).
    try { (character as dynamic).removeChosenDomain(key); currentCharacter.notifyListeners(); setState(() {}); }
    catch (_) {}
  }
}
