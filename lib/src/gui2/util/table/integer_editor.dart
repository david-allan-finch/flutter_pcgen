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

// FP-190: written for the port: a text field for a whole number.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A text field that takes only the digits 0-9. [onChanged] gets the number
/// typed when it lies within [minValue]..[maxValue] (each bound optional),
/// and null when the field is emptied; a number out of range is not passed
/// on. A new [value] from the parent replaces the text, unless the text
/// already reads as that number.
class IntegerEditor extends StatefulWidget {
  const IntegerEditor({
    super.key,
    this.value,
    this.minValue,
    this.maxValue,
    this.onChanged,
  });

  final int? value;
  final int? minValue;
  final int? maxValue;
  final void Function(int?)? onChanged;

  /// What [text] passes on, as the field reads it: null for '', the number
  /// when it is within the bounds, else nothing (the record's `ok` false).
  static ({bool ok, int? value}) read(String text, {int? minValue, int? maxValue}) {
    if (text.isEmpty) return (ok: true, value: null);
    final n = int.tryParse(text);
    if (n == null) return (ok: false, value: null);
    if (minValue != null && n < minValue) return (ok: false, value: null);
    if (maxValue != null && n > maxValue) return (ok: false, value: null);
    return (ok: true, value: n);
  }

  @override
  State<IntegerEditor> createState() => _IntegerEditorState();
}

class _IntegerEditorState extends State<IntegerEditor> {
  late final TextEditingController _text = TextEditingController(text: _shown(widget.value));

  static String _shown(int? v) => v == null ? '' : '$v';

  @override
  void didUpdateWidget(IntegerEditor old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && int.tryParse(_text.text) != widget.value) {
      _text.text = _shown(widget.value);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final r = IntegerEditor.read(text, minValue: widget.minValue, maxValue: widget.maxValue);
    if (r.ok) widget.onChanged?.call(r.value);
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _text,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: _typed,
      );
}
