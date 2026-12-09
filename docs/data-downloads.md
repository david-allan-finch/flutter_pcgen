# Data set downloads (FP-192c, FP-192d)

The app downloads PCGen data sets (3.5e SRD, Pathfinder core, …) instead of
shipping them. One code path serves desktop and mobile.

## The list the app carries

`assets/data_packs/packs.json` is the pack tool's list (`tool/pack_data.dart`,
FP-192b) from the run at the PCGen pin the app is tested with. It names the
sets the app offers and the size and SHA-256 of every zip. Every download is
checked against **this** list, never against a list from the server, so a
changed or tampered server cannot make the app install other bytes.

When the pin or the port's data changes, rerun the tool, copy its `packs.json`
here, and host that run's zips (all from the same run).

## The download address

One setting, `fpDataBaseUrl` (Data Packs › Download address):

- `https://…` (the hosting, FP-193); empty until it is chosen;
- a full local folder path or `file://…` (a folder holding the zips; a relative path is refused);
- `http://` only for `127.0.0.1` / `localhost` (tests, `tool/serve_packs.dart`).

With no address the app lists the sets with their boxes off, and "Install from a
file" (.pcglst, or Java's .zip/.pcz) still works.

## The data screen (FP-192d)

- **Choose and download.** Tick sets, then "Download selected". Each row shows
  the size (every zip the set installs), the source folder and the licence.
- **The licence first.** Before a set's first download the app shows the Open
  Game License 1.0a (`assets/licences/ogl_1.0a.txt`, byte-equal to PCGen's
  `system/opengaminglicense.10a.txt` at the pin; `.gitattributes` keeps it from
  line-ending changes). Accept and download, or Cancel (that set is skipped).
  Accepted sets are remembered (`fpLicenceAccepted`).
- **Update.** When the app's list offers an installed set at another tested pin,
  or with other zips, the row shows Update and both commits.
- **Remove.** Deletes the files the set installed (its file list, below) that no
  other installed set lists, and any port-addition file left in the set's own
  folder. A file the user put in the set's folder stays. Empty folders go. Its
  cached zip goes too.
- **Your changes to a set's own files** (a file at a path the set installed)
  are replaced by an update and deleted by Remove. Only files the set did not
  install are yours: keep edits in your own files or homebrew folder.
- **One at a time.** Downloads, removals, file installs and the latest copy run
  in one queue; a waiting one shows "Queued".

## Latest (not tested) — Advanced

"Download PCGen's latest data (not tested with this app)" reads PCGen's own
GitHub, the one path that does:

1. The default branch (`GET repos/PCGen/pcgen`, never a fixed "master"), its
   head commit and date. The warning names them and the tested commit, says the
   port's own data fixes are not applied, and asks to go on.
2. The file list: `git/trees/<commit>?recursive=1`; a truncated answer is walked
   folder by folder (data, system, outputsheets, preview only). Three API calls
   a run when not truncated; GitHub allows 60 an hour without a login, and the
   app names the time to try again when they are used up.
3. The files from raw.githubusercontent.com (not API calls), each checked
   against the tree's git blob SHA-1.
4. The sets you have installed, built by the pack tool's rules
   (`lib/src/data_pack/set_closure.dart`), plus system, output sheets, preview.

The copy goes to `<appData>/latest`, all or nothing, with its own records.
Nothing outside that folder is written. "Use the latest data" switches the app
to it (`fpDataChannel=latest`), "Back to the tested version" switches back, and
"Remove the latest copy" deletes it. The tested data is never touched.

## On disk (the app data folder, FP-192a)

| Path | What |
|---|---|
| `downloads/<zip>.<sha8>.part` | a download in progress; resumed with HTTP Range |
| `downloads/<zip>.<sha8>` | a verified zip, kept as a cache (every set at the pin: 6.9 MB in all; system.zip, 3.6 MB, is shared) |
| `downloads/rejected/<zip>` | the newest file that failed its check; never installed |
| `staging/<set>/` | an install in progress: `new/`, `backup/`, `journal.json` |
| `installed_files/<set>.json` | the files the set installed (FP-192d: updates and removal use it) |
| `data/`, `system/` | the installed data |
| `latest/` | the latest (not tested) copy, laid out the same way (FP-192d) |

Cached zips the app's list no longer names (an older pin's) are deleted after
each install and removal.

A set takes its own zip whole, and from the shared zips (system, the port
additions) only the data files under its own folders and everything outside
data/.

**Known limit:** a set installed before FP-192d (by FP-192c, only in test and
app-run folders; no release shipped it) has no file list: no update is
offered for it, and Remove deletes only its record. Remove that data folder
once by hand.

A set's zips (its own, system, the port additions) install together or not at
all: they are unpacked into `staging/<set>/new`, then moved into place under a
journal. Any failure rolls back. A journal left by a crash is rolled back at
the next start, before the data is read, unless it is marked committed (every
file was in place; only the record was missing).

## Trying it without hosting

```
dart run tool/pack_data.dart --pcgen <PCGen checkout> --out <folder>
dart run tool/serve_packs.dart <folder>
```

Then set the download address to `http://127.0.0.1:8765/`. The folder must
hold the zips of the same run as `assets/data_packs/packs.json`.
