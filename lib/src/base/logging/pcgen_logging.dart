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

import 'package:logging/logging.dart';
import 'package:flutter_pcgen/src/base/logging/severity.dart';

class PCGenLogging {
  static final Logger _logger = Logger('PCGen');

  /// Java's PCGenLogLevel.LST_ERROR ("LSTERROR", 950): above WARNING (900),
  /// below SEVERE (1000). Used for data (LST) errors, as Java's
  /// Logging.log(Logging.LST_ERROR, ...).
  static const Level lstErrorLevel = Level('LSTERROR', 950);

  PCGenLogging._();

  static void log(Severity severity, String message, [Object? error]) {
    switch (severity) {
      case Severity.trace:
      case Severity.debug:
        _logger.fine(message);
      case Severity.info:
        _logger.info(message);
      case Severity.warning:
        _logger.warning(message);
      case Severity.error:
      case Severity.lsevere:
        _logger.severe(message, error);
    }
  }

  static void errorPrint(String message, [Object? error]) =>
      _logger.severe(message, error);

  static void warningPrint(String message) => _logger.warning(message);

  /// Logs a data error at [lstErrorLevel], as Java's
  /// Logging.log(Logging.LST_ERROR, message).
  static void lstError(String message) => _logger.log(lstErrorLevel, message);

  static void infoPrint(String message) => _logger.info(message);

  static bool isDebugEnabled() =>
      _logger.isLoggable(Level.FINE);
}
