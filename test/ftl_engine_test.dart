// FP-9: FreeMarker directives and white-space rules used by PCGen's sheets.
import 'dart:io';

import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_context.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_whitespace.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Ctx extends FtlContext {
  _Ctx([this.tokens = const {}]);
  final Map<String, String> tokens;
  final List<String> asked = [];
  int sets = 0; // > 0: forEachEquipSet runs the body this many times
  @override
  String pcstring(String token) {
    asked.add(token);
    return tokens[token] ?? '';
  }

  @override
  double pcvar(String token) => double.tryParse(tokens[token] ?? '') ?? 0;
  @override
  bool pcboolean(String token) => tokens[token] == 'true';
  @override
  bool forEachEquipSet(void Function() body) {
    if (sets == 0) return false;
    for (var i = 0; i < sets; i++) {
      vars['set'] = i;
      body();
    }
    return true;
  }
}

void main() {
  late FtlEngine engine;
  setUp(() => engine = FtlEngine());
  String render(String t, [FtlContext? c]) => engine.render(t, c ?? _Ctx());

  group('white-space rules', () {
    test('a line holding only tags leaves nothing', () {
      expect(render('a\n  <#if true>\nb\n  </#if>\nc\n'), 'a\nb\nc\n');
    });
    test('#t, #lt, #rt trim their own line; #nt keeps it', () {
      expect(applyFtlWhitespace('  x  <#t>\ny\n'), 'xy\n');
      expect(applyFtlWhitespace('  x  <#lt>\ny\n'), 'x  \ny\n');
      expect(applyFtlWhitespace('  x  <#rt>\ny\n'), '  xy\n');
      expect(applyFtlWhitespace('  <#if a><#nt>\n'), '  <#if a>\n');
    });
    test('strip_whitespace=false turns stripping off', () {
      expect(applyFtlWhitespace('<#ftl strip_whitespace=false>\n <#if a>\n'),
          '<#ftl strip_whitespace=false>\n <#if a>\n');
    });
    test('a > inside brackets or quotes does not end a tag', () {
      expect(render('<#if (2 > 1)>yes</#if><#if "a>b"?contains(">")>q</#if>'), 'yesq');
    });
  });

  group('PCGen directives (Java FreeMarkerExportHandler)', () {
    test('<@pcstring tag=.../> writes the token', () {
      final c = _Ctx({'NAME': 'Tordek'});
      expect(render('[<@pcstring tag="NAME"/>]', c), '[Tordek]');
      expect(c.asked, ['NAME']);
    });
    test('<@pcstring> with the tag from an expression', () {
      final c = _Ctx({'STAT.2.SCORE': '14'});
      expect(render('<#assign i = 2><@pcstring tag="STAT.\${i}.SCORE"/>', c), '14');
    });
    test('<@pcstring> without a tag is a STUB, not silence', () {
      expect(render('<@pcstring/>'), '');
      expect(engine.stubs.single, contains('single tag parameter'));
    });
    test('<@loop> counts from..to by step, with has_next', () {
      expect(render('<@loop from=1 to=4 ; i, more>\${i}<#if more>,</#if></@loop>'), '1,2,3,4');
      expect(render('<@loop from=6 to=0 step=-3 ; i>\${i} </@loop>'), '6 3 0 ');
      expect(render('<@loop to=2 ; i>\${i}</@loop>'), '012');
      expect(render('<@loop from=3 to=2 ; i>\${i}</@loop>'), '');
      expect(engine.stubs, isEmpty);
    });
    test('<@loop> takes numbers from pcvar and strings', () {
      final c = _Ctx({'COUNT[SKILLS]': '3'});
      expect(render('<@loop from=0 to=pcvar("COUNT[SKILLS]")-1 ; i>\${i}</@loop>', c), '012');
      expect(render('<@loop from="1" to="2" ; i>\${i}</@loop>'), '12');
    });
    test('<@loop> errors are STUBs', () {
      render('<@loop from=1 ; i>x</@loop>');
      expect(engine.stubs.single, contains('"to"'));
      render('<@loop to=3 step=0 ; i>x</@loop>');
      expect(engine.stubs.single, contains('must not be 0'));
      render('<@loop to="abc" ; i>x</@loop>');
      expect(engine.stubs.single, contains('must be a number'));
    });
    test('<@equipsetloop> runs the body per set when the context can', () {
      final c = _Ctx()..sets = 2;
      expect(render('<@equipsetloop>[\${set}]</@equipsetloop>', c), '[0][1]');
      expect(engine.stubs, isEmpty);
    });
    test('<@equipsetloop> without set switching: once, with a STUB', () {
      expect(render('<@equipsetloop>x</@equipsetloop>'), 'x');
      expect(engine.stubs.single, contains('equipsetloop'));
    });
    test('pchasvar() and pcboolean()', () {
      final c = _Ctx({'HASVAR.Foo': 'true', 'X': 'true'});
      expect(render('<#if pchasvar("Foo")>a</#if><#if pcboolean("X")>b</#if><#if pchasvar("Bar")>c</#if>', c), 'ab');
    });
  });

  group('macros', () {
    test('parameters with defaults, by name or position', () {
      const t = '<#macro box title kind="plain">{\${title}/\${kind}}</#macro>';
      expect(render('$t<@box title="A"/><@box title="B" kind="bold"/><@box "C" "x"/>'),
          '{A/plain}{B/bold}{C/x}');
    });
    test('#nested writes the caller body; parameters do not leak', () {
      const t = '<#macro wrap x><b>\${x}<#nested></b></#macro>';
      final c = _Ctx();
      expect(render('$t<#assign x = "out"><@wrap x="in">!</@wrap>\${x}', c), '<b>in!</b>out');
      expect(render('$t<@wrap x=1>a</@>', c), '<b>1a</b>');
    });
    test('#local stays inside the call', () {
      expect(render('<#macro m><#local v = 5>\${v}</#macro><@m/><#if v??>leak<#else>ok</#if>'), '5ok');
    });
    test('a macro defined after its use still works', () {
      expect(render('<@late/><#macro late>L</#macro>'), 'L');
    });
    test('an unknown macro or parameter is a STUB', () {
      render('<@nope/>');
      expect(engine.stubs.single, contains('<@nope> is not defined'));
      render('<#macro m a>\${a}</#macro><@m a=1 b=2/>');
      expect(engine.stubs.single, contains('no parameter "b"'));
      render('<#macro m a>x</#macro><@m/>');
      expect(engine.stubs.single, contains('missing parameter "a"'));
    });
  });

  group('lists and other directives', () {
    test('#list with #else, _index and _has_next', () {
      expect(render('<#list ["a","b"] as x>\${x_index}\${x}<#if x_has_next>,</#if><#else>none</#list>'),
          '0a,1b');
      expect(render('<#list [] as x>\${x}<#else>none</#list>'), 'none');
    });
    test('#if / #elseif / #else', () {
      String t(int n) => render('<#assign n = $n><#if n == 1>one<#elseif n == 2>two<#else>many</#if>');
      expect([t(1), t(2), t(3)], ['one', 'two', 'many']);
    });
    test('#noparse writes its content as it is', () {
      expect(render(r'<#noparse><#if x>${y}</#if></#noparse>'), r'<#if x>${y}</#if>');
    });
    test('#-- comments --, #ftl and #compress print nothing', () {
      expect(render('<#ftl encoding="UTF-8"><#compress>a<#-- c -->b</#compress>'), 'ab');
    });
    test('an unknown directive is a STUB', () {
      expect(render('a<#switch x>b'), 'ab');
      expect(engine.stubs.single, contains('<#switch>'));
    });
  });

  group('expressions', () {
    test('string escapes and raw strings', () {
      expect(render(r'${"a\"b\\c\nd"}'), 'a"b\\c\nd');
      expect(render(r'${r"a\nb${x}"}'), r'a\nb${x}');
      expect(render(r'<#assign n = "W">${"Hi ${n}!"}'), 'Hi W!');
    });
    test('a ? inside a string is not a built-in', () {
      expect(render(r'${"why?"}'), 'why?');
      expect(render(r'${"a?b"?upper_case}'), 'A?B');
    });
    test('built-ins', () {
      expect(render(r'${"hello big world"?capitalize}'), 'Hello Big World');
      expect(render(r'${"<a & b>"?xml}'), '&lt;a &amp; b&gt;');
      expect(render(r'${"12"?number + 1}'), '13');
      expect(render(r'${"a.b.c"?keep_before(".")}|${"a.b.c"?keep_after(".")}'), 'a|b.c');
      expect(render(r'${"a1b22"?replace("[0-9]+", "#", "r")}'), 'a#b#');
      expect(render(r'${"aXbX"?replace("X", "-", "f")}'), 'a-bX');
    });
    test('?matches needs the whole string', () {
      expect(render(r'<#if "abc"?matches("b")>y<#else>n</#if>'), 'n');
      expect(render(r'<#if "abc"?matches("a.c")>y<#else>n</#if>'), 'y');
      expect(render(r'${"x12"?matches("x(\\d+)")?groups[1]}'), '12');
    });
    test('?? and has_content', () {
      expect(render(r'<#if nothing??>a<#else>b</#if><#if ""?has_content>c<#else>d</#if>'), 'bd');
    });
    test('undefined values, unknown built-ins and functions are STUBs', () {
      expect(render(r'[${missing}]'), '[]');
      expect(engine.stubs.single, contains('undefined'));
      render(r'${"a"?frobnicate}');
      expect(engine.stubs.single, contains('?frobnicate'));
      render(r'${nofunc(1)}');
      expect(engine.stubs.single, contains('nofunc()'));
    });
    test('each STUB is reported once per render', () {
      render(r'${missing}${missing}<@nope/><@nope/>');
      expect(engine.stubs, hasLength(2));
    });
  });

  test('<@equipsetloop> with a real character: each set active in turn, '
      'then the active set is put back', () async {
    final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
        'P:/projects/personal/teamPersonal/wt/pcgen-java';
    final src = File(p.join(javaDir, 'code', 'testsuite', 'PCGfiles', '35e_Bard.pcg'));
    if (!src.existsSync()) return markTestSkipped('pcgen-java not found');
    final tmp = Directory.systemTemp.createTempSync('fp9_eqset_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final f = File(p.join(tmp.path, 'Bard.pcg'))..writeAsBytesSync(src.readAsBytesSync());
    final c = (await CharacterFileIO.load(f.path))!;
    c.addEquipmentSet('Second');
    final sets = c.getEquipmentSets();
    expect(sets.length, greaterThanOrEqualTo(2));
    final before = c.getEquippedItems();
    var notified = 0;
    c.addListener(() => notified++);
    final seen = <Object>[];
    final ctx = _SpyContext(PcgenTokenContext(c, null), () => seen.add(c.getEquippedItems()));
    expect(engine.render('<@equipsetloop>x<@pcstring tag="SPY"/></@equipsetloop>', ctx),
        'x' * sets.length);
    expect(engine.stubs, isEmpty);
    expect(seen, sets);
    expect(identical(c.getEquippedItems(), before), isTrue);
    expect(notified, 0, reason: 'an export must not notify the UI');
  });
}

/// Passes everything to [inner]; the token "SPY" calls [onSpy] instead.
class _SpyContext extends FtlContext {
  _SpyContext(this.inner, this.onSpy);
  final PcgenTokenContext inner;
  final void Function() onSpy;
  @override
  String pcstring(String token) {
    if (token == 'SPY') {
      onSpy();
      return '';
    }
    return inner.pcstring(token);
  }

  @override
  double pcvar(String token) => inner.pcvar(token);
  @override
  bool pcboolean(String token) => inner.pcboolean(token);
  @override
  bool forEachEquipSet(void Function() body) => inner.forEachEquipSet(body);
}
