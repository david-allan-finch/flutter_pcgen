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

// FreeMarker template engine — Dart implementation of the FTL subset used by
// PCGen character sheet templates (.htm.ftl, base-xml.ftl).
//
// Directives: #if/#elseif/#else, #list (with #else), #assign/#local/#global,
//   #include, #macro (parameters with defaults) and #nested, #noparse,
//   #compress, #-- comment --, #ftl (accepted, no effect), and FreeMarker's
//   white-space rules with #t, #lt, #rt, #nt (see ftl_whitespace.dart).
// PCGen's directives and functions, as Java's FreeMarkerExportHandler
//   registers them (pcgen.io.freemarker): <@pcstring tag=.../> and
//   pcstring(), pcvar(), pcboolean(), pchasvar(), <@loop from= to= step= ;
//   var, has_next>, <@equipsetloop>.
// Expressions: string (with ${} and escapes, r"raw"), number, boolean and
//   sequence literals; variables, a.b, s[i], function calls; + - * / %;
//   comparisons; && || !; ??; built-ins (see _applyBuiltin).
//
// Anything else — an unknown directive, built-in or user directive, an
// undefined value, a failing expression — is reported as a "PCGen STUB:"
// line (once per render) and listed in [FtlEngine.stubs]; it is never
// dropped in silence (FP-9).

import 'dart:io';

import 'package:flutter_pcgen/src/io/freemarker/ftl_context.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_whitespace.dart';

// ─── Public API ──────────────────────────────────────────────────────────────

/// Abstract output sink — allows the evaluator to write to a StringBuffer
/// (for string output) or to a custom widget-building sink.
abstract class FtlSink {
  void write(String s);
}

class _StringSink extends FtlSink {
  final _buf = StringBuffer();
  @override void write(String s) => _buf.write(s);
  String build() => _buf.toString();
}

class FtlEngine {
  /// The STUB messages of the last render, each once, in order.
  final List<String> stubs = [];

  /// Render [template] using [ctx]. Optionally pass [baseDir] for #include.
  String render(String template, FtlContext ctx, {String? baseDir}) {
    final sink = _StringSink();
    _run(template, ctx, sink, baseDir);
    return sink.build();
  }

  /// Render the template file at [path].
  String renderFile(String path, FtlContext ctx) {
    final file = File(path);
    return render(file.readAsStringSync(), ctx, baseDir: file.parent.path);
  }

  /// Evaluate the template file at [path], writing directly into [sink].
  /// Use with [FtlWidgetSink] to produce Flutter widgets without an HTML string.
  void renderFileToSink(String path, FtlContext ctx, FtlSink sink) {
    final file = File(path);
    _run(file.readAsStringSync(), ctx, sink, file.parent.path);
  }

  void _run(String template, FtlContext ctx, FtlSink sink, String? baseDir) {
    stubs.clear();
    final nodes = _Parser(applyFtlWhitespace(template)).parse();
    final ev = _Evaluator(ctx, baseDir, stubs);
    ev.collectMacros(nodes);
    ev.evalList(nodes, sink);
  }
}

/// A template error, reported as a STUB by the evaluator.
class _FtlError implements Exception {
  _FtlError(this.message);
  final String message;
  @override
  String toString() => message;
}

// ─── AST nodes ───────────────────────────────────────────────────────────────

abstract class _Node {}

class _TextNode extends _Node {
  final String text;
  _TextNode(this.text);
}

class _ExprNode extends _Node {
  final String src;
  _ExprNode(this.src);
}

class _IfNode extends _Node {
  final List<({String condition, List<_Node> body})> branches;
  final List<_Node>? elseBranch;
  _IfNode(this.branches, this.elseBranch);
}

class _ListNode extends _Node {
  final String sequence;
  final String iterVar;
  final List<_Node> body;
  final List<_Node>? elseBranch;
  _ListNode(this.sequence, this.iterVar, this.body, this.elseBranch);
}

class _AssignNode extends _Node {
  final String name;
  final String src; // empty for a block assign
  final List<_Node> body;
  final bool isLocal;
  _AssignNode(this.name, this.src, this.body, {this.isLocal = false});
}

class _IncludeNode extends _Node {
  final String path;
  _IncludeNode(this.path);
}

class _MacroNode extends _Node {
  final String name;
  final List<({String name, String? defaultExpr})> params;
  final List<_Node> body;
  _MacroNode(this.name, this.params, this.body);
}

/// <@name args ; loopVars> body </@name>, or <@name args/> (body null).
class _CallNode extends _Node {
  final String name;
  final Map<String, String> args; // name -> expression source
  final List<String> positional; // expression sources
  final List<String> loopVars;
  final List<_Node>? body;
  _CallNode(this.name, this.args, this.positional, this.loopVars, this.body);
}

class _NestedNode extends _Node {}

/// <#compress>: FreeMarker's white-space compression of its output.
class _CompressNode extends _Node {
  final List<_Node> body;
  _CompressNode(this.body);
}

/// FreeMarker's compress: no leading or trailing white-space; a white-space
/// run that holds a line break becomes one line break, any other run one
/// space.
String ftlCompress(String s) => s
    .trim()
    .replaceAllMapped(RegExp(r'[ \t\r\n\f]+'),
        (m) => m[0]!.contains('\n') || m[0]!.contains('\r') ? '\n' : ' ');

/// Something the engine cannot do; reported when evaluated.
class _StubNode extends _Node {
  final String message;
  _StubNode(this.message);
}

// ─── Parser ───────────────────────────────────────────────────────────────────

typedef _Parsed = ({List<_Node> nodes, String stop, String arg});

class _Parser {
  final String _src;
  int _pos = 0;

