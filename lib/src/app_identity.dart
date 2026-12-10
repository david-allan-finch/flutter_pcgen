// FP-192a, FP-207: the app's name, folder name and ids, in ONE place.
// The name is "PCGenApp" for now (David, 2026-12-09: "Use PCGenApp for
// now"; it may change again before or after release). A rename is a
// change here plus the build files that carry the same values, which
// test/fp207_app_name_test.dart checks against these constants:
// windows/ and linux/CMakeLists.txt BINARY_NAME, windows/runner/main.cpp
// (window title), windows/runner/Runner.rc (ProductName, CompanyName,
// FileDescription, InternalName, OriginalFilename; the settings folder is
// %APPDATA%\<CompanyName>\<ProductName>), linux APPLICATION_ID and
// my_application.cc (title), android namespace, applicationId, label and
// MainActivity package, the macOS and iOS bundle ids and names, and web/.
// The Dart package name (pubspec `name: flutter_pcgen`) and the repository
// name stay: they are not shown to the user.

/// FP-211 R1: the Java PCGen release the port follows. The exported sheets'
/// "Created using PCGen |EXPORT.VERSION|" then names it, then the app
/// (see exportVersion in pcgen_token_api.dart).
const String pcgenFollowedVersion = '6.09.08';

/// The name the user sees: window title, About, dialog titles.
const String appDisplayName = 'PCGenApp';

/// The app's folder name under the user's application data
/// (%LOCALAPPDATA%\PCGenApp on Windows), and the build's binary name.
const String appFolderName = 'PCGenApp';

/// Windows Runner.rc CompanyName: the settings folder is
/// %APPDATA%\<appCompany>\<appFolderName> (path_provider).
const String appCompany = 'io.github.david_allan_finch';

/// The macOS and iOS bundle id (Apple allows hyphens, not underscores): the
/// folder name off Windows comes from the bundle id
/// (getApplicationSupportDirectory).
const String macBundleId = 'io.github.david-allan-finch.pcgenapp';

/// The app id (Android namespace/applicationId, which need underscores;
/// Linux APPLICATION_ID).
const String appId = 'io.github.david_allan_finch.pcgenapp';
