# Copyright 2026 (C) William de'Lara
#
# This library is free software; you can redistribute it and/or modify it under
# the terms of the GNU Lesser General Public License as published by the Free
# Software Foundation; either version 2.1 of the License, or (at your option)
# any later version.
#
# This library is distributed in the hope that it will be useful, but WITHOUT
# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
# FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
# details.
#
# You should have received a copy of the GNU Lesser General Public License
# along with this library; if not, write to the Free Software Foundation, Inc.,
# 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
"""FP-173: the copyright and licence header of every Dart file in lib/ and test/.

    python tool/licence/licence_headers.py --java <pcgen-java checkout> check
    python tool/licence/licence_headers.py --java <pcgen-java checkout> apply
    python tool/licence/licence_headers.py --java <pcgen-java checkout> prove --base <git rev> [--head <git rev>]   (default: the index; git add first)

A ported file (one with a Java original) gets the Java file's copyright lines
as they are at --rev (798dca368e; the last version before deletion for a class
gone by then), then OUR_LINE, the LGPL 2.1 block PCGen uses, and
"Translation of <class>". Our own files get OUR_LINE and the LGPL block,
then "Based on PCGen (pcgen.org)" when the file is based on PCGen's design
(David's Q26; based-on.tsv). Every own file in lib/ must be in based-on.tsv
(check fails on one that is not); an own test is "ours" unless listed.

The Java original comes from, in order: overrides.tsv; a "Translation of
<class>" line in the file's leading comment; a pcgen-java path named there (the
token_it tests); the file name, when the file sits in the class's package
(lib/src/base, lib/src/formula) or already carries a copyright line of its own.

apply replaces only the old copyright, licence and Translation lines at the top
of the file; any other leading comment is kept after the new header. Nothing
after the leading comment is touched.

check lists every file (header-list.tsv) and exits 1 if a header is missing or
wrong, or an own lib/ file is not in based-on.tsv.

The whole re-run on a new master is tool/licence/rerun.sh (see there). prove compares every file with --base: everything after the leading
comment must be byte-identical, and the leading part must be comments only.
"""
import argparse
import collections
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
OUR_LINE = "Copyright 2026 (C) William de'Lara"
BASED_ON = 'Based on PCGen (pcgen.org)'
LGPL = """This library is free software; you can redistribute it and/or modify it under
the terms of the GNU Lesser General Public License as published by the Free
Software Foundation; either version 2.1 of the License, or (at your option)
any later version.

This library is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
details.

You should have received a copy of the GNU Lesser General Public License
along with this library; if not, write to the Free Software Foundation, Inc.,
59 Temple Place, Suite 330, Boston, MA 02111-1307 USA""".split('\n')

JAVA_ROOT = re.compile(r'^(?:[a-z]+/)?code/src/(?:java|test|itest|slowtest|testcommon|utest)/')
JAVA_PATH = re.compile(r'((?:[a-z]+/)?code/src/[a-z]+/[A-Za-z0-9_/]+\.java)')
# FP-173 R1: the class name may start lower case (Java's doomsdaybook.variableException).
TRANSLATION = re.compile(r'Translation of ((?:[a-z_0-9]+\.)+[A-Za-z][A-Za-z0-9_$]*)')
BOM = '\ufeff'
# FP-173 R3 (review F1): a copyright line starts with Copyright or (C).
# Anywhere in the line, it dropped doc text such as "the Section 15 lines
# (COPYRIGHT)". Java's headers keep the loose search: copyright_lines
# only reads the Java file's own notice lines from them.
# (Not ^\W*(?:copyright|\(c\))\b: the \b after ")" needs a word character
# next, so "(C) 2010 Someone" did not match.)
COPYRIGHT = re.compile(r'^\W*?(?:copyright\b|\(c\))', re.I)
JAVA_COPYRIGHT = re.compile(r'copyright', re.I)
# Words only the licence text uses: a leading comment line with one of them
# is part of an old licence block. License and Licence as whole words only:
# "showLicenses" or "LicenseToken" in a doc comment is not licence text.
LICENCE_WORDS = re.compile(
    r'GNU|Free Software|WARRANTY|MERCHANTABILITY|FITNESS FOR|Temple Place|Franklin St|Boston, MA|'
    r'Lesser General|General Public|License|Licence|This library is|This program is|redistribute it|'
    r'any later version|^\s*details\.\s*$|along with this (?:library|program)|www\.gnu\.org|'
    r'^\s*version 2\.1|^\s*Public License')


