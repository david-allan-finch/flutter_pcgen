// Copyright 2003 (C) David Hibbs <sage_sam@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.URIFactory

import 'dart:io';

/// Constructs a URI from a root URI and an offset string, following PCGen's
/// resolution rules (absolute paths, relative paths, and special @-prefixes
/// for data/vendor/homebrew directories).
class UriFactory {
  static final Uri failedUri = Uri.file('/FAIL');

  final Uri rootUri;
  final String offset;

  UriFactory(this.rootUri, this.offset);

  Uri getRootUri() => rootUri;
  String getOffset() => offset;

  /// Resolves the URI from [rootUri] and [offset].
  Uri resolve() {
    try {
      if (offset.startsWith('@')) {
        // Special prefix resolution (data/, vendor/, homebrew/ etc.)
        // TODO: implement PCGenSettings path resolution
        return failedUri;
      }
      final offsetUri = Uri.parse(offset);
      if (offsetUri.isAbsolute) return offsetUri;
      return rootUri.resolve(offset);
    } catch (_) {
      return failedUri;
    }
  }

  @override
  String toString() => '$rootUri + $offset';
}
