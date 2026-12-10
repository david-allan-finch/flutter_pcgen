// Copyright 2011 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.core.InfoFactory

abstract interface class InfoFactory {
  String getLevelAdjustment(dynamic template);
  String getModifier(dynamic template);
  String getPreReqHTML(dynamic obj);
  double getCost(dynamic equipment);
  double getWeight(dynamic equipment);
  String getStatAdjustments(dynamic race);
  String getVision(dynamic race);
  String getFavoredClass(dynamic race);
  String getMovement(dynamic race);
  int getNumMonsterClassLevels(dynamic race);
  String getHTMLInfo(dynamic obj, [dynamic parentClass]);
}
