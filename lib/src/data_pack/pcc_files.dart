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

// FP-192b: which files a set's .pcc files name, resolved as Java resolves them.
//
// Java 798dca368e:
//  - CampaignSourceEntry.getNewCSE (150-180): the path is the value up to the
//    first '|' (the rest is INCLUDE/EXCLUDE or PRE tags).
//  - URIFactory.getNonNormalizedPathURI (144-240):
//      '@' -> the data folder (pccFilesPath);
//      '&' -> vendordata; '$' -> homebrewdata;
//      '*' -> homebrewdata if the file is there, else vendordata if there,
//             else data (176-190);
//      a ':' after the first character -> a URL (not a file);
//      a relative path starting with "data" -> the data folder (214-219,
//             Java's own "BUG" comment; followed, since it is what Java loads);
//      else relative to the .pcc's folder, '\' read as '/'.
//    A leading '/' after the prefix is dropped (trimLeadingFileSeparator).
//  - The campaign tokens that name files (plugin/lsttokens/campaign, every
//    token calling getNewCSE): [fileTokens]; LSTEXCLUDE takes several paths
//    split by '|' (LstexcludeToken:56); LICENSE:FILE=<path> (LicenseToken).
//
// The pack tool reads the paths from the pinned tree, so "exists" means
// "is a file at the pin".

import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// The campaign tokens whose value is one file (Java plugin/lsttokens/campaign).
/// FEAT is Java's deprecated CampaignFeatToken (unused at 798dca368e; kept
/// for newer data, FP-192b blind check).
const Set<String> fileTokens = {
  'ABILITY', 'ABILITYCATEGORY', 'ALIGNMENT', 'ARMORPROF', 'BIOSET', 'CLASS', //
  'COMPANIONMOD', 'COVER', 'DATACONTROL', 'DATATABLE', 'DEITY', 'DOMAIN', //
  'DYNAMIC', 'EQUIPMENT', 'EQUIPMOD', 'FEAT', 'GLOBALMODIFIER', 'KIT', 'LANGUAGE', //
  'LOGO', 'PCC', 'RACE', 'SAVE', 'SHIELDPROF', 'SIZE', 'SKILL', 'SPELL', //
  'STAT', 'TEMPLATE', 'VARIABLE', 'WEAPONPROF',
};

/// The repo folders Java's prefixes point at (a PCGen checkout's layout).
const String dataDir = 'data';
const String vendorDir = 'vendordata';
const String homebrewDir = 'homebrewdata';

/// One .pcc file read: the files it names (repo paths), its PCC includes,
/// whether it says ISOGL:YES, its LICENSE:FILE= files and whether it has
/// LICENSE text.
class PccInfo {
  final List<String> named = [];
  final List<String> includes = [];
  final List<String> urls = [];
  final List<String> licenceFiles = [];

  /// Named files that come alone, without their folder: LOGO and COVER
  /// images (FP-192b blind check: a publisher logo folder holds every
  /// publisher's logo).
  final List<String> single = [];
  bool ogl = false;
  bool licenceText = false;
}

class PccReader {
  PccReader(this.exists);

  /// Whether a repo path is a file at the pin.
  final bool Function(String path) exists;

  static String _trimLead(String s) => s.startsWith('/') || s.startsWith(r'\') ? s.substring(1) : s;

  static String _norm(String path) => p.posix.normalize(path.replaceAll(r'\', '/'));

  /// The repo path [value] names, read from the .pcc at [pccPath]; null for
  /// a URL or an empty value.
  String? resolve(String pccPath, String value) {
    if (value.isEmpty) return null;
    final c = value[0];
    String under(String dir) => _norm('$dir/${_trimLead(value.substring(1))}');
    if (c == '@') return under(dataDir);
    if (c == '&') return under(vendorDir);
    if (c == r'$') return under(homebrewDir);
    if (c == '*') {
      for (final dir in [homebrewDir, vendorDir]) {
        final path = under(dir);
        if (exists(path)) return path;
      }
      return under(dataDir);
    }
    if (value.indexOf(':') > 0) return null;
    final noLead = _trimLead(value);
    if (noLead.startsWith('data')) {
      return _norm('$dataDir/${noLead.length > 5 ? noLead.substring(5) : ''}');
    }
    return _norm('${p.posix.dirname(pccPath)}/$value');
  }

  /// Reads the .pcc at [pccPath] with the bytes [bytes] (UTF-8, or Latin-1
  /// when not valid UTF-8, as the loaders read).
  PccInfo read(String pccPath, Uint8List bytes) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = latin1.decode(bytes);
    }
    final info = PccInfo();
    for (var line in const LineSplitter().convert(text)) {
      line = line.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      for (final token in line.split('\t')) {
        final colon = token.indexOf(':');
        if (colon <= 0) continue;
        final name = token.substring(0, colon).trim();
        final value = token.substring(colon + 1).trim();
        if (name == 'ISOGL') {
          info.ogl = value.toUpperCase().startsWith('Y');
        } else if (name == 'LICENSE') {
          if (value.startsWith('FILE=')) {
            final f = resolve(pccPath, value.substring(5));
            if (f != null) {
              info.named.add(f);
              info.licenceFiles.add(f);
            }
          } else {
            info.licenceText = true;
          }
        } else if (name == 'LSTEXCLUDE') {
          for (final v in value.split('|')) {
            _add(info, pccPath, v.trim(), isPcc: false);
          }
        } else if (fileTokens.contains(name)) {
          final bar = value.indexOf('|');
          final path = bar < 0 ? value : value.substring(0, bar);
          if (path.startsWith('(')) continue; // Java: invalid, no file
          _add(info, pccPath, path, isPcc: name == 'PCC', single: name == 'LOGO' || name == 'COVER');
        }
      }
    }
    return info;
  }

  void _add(PccInfo info, String pccPath, String value, {required bool isPcc, bool single = false}) {
    if (value.isEmpty) return;
    final f = resolve(pccPath, value);
    if (f == null) {
      info.urls.add(value);
      return;
    }
    info.named.add(f);
    if (isPcc) info.includes.add(f);
    if (single) info.single.add(f);
  }
}
