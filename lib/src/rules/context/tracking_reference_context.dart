// Copyright 2009 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.context.TrackingReferenceContext

import 'package:flutter_pcgen/src/base/util/double_key_map_to_list.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/reference/manufacturable_factory.dart';
import 'package:flutter_pcgen/src/cdom/reference/reference_manufacturer.dart';
import 'package:flutter_pcgen/src/cdom/reference/unconstructed_event.dart';
import 'package:flutter_pcgen/src/cdom/reference/unconstructed_listener.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_reference_context.dart';
import 'package:flutter_pcgen/src/rules/context/tracking_manufacturer.dart';

class TrackingReferenceContext extends RuntimeReferenceContext
    implements UnconstructedListener {
  // Weak-keyed map in Java; Dart has no built-in WeakHashMap, use regular map.
  // Key: CDOMReference, secondary key: URI (String), value list: token class names
  final DoubleKeyMapToList<CDOMReference<dynamic>, String, String> _track =
      DoubleKeyMapToList();

  final Set<ReferenceManufacturer<dynamic>> _listening = {};

  String? _sourceURI;

  TrackingReferenceContext._();

  @override
  ReferenceManufacturer<T> getManufacturer<T extends Loadable>(Type cl) {
    final mfg = super.getManufacturer<T>(cl);
    if (mfg is TrackingManufacturer<T>) {
      return mfg;
    }
    if (!_listening.contains(mfg)) {
      mfg.addUnconstructedListener(this);
      _listening.add(mfg);
    }
    return TrackingManufacturer<T>(this, mfg);
  }

  @override
  ReferenceManufacturer<T> getManufacturerFac<T extends Loadable>(
      ManufacturableFactory<T> factory) {
    final mfg = super.getManufacturerFac<T>(factory);
    if (mfg is TrackingManufacturer<T>) {
      return mfg;
    }
    if (!_listening.contains(mfg)) {
      mfg.addUnconstructedListener(this);
      _listening.add(mfg);
    }
    return TrackingManufacturer<T>(this, mfg);
  }

  @override
  void unconstructedReferenceFound(UnconstructedEvent e) {
    final ref = e.getReference();
    final uris = _track.getSecondaryKeySet(ref);
    // getSecondaryKeySet returns an empty set when absent; treat empty as absent
    if (uris.isEmpty) {
      // Shouldn't happen, but this is reporting, not critical, so be safe
      return;
    }
    for (final uri in uris) {
      final tokens = _track.getListFor(ref, uri);
      final tokenNames = <String>{};
      if (tokens != null) {
        for (final tok in tokens) {
          tokenNames.add(tok);
        }
      }
      // stub: Logging.errorPrint equivalent
      print('  Was used in $uri in tokens: $tokenNames');
    }
  }

  /// Walks the current call stack looking for a frame whose class name
  /// starts with "plugin.lsttokens".  In Dart there is no portable stack
  /// introspection, so we always return null and callers use "?" as the
  /// source label.
  String? _getSource() {
    // stub: Java uses Thread.currentThread().getStackTrace(); not available in Dart
    return null;
  }

  void trackReference(CDOMReference<dynamic> ref) {
    final src = _getSource() ?? '?';
    _track.addToListFor(ref, _sourceURI ?? '', src);
  }

  /// Expose source URI so trackReference can use it.
  void setTrackingSourceURI(String? uri) {
    _sourceURI = uri;
  }

  /// Return a new TrackingReferenceContext initialised as per AbstractReferenceContext.
  static TrackingReferenceContext createTrackingReferenceContext() {
    final context = TrackingReferenceContext._();
    context.initialize();
    return context;
  }
}
