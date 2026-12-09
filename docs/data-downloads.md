# Data set downloads (FP-192c)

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

With no address the app lists the sets with Download off, and "Install from a
file" (.pcglst, or Java's .zip/.pcz) still works.

## On disk (the app data folder, FP-192a)

| Path | What |
|---|---|
| `downloads/<zip>.<sha8>.part` | a download in progress; resumed with HTTP Range |
| `downloads/<zip>.<sha8>` | a verified zip, kept as a cache (every set at the pin: 6.9 MB in all; system.zip, 3.6 MB, is shared) |
| `downloads/rejected/<zip>` | the newest file that failed its check; never installed |
| `staging/<set>/` | an install in progress: `new/`, `backup/`, `journal.json` |
| `data/`, `system/` | the installed data |

A set's zips (its own, system, the port additions) install together or not at
all: they are unpacked into `staging/<set>/new`, then moved into place under a
journal. Any failure rolls back. A journal left by a crash is rolled back at
the next start, before the data is read.

## Trying it without hosting

```
dart run tool/pack_data.dart --pcgen <PCGen checkout> --out <folder>
dart run tool/serve_packs.dart <folder>
```

Then set the download address to `http://127.0.0.1:8765/`. The folder must
hold the zips of the same run as `assets/data_packs/packs.json`.
