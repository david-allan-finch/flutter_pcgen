// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.persistence.lst.CampaignOutput

import 'dart:io';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart' hide Campaign;

/// Utility class (no instances) that writes a Campaign back out to a .pcc file.
///
/// Used when saving a modified campaign to disk (e.g. after the editor modifies it).
final class CampaignOutput {
  CampaignOutput._();

  /// Writes [campaign] to its destination .pcc file.
  ///
  /// The destination path is derived from the campaign's DESTINATION StringKey
  /// relative to the PCC files directory.
  static Future<void> output(LoadContext context, Campaign campaign) async {
    // TODO: resolve destination path from ConfigurationSettings.getPccFilesDir()
    //       and campaign.getSafeString(StringKey.destination)
    // TODO: write COMMENT lines from campaign's comment list
    // TODO: call context.unparse(campaign) to get LST lines and write them
  }
}