def git(cwd, *args):
    r = subprocess.run(['git', *args], cwd=cwd, capture_output=True, text=True, encoding='utf-8', errors='replace')
    return r.stdout


class Java:
    """The Java classes of pcgen-java at a revision, and their copyright lines."""

    def __init__(self, path, rev):
        self.path, self.rev = path, rev
        self.byfq = {}
        self.bysimple = collections.defaultdict(list)
        for f in git(path, 'ls-tree', '-r', '--name-only', rev).splitlines():
            m = JAVA_ROOT.match(f)
            if f.endswith('.java') and m:
                fq = f[m.end():-5].replace('/', '.')
                self.byfq.setdefault(fq, f)
                self.bysimple[fq.rsplit('.', 1)[-1]].append(fq)
        self.bysnake = collections.defaultdict(set)
        for simple, fqs in self.bysimple.items():
            for s in snake_forms(simple):
                self.bysnake[s].update(fqs)
        self._gone = {}

    def gone(self, fq):
        """(path, last revision that had it) for a class deleted before rev, or None."""
        if fq in self._gone:
            return self._gone[fq]
        rel = fq.replace('.', '/') + '.java'
        found = None
        for root in ('code/src/java/', 'code/src/test/', 'code/src/utest/', 'code/src/itest/',
                     'base/code/src/java/', 'formula/code/src/java/'):
            last = git(self.path, 'log', '-1', '--format=%H', self.rev, '--', root + rel).strip()
            if last:
                found = (root + rel, last + '^')
                break
        self._gone[fq] = found
        return found

    def source(self, fq):
        """(text, flag) of the Java file of fq: at rev, else its last version."""
        if fq in self.byfq:
            return git(self.path, 'show', f'{self.rev}:{self.byfq[fq]}'), ''
        g = self.gone(fq)
        if g:
            return git(self.path, 'show', f'{g[1]}:{g[0]}'), 'gone-at-rev'
        return None, 'not-found'

    def notice(self, fq):
        """(the comment lines before `package`, cleaned; licence kind; flag).
        The kind is LGPL, OTHER (another licence: keep its notice) or none."""
        text, flag = self.source(fq)
        if text is None:
            return [], 'none', flag
        head = text.replace('\r\n', '\n').split('\npackage ', 1)[0]
        out = []
        for block in re.findall(r'/\*.*?\*/|(?://[^\n]*\n?)+', head, re.S):
            for line in block.split('\n'):
                s = line.strip()
                s = re.sub(r'^/\*+\s?', '', s)
                s = re.sub(r'\*+/$', '', s).rstrip()
                s = re.sub(r'^\*\s?', '', s)
                s = re.sub(r'^//\s?', '', s)
                out.append(s.rstrip())
        while out and not out[0]:
            out.pop(0)
        while out and not out[-1]:
            out.pop()
        if 'Lesser General' in head or 'LGPL' in head:
            kind = 'LGPL'
        elif re.search(r'licen[cs]e|warrant|rights reserved', head, re.I):
            kind = 'OTHER'
        else:
            kind = 'none'
        return out, kind, flag

    def copyright_notices(self, fq):
        """([notice], flag): each notice is the lines of one copyright
        notice, verbatim and in Java's order. A notice starts at a line
        naming copyright and runs on over the lines after it (a name or an
        e-mail wrapped onto the next line) until a blank line or the licence
        text (FP-173 R4, F1)."""
        text, flag = self.source(fq)
        if text is None:
            return [], flag
        head = text.replace('\r\n', '\n').split('\npackage ', 1)[0]
        out = []
        for block in re.findall(r'/\*.*?\*/|(?://[^\n]*\n?)+', head, re.S):
            notice = None
            for line in block.split('\n'):
                s = line.strip()
                s = re.sub(r'^/\*+\s?', '', s)
                s = re.sub(r'\*+/$', '', s).rstrip()
                s = re.sub(r'^\*\s?', '', s)
                s = re.sub(r'^//\s?', '', s)
                s = s.rstrip()
                if JAVA_COPYRIGHT.search(s):
                    if notice is None:
                        notice = []
                        out.append(notice)
                    notice.append(s)
                elif notice is not None and s and not LICENCE_WORDS.search(s):
                    notice.append(s)
                else:
                    notice = None
        return out, flag

    def copyright_lines(self, fq):
        notices, flag = self.copyright_notices(fq)
        return [l for n in notices for l in n], flag


