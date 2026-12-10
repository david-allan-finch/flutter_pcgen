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
// Translation of pcgen.facade.core.UIDelegate

import 'package:flutter_pcgen/src/facade/core/chooser_facade.dart';
import 'package:flutter_pcgen/src/facade/core/equipment_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/core/spell_builder_facade.dart';

enum CustomEquipResult { complete, cancelled }

abstract interface class UIDelegate {
  bool showWarningConfirm(String title, String message);
  void showWarningMessage(String title, String message);
  void showErrorMessage(String title, String message);
  void showInfoMessage(String title, String message);
  void showLevelUpInfo(dynamic character, int oldLevel);
  bool showGeneralChooser(ChooserFacade chooserFacade);
  CustomEquipResult showCustomEquipDialog(
      dynamic character, EquipmentBuilderFacade equipBuilder);
  bool showCustomSpellDialog(SpellBuilderFacade spellBuilderFacade);
}