  _Parser(this._src);

  static final _name = RegExp(r'[A-Za-z_][\w.]*');
  static const _ignoredDirectives = {'ftl', 'flush'};

  List<_Node> parse() => _parseUntil(const {}).nodes;

  bool _at(String s) => _src.startsWith(s, _pos);

  /// Takes the tag that starts at the current position: returns its inner
  /// text (without "<" plus [prefixLen] - 1 chars, and without ">") and moves
  /// past it.
  String _takeTag(int prefixLen) {
    final end = ftlTagEnd(_src, _pos);
    final close = end < 0 ? _src.length : end;
    final inner = _src.substring((_pos + prefixLen).clamp(0, close), close);
    _pos = end < 0 ? _src.length : end + 1;
    return inner;
  }

  /// Parses until one of [stops]: '/#name' (</#name>), '/@name' (</@name>
  /// or </@>), '#else', '#elseif'. Returns the nodes and the stop met ('' at
  /// the end of the text); for '#elseif' [arg] is its condition.
  _Parsed _parseUntil(Set<String> stops) {
    final nodes = <_Node>[];
    while (_pos < _src.length) {
      if (_at('<#--')) {
        final e = _src.indexOf('-->', _pos + 4);
        _pos = e < 0 ? _src.length : e + 3;
        continue;
      }
      if (_at('</#') || _at('</@')) {
        final isUser = _src[_pos + 2] == '@';
        final start = _pos;
        final name = _takeTag(3).trim();
        final key = '${isUser ? '/@' : '/#'}$name';
        if (stops.contains(key)) return (nodes: nodes, stop: key, arg: '');
        if (isUser && name.isEmpty && stops.any((s) => s.startsWith('/@'))) {
          return (nodes: nodes, stop: stops.firstWhere((s) => s.startsWith('/@')), arg: '');
        }
        if (!isUser && _ignoredDirectives.contains(name)) continue;
        nodes.add(_StubNode('end tag ${_src.substring(start, _pos)} without its start tag'));
        continue;
      }
      if (_at('<#') && _pos + 2 < _src.length && _isLetter(_src[_pos + 2])) {
        final inner = _takeTag(2);
        final m = _name.matchAsPrefix(inner);
        final name = m == null ? '' : m.group(0)!;
        final rest = inner.substring(name.length);
        switch (name) {
          case 'else':
            if (stops.contains('#else')) return (nodes: nodes, stop: '#else', arg: '');
            nodes.add(_StubNode('<#else> outside #if or #list'));
          case 'elseif':
            if (stops.contains('#elseif')) return (nodes: nodes, stop: '#elseif', arg: rest.trim());
            nodes.add(_StubNode('<#elseif> outside #if'));
          case 'if':
            nodes.add(_parseIf(rest.trim()));
          case 'list':
            nodes.add(_parseList(rest.trim()));
          case 'assign' || 'global':
            nodes.add(_parseAssign(rest, false));
          case 'local':
            nodes.add(_parseAssign(rest, true));
          case 'include':
            nodes.add(_IncludeNode(_unquoteSimple(rest.trim())));
          case 'macro':
            nodes.add(_parseMacro(rest.trim()));
          case 'nested':
            nodes.add(_NestedNode());
          case 'compress':
            nodes.add(_CompressNode(_parseUntil(const {'/#compress'}).nodes));
          case 'noparse':
            final e = _src.indexOf('</#noparse>', _pos);
            nodes.add(_TextNode(_src.substring(_pos, e < 0 ? _src.length : e)));
            _pos = e < 0 ? _src.length : e + '</#noparse>'.length;
          default:
            if (!_ignoredDirectives.contains(name)) {
              nodes.add(_StubNode('directive <#$name> is not supported'));
            }
        }
        continue;
      }
      if (_at('<@')) {
        nodes.add(_parseCall());
        continue;
      }
      if (_at(r'${')) {
        final e = ftlInterpolationEnd(_src, _pos);
        if (e < 0) {
          nodes.add(_StubNode(r'${ without its closing }'));
          _pos = _src.length;
        } else {
          nodes.add(_ExprNode(_src.substring(_pos + 2, e)));
          _pos = e + 1;
        }
        continue;
      }
      // Plain text up to the next '<' or '${'.
      final start = _pos;
      _pos++;
      while (_pos < _src.length) {
        final c = _src[_pos];
        if (c == '<' || (c == r'$' && _pos + 1 < _src.length && _src[_pos + 1] == '{')) break;
        _pos++;
      }
      nodes.add(_TextNode(_src.substring(start, _pos)));
    }
    return (nodes: nodes, stop: '', arg: '');
  }

  static bool _isLetter(String c) => RegExp(r'[A-Za-z]').hasMatch(c);

  _IfNode _parseIf(String cond) {
    final branches = <({String condition, List<_Node> body})>[];
    List<_Node>? elseBranch;
    var c = cond;
    while (true) {
      final r = _parseUntil(const {'#else', '#elseif', '/#if'});
      branches.add((condition: c, body: r.nodes));
      if (r.stop == '#elseif') {
        c = r.arg;
        continue;
      }
      if (r.stop == '#else') elseBranch = _parseUntil(const {'/#if'}).nodes;
      break;
    }
    return _IfNode(branches, elseBranch);
  }

  _ListNode _parseList(String header) {
    // "sequence as item"
    final asIdx = header.lastIndexOf(' as ');
    final seqExpr = asIdx >= 0 ? header.substring(0, asIdx).trim() : header;
    final iterVar = asIdx >= 0 ? header.substring(asIdx + 4).trim() : 'item';
    final r = _parseUntil(const {'/#list', '#else'});
    final elseBranch = r.stop == '#else' ? _parseUntil(const {'/#list'}).nodes : null;
    return _ListNode(seqExpr, iterVar, r.nodes, elseBranch);
  }

