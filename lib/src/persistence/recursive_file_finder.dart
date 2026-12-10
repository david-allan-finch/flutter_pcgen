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
// Translation of pcgen.persistence.RecursiveFileFinder

import 'dart:io';

// Recursively searches a directory for .pcc files.
class RecursiveFileFinder {
  void findFiles(Directory aDirectory, List<String> campaignFiles) {
    if (!aDirectory.existsSync()) return;
    _findFiles(aDirectory, campaignFiles);
  }

  void _findFiles(Directory aDirectory, List<String> campaignFiles) {
    for (final entity in aDirectory.listSync()) {
      if (entity is Directory) {
        _findFiles(entity, campaignFiles);
      } else if (entity is File &&
          entity.path.toLowerCase().endsWith('.pcc')) {
        campaignFiles.add(entity.uri.toString());
      }
    }
  }
}