def snake_forms(name):
    every = re.sub(r'(?<!^)([A-Z])', r'_\1', name).lower()
    s = re.sub(r'([A-Z]+)([A-Z][a-z])', r'\1_\2', name)
    s = re.sub(r'([a-z0-9])([A-Z])', r'\1_\2', s).lower()
    return {every, s, re.sub(r'([a-z])([0-9])', r'\1_\2', s)}


def split_leading(text):
    """(leading comment lines, rest of the text). The leading part is the
    blank and comment lines (// and /* */, not /// docs) at the top."""
    lines = text.split('\n')
    i, inblock = 0, False
    while i < len(lines):
        s = lines[i].strip()
        if inblock:
            if '*/' in s:
                inblock = False
                if s.split('*/', 1)[1].strip():
                    break
        elif s == '' or (s.startswith('//') and not s.startswith('///')):
            pass
        elif s.startswith('/*') and not s.startswith('/**'):
            inblock = '*/' not in s[2:]
            if not inblock and s.split('*/', 1)[1].strip():
                break
        else:
            break
        i += 1
    return lines[:i], '\n'.join(lines[i:])


def comment_text(line):
    s = line.strip()
    s = re.sub(r'^/\*+\s?', '', s)
    s = re.sub(r'\s*\*+/$', '', s)
    s = re.sub(r'^\*(?!/)\s?', '', s)
    s = re.sub(r'^//\s?', '', s)
    return s.rstrip()


def load_overrides():
    out = {}
    p = os.path.join(HERE, 'overrides.tsv')
    if os.path.exists(p):
        for line in open(p, encoding='utf-8'):
            if line.strip() and not line.startswith('#'):
                parts = line.rstrip('\n').split('\t')
                out[parts[0]] = (parts[1], parts[2] if len(parts) > 2 else '')
    return out


def load_based_on():
    """{dart file: (True for based on PCGen, False for entirely ours, reason)}."""
    out = {}
    p = os.path.join(HERE, 'based-on.tsv')
    if os.path.exists(p):
        for line in open(p, encoding='utf-8'):
            if line.strip() and not line.startswith('#'):
                parts = line.rstrip('\n').split('\t')
                assert parts[1] in ('based', 'ours'), line
                credits = [c.strip() for c in parts[3].split(',') if c.strip()] if len(parts) > 3 else []
                out[parts[0]] = (parts[1] == 'based', parts[2] if len(parts) > 2 else '', credits)
    return out


def basis(path, kind, based_on):
    """Q26 for an own file: 'based', 'ours', or 'unclassified' (an own lib/
    file not in based-on.tsv); '' for a ported file."""
    if kind != 'own':
        return ''
    if path in based_on:
        return 'based' if based_on[path][0] else 'ours'
    return 'ours' if path.startswith('test/') else 'unclassified'


def classify(path, text, java, overrides):
    """(kind, [fq], how): kind is 'ported' or 'own'."""
    if path in overrides:
        v, why = overrides[path]
        return ('own', [], 'override: ' + why) if v == 'own' else ('ported', v.split(','), 'override: ' + why)
    lead, _ = split_leading(text)
    lead_text = '\n'.join(comment_text(l) for l in lead)
    fqs = list(dict.fromkeys(TRANSLATION.findall(lead_text)))
    if not fqs:
        top = '\n'.join(text.split('\n')[:80])
        fqs = list(dict.fromkeys(TRANSLATION.findall(top)))
    if fqs:
        out = []
        for fq in fqs:
            if fq in java.byfq or java.gone(fq):
                out.append(fq)
            else:
                alt = java.bysimple.get(fq.rsplit('.', 1)[-1], [])
                if len(alt) == 1:
                    out.append(alt[0])
        if out:
            return 'ported', out, 'translation line'
    paths = JAVA_PATH.findall(re.sub(r'\n\s*', '', lead_text))
    if paths:
        out = []
        for p in paths:
            m = JAVA_ROOT.match(p)
            if m:
                out.append(p[m.end():-5].replace('/', '.'))
        if out:
            return 'ported', list(dict.fromkeys(out)), 'java path named'
    base = os.path.basename(path)[:-5]
    cands = java.bysnake.get(base, set())
    pkg = os.path.dirname(path).replace('lib/src/', '').replace('/', '.')
    in_pkg = [c for c in cands if c.rsplit('.', 1)[0] in ('pcgen.' + pkg, 'pcgen.base.' + pkg.split('.', 1)[-1])
              or c.rsplit('.', 1)[0].endswith('.' + pkg)]
    own_copy = any(COPYRIGHT.search(comment_text(l)) and OUR_LINE not in l and 'PCGen authors' not in l for l in lead)
    if path.startswith('lib/') and len(in_pkg) == 1:
        return 'ported', in_pkg, 'name in package'
    if path.startswith('lib/') and len(cands) == 1 and own_copy:
        return 'ported', list(cands), 'name and copyright'
    return 'own', [], 'no java original'


