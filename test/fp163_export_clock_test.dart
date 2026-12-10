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

// FP-163: the DD save-and-reload pass saw one export line change by chance:
// EXPORT.TIME (local HH:mm) whenever a minute turned between the export
// before the save and the one after the reload. Now EXPORT.DATE and
// EXPORT.TIME are Java's ExportToken (LocalDate / LocalTime
// .now(Clock.systemUTC()).toString()), read from [exportClock], which a
// check that compares two exports pins. In memory only.
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => exportClock = DateTime.now);

  String token(String t) => PcgenTokenContext(CharacterFacadeImpl({'name': 'X'}), DataSet()).pcstring(t);

  test('EXPORT.DATE and EXPORT.TIME are UTC, as Java', () {
    // 23:59:30 at UTC-5 on 31 Dec is 04:59:30 UTC on 1 Jan.
    exportClock = () => DateTime.parse('2026-12-31T23:59:30-05:00');
    expect(token('EXPORT.DATE'), '2027-01-01');
    expect(token('EXPORT.TIME'), '04:59:30');
  });

  test('a local clock time is printed in UTC (Clock.systemUTC())', () {
    // Summer: here British Summer Time, an hour ahead of UTC. Where the zone
    // has no offset then, local and UTC text are the same and this checks
    // nothing more.
    final local = DateTime(2026, 7, 1, 12, 30);
    exportClock = () => local;
    final utc = local.toUtc();
    expect(token('EXPORT.TIME'), javaLocalTimeText(utc));
    expect(token('EXPORT.DATE'), javaLocalDateText(utc));
    if (local.timeZoneOffset != Duration.zero) expect(token('EXPORT.TIME'), isNot('12:30'));
  });

  test("LocalTime.toString's forms", () {
    DateTime u(int h, int m, [int s = 0, int ms = 0, int us = 0]) => DateTime.utc(2026, 1, 2, h, m, s, ms, us);
    expect(javaLocalTimeText(u(9, 5)), '09:05');
    expect(javaLocalTimeText(u(9, 5, 7)), '09:05:07');
    expect(javaLocalTimeText(u(9, 5, 0, 120)), '09:05:00.120');
    expect(javaLocalTimeText(u(9, 5, 7, 0, 5)), '09:05:07.000005');
    expect(javaLocalTimeText(u(9, 5, 7, 1, 500)), '09:05:07.001500');
    expect(javaLocalDateText(DateTime.utc(987, 3, 4)), '0987-03-04');
    expect(javaLocalDateText(DateTime.utc(12345, 3, 4)), '+12345-03-04');
  });

  test('a pinned clock gives the same text on every export (the reload check)', () {
    var t = DateTime.utc(2026, 12, 7, 2, 2, 59, 999);
    exportClock = () => t;
    final first = [token('EXPORT.DATE'), token('EXPORT.TIME')];
    t = t.add(const Duration(milliseconds: 2)); // the real clock turns a minute and a day...
    exportClock = () => DateTime.utc(2026, 12, 7, 2, 2, 59, 999); // ...a pinned one does not
    expect([token('EXPORT.DATE'), token('EXPORT.TIME')], first);
    exportClock = () => t;
    expect(token('EXPORT.TIME'), '02:03:00.001', reason: 'with the real clock the line changes, as in Java');
  });
}
