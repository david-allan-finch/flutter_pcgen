// FP-87: combat numbers. Step 1: PREEQUIPPRIMARY, PREEQUIPSECONDARY,
// PREEQUIPBOTH and PREEQUIPTWOWEAPON as Java's PreEquippedTester (they all
// passed before, so 3.5e's two-weapon -1 to hit was always given).
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ctx implements PrereqContext {
  _Ctx(this.at);
  final Map<String, List<EquippedWeapon>>? at;
  @override
  List<EquippedWeapon>? weaponsAt(String location) => at == null ? null : (at![location] ?? const []);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

EquippedWeapon _w(String name, String base, List<String> types) => (name: name, baseItem: base, types: types);

bool _pre(String token, _Ctx ctx) => ParsedPrereq.parse(token)!.evaluate(ctx);

void main() {
  final spear = _w('Shortspear', 'Shortspear', ['Weapon', 'Melee', 'Simple', 'Piercing']);
  final bow = _w('+1 Longbow', 'Longbow', ['Weapon', 'Ranged', 'Martial']);

  test('PREEQUIPBOTH and PREEQUIPSECONDARY look only at their own location', () {
    final primaryOnly = _Ctx({'PRIMARY': [spear]});
    expect(_pre('PREEQUIPBOTH:1,TYPE=Melee', primaryOnly), isFalse);
    expect(_pre('PREEQUIPSECONDARY:1,TYPE=Melee', primaryOnly), isFalse);
    expect(_pre('PREEQUIPPRIMARY:1,TYPE=Melee', primaryOnly), isTrue);
    expect(_pre('PREMULT:1,[PREEQUIPBOTH:1,TYPE=Melee],[PREEQUIPSECONDARY:1,TYPE=Melee]', primaryOnly), isFalse,
        reason: "3.5e's two-weapon -1 line, on 35e_Quasvin");
    expect(_pre('PREEQUIPBOTH:1,TYPE=Melee', _Ctx({'BOTH': [spear]})), isTrue);
    expect(_pre('PREEQUIPSECONDARY:1,TYPE=Melee', _Ctx({'SECONDARY': [spear]})), isTrue);
    expect(_pre('PREEQUIPTWOWEAPON:1,TYPE=Melee', _Ctx({'TWO_HANDS': [spear]})), isTrue);
  });

  test('an item is TYPE= (every type), BASEITEM=, a name, or a name with %', () {
    final both = _Ctx({'BOTH': [bow]});
    expect(_pre('PREEQUIPBOTH:1,TYPE=Ranged.Martial', both), isTrue);
    expect(_pre('PREEQUIPBOTH:1,TYPE=Ranged.Simple', both), isFalse, reason: 'all the types are needed');
    expect(_pre('PREEQUIPBOTH:1,TYPE=Melee', both), isFalse);
    expect(_pre('PREEQUIPBOTH:1,BASEITEM=Longbow', both), isTrue);
    expect(_pre('PREEQUIPBOTH:1,Longbow', both), isFalse, reason: 'the name is "+1 Longbow"');
    expect(_pre('PREEQUIPBOTH:1,+1 long%', both), isTrue);
    expect(_pre('PREEQUIPBOTH:2,TYPE=Ranged,BASEITEM=Longbow', both), isTrue);
    expect(_pre('PREEQUIPBOTH:2,TYPE=Ranged,BASEITEM=Shortspear', both), isFalse);
    expect(_pre('!PREEQUIPBOTH:1,TYPE=Ranged', both), isFalse);
  });

  test('a context that does not know the equipment passes them, as before', () {
    expect(_pre('PREEQUIPBOTH:1,TYPE=Melee', _Ctx(null)), isTrue);
  });
}
