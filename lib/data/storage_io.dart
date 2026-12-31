import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../domain/society.dart';
import 'local.dart';

Future<SocietyRepository> openPlatformRepository() async {
  final desktop = Platform.isWindows || Platform.isLinux;
  if (desktop) sqfliteFfiInit();
  var path = 'society_desk.db';
  if (Platform.isWindows) {
    final folder = Directory(
      '${Platform.environment['LOCALAPPDATA']}\\SocietyDesk',
    );
    await folder.create(recursive: true);
    path = '${folder.path}\\society_desk.db';
  }
  return LocalRepository.open(
    desktop ? databaseFactoryFfi : databaseFactory,
    path,
  );
}
