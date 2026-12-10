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

// A report-only hook: loaders call [LoadDropReport.drop] for data they read
// but do not use, so the compatibility check (test/compat) can count it per
// source. The app never sets a listener, so a call does nothing. It does not
// change what is loaded or how.

/// Called with a kind (e.g. 'KIT token') and a detail (e.g. the token name).
typedef LoadDropListener = void Function(String kind, String detail);

class LoadDropReport {
  LoadDropReport._();

  /// Set only by the compatibility check; null in the app.
  static LoadDropListener? listener;

  static void drop(String kind, String detail) => listener?.call(kind, detail);

  /// Set only by the compatibility check: things the loaders made that Java
  /// also makes (e.g. '.COPY made'), counted apart from the drops.
  static LoadDropListener? madeListener;

  static void made(String kind, String detail) => madeListener?.call(kind, detail);
}

/// The token name of a `NAME:value` field, for a drop report.
String dropTokenName(String field) {
  final i = field.indexOf(':');
  return (i < 0 ? field : field.substring(0, i)).trim();
}
