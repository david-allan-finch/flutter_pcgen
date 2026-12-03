// FP-10: EntityEncoder is an exact port of pcgen.io.EntityEncoder.
// Expected values follow Java's code (pcgen-java 798dca368e), including its
// StringTokenizer behaviour on broken input.

import 'package:flutter_pcgen/src/io/entity_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('encode maps every character Java maps', () {
    const cases = {
      '\n': '&nl;',
      '\r': '&cr;',
      '\f': '&lf;',
      ':': '&colon;',
      '|': '&pipe;',
      '[': '&lbracket;',
      ']': '&rbracket;',
      '&': '&amp;',
    };
    cases.forEach((plain, entity) {
      test('${entity.replaceAll('&', '')} both ways', () {
        expect(EntityEncoder.encode(plain), entity);
        expect(EntityEncoder.decode(entity), plain);
        expect(EntityEncoder.encode('a${plain}b'), 'a${entity}b');
        expect(EntityEncoder.decode('a${entity}b'), 'a${plain}b');
      });
    });
  });

  test('a sentence', () {
    const plain = 'Tom & Jerry: [1|2]\nend';
    const coded = 'Tom &amp; Jerry&colon; &lbracket;1&pipe;2&rbracket;&nl;end';
    expect(EntityEncoder.encode(plain), coded);
    expect(EntityEncoder.decode(coded), plain);
  });

  test('backslash is a delimiter with no entity: kept', () {
    expect(EntityEncoder.encode(r'C:\pcgen\x'), r'C&colon;\pcgen\x');
    expect(EntityEncoder.decode(r'C&colon;\pcgen\x'), r'C:\pcgen\x');
  });

  test('null and empty', () {
    expect(EntityEncoder.encode(null), '');
    expect(EntityEncoder.encode(''), '');
    expect(EntityEncoder.encodeLight(null), '');
    expect(EntityEncoder.decode(''), '');
  });

  test('encodeLight maps only newline, cr, lf, pipe and ampersand', () {
    expect(EntityEncoder.encodeLight('a:b|c[d]&\n\r\f'), 'a:b&pipe;c[d]&amp;&nl;&cr;&lf;');
  });

  test('characters outside the map are untouched, including non-ASCII', () {
    const s = 'Élan, Brünhilde; 50% (x) {y} "z" é';
    expect(EntityEncoder.encode(s), s);
    expect(EntityEncoder.decode(s), s);
  });

  test('an entity-like text is itself encoded', () {
    expect(EntityEncoder.encode('&nl;'), '&amp;nl;');
    expect(EntityEncoder.decode('&amp;nl;'), '&nl;');
  });

  group('decode of broken input, as Java does it', () {
    // tokens are split on & and ; (each returned), no empty tokens
    test('lone ampersand', () => expect(EntityEncoder.decode('&'), '&'));
    test('ampersand then one token', () => expect(EntityEncoder.decode('a&b'), 'a&b'));
    test('unterminated entity', () => expect(EntityEncoder.decode('&amp'), '&amp'));
    test('unknown entity kept', () => expect(EntityEncoder.decode('&foo;'), '&foo;'));
    test('double ampersand swallows the next entity', () {
      // "&" + "&" + "amp" is not an entity, so it is kept; then ";" follows.
      expect(EntityEncoder.decode('&&amp;'), '&&amp;');
    });
    test('ampersand then two semicolons', () => expect(EntityEncoder.decode('&;;'), '&;;'));
    test('semicolons alone', () => expect(EntityEncoder.decode('x;y;'), 'x;y;'));
    test('raw colon and pipe are left alone', () => expect(EntityEncoder.decode('a:b|c'), 'a:b|c'));
  });

  test('round trip of every printable ASCII character and the control ones', () {
    final s = String.fromCharCodes([for (var c = 1; c < 127; c++) c]);
    expect(EntityEncoder.decode(EntityEncoder.encode(s)), s);
    expect(EntityEncoder.decode(EntityEncoder.encodeLight(s)), s);
  });
}
