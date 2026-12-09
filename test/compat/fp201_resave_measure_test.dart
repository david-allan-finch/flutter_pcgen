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
}
