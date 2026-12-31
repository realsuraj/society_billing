import '../domain/society.dart';
import 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart';

Future<SocietyRepository> openRepository() => openPlatformRepository();
