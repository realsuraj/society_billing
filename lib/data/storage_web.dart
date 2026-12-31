import 'dart:convert';
import 'dart:js_interop';

import '../domain/operations.dart';
import '../domain/society.dart';
import 'demo.dart';

@JS('localStorage')
external _BrowserStorage? get _localStorage;

extension type _BrowserStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

Future<SocietyRepository> openPlatformRepository() async =>
    WebRepository.open();

class WebRepository implements SocietyRepository {
  static const storageKey = 'society_desk.societies.v1';
  final _BrowserStorage? _storage;
  String? _memory;

  WebRepository._(this._storage);

  static WebRepository open() {
    _BrowserStorage? storage;
    try {
      storage = _localStorage;
    } catch (_) {
      storage = null;
    }
    final repo = WebRepository._(storage);
    if (repo._readRaw() == null) {
      repo._writeAll(demoSocieties());
    }
    return repo;
  }

  String? _readRaw() {
    if (_storage != null) {
      try {
        return _storage.getItem(storageKey);
      } catch (_) {
        return _memory;
      }
    }
    return _memory;
  }

  void _writeRaw(String payload) {
    _memory = payload;
    if (_storage != null) {
      try {
        _storage.setItem(storageKey, payload);
      } catch (_) {
        // Fall back to in-memory data if browser storage is blocked or full.
      }
    }
  }

  List<Society> _readAll() {
    final raw = _readRaw();
    if (raw == null) return demoSocieties();
    final list = jsonDecode(raw) as List<dynamic>;
    return [for (final item in list) Society.read(item as Json)];
  }

  void _writeAll(List<Society> societies) {
    _writeRaw(jsonEncode([for (final s in societies) s.toJson()]));
  }

  @override
  Future<List<Society>> all() async => _readAll();

  @override
  Future<Society> create(Fields profile, int year) async {
    final name = (profile['Name'] ?? '').trim();
    final city = (profile['City'] ?? '').trim();
    require(
      name.isNotEmpty && city.isNotEmpty && year >= 1900 && year <= 2200,
      'Enter name, city and a valid starting year',
    );
    final items = _readAll();
    require(
      !items.any((e) => e.name.toLowerCase() == name.toLowerCase()),
      'Society name already exists',
    );
    var id = DateTime.now().microsecondsSinceEpoch.toString();
    var suffix = 1;
    while (items.any((e) => e.id == id)) {
      id = '${DateTime.now().microsecondsSinceEpoch}_${suffix++}';
    }
    final s = Society.create(id, {
      'Name': name,
      ...profile.map((k, v) => MapEntry(k, v.trim())),
    }, year);
    items.add(s);
    _writeAll(items);
    return s;
  }

  @override
  Future<Society> execute(
    String id,
    int revision,
    int year,
    Command command,
  ) async {
    final items = _readAll();
    final index = items.indexWhere((e) => e.id == id);
    require(index != -1, 'Society not found');
    final s = items[index];
    if (s.replay(year, command)) return s;
    require(
      s.revision == revision,
      'Changes detected. Reopen this society.',
    );
    s.apply(year, command);
    items[index] = s;
    _writeAll(items);
    return s;
  }
}
