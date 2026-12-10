// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.SourceLoader

/// Parses SOURCE token lines from LST files, committing each token to the
/// load context via addStatefulToken.
class SourceLoader {
  SourceLoader._();

  static void parseLine(dynamic context, String lstLine, Uri sourceFile) {
    final tokens = lstLine.split('\t');
    for (final col in tokens) {
      final colString = col.trim();
      if (colString.isEmpty) continue;
      final ok = context.addStatefulToken(colString);
      if (ok) {
        context.commit();
      } else {
        context.rollback();
      }
    }
  }
}