  _AssignNode _parseAssign(String rest, bool isLocal) {
    var header = rest.trim();
    if (header.endsWith('/')) header = header.substring(0, header.length - 1).trim();
    final eq = header.indexOf('=');
    if (eq >= 0) {
      return _AssignNode(header.substring(0, eq).trim(),
          header.substring(eq + 1).trim(), const [], isLocal: isLocal);
    }
    final body = _parseUntil({isLocal ? '/#local' : '/#assign', '/#global'}).nodes;
    return _AssignNode(header, '', body, isLocal: isLocal);
  }

  _MacroNode _parseMacro(String header) {
    final m = _name.matchAsPrefix(header);
    final name = m == null ? 'macro' : m.group(0)!;
    final params = <({String name, String? defaultExpr})>[];
    final re = RegExp(r'''([A-Za-z_]\w*)(?:\s*=\s*("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|[^\s]+))?''');
    for (final p in re.allMatches(header.substring(name.length))) {
      params.add((name: p.group(1)!, defaultExpr: p.group(2)));
    }
    final body = _parseUntil(const {'/#macro'}).nodes;
    return _MacroNode(name, params, body);
  }

  _Node _parseCall() {
    var inner = _takeTag(2).trimRight();
    var selfClosing = false;
    if (inner.endsWith('/')) {
      selfClosing = true;
      inner = inner.substring(0, inner.length - 1);
    }
    final m = _name.matchAsPrefix(inner);
    if (m == null) return _StubNode('user directive call <@$inner> has no name');
    final name = m.group(0)!;
    final rest = inner.substring(name.length);
    final semi = _topLevelIndex(rest, ';');
    final argPart = semi < 0 ? rest : rest.substring(0, semi);
    final loopVars = semi < 0
        ? const <String>[]
        : [for (final v in rest.substring(semi + 1).split(',')) if (v.trim().isNotEmpty) v.trim()];
    final args = <String, String>{};
    final positional = <String>[];
    _parseCallArgs(argPart, args, positional);
    final body = selfClosing ? null : _parseUntil({'/@$name'}).nodes;
    return _CallNode(name, args, positional, loopVars, body);
  }

  static final _namedArg = RegExp(r'[A-Za-z_]\w*\s*=(?!=)');

  /// name=expr pairs (expressions may hold spaces, quotes and brackets);
  /// anything without a name goes to [positional].
  static void _parseCallArgs(String s, Map<String, String> args, List<String> positional) {
    var i = 0;
    bool space(String c) => c == ' ' || c == '\t' || c == '\r' || c == '\n';
    while (i < s.length) {
      while (i < s.length && space(s[i])) {
        i++;
      }
      if (i >= s.length) break;
      String? key;
      final m = _namedArg.matchAsPrefix(s, i);
      if (m != null) {
        key = s.substring(i, m.end - 1).trim();
        i = m.end;
        while (i < s.length && space(s[i])) {
          i++;
        }
      }
      final start = i;
      var depth = 0;
      String? q;
      while (i < s.length) {
        final c = s[i];
        if (q != null) {
          if (c == r'\') {
            i++;
          } else if (c == q) {
            q = null;
          }
          i++;
          continue;
        }
        if (c == '"' || c == "'") {
          q = c;
        } else if ('([{'.contains(c)) {
          depth++;
        } else if (')]}'.contains(c)) {
          depth--;
        } else if (depth == 0 && space(c)) {
          if (key == null) break; // a positional argument ends at a space
          var j = i;
          while (j < s.length && space(s[j])) {
            j++;
          }
          if (j >= s.length || _namedArg.matchAsPrefix(s, j) != null) break;
        }
        i++;
      }
      final expr = s.substring(start, i).trim();
      if (key != null) {
        args[key] = expr;
      } else if (expr.isNotEmpty) {
        positional.add(expr);
      }
    }
  }

  static String _unquoteSimple(String s) {
    if (s.length >= 2 && (s[0] == '"' || s[0] == "'") && s[s.length - 1] == s[0]) {
      return s.substring(1, s.length - 1);
    }
    return s;
  }
}

/// Index of [ch] in [s] outside quotes and brackets, or -1.
int _topLevelIndex(String s, String ch) {
  var depth = 0;
  String? q;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (q != null) {
      if (c == r'\') {
        i++;
      } else if (c == q) {
        q = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      q = c;
    } else if ('([{'.contains(c)) {
      depth++;
    } else if (')]}'.contains(c)) {
      depth--;
    } else if (depth == 0 && c == ch) {
      return i;
    }
  }
  return -1;
}

// ─── Evaluator ────────────────────────────────────────────────────────────────

typedef _Frame = ({List<_Node>? body, Map<String, dynamic> saved, Set<String> absent});

class _Evaluator {
  final FtlContext _ctx;
  final List<String> _baseDirs;
  final List<String> _stubs;
  final Set<String> _seen = {};
  final Map<String, _MacroNode> _macros = {};

  /// Per macro call: the call's body (for #nested), and the variables to put
  /// back when it returns ([absent]: names that did not exist before).
  final List<_Frame> _frames = [];

  _Evaluator(this._ctx, String? baseDir, this._stubs)
      : _baseDirs = [?baseDir];

  /// Macros are defined wherever they stand in the template, as in FreeMarker.
  void collectMacros(List<_Node> nodes) {
    for (final n in nodes) {
      if (n is _MacroNode) {
        _macros[n.name] = n;
      } else if (n is _IfNode) {
        for (final b in n.branches) {
          collectMacros(b.body);
        }
        if (n.elseBranch != null) collectMacros(n.elseBranch!);
      }
    }
  }

