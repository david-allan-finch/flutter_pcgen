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
// Translation of pcgen.persistence.lst.URIEntry

import 'package:flutter_pcgen/src/persistence/lst/uri_factory.dart';

/// Associates a URI (or deferred URIFactory) with a campaign name.
class UriEntry {
  final String campaignName;
  final UriFactory? _uriFactory;
  Uri? _uri;

  UriEntry.direct(this.campaignName, Uri uri)
      : _uriFactory = null,
        _uri = uri;

  UriEntry._factory(this.campaignName, this._uriFactory);

  /// Lazily resolves the URI from the factory on first access.
  Uri get uri {
    if (_uri != null) return _uri!;
    _uri = _uriFactory!.resolve();
    return _uri!;
  }

  String getCampaignName() => campaignName;

  /// Returns the URI (may trigger lazy resolution).
  Uri getUri() => uri;
}
