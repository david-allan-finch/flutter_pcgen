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

// FP-146: a domain reference with its PREs, as Java keeps class DOMAIN
// (QualifiedObject<CDOMSingleRef<Domain>> on ListKey.DOMAIN of the class
// or a class level), ADDDOMAINS (PCClass.ALLOWED_DOMAINS, an
// AssociatedPrereqObject per domain) and a deity's DOMAINS
// (Deity.DOMAINLIST). Before, each token's text was kept as a string that
// nothing read.
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// One domain entry: [key] (or [all] for a deity's DOMAINS:ALL), the class
/// level it is on (0: the class line; a deity's are 0), and its PREs.
class QualifiedDomain {
  final String key;
  final int level;
  final List<ParsedPrereq> prereqs;

  const QualifiedDomain(this.key, {this.level = 0, this.prereqs = const []});

  /// Java's CDOMAllReference: DOMAINS:ALL / ANY on a deity.
  static const String all = 'ALL';

  bool get isAll => key == all;

  /// The key with its PREs, as Java writes the entry back (name|PRE...).
  String get text => [key, for (final p in prereqs) '${p.negated ? '!' : ''}${p.type}:${p.raw}'].join('|');

  @override
  String toString() => text;
}

/// The result of reading one token: the entries to add, whether the
/// token cleared first (.CLEAR), the keys a .CLEAR.x takes out, and an
/// error (Java's ParseResult.Fail: nothing changes).
class DomainTokenResult {
  final List<QualifiedDomain> add;
  final bool clear;
  final List<String> clearKeys;
  final String? error;

  const DomainTokenResult({this.add = const [], this.clear = false, this.clearKeys = const [], this.error});

  const DomainTokenResult.fail(String this.error)
      : add = const [],
        clear = false,
        clearKeys = const [];
}

bool _isPre(String t) => RegExp(r'^!?PRE[A-Z]+:').hasMatch(t);

ParsedPrereq? _pre(String t) => _isPre(t) ? ParsedPrereq.parse(t) : null;

/// Java plugin.lsttokens.pcclass(.level).DomainToken: `name|name|PRExxx|...`.
/// .CLEAR only first, and no PREs with it; a PRE alone is refused; the
/// PREs apply to every name.
DomainTokenResult parseClassDomainToken(String value, int level) {
  final parts = value.split('|');
  if (parts.isEmpty || parts.first.isEmpty) return const DomainTokenResult.fail('empty');
  if (_isPre(parts.first)) return const DomainTokenResult.fail('Cannot have only PRExxx subtoken');
  var clear = false;
  final names = <String>[];
  var i = 0;
  for (; i < parts.length && !_isPre(parts[i]); i++) {
    final t = parts[i];
    if (t.isEmpty) return const DomainTokenResult.fail('empty name');
    if (t == '.CLEAR') {
      if (i != 0) return const DomainTokenResult.fail('.CLEAR was not the first list item');
      clear = true;
    } else {
      names.add(t);
    }
  }
  final pres = <ParsedPrereq>[];
  for (; i < parts.length; i++) {
    final p = _pre(parts[i]);
    if (p == null) return const DomainTokenResult.fail('Did you put domains after the PRExxx tags?');
    pres.add(p);
  }
  if (clear && pres.isNotEmpty) return const DomainTokenResult.fail('Cannot use PREREQs when using .CLEAR');
  return DomainTokenResult(
    clear: clear,
    add: [for (final n in names) QualifiedDomain(n, level: level, prereqs: pres)],
  );
}

/// Java AdddomainsToken: `a.b[PRExxx].c|PRExxx|...`: the names split at
/// '.', each with an optional bracketed PRE (deprecated), then trailing
/// PREs that apply to every name. No .CLEAR.
DomainTokenResult parseAddDomainsToken(String value, int level) {
  if (value.isEmpty || value.startsWith('|') || value.endsWith('|') || value.contains('||')) {
    return const DomainTokenResult.fail('illegal separator');
  }
  final parts = value.split('|');
  final entries = <(String, ParsedPrereq?)>[];
  for (final tok in parts.first.split('.')) {
    if (tok.isEmpty) return const DomainTokenResult.fail('empty name');
    final open = tok.indexOf('[');
    if (open < 0) {
      if (tok.contains(']')) return const DomainTokenResult.fail("must have '[' if it contains a PREREQ tag");
      entries.add((tok, null));
      continue;
    }
    if (tok.indexOf(']') != tok.length - 1) {
      return const DomainTokenResult.fail("must end with ']' if it contains a PREREQ tag");
    }
    final preText = tok.substring(open + 1, tok.length - 1);
    if (preText.isEmpty) return const DomainTokenResult.fail('empty prerequisite');
    final p = _pre(preText);
    if (p == null) return const DomainTokenResult.fail('invalid prerequisite');
    entries.add((tok.substring(0, open), p));
  }
  final trailing = <ParsedPrereq>[];
  for (final t in parts.skip(1)) {
    final p = _pre(t);
    if (p == null) return const DomainTokenResult.fail('invalid prerequisite');
    trailing.add(p);
  }
  return DomainTokenResult(add: [
    for (final (name, own) in entries)
      QualifiedDomain(name, level: level, prereqs: [?own, ...trailing]),
  ]);
}

