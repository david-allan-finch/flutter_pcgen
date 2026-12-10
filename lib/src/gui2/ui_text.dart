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

// FP-175b: widget text from the LanguageBundle.
//
// Java's Swing and JavaFX screens read their text with
// LanguageBundle.getString / getFormattedString; the port's screens do the
// same through these two helpers. Texts that only the port shows use keys
// starting with `fp_` (assets/lang/port/<code>.json).

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/version.dart';

/// Java's Constants.APPLICATION_NAME: the program's name, never translated.
/// FP-207: the port's own name ([appDisplayName]), not Java's name PCGen.
const String applicationName = appDisplayName;

/// FP-207 R1: the frame title, the app's name and its version, as Java's
/// frame ends in `PCGen v<version>` (PCGenFrame.updateTitle 1347-1349). The
/// version is the app's own (version.dart), not Java's.
String get appTitle => tr('fp_frameTitle', [applicationName, kVersionString]);

/// The text of [key], formatted with [args] as Java's
/// LanguageBundle.getFormattedString (MessageFormat only when there are
/// arguments).
String tr(String key, [List<Object?> args = const []]) => LanguageBundle.getFormattedString(key, args);

/// A button's text: [key]'s text without JavaFX's mnemonic mark (the first
/// `_`), as Java's buttons show it.
String buttonText(String key) {
  final s = LanguageBundle.getString(key);
  final i = s.indexOf('_');
  return i < 0 ? s : s.replaceRange(i, i + 1, '');
}

/// [html] without its tags (`<html><p>Text</p></html>` -> `Text`): Java's
/// Swing labels render a bundle text's HTML; a Flutter Text shows it plain.
String plainText(String html) => html.replaceAll(RegExp(r'<[^>]*>'), '').trim();
