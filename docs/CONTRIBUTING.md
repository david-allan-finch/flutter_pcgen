# Contributing to flutter_pcgen

flutter_pcgen is a Dart/Flutter port of [PCGen](https://github.com/PCGen/pcgen) 6.09.
The first goal is **100% compatibility with PCGen**: every data file loads, and every
character file reads, exports and saves the same as Java PCGen 6.09.08 does. New features
come after that.

This file describes how the work is organised, so that another team (people or AI
sessions) can pick up tickets and work the same way. See also [DESIGN.md](DESIGN.md)
for the code structure, [BUILD.md](BUILD.md) for building, testing and measuring, and
[PROTOCOLS.md](PROTOCOLS.md) for the step-by-step protocol of each role (tickets, review,
acceptance check, app check, merging).

## The principles

1. **Java is the specification.** Every behaviour is checked against the Java source of
   PCGen 6.09.08 (commit `798dca368e`). A change cites the Java class and lines it follows.
2. **Correct, not bug-compatible.** Where Java has a clear bug, the port does the right
   thing and the bug is written down (see "Java bugs" below). It is never copied silently.
3. **No rules in widgets.** UI code only shows data and passes the user's choices on.
   Every game rule lives behind the character facade, as in Java's `CharacterFacade`.
4. **Measured, not assumed.** A change is judged by numbers against Java's own output
   (export sheets, saved files, real characters), and nothing measured may go down
   without a stated reason.
5. **Small, checked steps.** One ticket, one branch, one worker; a second reader and a
   blind check before anything reaches `master`.

## Roles

The work is split into roles. One person or session can hold more than one, but the
**writer of a change never checks it**.

| Role | Does |
|---|---|
| Leader | Writes tickets, gives them out, keeps the task list, routes work to the checkers, merges, decides small questions and records the decision. |
| Worker | Does one ticket on its own branch, measures it, writes a report. |
| Reviewer | Reads the change against the Java source; passes it or lists findings. Read-only. |
| Acceptance checker | Checks the ticket's "done when" list **blind**: it sees only the ticket, the branch and the head commit, never the worker's report or numbers. Runs its own measurements and the breakage sample. Measures `master` after merges. |
| App checker | Runs the app (and Java PCGen beside it) to check anything with a UI, and runs Java when a question needs Java's real behaviour. |
| Owner | Decides scope, anything not settled by Java, every push and every delete. |

## A ticket

For now the ticket list and the Java-bug list are kept by the project owner, who gives
out tickets on request; there is no public tracker yet.

Each ticket is one file, `FP-<n>`, with:

- what is wrong or wanted, with the Java class that defines the right behaviour;
- **Done when:** a short list of checkable points;
- the standard done-criteria below, which every ticket includes without repeating them.

Large tickets are split before building (`FP-<n>a`, `FP-<n>b`), each part with its own
branch and check. Findings that are real but outside the ticket become new tickets, not
extra work on the current one.

### Standard done-criteria

1. A branch `fp-<n>-<short-name>` from the current `master`, unless the ticket names
   another base (a stacked ticket builds on the branch it needs).
2. The change follows Java; the report cites the Java class and lines.
3. Unit tests for the new behaviour, written so that they **fail when the change is
   undone** (see "Breakage checks"). The whole suite passes.
4. `flutter analyze`: no error, no new warning, no new info.
5. Measured against the base: export lines, saved-file round trip, and the character
   comparisons (see [BUILD.md](BUILD.md)). Nothing is lower, or each lower count is
   explained and accepted.
6. Only changes for this ticket. No commit of files that the Flutter tool rewrites by
   itself (`analysis_options.yaml`, generated plugin files).
7. A report: the cause, the change, the commands run with their key numbers, the
   breakage checks, and what was not tested.
8. Every source file keeps its licence header (see "Licence headers").

## The flow of a change

```
ticket -> worker (branch, tests, measure, report)
       -> reviewer (reads the diff against Java)            -- findings go back to the worker
       -> acceptance check (blind) + app check if UI        -- findings go back to the worker
       -> leader merges into master (--no-ff)
       -> acceptance checker measures master
```

- **Review findings** are labelled **F** (blocking: must be fixed before merge) or **N**
  (a note: fix now if small, otherwise a follow-up ticket).
- **Blind acceptance check.** The checker gets the ticket, branch, head and base only. It must
  not read the worker's report, the review, or anything that repeats them, and the
  worker's results are never written into the ticket file. If blindness is lost, the
  report says so.
- **App check.** Anything with a UI is run in the app and compared with Java PCGen side
  by side. Test characters only, in a separate user folder; never anyone's real files.

## Breakage checks

Passing tests are not enough; they must be able to fail. For each behaviour a change
adds, the worker (and later the checker, on a sample) undoes or breaks that code on
purpose and runs the tests. Every break must make a test fail. A break that no test
catches means a missing test, which is added before merge.

For a large block the checker runs a sample (about two breaks per part, the riskiest),
and the report says it was a sample.

## Branches and merges

- Branches are merged into `master` with `git merge --no-ff`. A branch is **never
  rebased** onto a new master.
- If a merge conflicts, the merge is aborted, the worker merges `master` into its own
  branch, resolves the conflict keeping both sides' behaviour, and the reviewer checks
  the resolution before the merge is tried again.
- A branch that has waited merges the current `master` once, just before its check
  starts, so the check sees what will really be merged.
- **Stacked tickets** (one built on another) may be checked together as one block, with
  a verdict per ticket.
- **Merge traps.** When two open branches change the same thing in different ways (for
  example one renames a key the other reads), the trap is written into both tickets with
  the fix, so whoever merges second applies it. Some traps produce no text conflict and
  only show as a failing test or a runtime error.
- Nothing is pushed or deleted without the owner's word for that one action.

## Java bugs

When Java does something clearly wrong, the port does the right thing and the case is
logged as a Java bug entry (`JB-<n>`) with the Java file and line, how it was seen (source
reading or a real Java run), and what the port does instead. Nothing is reported to the
PCGen project without the owner's agreement for each bug.

## Licence headers

The project follows PCGen's own source style:

- Every Dart file starts with one header comment: the copyright lines, then the
  GNU LGPL 2.1 ("or any later version") notice.
- A file ported from Java keeps the **original Java file's copyright lines**, unchanged
  and oldest first, then adds the port's line, and names its original with a
  `Translation of <java.class.Name>` line.
- A file with no Java original carries the port's copyright line and the LGPL notice.
- New contributors add their own `Copyright <year> (C) <Name>` line at the bottom of the
  list, as PCGen does. An email address is optional.

## Measuring and data

The comparisons run against PCGen's own sample sheets and against character files that
are **not** part of this repository. Test data (third-party sources, real characters, Java
outputs) is never committed or published, and reports give counts only. See
[BUILD.md](BUILD.md) for how to run the comparisons with your own data.

## Working as AI sessions

The project has been built by a small team of Claude sessions with a human owner. What
made that work:

- one task list and one ticket file per task, so every session can see the state;
- a notes file per role, read after every context compaction, holding commands, traps and
  open threads;
- short messages carrying the result and the numbers only; details stay in report files;
- one measurement of `master` per merge, not one per session;
- a worker stops and asks before building when a ticket turns out larger than written,
  with a proposed split;
- decisions the owner has to make go to the owner, one question at a time; a peer cannot
  approve anything for the owner.
