import 'platform_actions_io.dart'
    if (dart.library.js_interop) 'platform_actions_web.dart';

bool get supportsFilePaths => platformSupportsFilePaths;

Future<bool> openExternalUrl(Uri uri) => platformOpenExternalUrl(uri);

Future<String> defaultExportPath(String filename) =>
    platformDefaultExportPath(filename);

Future<String?> saveTextFile(
  String filename,
  String content, {
  String? pathOverride,
}) => platformSaveTextFile(filename, content, pathOverride: pathOverride);

Future<String?> readTextFile(String path) => platformReadTextFile(path);

Future<String?> pickTextFile() => platformPickTextFile();
