import 'dart:io';

import 'package:path/path.dart' as p;

bool get platformSupportsFilePaths => true;

Future<bool> platformOpenExternalUrl(Uri uri) async {
  try {
    if (Platform.isWindows) {
      await Process.start('rundll32.exe', [
        'url.dll,FileProtocolHandler',
        uri.toString(),
      ], mode: ProcessStartMode.detached);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', [
        uri.toString(),
      ], mode: ProcessStartMode.detached);
      return true;
    }
    if (Platform.isLinux) {
      await Process.start('xdg-open', [
        uri.toString(),
      ], mode: ProcessStartMode.detached);
      return true;
    }
  } catch (_) {
    return false;
  }
  return false;
}

Directory _downloadsDirectory() {
  final home =
      Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '';
  if (home.isNotEmpty) {
    final downloads = Directory(p.join(home, 'Downloads'));
    if (downloads.existsSync()) return downloads;
    return Directory(home);
  }
  return Directory.current;
}

Future<String> platformDefaultExportPath(String filename) async =>
    p.join(_downloadsDirectory().path, filename);

Future<String?> platformSaveTextFile(
  String filename,
  String content, {
  String? pathOverride,
}) async {
  final targetPath = (pathOverride ?? '').trim().isNotEmpty
      ? pathOverride!.trim()
      : await platformDefaultExportPath(filename);
  final file = File(targetPath);
  await file.parent.create(recursive: true);
  await file.writeAsString(content, flush: true);
  return file.path;
}

Future<String?> platformReadTextFile(String path) async {
  final target = path.trim();
  if (target.isEmpty) throw StateError('Enter a CSV file path');
  final file = File(target);
  if (!await file.exists()) {
    throw StateError('File not found: $target');
  }
  return file.readAsString();
}

Future<String?> platformPickTextFile() async {
  if (!Platform.isWindows) return null;
  try {
    final result = await Process.run('powershell.exe', [
      '-NoProfile',
      '-STA',
      '-Command',
      "Add-Type -AssemblyName System.Windows.Forms; "
          "\$d = New-Object System.Windows.Forms.OpenFileDialog; "
          "\$d.Filter = 'CSV files (*.csv)|*.csv|All files (*.*)|*.*'; "
          "if (\$d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output \$d.FileName }",
    ]);
    if (result.exitCode != 0) return null;
    final selected = result.stdout.toString().trim();
    if (selected.isEmpty) return null;
    return await File(selected).readAsString();
  } catch (_) {
    return null;
  }
}
