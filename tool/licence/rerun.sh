#!/usr/bin/env bash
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
#
# FP-173: the whole header pass, again, on a new master (David's Q24: the
# header change merges last, re-run on that master). Run it from the repo
# root of a clean worktree whose HEAD holds the tool:
#
#   PY=<python> bash tool/licence/rerun.sh <master rev> <new branch> <pcgen-java checkout>
#
# It makes <new branch> from <master rev> with two commits:
#   1. the tool (tool/licence/ as at the HEAD it starts from, and the
#      .gitignore line for its cache);
#   2. the headers: the tool's tests, apply, then check (every header
#      right, every own lib/ file in based-on.tsv) and prove (every file
#      byte-identical to <master rev> after the leading comment, and every
#      leading comment line that is gone is licence text, by rules of its
#      own). It stops before that commit if any fails, and goes back to the
#      branch it started on.
# A new own file in lib/ makes check stop with "UNCLASSIFIED": add it to
# based-on.tsv (based or ours, with a reason) on the tool branch, commit,
# and run again with a new branch name.
set -euo pipefail
# The checkout below rewrites this file while bash reads it, and the
# worktree may give it CRLF line ends: run from a copy without CRs.
# FP-173 R3 (review N2): the copy is removed however the run ends.
if [ -z "${FP173_RERUN_COPY:-}" ]; then
  c=$(mktemp)
  trap 'rm -f "$c"' EXIT
  tr -d '\r' < "$0" > "$c"
  rc=0
  FP173_RERUN_COPY=1 bash "$c" "$@" || rc=$?
  exit $rc
fi
M=${1:?master rev}
B=${2:?new branch name}
J=${3:?pcgen-java checkout}
PY=${PY:-python}
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "rerun: the worktree is not clean" >&2
  exit 1
fi
TOOL=$(git rev-parse HEAD)
START=$(git symbolic-ref -q --short HEAD || echo "$TOOL")
MASTER=$(git rev-parse "$M")
git checkout -q -b "$B" "$MASTER"
# FP-173 R3 (review N2): if anything fails from here on, the worktree goes
# back to the branch it started on (the tool branch), and the half-done
# header changes are discarded. <new branch> keeps its tool commit.
DONE=0
trap '[ "$DONE" = 1 ] || { git checkout -q -f "$START"; echo "rerun: back on $START" >&2; }' EXIT
git checkout -q "$TOOL" -- tool/licence
grep -qx 'tool/licence/__pycache__/' .gitignore ||
  printf '\n# FP-173: the licence tool'"'"'s Python cache\ntool/licence/__pycache__/\n' >> .gitignore
git add tool/licence .gitignore
git commit -q -m "FP-173: licence header tool (from ${TOOL:0:8}), for master ${MASTER:0:8}

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
"$PY" -m unittest -q tool/licence/test_licence_headers.py
"$PY" tool/licence/licence_headers.py --java "$J" apply
git add -u lib test tool/licence/header-list.tsv
"$PY" tool/licence/licence_headers.py --java "$J" check > /dev/null || {
  "$PY" tool/licence/licence_headers.py --java "$J" check | grep -v '^ok' | tail -20
  echo "rerun: check failed; nothing committed after the tool commit" >&2
  exit 1
}
# the list as check wrote it, on the headed files
git add tool/licence/header-list.tsv
"$PY" tool/licence/licence_headers.py --java "$J" prove --base "$MASTER" || {
  echo "rerun: prove failed; nothing committed after the tool commit" >&2
  exit 1
}
git commit -q -m "FP-173: copyright and licence header on every Dart file in lib/ and test/ (master ${MASTER:0:8})

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
DONE=1
git log --oneline -3
