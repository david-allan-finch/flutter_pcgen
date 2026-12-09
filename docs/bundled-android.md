# The Android "bundled" flavor (FP-192f, interim)

FP-192 D8: until the downloader (FP-192c) is done, an Android build can carry
the data packs inside the APK. This is **off by default**.

| Flavor | How to build | Data |
|---|---|---|
| standard | `flutter build apk --flavor standard` | none: the app asks for data on first start |
| bundled | fill `assets/bundled_packs/` (below), then `flutter build apk --flavor bundled` | the five sets, system, port additions |

Android builds must name a flavor (`--flavor standard` or `--flavor bundled`):
the pubspec has no `default-flavor`, because one would move every desktop
build's output folder (`build/windows/x64/<flavor>/runner/...`). Desktop and
iOS builds have no flavors and never carry the packs folder.

Building or shipping a bundled APK is a **release** and needs David's word.

Steps for a bundled build:

1. `dart run tool/pack_data.dart --pcgen <PCGen checkout at the pin> --out assets/bundled_packs`
   (the only folder inside this repository the tool writes to; it checks the
   output is gitignored first).
2. `flutter build apk --flavor bundled`
3. Check the build: `dart run tool/check_release_files.dart --bundled build/app/outputs/flutter-apk/app-bundled-release.apk`.

On a first start with no data, the bundled build checks each zip against
`packs.json` (size and SHA-256), unzips the set zips, then system, then the
port additions into the app's packs folder, deletes the list's `removes`,
and records the sets as installed (`lib/src/data_pack/bundled_packs.dart`).

Every other build: `dart run tool/check_release_files.dart <build output>`
fails if it carries any PCGen data or the bundled packs folder.
