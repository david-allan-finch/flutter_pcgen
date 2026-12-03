// FP-22: an equipment modifier (EQMOD) line, loaded as Equipment.
//
// The port loads EQMOD files with the Equipment loader. Its reference
// context keys objects by runtime type and name, so an EQMOD and an item of
// the same name (the "Leather" base material and Leather armour) took the
// same slot, and the EQMOD replaced the item: Leather armour gave no AC.
// Java keeps them apart (EquipmentModifier is its own class); this subtype
// does the same here, and everything else still sees an Equipment.

import 'package:flutter_pcgen/src/core/equipment.dart';

/// An EQMOD line: an [Equipment] kept apart from items of the same name.
class EqModEquipment extends Equipment {}
