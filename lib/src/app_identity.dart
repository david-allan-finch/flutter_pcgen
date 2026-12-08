// FP-192a: the app's name, folder name and id, in ONE place (FP-192 D4b:
// the proper name is open until before release, FP-193). A rename is a
// change here plus the build files that carry the same values, which
// test/fp192a_app_identity_test.dart checks against these constants:
// pubspec.yaml `name`, windows/ and linux/CMakeLists.txt BINARY_NAME,
// linux APPLICATION_ID, android namespace and applicationId, and
// windows/runner/Runner.rc ProductName.

/// The working name (FP-192 D4b): the app's folder name under the user's
/// application data, and the build's binary name.
const String appFolderName = 'flutter_pcgen';

/// The app id (Android namespace/applicationId, Linux APPLICATION_ID).
const String appId = 'com.example.flutter_pcgen';