  void _stub(String message) {
    if (_seen.add(message)) {
      _stubs.add(message);
      // ignore: avoid_print
      print('PCGen STUB: FTL $message');
    }
  }

  void evalList(List<_Node> nodes, FtlSink out) {
    for (final node in nodes) {
      _eval(node, out);
    }
  }

  void _eval(_Node node, FtlSink out) {
    final vars = _ctx.vars;
    switch (node) {
      case _TextNode():
        out.write(node.text);
      case _StubNode():
        _stub(node.message);
      case _ExprNode():
        final dynamic v;
        try {
          v = _evalExpr(node.src, vars);
        } catch (e) {
          _stub('\${${node.src}} failed: $e');
          return;
        }
        if (v == null) {
          _stub('\${${node.src}} is undefined');
          return;
        }
        out.write(_toStr(v));
      case _IfNode():
        for (final branch in node.branches) {
          bool cond;
          try {
            cond = _isTruthy(_evalExpr(branch.condition, vars));
          } catch (e) {
            _stub('<#if ${branch.condition}> failed: $e');
            cond = false;
          }
          if (cond) {
            evalList(branch.body, out);
            return;
          }
        }
        if (node.elseBranch != null) evalList(node.elseBranch!, out);
      case _ListNode():
        _evalListNode(node, out);
      case _AssignNode():
        dynamic value;
        if (node.src.isNotEmpty) {
          try {
            value = _evalExpr(node.src, vars);
          } catch (e) {
            _stub('<#assign ${node.name} = ${node.src}> failed: $e');
            return;
          }
        } else {
          final buf = _StringSink();
          evalList(node.body, buf);
          value = buf.build();
        }
        if (node.isLocal && _frames.isNotEmpty) _remember(node.name);
        vars[node.name] = value;
      case _IncludeNode():
        _evalInclude(node, out);
      case _MacroNode():
        _macros[node.name] = node;
      case _NestedNode():
        if (_frames.isEmpty || _frames.last.body == null) {
          _stub('<#nested> outside a macro call with a body');
        } else {
          evalList(_frames.last.body!, out);
        }
      case _CallNode():
        _evalCall(node, out);
      case _CompressNode():
        final buf = _StringSink();
        evalList(node.body, buf);
        out.write(ftlCompress(buf.build()));
    }
  }

  void _evalListNode(_ListNode node, FtlSink out) {
    final vars = _ctx.vars;
    final List<dynamic> items;
    try {
      items = _toList(_evalExpr(node.sequence, vars));
    } catch (e) {
      _stub('<#list ${node.sequence}> failed: $e');
      return;
    }
    if (items.isEmpty) {
      if (node.elseBranch != null) evalList(node.elseBranch!, out);
      return;
    }
    final names = [node.iterVar, '${node.iterVar}_index', '${node.iterVar}_has_next'];
    final saved = {for (final n in names) if (vars.containsKey(n)) n: vars[n]};
    for (var i = 0; i < items.length; i++) {
      vars[names[0]] = items[i];
      vars[names[1]] = i;
      vars[names[2]] = i < items.length - 1;
      evalList(node.body, out);
    }
    for (final n in names) {
      vars.remove(n);
    }
    vars.addAll(saved);
  }

  void _evalInclude(_IncludeNode node, FtlSink out) {
    if (_baseDirs.isEmpty) {
      _stub('<#include "${node.path}"> without a template folder');
      return;
    }
    final file = File('${_baseDirs.last}/${node.path}');
    final String content;
    try {
      content = file.readAsStringSync();
    } catch (e) {
      _stub('<#include "${node.path}"> could not be read: $e');
      return;
    }
    final sub = _Parser(applyFtlWhitespace(content)).parse();
    collectMacros(sub);
    _baseDirs.add(file.parent.path);
    try {
      evalList(sub, out);
    } finally {
      _baseDirs.removeLast();
    }
  }

  // ─── Directive calls ──────────────────────────────────────────────────────

  void _evalCall(_CallNode node, FtlSink out) {
    switch (node.name) {
      case 'pcstring':
        _evalPcString(node, out);
      case 'loop':
        _evalLoop(node, out);
      case 'equipsetloop':
        _evalEquipSetLoop(node, out);
      default:
        final macro = _macros[node.name];
        if (macro == null) {
          _stub('user directive <@${node.name}> is not defined');
          return;
        }
        _callMacro(macro, node, out);
    }
  }

  /// Java PCStringDirective: one "tag" parameter, no body, no loop variables;
  /// writes the export token's value.
  void _evalPcString(_CallNode node, FtlSink out) {
    final tagExpr = node.args['tag'];
    if (tagExpr == null || node.args.length != 1 || node.positional.isNotEmpty) {
      _stub('<@pcstring> needs a single tag parameter');
      return;
    }
    if (node.body != null) _stub('<@pcstring> cannot take a body');
    if (node.loopVars.isNotEmpty) _stub("<@pcstring> doesn't allow loop variables");
    final String tag;
    try {
      tag = _toStr(_evalExpr(tagExpr, _ctx.vars));
    } catch (e) {
      _stub('<@pcstring tag=$tagExpr> failed: $e');
      return;
    }
    out.write(_ctx.pcstring(tag));
  }