def year(line):
    m = re.search(r'(19|20)\d\d', line)
    return int(m.group(0)) if m else 9999


def header_for(kind, fqs, java, based=False, credits=()):
    """(header lines, flags). [credits]: Java classes an own file follows,
    whose notices it carries (FP-173 R4, F4)."""
    flags = []
    notices = []
    for fq in list(fqs) + [c for c in credits if c not in fqs]:
        ns, flag = java.copyright_notices(fq)
        if flag:
            flags.append(f'{flag}:{fq}')
        if not ns:
            flags.append(f'no-java-copyright:{fq}')
        for n in ns:
            if tuple(n) not in {tuple(x) for x in notices}:
                notices.append(n)
    # One original: its notices exactly as Java has them (newest first, as
    # Java writes them). Several: each notice whole, the oldest first.
    sources = len(list(fqs) + [c for c in credits if c not in fqs])
    if sources > 1:
        notices = sorted(notices, key=lambda n: year(n[0]))
    copy = [l for n in notices for l in n]
    body = copy + [OUR_LINE, ''] + LGPL
    # A Java original under another licence (Oracle BSD, Sun): its notice
    # verbatim, then our line; no LGPL block over it.
    other = [fq for fq in fqs if java.notice(fq)[1] == 'OTHER']
    if other:
        flags.append('third-party-licence:' + ','.join(other))
        body = []
        for fq in other:
            body += java.notice(fq)[0] + ['']
        body += [OUR_LINE]
    if kind == 'ported':
        body += [''] + [f'Translation of {fq}' for fq in fqs]
    elif based:
        body += ['', BASED_ON]
    return [('// ' + l) if l else '//' for l in body], flags


def credits_missing(text, credits, java):
    """The copyright lines of the Java classes an own file credits
    (based-on.tsv) that its leading comment lacks. Read from the Java files,
    not from the header the tool built, so a credit the build drops is
    still caught (FP-173 R4, G1)."""
    lead, _ = split_leading(text.lstrip(BOM))
    have = {' '.join(comment_text(l).split()) for l in lead}
    return [l for fq in credits for l in java.copyright_lines(fq)[0] if ' '.join(l.split()) not in have]


def one_translation(header, text):
    """[header] without its "Translation of" lines when the file's own
    leading comment already has a fuller one ("Translation of X, with ...",
    which says more): one Translation line, not two (FP-173 R4, F3)."""
    lead, _ = split_leading(text.lstrip(BOM))
    fuller = any(comment_text(l).startswith('Translation of ') and not EXACT_TRANSLATION.match(comment_text(l))
                 for l in lead)
    if not fuller or not header or not header[-1].startswith('// Translation of '):
        return header
    out = list(header)
    while out and out[-1].startswith('// Translation of '):
        out.pop()
    if out and out[-1] == '//':
        out.pop()
    return out


def norm(s):
    return ' '.join(s.split())


EXACT_TRANSLATION = re.compile(r'^Translation of (?:[a-z_0-9]+\.)+[A-Za-z][A-Za-z0-9_$]*\.?$')


def new_text(text, header):
    """[text] with [header] at the top. Every byte after the leading comment
    is kept as it was (line ends included); the header lines take the line
    end of the file's first line."""
    bom = text.startswith(BOM)
    t = text[1:] if bom else text
    cr = '\r' if t.split('\n', 1)[0].endswith('\r') else ''
    lead, rest = split_leading(t)
    kept, dropped, blank = [], [], []
    in_header = {norm(comment_text(h)) for h in header if comment_text(h)}
    for l in lead:
        s = l.strip()
        c = comment_text(l)
        # FP-173 R3 (review N1): a blank // line between two kept lines is
        # kept; one next to licence text or a blank line goes with it.
        if c == '' and s.startswith('//'):
            if kept:
                blank.append(l)
            continue
        # Old copyright and licence lines, a bare "Translation of <class>"
        # (one with more text is kept), and lines the new header repeats.
        old_licence = (c == '' or COPYRIGHT.search(c) or EXACT_TRANSLATION.match(c) or LICENCE_WORDS.search(c)
                       or c == BASED_ON
                       or norm(c) in in_header or s in ('/*', '*/', '*'))
        if old_licence:
            blank = []
            if c:
                dropped.append(c)
            if s == '' and kept and kept[-1].strip() != '':
                kept.append(cr)
            continue
        kept += blank
        blank = []
        kept.append(l if s.startswith('//') else '// ' + c + cr)
    while kept and kept[0].strip() == '':
        kept.pop(0)
    # The kept comment keeps its distance to the code: a blank line after
    # it only when the original had one.
    if kept and lead and lead[-1].strip() != '':
        while kept and kept[-1].strip() == '':
            kept.pop()
    out = [h + cr for h in header] + [cr]
    if kept:
        out += kept
        if kept[-1].strip() != '' and lead and lead[-1].strip() == '':
            out.append(cr)
    result = '\n'.join(out) + '\n' + rest if rest else '\n'.join(out) + '\n'
    return (BOM if bom else '') + result, dropped


