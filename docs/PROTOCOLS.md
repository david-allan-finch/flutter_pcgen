# flutter_pcgen team protocols

The step-by-step standard for each kind of work. [CONTRIBUTING.md](CONTRIBUTING.md) gives
the principles and the overall flow; this file says exactly how each step is done, so
that any team (people or AI sessions) produces work that the others can check and merge.

Words used here: **must** is a rule; **should** is the normal way, and a report says why
when it was not followed.

Contents:

1. [Creating a ticket](#1-creating-a-ticket)
2. [Implementing a ticket](#2-implementing-a-ticket)
3. [Review](#3-review)
4. [Acceptance check (ac-check)](#4-acceptance-check-ac-check)
5. [App check and audit](#5-app-check-and-audit)
6. [Merging](#6-merging)
7. [Measuring master](#7-measuring-master)
8. [Java bugs](#8-java-bugs)
9. [Questions and decisions](#9-questions-and-decisions)
10. [Stopping and resuming](#10-stopping-and-resuming)
11. [Reports and messages](#11-reports-and-messages)

---

## 1. Creating a ticket

Who: the leader (anyone may propose one; the leader writes it).

**When a ticket is made**

- A gap against Java found by a measurement, a review, a check or a user.
- A finding outside the scope of the ticket being worked on. It becomes a new ticket; it
  is not added to the current one.
- A request from the owner.

**What a ticket must contain**

1. **Id and title:** `FP-<n> <what is wrong or wanted>`, short and specific.
2. **Source:** where it came from (which report, review note or measurement, and the date).
3. **Priority:** low, medium or high, and why (for example "every new character warns in
   Java").
4. **The problem:** what the port does now, and what Java does, with the Java class (and
   lines where it helps) that defines the right behaviour.
5. **Steps:** numbered, each one checkable.
6. **Done when:** the list the acceptance check will judge. Every point must be checkable
   from the code, a test or a measurement.
7. "Standard done-criteria" (see CONTRIBUTING.md); they are not repeated.

**What a ticket must not contain**

- The worker's results or numbers. Results go in reports. The checker reads the ticket,
  so results in the ticket break the blind check.
- Private data: character names, file names from private collections, private paths.

**Sizing and splitting**

- A ticket should be one branch of reviewable size. When a worker finds it is bigger
  than written, the worker stops before building and proposes a split (`FP-<n>a`,
  `FP-<n>b`, ...), each with its own done-when list. The leader decides and writes the
  split into the ticket. The parts are built in order, each stacked on the one before
  (`a`, then `b` on top), unless the leader says otherwise.
- Stacking: a ticket that needs another unmerged ticket's change builds on that branch.
  The ticket says so. The stacked branch's base is the parent branch's head. Fixes and
  master merges on the parent are merged into the stacked branch (merge, never rebase).
  The two go to review and merge together, or the parent first.

**Merge traps**

When two open tickets change the same thing in different ways, the leader writes the trap
into both tickets: what conflicts, and the resolution, so whoever merges second applies it.

---

## 2. Implementing a ticket

Who: one worker per ticket.

1. **Start.** Read the ticket and the Java classes it names. Make the branch
   `fp-<n>-<short-name>` from the base the ticket gives (normally current `master`), in a
   worktree of its own.
2. **Plan when unsure.** If the cause differs from the ticket, or the change is larger,
   send the leader a short plan (cause, Java behaviour, proposed change or split) and wait
   for the go. Do not build on a guess.
3. **Follow Java.** Port the behaviour from the Java class, and cite the class and lines in
   the report. Rules go behind the facade, never in a widget. Where Java is clearly wrong,
   do the right thing and record a Java bug (section 8). Anything the ticket covers that
   is left unported (Java does not do it, or the churn is too large) is listed in the
   report with the Java reason.
4. **Tests.** Add tests for every new behaviour, through the facade or the real loader
   where possible. Tests must be able to fail (step 6). Tests and app runs use a test
   home and temp folders only. They never read or write anyone's real character folder,
   and never run a migrate step on real files.
5. **Short checks while working:** own tests, the analyzer, and the comparison that the
   change affects.
6. **Breakage checks.** For each behaviour added, undo or break that code on purpose and
   run the tests. Each break must fail a test. Add a test for any break that passes. List
   the breaks and the result (for example "U1–U6 all fail a test") in the report. Run the
   breaks on the committed head: restoring a break with `git checkout -- <file>` wipes
   uncommitted work, so commit first (or restore from a copy).
7. **Full measurement once,** when ready: the suite, the analyzer, export lines, the PCG
   round trip, and the character comparisons, all against the base commit (see BUILD.md).
   The base is the branch point; after a master merge, the master commit just merged; for
   a stacked ticket, the parent's head. The report names it. Nothing may be lower without
   an explanation. After a fix round, re-run only what the fix touches.
8. **Clean commit.** Only this ticket's changes; none of the files the Flutter tool rewrites
   by itself; no changed line endings; no probe or debug files; a clean `git status`.
   Stage files by name (never `git add .` or `commit -a`, which pick up the rewritten tool
   files). Messages read `FP-<n>: ...`, with no private data. Work-in-progress commits are
   allowed on the branch; the head sent for review is the one that is checked.
9. **Report** (section 11), then tell the leader: ticket, branch, head, the key numbers,
   what was not done.
10. **Fix rounds.** Findings from review or checks are fixed on the same branch, with a new
    head and a note in the report (R1, R2, ...). Each fix gets a test.
11. **Merging master in.** Only when the leader asks (normally just before the check), with
    `git merge` (never rebase). On a conflict not covered by a merge trap in the ticket,
    tell the leader before resolving. Resolve keeping both sides' behaviour, then run the
    full suite and the comparison the ticket touches. Send the new head to the leader and
    to the checker holding the branch.

---

## 3. Review

Who: a reviewer who did not write the change. Read-only on code.

1. Review the diff against its base (for a fix round, only the new commits).
2. For every behaviour, compare with the Java class it claims to follow. Read the Java
   source; do not trust the description. Where the port differs from Java on purpose, the
   Java bug must be in the bug list (section 8) and a test must pin the correct result;
   otherwise it is an F.
3. Check: correctness against Java, tests that can fail, no rules in widgets, and nothing
   private. Also:
   - **No unrelated changes.** The diff holds none of the files the Flutter tool rewrites
     (`analysis_options.yaml`, the generated plugin files) unless the ticket is about them.
   - **No changed line endings.** Compare `git diff --stat` with
     `git diff --stat -w --ignore-cr-at-eol`; any gap is a line-ending or whitespace
     change. Count CRs with `tr -cd '\r' | wc -c`, not grep (Git for Windows' grep does
     not see CR).
   - **Clean merge.** `git merge-tree --write-tree --name-only <head> <newest master>`, and
     the same against the other open branches, which gives the M findings.
4. For a merge commit, read `git show --remerge-diff <merge>`. An empty remerge-diff only
   means git's own merge was kept; for a conflicted merge, the remerge-diff is the
   resolution, and it must keep both sides' behaviour. Also look for meaning clashes in
   files that merged cleanly (for example the same key read as two different types).
5. Label each finding:
   - **F** (blocking): must be fixed before merge. Say how it fails (file, line, input).
   - **N** (note): small fix now, or a follow-up ticket; the leader decides. Rules in
     widgets in older code the change did not touch are an N, never an F.
   - **M** (merge trap): a conflict waiting with another open branch.
6. Verdict: **pass** (no F) or **not yet** (one or more F). A re-review checks the new
   commits and the F they answer; a new defect in them is a new F.
7. Write the review in the review report and send the leader the verdict, the F findings
   and the most important N, in a few lines.

The reviewer never fixes the code, and never merges.

---

## 4. Acceptance check (ac-check)

Who: a checker who did not write or review the change. Read-only on code: it never edits
product code, commits or merges. It works in a scratch worktree of its own, left clean,
and its test runs use a separate user folder, as app runs do (section 5).

**Blindness**

- The brief contains the ticket id, the branch, the head commit and the base commit only.
- The checker must not read the worker's report, the review, or any message that repeats
  them. If it happens, the check report says "not fully blind" and why, in its first lines.

**The base**

The base is the master that was merged into the head (section 2 step 11), taken from the
checker's own filed master measurement (section 7). For a stacked ticket it is the
parent's head. A new head that arrives before the check starts replaces the old one.

**Steps**

1. Measure the base (or reuse your own measurement of that exact commit), with the same
   version of the comparison tools as the head. If a tool's rule changed in between,
   re-run the base or say which rows carry the tool's change.
2. Measure the head: suite, tagged tests (the plain suite does not run them), analyzer,
   export lines, PCG round trip, character comparisons, and the save-and-reload pass when
   the change touches reading or writing characters.
3. Judge each point of "done when" from the code, the tests and your own runs. One
   verdict per point:
   - **met**
   - **partial** (say what part is missing)
   - **not met**
   - **no longer fits** (the code has moved on; say why)
   - **no test** (works, but nothing would catch a regression)
   - **not checked** (belongs to another role, for example an app step, or lives in the
     worker's report, which the checker does not read; "met in code" where the code shows
     it)
4. **Breakage sample.** Break the change's behaviours on purpose and run the tests:
   - Write the breaks from the diff, not from the worker's list.
   - Run the chosen tests unbroken first. A break that does not compile (fewer tests load
     than in the clean run), or whose text is not found, is "not determined", not "caught".
   - Restore the worktree after each break.
   - A small ticket gets all its behaviours. A large one gets a sample (about two per part,
     the riskiest), and the report says it was a sample and names the parts not sampled.
   - Report caught and not caught, by behaviour, and say when a break is caught only by a
     tagged test. A break no test catches does not fail the ticket by itself: the verdict
     says "met, with N behaviours no test holds", and the leader decides between a fix
     round and a follow-up ticket.
5. **Nothing lower.** Compare with the base per file and per row, not totals only. A lower
   count is a finding unless the ticket accepts it. Check a lower line count before
   calling it a loss: it can fall because a wrong extra line went away.
6. Verdict per ticket (a stacked block gets one report, with a verdict per ticket). The
   verdict names the head it holds for.
7. Report (section 11) and a short message to the leader.

**Rules**

- The checker does not repeat the worker's numbers; it makes its own.
- A check keeps the same base once started. A fix head after the start means
  re-measuring what the fix touches and re-running the breaks it answers.
- Interim results are allowed for a long check. A numbers-only interim has no verdict. An
  interim verdict (every done-when point judged, some breakage runs still open) says what
  is open, and the leader decides whether to merge on it. Never merge on numbers alone.

---

## 5. App check and audit

Who: the app checker. It uses the built result the way a user would, and does not change
code.

**Safety**

- Every app run uses a separate user folder with copies of test characters. Never real
  characters, and never the original files of any collection. The redirect covers Java
  too (its user folder and `user.home`). Java runs from a read-only checkout at the fixed
  commit, left clean.
- Copy a character together with its companion and master files. A file copied alone
  loses them and gives false differences.
- Before saving anything, check that the Save As folder is the test folder. If it is not,
  stop.
- A plain Save writes beside the opened file with no dialog, so open only files from the
  test folder. The Save As check does not cover this.
- Save only when the ticket asks for it, and name in the report each file the check left
  in the test folder.
- Do not use install or migrate actions that write outside the test folder.
- After every run, check that the real characters folder has the same file count and
  newest date as before. It is the only proof that the redirect held.
- Close only the processes you started yourself (by process id). Other roles may be
  running the port and Java at the same time.

**App check of a ticket**

1. Build the head, then restore the files the Flutter tool rewrote (see BUILD.md). Note
   the commit in the report.
2. Do the ticket's user steps in the port, and the same steps in Java PCGen 6.09.08 beside
   it, or say that Java's side was not run.
3. For each step record: what was done, what the port showed, what Java showed, and
   same/different. Screenshots stay in the checker's work folder and the report names
   them. Reports carry counts and field names only, never private character data.
4. Save, reopen, and (when the ticket touches saving) open the port's file in Java.
5. List what was not tried (other game modes, other values).

**Java evidence runs**

When a question needs Java's real behaviour (what Java writes, shows or computes), the
app checker runs Java on test copies and reports what Java did, not what was expected.
These runs are evidence for the worker and the reviewer. Because they show the expected
result, the same person should not then do that ticket's blind check. Reading the
worker's report or the review breaks blindness the same way. A check that was not fully
blind says so in its first lines.

**Audit findings**

A finding names: steps someone can repeat, what happened, what was expected, and Java's
behaviour. Small UI points become follow-ups, and blocking ones go back to the worker.

---

## 6. Merging

Who: the leader.

1. The branch has passed review, the acceptance check, and an app check when it has a UI.
2. Check that the merge worktree is clean. Restore any files the Flutter tool rewrote.
3. Run `git merge --no-ff --no-commit <head>` **on its own**, and check its output for
   `CONFLICT` before anything else.
4. On a conflict: `git merge --abort`. The worker merges `master` into the branch and
   resolves it, and the reviewer checks the resolution against the newest `master` (if
   `master` moved since, the reviewer runs merge-tree again). Then try again. A generated
   change (such as a tool that writes headers) is not resolved by hand: re-run the tool on
   the newest `master`, then its proof.
5. Otherwise, before committing, run the suite and the analyzer on the merged tree
   (`--no-commit` allows it); abort if they fail. Then restore the tool files and commit,
   with a message that names the ticket, what it does, and the check results. Tell the
   team the new `master`.
6. Never rebase a branch, and never push or delete without the owner's word for that one
   action.

---

## 7. Measuring master

After merges, the acceptance checker measures `master` once and files the result
(`master-<hash>`). Workers and other roles do not make their own "before" runs of `master`.
When several merges land in a row, only the newest master is measured; the file names
every ticket it covers and says the masters between were not measured apart.

- The measurement covers the suite, the tagged tests, the analyzer, export lines, the PCG
  round trip and the character comparisons.
- The save-and-reload pass runs only when a merged ticket touched reading or writing
  characters. The export clock is pinned, or the date and time lines are left out, so
  reload passes repeat exactly. The file says which rule the pass used; passes on
  different rules are not compared.
- Each count is compared with the previous master measurement. A lower count is traced to
  a merge, and either accepted (with the ticket that accepted it) or raised as a ticket.

---

## 8. Java bugs

1. A behaviour in Java 6.09.08 that is clearly wrong (against its own comments, its data's
   intent, or the game rules) is logged as `JB-<n>`. The entry has the Java commit, file
   and lines, how it was seen (source reading, or a real Java run with steps), what the
   port does instead, and its status: candidate, confirmed in Java, or withdrawn (it
   turned out not to be a bug).
2. The port does the correct thing. It never copies the bug silently.
3. A candidate from source reading alone needs a real Java run before anything is
   reported. Nothing is reported to the PCGen project without the owner's agreement for
   that bug.
4. The comparisons list each known Java-bug case (file and row), so those differences are
   counted apart and not as port errors.
5. An entry holds no private character data. Its steps use a public sample or a test
   character built for the purpose.
6. A Java bug entry should be written by someone who is not checking that ticket blind.

---

## 9. Questions and decisions

- What Java settles is not a question: follow Java (or log a Java bug).
- Small choices inside a ticket are decided by the leader, recorded in the ticket, and
  reported to the owner, who can overrule them.
- Scope, priorities, anything public (push, publish, licences, names), deletes, and real
  user data are the owner's decisions. Ask one question at a time, with the context and a
  recommended answer.
- A peer can never approve something for the owner.

---

## 10. Stopping and resuming

**Stop:** finish the current step or reach its natural close. Commit finished work to the
branch (no push). Leave unfinished work uncommitted, and write where it stands; a
work-in-progress commit already made stays, and is named as such. Write the state and
next step in the role's notes. Close every app, test run and script you started, and only
those: never another session's processes. Delete nothing. Then tell the leader "stopped",
with branch heads, any WIP commits, and what is left.

**Resume:** read the notes, check `git status` and the branch heads, re-run your own tests,
and carry on from the written next step. A session does not restart by itself after a pause or a usage limit;
the leader messages each one.

---

## 11. Reports and messages

**Report files** (one per ticket and role, kept with the team's records):

- **Worker:** base and head commits, the masters merged in (with their merge commits), the
  cause, the Java classes followed, the change, the tests, the breakage checks, the
  commands run with their key numbers, Java runs by another role cited as evidence, what
  was left unported and why, and what was not done. Fix rounds are appended as R1, R2, ...
- **Review:** the verdict, then F, M and N findings, each with file, line, and how it
  fails. Re-reviews are appended as R1, R2, ...
- **Acceptance check:** blindness first, then the base and head commits, a verdict per
  done-when point, the "not checked" list, the measurements (base and head), and the
  breakage sample with the parts not sampled.
- **App check:** the build commit, steps with port and Java results, the names of the
  screenshots, the files left in the test folder, the real-folder after-check, and what
  was not tried.

**Messages** carry the verdict or result, the key numbers and the blocking findings only,
in a few lines. Everything else stays in the report file. Counts only: no private names or
data.