  /// Java LoopDirective: from (default 0), to (required), step (default 1,
  /// not 0); loop variables: the counter and "has next".
  void _evalLoop(_CallNode node, FtlSink out) {
    final vars = _ctx.vars;
    int? number(String name) {
      final src = node.args[name];
      if (src == null) return null;
      final v = _evalExpr(src, vars);
      final n = v is num ? v : num.tryParse(_toStr(v).trim());
      if (n == null) {
        throw _FtlError('the "$name" parameter must be a number, not "${_toStr(v)}" ($src)');
      }
      return n.toInt();
    }

    final int from, step;
    final int? to;
    try {
      from = number('from') ?? 0;
      to = number('to');
      step = number('step') ?? 1;
    } catch (e) {
      _stub('<@loop> failed: $e');
      return;
    }
    if (to == null) {
      _stub('<@loop> needs a "to" parameter');
      return;
    }
    if (step == 0) {
      _stub('<@loop> "step" must not be 0');
      return;
    }
    final body = node.body;
    if (body == null) {
      _stub('<@loop> must have content');
      return;
    }
    const maxRounds = 100000;
    final names = node.loopVars.take(2).toList();
    final saved = {for (final n in names) if (vars.containsKey(n)) n: vars[n]};
    var rounds = 0;
    for (var i = from; step > 0 ? i <= to : i >= to; i += step) {
      if (++rounds > maxRounds) {
        _stub('<@loop from=$from to=$to step=$step> stopped after $maxRounds rounds');
        break;
      }
      if (names.isNotEmpty) vars[names[0]] = i;
      if (names.length > 1) vars[names[1]] = step > 0 ? i + step <= to : i + step >= to;
      evalList(body, out);
    }
    for (final n in names) {
      vars.remove(n);
    }
    vars.addAll(saved);
  }

  /// Java EquipSetLoopDirective: the body once per top-level equipment set,
  /// with that set active.
  void _evalEquipSetLoop(_CallNode node, FtlSink out) {
    final body = node.body;
    if (body == null) {
      _stub('<@equipsetloop> must have content');
      return;
    }
    if (!_ctx.forEachEquipSet(() => evalList(body, out))) {
      _stub('<@equipsetloop>: this character cannot switch equipment sets; '
          'the body is written once, for the current set');
      evalList(body, out);
    }
  }

  void _callMacro(_MacroNode macro, _CallNode call, FtlSink out) {
    final vars = _ctx.vars;
    final values = <String, dynamic>{};
    final known = {for (final p in macro.params) p.name};
    for (final a in call.args.keys) {
      if (!known.contains(a)) _stub('<@${macro.name}> has no parameter "$a"');
    }
    for (var i = 0; i < macro.params.length; i++) {
      final p = macro.params[i];
      final src = call.args[p.name] ??
          (i < call.positional.length ? call.positional[i] : null) ??
          p.defaultExpr;
      if (src == null) {
        _stub('<@${macro.name}> is missing parameter "${p.name}"');
        continue;
      }
      try {
        values[p.name] = _evalExpr(src, vars);
      } catch (e) {
        _stub('<@${macro.name} ${p.name}=$src> failed: $e');
      }
    }
    final _Frame frame = (body: call.body, saved: <String, dynamic>{}, absent: <String>{});
    _frames.add(frame);
    values.keys.forEach(_remember);
    vars.addAll(values);
    try {
      evalList(macro.body, out);
    } finally {
      _frames.removeLast();
      for (final n in frame.absent) {
        vars.remove(n);
      }
      vars.addAll(frame.saved);
    }
  }

  /// Notes the current value of [name] so the current macro call restores it.
  void _remember(String name) {
    final f = _frames.last;
    if (f.saved.containsKey(name) || f.absent.contains(name)) return;
    if (_ctx.vars.containsKey(name)) {
      f.saved[name] = _ctx.vars[name];
    } else {
      f.absent.add(name);
    }
  }

  // ─── Expression evaluator ─────────────────────────────────────────────────

