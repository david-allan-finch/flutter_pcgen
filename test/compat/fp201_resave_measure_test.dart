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

// FP-201 part 2: the helpers of the round trip's second measure, the port's
// re-save against Java 798's own re-save (testdata/java-resave/<set>/<path>).
// Not tagged compat: no data is loaded; a temp folder only.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('the sets: pcgfiles by default, a list in set order, all; an unknown name is refused', () {
    expect(roundTripSets(''), ['pcgfiles']);
    expect(roundTripSets('all'), ['pcgfiles', 'examples', 'companions', 'dragons-delve']);
    expect(roundTripSets(' Dragons-Delve, pcgfiles '), ['pcgfiles', 'dragons-delve']);
    expect(() => roundTripSets('pcgfiles,bogus'), throwsArgumentError);
  });

  group('files and their Java re-saves', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('fp201_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    File put(String rel, [String text = 'X']) =>
        File('${tmp.path}/$rel')..createSync(recursive: true)..writeAsStringSync(text);

    test('the .pcg files of a set, by their path in it, any case, sorted', () {
      put('orig/b/Two.pcg');
      put('orig/one.PCG');
      put('orig/notes.txt');
      expect(pcgFilesIn('${tmp.path}/orig'), ['b/Two.pcg', 'one.PCG']);
      expect(pcgFilesIn('${tmp.path}/none'), isEmpty);
    });

    test('a re-save is looked up by set and path; none is null', () {
      put('resave/examples/b/Two.pcg');
      final dir = '${tmp.path}/resave';
      expect(javaResaveFor('examples', 'b/Two.pcg', dir), isNotNull);
      expect(javaResaveFor('examples', 'one.PCG', dir), isNull);
      expect(javaResaveFor('companions', 'b/Two.pcg', dir), isNull, reason: 'another set');
    });
  });

  test("Dragon's Delve files (its set, companions/dd) are private", () {
    expect(isPrivateRoundTripFile('dragons-delve', 'x/y.pcg'), isTrue);
    expect(isPrivateRoundTripFile('companions', 'dd/Master/Pet.pcg'), isTrue);
    expect(isPrivateRoundTripFile('companions', 'examples/x032/Pet.pcg'), isFalse);
    expect(isPrivateRoundTripFile('examples', 'dd/a.pcg'), isFalse);
  });

  test("against Java's re-save: Java's lines the port has, in order, of Java's lines", () {
    expect(againstJavaResave(['A', 'B', 'C'], ['A', 'X', 'C', 'D']), (equal: 2, total: 4, portOnly: 1));
    expect(againstJavaResave(['C', 'A'], ['A', 'C']), (equal: 1, total: 2, portOnly: 1), reason: 'order counts');
    expect(againstJavaResave(['A', 'B', 'Z'], ['A', 'B']), (equal: 2, total: 2, portOnly: 1),
        reason: 'extra port lines do not lower the share; they are counted apart (R1 N1)');
    expect(againstJavaResave([], []), (equal: 0, total: 0, portOnly: 0));
    // R1 F1: a file the port could not load is 0 equal of all Java's lines.
    expect(againstJavaResave(null, ['A', 'B', 'C']), (equal: 0, total: 3, portOnly: 0));
  });

  // The blind check's gap: the measure itself, not only the helper. A file
  // with a Java re-save that the port cannot load (no portWrote) keeps all
  // Java's lines in its set's total, 0 of them equal.
  group('a set measured against its re-saves, with a file the port cannot load', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('fp201u_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test("the unloaded file's Java lines are in the total, none equal", () {
      final dir = '${tmp.path}/resave';
      File('$dir/examples/Good.pcg')
        ..createSync(recursive: true)
        ..writeAsStringSync('A\nB\nC\nD\n');
      File('$dir/examples/Bad.pcg')
        ..createSync(recursive: true)
        ..writeAsStringSync('A\nB\nC\n');
      ResaveMeasure measure(String rel) {
        final f = javaResaveFor('examples', rel, dir);
        return ResaveMeasure(f?.readAsLinesSync());
      }

      final good = measure('Good.pcg')..portWrote(['A', 'B', 'X', 'D', 'Y']);
      final bad = measure('Bad.pcg'); // the port's load failed: nothing written
      final none = measure('None.pcg'); // no Java re-save
      expect([bad.lines, bad.equal, bad.portOnly], [3, 0, 0]);
      expect(resaveSetTotals([
        (loaded: true, resave: good),
        (loaded: false, resave: bad),
        (loaded: true, resave: none),
      ]), {'withJavaResave': 2, 'loaded': 1, 'lines': 7, 'equal': 3, 'portOnly': 2},
          reason: 'Good 3 of 4 (2 port-only), Bad 0 of 3; None has no re-save and is not counted');
    });

    test('a file with no Java re-save counts nothing, written or not', () {
      final m = ResaveMeasure(null)..portWrote(['A']);
      expect([m.hasJavaResave, m.lines, m.equal, m.portOnly], [false, 0, 0, 0]);
    });
  });
}