/// Java plugin.lsttokens.deity.DomainsToken: `a,b,c|PRExxx|...`; ALL (or
/// ANY) is every domain and not with a name; .CLEAR first empties the
/// list; .CLEAR.x takes the x entry out (.CLEAR.ALL the ALL one); no PREs with a
/// clear; a PRE inside the comma list is refused.
DomainTokenResult parseDeityDomainsToken(String value) {
  final parts = value.split('|');
  var clear = false;
  var foundAll = false;
  var foundOther = false;
  final clearKeys = <String>[];
  final names = <String>[];
  final items = parts.first.split(',');
  for (var i = 0; i < items.length; i++) {
    final t = items[i].trim();
    if (t.isEmpty) continue;
    if (_isPre(t)) return const DomainTokenResult.fail('PRExxx was comma delimited');
    if (t == '.CLEAR') {
      if (i != 0) return const DomainTokenResult.fail('.CLEAR was not the first list item');
      clear = true;
    } else if (t.startsWith('.CLEAR.')) {
      final x = t.substring(7);
      clearKeys.add(x == 'ANY' ? QualifiedDomain.all : x);
    } else if (t == 'ALL' || t == 'ANY') {
      names.add(QualifiedDomain.all);
      foundAll = true;
    } else {
      names.add(t);
      foundOther = true;
    }
  }
  if (foundAll && foundOther) return const DomainTokenResult.fail('Contains ALL and a specific reference');
  final pres = <ParsedPrereq>[];
  for (final t in parts.skip(1)) {
    if (clear || clearKeys.isNotEmpty) {
      return const DomainTokenResult.fail('Cannot use PREREQs when using .CLEAR or .CLEAR.');
    }
    final p = _pre(t);
    if (p == null) return const DomainTokenResult.fail('Did you put items after the PRExxx tags?');
    pres.add(p);
  }
  return DomainTokenResult(
    clear: clear,
    clearKeys: clearKeys,
    add: [for (final n in names) QualifiedDomain(n, prereqs: pres)],
  );
}

/// FP-146: where the entries are kept (typed lists on the object).
final ListKey<QualifiedDomain> classDomainsKey = ListKey.getConstant<QualifiedDomain>('CLASS_DOMAINS');
final ListKey<QualifiedDomain> allowedDomainsKey = ListKey.getConstant<QualifiedDomain>('ALLOWED_DOMAINS');
final ListKey<QualifiedDomain> deityDomainsKey = ListKey.getConstant<QualifiedDomain>('DEITY_DOMAINS');

void _apply(CDOMObject obj, ListKey<QualifiedDomain> key, String token, String value, DomainTokenResult r,
    {int? clearLevel}) {
  if (r.error != null) {
    PCGenLogging.lstError('$token: ${r.error}: $value');
    return;
  }
  if (r.clear) {
    // A class line and each class level are their own object in Java; here
    // one list holds them, so .CLEAR takes out only [clearLevel]'s entries.
    final keep = [for (final d in obj.getSafeListFor(key)) if (clearLevel != null && d.level != clearLevel) d];
    obj.removeListFor(key);
    for (final d in keep) {
      obj.addToListFor(key, d);
    }
  }
  for (final x in r.clearKeys) {
    for (final d in [...obj.getSafeListFor(key)]) {
      if (d.key == x) obj.removeFromListFor(key, d);
    }
  }
  for (final d in r.add) {
    obj.addToListFor(key, d);
  }
}

/// DOMAIN on a class line (level 0) or a class level.
void applyClassDomainToken(CDOMObject cls, String value, int level) =>
    _apply(cls, classDomainsKey, 'DOMAIN', value, parseClassDomainToken(value, level), clearLevel: level);

/// ADDDOMAINS on a class line (level 0) or a class level.
void applyAddDomainsToken(CDOMObject cls, String value, int level) =>
    _apply(cls, allowedDomainsKey, 'ADDDOMAINS', value, parseAddDomainsToken(value, level));

/// DOMAINS on a deity.
void applyDeityDomainsToken(CDOMObject deity, String value) =>
    _apply(deity, deityDomainsKey, 'DOMAINS', value, parseDeityDomainsToken(value));