  dynamic _evalExpr(String src, Map<String, dynamic> vars) {
    src = src.trim();
    if (src.isEmpty) return '';

    // Null-check operator at top level: expr??
    if (src.endsWith('??')) {
      try {
        final v = _evalExpr(src.substring(0, src.length - 2), vars);
        return v != null;
      } catch (_) {
        return false;
      }
    }

    // Logical OR/AND (simple left-to-right, no precedence)
    final orIdx = _findTopLevel(src, '||');
    if (orIdx >= 0) {
      return _isTruthy(_evalExpr(src.substring(0, orIdx), vars)) ||
             _isTruthy(_evalExpr(src.substring(orIdx + 2), vars));
    }
    final andIdx = _findTopLevel(src, '&&');
    if (andIdx >= 0) {
      return _isTruthy(_evalExpr(src.substring(0, andIdx), vars)) &&
             _isTruthy(_evalExpr(src.substring(andIdx + 2), vars));
    }

    // Comparison operators — multi-char checked before single-char.
    // FreeMarker = and == are both equality.
    for (final op in ['==', '!=', '>=', '<=', '>', '<', '=']) {
      final idx = _findTopLevel(src, op);
      if (idx >= 0) {
        final ls = src.substring(0, idx), rs = src.substring(idx + op.length);
        final left  = _evalExpr(ls, vars);
        final right = _evalExpr(rs, vars);
        // FreeMarker stops with an error when a side is undefined; here it
        // is a STUB (the caller reports the _FtlError), never silent (A1).
        if (left == null) throw _FtlError('"${ls.trim()}" is undefined in a comparison');
        if (right == null) throw _FtlError('"${rs.trim()}" is undefined in a comparison');
        return _compare(left, right, op);
      }
    }

    // Logical NOT
    if (src.startsWith('!')) {
      return !_isTruthy(_evalExpr(src.substring(1), vars));
    }

    // Arithmetic (low precedence)
    final addIdx = _findTopLevel(src, '+');
    if (addIdx > 0) {
      final left = _evalExpr(src.substring(0, addIdx), vars);
      final right = _evalExpr(src.substring(addIdx + 1), vars);
      if (left is num && right is num) return left.toDouble() + right.toDouble();
      return '${_toStr(left)}${_toStr(right)}';
    }
    final subIdx = _findTopLevel(src, '-');
    if (subIdx > 0) {
      final left = _evalExpr(src.substring(0, subIdx), vars);
      final right = _evalExpr(src.substring(subIdx + 1), vars);
      final ln = left is num ? left : num.tryParse(_toStr(left));
      final rn = right is num ? right : num.tryParse(_toStr(right));
      if (ln != null && rn != null) return ln.toDouble() - rn.toDouble();
      throw _FtlError('cannot subtract "${_toStr(right)}" from "${_toStr(left)}"');
    }
    final mulIdx = _findTopLevel(src, '*');
    if (mulIdx >= 0) {
      final left = _evalExpr(src.substring(0, mulIdx), vars);
      final right = _evalExpr(src.substring(mulIdx + 1), vars);
      if (left is num && right is num) return left.toDouble() * right.toDouble();
    }
    final divIdx = _findTopLevel(src, '/');
    if (divIdx >= 0) {
      final left = _evalExpr(src.substring(0, divIdx), vars);
      final right = _evalExpr(src.substring(divIdx + 1), vars);
      if (left is num && right is num && right != 0) return left.toDouble() / right.toDouble();
    }
    final modIdx = _findTopLevel(src, '%');
    if (modIdx >= 0) {
      final left = _evalExpr(src.substring(0, modIdx), vars);
      final right = _evalExpr(src.substring(modIdx + 1), vars);
      if (left is num && right is num && right != 0) return left.toDouble() % right.toDouble();
    }

    // Sequence literal [a, b] or index expr[i]
    if (src.endsWith(']')) {
      final open = _openOfLast(src);
      if (open == 0) {
        return [for (final a in _splitArgs(src.substring(1, src.length - 1))) _evalExpr(a, vars)];
      }
      if (open > 0) {
        final base = _evalExpr(src.substring(0, open), vars);
        final idx = _evalExpr(src.substring(open + 1, src.length - 1), vars);
        if (base is List && idx is num) {
          final i = idx.toInt();
          return (i >= 0 && i < base.length) ? base[i] : null;
        }
        if (base is Map) return base[_toStr(idx)];
        return null;
      }
    }

    // Built-ins: expr?builtin or expr?builtin(args)
    final qIdx = _lastBuiltinMark(src);
    if (qIdx > 0) {
      return _applyBuiltin(_evalExpr(src.substring(0, qIdx), vars), src.substring(qIdx + 1), vars);
    }

    // Numeric literal
    final n = num.tryParse(src);
    if (n != null) return n;

    // String literals: "..." '...' (escapes and ${}) and r"..." (raw)
    if (src.length >= 3 && src[0] == 'r' && (src[1] == '"' || src[1] == "'") &&
        src.endsWith(src[1])) {
      return src.substring(2, src.length - 1);
    }
    if (src.length >= 2 && (src[0] == '"' || src[0] == "'") &&
        _closingQuote(src) == src.length - 1) {
      return _stringLiteral(src.substring(1, src.length - 1), vars);
    }

    // Dot access: a.b.c
    if (src.contains('.')) {
      final dotIdx = src.indexOf('.');
      final parenIdx = src.indexOf('(');
      if (parenIdx < 0 || dotIdx < parenIdx) {
        final obj = _evalExpr(src.substring(0, dotIdx), vars);
        final rest = src.substring(dotIdx + 1);
        // range: 0..N
        if (obj is num && rest.startsWith('.')) {
          final end = _evalExpr(rest.substring(1), vars);
          if (end is num) {
            return List.generate(end.toInt() - obj.toInt() + 1, (i) => obj.toInt() + i);
          }
        }
        if (obj is Map) {
          final key = rest.contains('.') ? rest.split('.').first : rest;
          final child = obj[key];
          if (rest.contains('.')) {
            return _evalExpr(rest, {...vars, key: child});
          }
          return child;
        }
        return null;
      }
    }

    // Function calls: fname(args)
    if (src.endsWith(')')) {
      final parenIdx = src.indexOf('(');
      if (parenIdx > 0) {
        final fname = src.substring(0, parenIdx).trim();
        final argStr = src.substring(parenIdx + 1, src.length - 1).trim();
        return _callFunction(fname, argStr, vars);
      }
    }

    // Parenthesised expression
    if (src.startsWith('(') && src.endsWith(')')) {
      return _evalExpr(src.substring(1, src.length - 1), vars);
    }

    // Boolean literals
    if (src == 'true') return true;
    if (src == 'false') return false;

    // Variable lookup
    return vars[src];
  }

