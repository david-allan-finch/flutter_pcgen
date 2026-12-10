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

// Evaluation context passed to the FTL engine.
// Provides variable storage and the PCGen token API (pcstring/pcvar/pcboolean).

abstract class FtlContext {
  final Map<String, dynamic> vars = {};

  /// Evaluate a PCGen export string token (e.g. "NAME", "STAT.0.SCORE").
  String pcstring(String token);

  /// Evaluate a PCGen numeric variable (e.g. "STR", "COUNT[CLASSES]").
  double pcvar(String token);

  /// Evaluate a PCGen boolean (e.g. "WEAPON.0.ISRANGED").
  bool pcboolean(String token);

  /// Java EquipSetLoopDirective: run [body] once per top-level equipment set
  /// (parent id "0"), with that set made the one calculations use, then put
  /// the previous set back. Returns false when this context cannot switch
  /// sets; the engine then reports a STUB and runs [body] once, for the
  /// current set (FP-9).
  bool forEachEquipSet(void Function() body) => false;
}