def dart_files():
    return [f for f in git(REPO, 'ls-files', '--cached', '--others', '--exclude-standard').splitlines()
            if f.endswith('.dart') and (f.startswith('lib/') or f.startswith('test/'))]


def read(path):
    with open(os.path.join(REPO, path), encoding='utf-8', newline='') as f:
        return f.read()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--java', required=True, help='a pcgen-java git checkout')
    ap.add_argument('--rev', default='798dca368e')
    ap.add_argument('--base', help='prove: the git revision to compare with')
    ap.add_argument('--head', default='', help='prove: the revision to check (default: the index; git add first)')
    ap.add_argument('mode', choices=['check', 'apply', 'prove'])
    a = ap.parse_args()
    if a.mode == 'prove':
        return prove(a.base, a.head)
    java = Java(a.java, a.rev)
    overrides = load_overrides()
    based_on = load_based_on()
    rows, bad, drops, unclassified = [], [], collections.Counter(), []
    for path in sorted(dart_files()):
        text = read(path)
        kind, fqs, how = classify(path, text, java, overrides)
        own_basis = basis(path, kind, based_on)
        if own_basis == 'unclassified':
            unclassified.append(path)
        credits = based_on[path][2] if kind == 'own' and path in based_on else []
        header, flags = header_for(kind, fqs, java, own_basis == 'based', credits)
        header = one_translation(header, text)
        if a.mode == 'apply':
            out, dropped = new_text(text, header)
            # FP-173 R3 (review F1): reported by the check's own rules, not
            # the regexes that chose the drop; a line the new header repeats
            # is not lost.
            # FP-173 R4 (F2): compared without a block comment's leading *.
            repeated = {' '.join(comment_text(h).split()) for h in header}
            for d in dropped:
                dn = ' '.join(re.sub(r'^[*\s]+', '', d).split())
                if not expected_loss(dn) and dn not in repeated:
                    drops[d] += 1
            if out != text:
                with open(os.path.join(REPO, path), 'w', encoding='utf-8', newline='') as f:
                    f.write(out)
            text = out
        got = [l.rstrip('\r') for l in text.lstrip(BOM).split('\n')[:len(header)]]
        ok = got == header and not credits_missing(text, credits, java)
        if not ok:
            bad.append(path)
        rows.append((path, kind, ','.join(fqs), how, own_basis, ' '.join(flags), 'ok' if ok else 'WRONG'))
    with open(os.path.join(HERE, 'header-list.tsv'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('file\tkind\tjava\thow\tbasis\tflags\theader\n')
        for r in rows:
            f.write('\t'.join(r) + '\n')
    c = collections.Counter((r[0].split('/')[0], r[1]) for r in rows)
    for k in sorted(c):
        print(f'{k[0]:5} {k[1]:7} {c[k]}')
    print('own: based on PCGen', sum(1 for r in rows if r[4] == 'based'), '| entirely ours', sum(1 for r in rows if r[4] == 'ours'))
    print('flagged', sum(1 for r in rows if r[5]), '| wrong or missing', len(bad), '| own lib/ files not in based-on.tsv', len(unclassified))
    if drops:
        print('dropped leading lines that are not copyright/licence/translation text (review):')
        for d, n in drops.most_common():
            print(f'  {n:4}  {d}')
    for b in bad[:20]:
        print('WRONG', b)
    for u in unclassified:
        print('UNCLASSIFIED (add to based-on.tsv: based or ours)', u)
    return 1 if bad or unclassified else 0


def prove(base, head=''):
    """Everything after the leading comment is byte-identical to base (line
    ends included); the leading part is comments and blank lines only."""
    if not base:
        print('prove needs --base')
        return 2
    diff, stripped, lost, checked, new = [], [], [], 0, 0
    for path in sorted(dart_files()):
        old = subprocess.run(['git', 'show', f'{base}:{path}'], cwd=REPO, capture_output=True)
        if old.returncode != 0:
            new += 1
            continue
        # Bytes, not normalised text: line ends must be kept too (FP-173 R1).
        old_t = old.stdout.decode('utf-8')
        # As git stores it (core.autocrlf turns CRLF in the work tree to LF).
        stored = subprocess.run(['git', 'show', f'{head}:{path}'], cwd=REPO, capture_output=True)
        new_t = stored.stdout.decode('utf-8')
        if old_t.startswith(BOM) != new_t.startswith(BOM):
            diff.append(path)
        old_t, new_t = old_t.lstrip(BOM), new_t.lstrip(BOM)
        _, old_rest = split_leading(old_t)
        lead, new_rest = split_leading(new_t)
        checked += 1
        if old_rest != new_rest or any(l.strip() and not l.strip().startswith('//') for l in lead):
            diff.append(path)
        # A second, independent check: the lines left when every comment
        # line and blank line is taken out are the same.
        if code_lines(old_t) != code_lines(new_t):
            stripped.append(path)
        # A third check, on its own rules (FP-173 R3, F1): every leading
        # comment line that is gone is licence text. It does not use the
        # regexes that chose what to drop, so it cannot share their bugs.
        for l in lost_lines(old_t, new_t):
            if not expected_loss(l):
                lost.append((path, l))
    print(f'checked {checked}, not in {base} {new}, code after the leading comment differs {len(diff)}, '
          f'comment-stripped lines differ {len(stripped)}, non-licence comment lines lost {len(lost)}')
    for p, l in lost[:50]:
        print('LOST', p, '|', l)
    for d in stripped[:50]:
        print('STRIPPED-DIFF', d)
    for d in diff[:50]:
        print('DIFF', d)
    return 1 if diff or stripped or lost else 0


def lead_texts(text):
    lead, _ = split_leading(text)
    out = []
    for l in lead:
        s = l.strip()
        for m in ('//', '/*', '*/'):
            s = s.replace(m, ' ')
        s = s.strip()
        if s.startswith('*'):
            s = s[1:]
        s = ' '.join(s.split())
        if s:
            out.append(s)
    return out


def lost_lines(old_t, new_t):
    """The words-only leading comment lines of old_t that new_t has not."""
    left = collections.Counter(lead_texts(new_t))
    out = []
    for s in lead_texts(old_t):
        if left[s] > 0:
            left[s] -= 1
        else:
            out.append(s)
    return out


def words(s):
    return [w for w in (re.sub(r'[^\w.+-]', '', t).strip('.').lower() for t in s.split()) if w]


# The notice as old headers wrapped it in many ways: the LGPL text with
# "library" or "program", and the old or the new FSF address. A lost line
# is notice text when its words are a run of one of these.
_NOTICE = ' '.join(LGPL)
_ADDR_OLD = '59 Temple Place, Suite 330, Boston, MA 02111-1307 USA'
_ADDR_NEW = '51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA'
NOTICES = [' ' + ' '.join(words(_NOTICE.replace('library', thing).replace(_ADDR_OLD, addr))) + ' '
           for thing in ('library', 'program') for addr in (_ADDR_OLD, _ADDR_NEW)]
# The short form some ported files had (runtime_load_context.dart).
NOTICES.append(' ' + ' '.join(words('This library is free software; you can redistribute it and/or modify it '
                                    'under the terms of the GNU Lesser General Public License v2.1+.')) + ' ')


def expected_loss(s):
    """Licence text: a run of the LGPL notice's words, a line that starts
    with Copyright or (C), a bare Translation of <class>, or the Based on
    line."""
    low = s.lower()
    w = words(s)
    return (bool(w) and any(' ' + ' '.join(w) + ' ' in n for n in NOTICES)
            or low.startswith('copyright') or low.startswith('(c)')
            or s == BASED_ON or (s.startswith('Translation of ') and ' ' not in s[15:].rstrip('.')))


def code_lines(text):
    out = []
    for l in text.split('\n'):
        s = l.strip()
        if not s or s.startswith('//') or s.startswith('/*') or s.startswith('*'):
            continue
        out.append(l)
    return out


if __name__ == '__main__':
    sys.exit(main())