  dynamic _callFunction(String name, String argStr, Map<String, dynamic> vars) {
    final rawArgs = _splitArgs(argStr);
    final evaled = rawArgs.map((a) => _evalExpr(a, vars)).toList();

    switch (name.toLowerCase()) {
      case 'pcstring': {
        final arg = _toStr(evaled.isEmpty ? '' : evaled.first);
        if (arg.isEmpty && rawArgs.isNotEmpty) {
          // ignore: avoid_print
          print('PCGen STUB: pcstring() called with empty arg — raw: "${rawArgs.first.trim()}"');
        }
        return _ctx.pcstring(arg);
      }
      case 'pcvar':    return _ctx.pcvar(_toStr(evaled.isEmpty ? '' : evaled.first));
      case 'pcboolean':return _ctx.pcboolean(_toStr(evaled.isEmpty ? '' : evaled.first));
      case 'pclabel': return _ctx.pcstring(_toStr(evaled.isEmpty ? '' : evaled.first));
      case 'pchasvar': return _ctx.pcboolean('HASVAR.${evaled.isEmpty ? '' : evaled.first}');
      case 'math.abs':case 'abs': return (evaled.first as num?)?.abs() ?? 0;
      case 'math.floor':case 'floor': return (evaled.first as num?)?.toInt() ?? 0;
      case 'math.ceil': return ((evaled.first as num?) ?? 0).ceil();
      case 'math.round': return ((evaled.first as num?) ?? 0).round();
      case 'math.max': return evaled.length >= 2 ? ([evaled[0] as num, evaled[1] as num]..sort()).last : evaled.first;
      case 'math.min': return evaled.length >= 2 ? ([evaled[0] as num, evaled[1] as num]..sort()).first : evaled.first;
      default:
        throw _FtlError('function $name() is not defined');
    }
  }

  /// FreeMarker built-ins used by PCGen's templates.
  dynamic _applyBuiltin(dynamic val, String builtin, Map<String, dynamic> vars) {
    final paren = builtin.indexOf('(');
    final name = (paren < 0 ? builtin : builtin.substring(0, paren)).trim();
    List<dynamic> args() => paren < 0 || !builtin.endsWith(')')
        ? const []
        : [for (final a in _splitArgs(builtin.substring(paren + 1, builtin.length - 1))) _evalExpr(a, vars)];
    String arg(int i) {
      final a = args();
      if (i >= a.length) throw _FtlError('?$name needs ${i + 1} argument(s)');
      return _toStr(a[i]);
    }

    if (name == 'has_content') {
      if (val == null) return false;
      if (val is List) return val.isNotEmpty;
      if (val is Map) return val.isNotEmpty;
      return _toStr(val).isNotEmpty;
    }
    if (name == 'size') return val is List ? val.length : (val is Map ? val.length : 0);
    if (name == 'groups' && val is List && val.isNotEmpty && val.first is _FtlMatch) {
      final m = (val.first as _FtlMatch).match;
      return List.generate(m.groupCount + 1, (i) => m.group(i) ?? '');
    }
    if (val == null) throw _FtlError('?$name of an undefined value');
    final s = _toStr(val);
    switch (name) {
      case 'upper_case': return s.toUpperCase();
      case 'lower_case': return s.toLowerCase();
      case 'trim': return s.trim();
      case 'length': return s.length;
      case 'string': return s;
      case 'c': return s;
      case 'int': return (val is num) ? val.toInt() : (num.tryParse(s)?.toInt() ?? 0);
      case 'number':
        final n = val is num ? val : num.tryParse(s.trim());
        if (n == null) throw _FtlError('?number of "$s", which is not a number');
        return n;
      case 'cap_first': return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
      case 'uncap_first': return s.isEmpty ? '' : s[0].toLowerCase() + s.substring(1);
      case 'capitalize':
        // FreeMarker: the first letter of every word in upper case.
        return s.replaceAllMapped(RegExp(r'(^|\s)(\S)'), (m) => '${m[1]}${m[2]!.toUpperCase()}');
      case 'xml':
        return s
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;')
            .replaceAll('"', '&quot;')
            .replaceAll("'", '&#39;');
      case 'contains': return s.contains(arg(0));
      case 'starts_with': return s.startsWith(arg(0));
      case 'ends_with': return s.endsWith(arg(0));
      case 'index_of': return s.indexOf(arg(0));
      case 'keep_before':
        final i = s.indexOf(arg(0));
        return i < 0 ? s : s.substring(0, i);
      case 'keep_after':
        final i = s.indexOf(arg(0));
        return i < 0 ? '' : s.substring(i + arg(0).length);
      case 'replace':
        final from = arg(0), to = arg(1);
        final flags = args().length > 2 ? arg(2) : '';
        if (flags.contains('r')) {
          final regex = RegExp(from, caseSensitive: !flags.contains('i'));
          return flags.contains('f')
              ? s.replaceFirstMapped(regex, (m) => _regexReplacement(to, m))
              : s.replaceAllMapped(regex, (m) => _regexReplacement(to, m));
        }
        return flags.contains('f') ? s.replaceFirst(from, to) : s.replaceAll(from, to);
      case 'matches':
        // FreeMarker: true only when the whole string matches.
        final m = RegExp('^(?:${arg(0)})\$').firstMatch(s);
        return m == null ? <_FtlMatch>[] : [_FtlMatch(m)];
      case 'substring':
        final a = args();
        final from = (a.isNotEmpty ? a[0] as num : 0).toInt();
        final to = (a.length > 1 ? a[1] as num : s.length).toInt();
        return s.substring(from, to.clamp(0, s.length));
      default:
        throw _FtlError('built-in ?$name is not supported');
    }
  }

  /// Java-style "$1" group references in a ?replace(..., "r") replacement.
  String _regexReplacement(String to, Match m) => to.replaceAllMapped(
      RegExp(r'\$(\d)'), (g) => m.group(int.parse(g[1]!)) ?? '');

  /// A FreeMarker string literal's content: escapes and ${} interpolations.
  String _stringLiteral(String s, Map<String, dynamic> vars) {
    final buf = StringBuffer();
    var i = 0;
    while (i < s.length) {
      final c = s[i];
      if (c == r'\' && i + 1 < s.length) {
        final e = s[i + 1];
        buf.write(switch (e) {
          'n' => '\n',
          'r' => '\r',
          't' => '\t',
          'b' => '\b',
          'f' => '\f',
          'l' => '<',
          'g' => '>',
          'a' => '&',
          _ => e, // \\ \" \' \$ \{ and anything else
        });
        i += 2;
        continue;
      }
      if (c == r'$' && i + 1 < s.length && s[i + 1] == '{') {
        final end = ftlInterpolationEnd(s, i);
        if (end < 0) {
          buf.write(s.substring(i));
          break;
        }
        final v = _evalExpr(s.substring(i + 2, end), vars);
        if (v == null) throw _FtlError('\${${s.substring(i + 2, end)}} is undefined');
        buf.write(_toStr(v));
        i = end + 1;
        continue;
      }
      buf.write(c);
      i++;
    }
    return buf.toString();
  }

