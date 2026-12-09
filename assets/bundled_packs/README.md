# Bundled data packs (FP-192f, interim)

This folder is empty in the repository apart from this file. It is an asset
folder of the Android **bundled** flavor only (pubspec `flavors: [bundled]`);
every other build leaves it out.

To fill it, run the pack tool (FP-192b) with this folder as its output:

    dart run tool/pack_data.dart --pcgen <PCGen checkout> --out assets/bundled_packs

The tool writes here only after `git check-ignore` confirms the files are
ignored (.gitignore: `assets/bundled_packs/*`, `!assets/bundled_packs/README.md`).
Never commit the zips. See docs/bundled-android.md.
