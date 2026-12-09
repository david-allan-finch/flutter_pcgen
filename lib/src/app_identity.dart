// FP-192a: the app's name, folder name and id, in ONE place (FP-192 D4b:
// the proper name is open until before release, FP-193). A rename is a
// change here plus the build files that carry the same values, which
// test/fp192a_data_folders_test.dart (group 1) checks against these constants:
// pubspec.yaml `name`, windows/ and linux/CMakeLists.txt BINARY_NAME,
// linux APPLICATION_ID, android namespace and applicationId, and
// windows/runner/Runner.rc ProductName and CompanyName (the settings
// folder is %APPDATA%\<CompanyName>\<ProductName>), and the macOS
// bundle id in macos/Runner/Configs/AppInfo.xcconfig.

/// The working name (FP-192 D4b): the app's folder name under the user's
/// application data, and the build's binary name.
const String appFolderName = 'flutter_pcgen';

/// Windows Runner.rc CompanyName: the settings folder is
/// %APPDATA%\<appCompany>\<appFolderName> (path_provider).
const String appCompany = 'com.example';

/// The macOS bundle id (Flutter's default form): the folder name off
/// Windows comes from the bundle id (getApplicationSupportDirectory).
const String macBundleId = 'com.example.flutterPcgen';

/// The app id (Android namespace/applicationId, Linux APPLICATION_ID).
const String appId = 'com.example.flutter_pcgen';