  bool _compare(dynamic left, dynamic right, String op) {
    final ls = _toStr(left);
    final rs = _toStr(right);
    final ln = left is num ? left : num.tryParse(ls);
    final rn = right is num ? right : num.tryParse(rs);
    switch (op) {
      case '=':
      case '==': return ln != null && rn != null ? ln == rn : ls == rs;
      case '!=': return ln != null && rn != null ? ln != rn : ls != rs;
      case '>':  return ln != null && rn != null ? ln > rn : ls.compareTo(rs) > 0;
      case '<':  return ln != null && rn != null ? ln < rn : ls.compareTo(rs) < 0;
      case '>=': return ln != null && rn != null ? ln >= rn : ls.compareTo(rs) >= 0;
      case '<=': return ln != null && rn != null ? ln <= rn : ls.compareTo(rs) <= 0;
    }
    return false;
  }

  bool _isTruthy(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) return v.isNotEmpty;
    if (v is List) return v.isNotEmpty;
    return true;
  }

  List<dynamic> _toList(dynamic v) {
    if (v is List) return v;
    if (v is String) {
      final n = int.tryParse(v);
      if (n != null) return List.generate(n, (i) => i);
      return [v];
    }
    if (v is num) return List.generate(v.toInt(), (i) => i);
    if (v == null) throw _FtlError('the sequence is undefined');
    return [];
  }

  String _toStr(dynamic v) {
    if (v == null) return '';
    if (v is bool) return v ? '1' : '0';
    if (v is double) {
      if (v == v.truncateToDouble()) return v.toInt().toString();
      return v.toString();
    }
    return v.toString();
  }

  /// The first [op] in [src] outside quotes and brackets, or -1.
  int _findTopLevel(String src, String op) {
    var depth = 0;
    String? q;
    for (var i = 0; i <= src.length - op.length; i++) {
      final c = src[i];
      if (q != null) {
        if (c == r'\') {
          i++;
        } else if (c == q) {
          q = null;
        }
        continue;
      }
      if (c == '"' || c == "'") {
        q = c;
        continue;
      }
      if (c == '(' || c == '[' || c == '{') { depth++; continue; }
      if (c == ')' || c == ']' || c == '}') { depth--; continue; }
      if (depth == 0 && src.startsWith(op, i)) return i;
    }
    return -1;
  }

  /// The last top-level '?' that starts a built-in (not part of '??'), or -1.
  int _lastBuiltinMark(String src) {
    var depth = 0;
    String? q;
    var last = -1;
    for (var i = 0; i < src.length; i++) {
      final c = src[i];
      if (q != null) {
        if (c == r'\') {
          i++;
        } else if (c == q) {
          q = null;
        }
        continue;
      }
      if (c == '"' || c == "'") {
        q = c;
      } else if ('([{'.contains(c)) {
        depth++;
      } else if (')]}'.contains(c)) {
        depth--;
      } else if (depth == 0 && c == '?') {
        if (i + 1 < src.length && src[i + 1] == '?') {
          i++;
          continue;
        }
        last = i;
      }
    }
    return last;
  }

  /// Index of the '[' that matches the final ']' of [src], or -1.
  int _openOfLast(String src) {
    final stack = <int>[];
    String? q;
    var match = -1;
    for (var i = 0; i < src.length; i++) {
      final c = src[i];
      if (q != null) {
        if (c == r'\') {
          i++;
        } else if (c == q) {
          q = null;
        }
        continue;
      }
      if (c == '"' || c == "'") {
        q = c;
      } else if ('([{'.contains(c)) {
        stack.add(i);
      } else if (')]}'.contains(c)) {
        final open = stack.isEmpty ? -1 : stack.removeLast();
        if (i == src.length - 1 && c == ']' && open >= 0 && src[open] == '[') match = open;
      }
    }
    return match;
  }

  /// Where the string literal that starts [src] closes, or -1.
  int _closingQuote(String src) {
    final q = src[0];
    for (var i = 1; i < src.length; i++) {
      if (src[i] == r'\') {
        i++;
      } else if (src[i] == q) {
        return i;
      }
    }
    return -1;
  }

  List<String> _splitArgs(String src) {
    final args = <String>[];
    var depth = 0;
    String? q;
    var start = 0;
    for (var i = 0; i < src.length; i++) {
      final c = src[i];
      if (q != null) {
        if (c == r'\') {
          i++;
        } else if (c == q) {
          q = null;
        }
        continue;
      }
      if (c == '"' || c == "'") { q = c; continue; }
      if (c == '(' || c == '[' || c == '{') { depth++; continue; }
      if (c == ')' || c == ']' || c == '}') { depth--; continue; }
      if (depth == 0 && c == ',') {
        args.add(src.substring(start, i));
        start = i + 1;
      }
    }
    if (start < src.length) args.add(src.substring(start));
    return args.where((s) => s.trim().isNotEmpty).map((s) => s.trim()).toList();
  }
}

/// Wraps a Dart RegExp match so ?matches() results support ?groups[n].
class _FtlMatch {
  final RegExpMatch match;
  const _FtlMatch(this.match);
}
