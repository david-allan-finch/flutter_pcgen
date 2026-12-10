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

// FP-211e: a tab strip that wraps onto more rows, as Swing's JTabbedPane
// does by default (WRAP_TAB_LAYOUT). Java's InfoTabbedPane is a plain
// JTabbedPane, so at its default 1060x725 frame (PCGenFrame 233) every tab
// shows; the port's scrolling TabBar hid the last ones (Temporary Bonuses,
// Companions, Character Sheet, History) behind a scroll.

import 'package:flutter/material.dart';

class WrapTabBar extends StatefulWidget {
  const WrapTabBar({super.key, required this.controller, required this.tabs});

  final TabController controller;

  /// The tabs, as a TabBar's (their text is shown).
  final List<Tab> tabs;

  @override
  State<WrapTabBar> createState() => _WrapTabBarState();
}

class _WrapTabBarState extends State<WrapTabBar> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(WrapTabBar old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme.titleSmall;
    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Wrap(
          children: [
            for (var i = 0; i < widget.tabs.length; i++)
              InkWell(
                key: ValueKey('wrap_tab_$i'),
                onTap: () => widget.controller.animateTo(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == widget.controller.index ? scheme.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    widget.tabs[i].text ?? '',
                    style: text?.copyWith(color: i == widget.controller.index ? scheme.primary : scheme.onSurfaceVariant),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
