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
// Translation of pcgen.rules.context.RuntimeObjectContext

import 'package:flutter_pcgen/src/rules/context/object_commit_strategy.dart';

// stub: AbstractObjectContext and ConsolidatedObjectCommitStrategy not yet translated
abstract class AbstractObjectContext {
  ObjectCommitStrategy getCommitStrategy();
}

// stub: full implementation deferred (ConsolidatedObjectCommitStrategy not translated)
class ConsolidatedObjectCommitStrategy implements ObjectCommitStrategy {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString()); // stub
}

class RuntimeObjectContext extends AbstractObjectContext {
  final ConsolidatedObjectCommitStrategy commit =
      ConsolidatedObjectCommitStrategy();

  @override
  ObjectCommitStrategy getCommitStrategy() => commit;
}
