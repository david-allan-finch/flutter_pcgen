// Copyright (c) 2009 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.gui2.converter.DefaultTokenProcessor

import 'package:flutter_pcgen/src/gui2/converter/event/token_process_event.dart';
import 'package:flutter_pcgen/src/gui2/converter/event/token_processor.dart';

/// The default [TokenProcessor] used when no specialist plugin handles a token.
/// Delegates to the load context to parse and re-unparse the token, producing
/// the canonical representation in the output buffer.
class DefaultTokenProcessor implements TokenProcessor {
  @override
  String? process(TokenProcessEvent tpe) {
    final context = tpe.getContext();
    final obj = tpe.getPrimary();

    final bool processed =
        context.processToken(obj, tpe.getKey(), tpe.getValue());
    if (processed) {
      context.commit();
    } else {
      context.rollback();
      context.replayParsedMessages();
    }
    context.clearParseMessages();

    final List<String>? output =
        (context.unparse(obj) as Iterable?)?.cast<String>().toList();
    if (output == null || output.isEmpty) {
      return 'Unable to unparse: ${tpe.getKey()}:${tpe.getValue()}';
    }

    bool needTab = false;
    for (final s in output) {
      if (needTab) {
        tpe.appendChar('\t');
      }
      needTab = true;
      tpe.appendString(s);
    }
    tpe.consume();
    return null;
  }
}
