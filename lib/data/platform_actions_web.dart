import 'dart:async';
import 'dart:js_interop';

@JS('window.open')
external JSAny? _windowOpen(String url, String target);

@JS('document.createElement')
external _DomElement _createElement(String tag);

@JS('document.body')
external _DomElement _body;

extension type _DomElement(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external set type(String value);
  external set accept(String value);
  external set onchange(JSFunction? handler);
  external _FileList? get files;
  external void click();
  external void remove();
  external void appendChild(_DomElement child);
}

extension type _FileList(JSObject _) implements JSObject {
  external int get length;
  external _File? item(int index);
}

extension type _File(JSObject _) implements JSObject {
  external JSPromise<JSString> text();
}

bool get platformSupportsFilePaths => false;

Future<bool> platformOpenExternalUrl(Uri uri) async {
  try {
    _windowOpen(uri.toString(), '_blank');
    return true;
  } catch (_) {
    return false;
  }
}

Future<String> platformDefaultExportPath(String filename) async => filename;

Future<String?> platformSaveTextFile(
  String filename,
  String content, {
  String? pathOverride,
}) async {
  try {
    final name = (pathOverride ?? '').trim().isNotEmpty
        ? pathOverride!.trim()
        : filename;
    final anchor = _createElement('a');
    anchor.href =
        'data:text/csv;charset=utf-8,${Uri.encodeComponent(content)}';
    anchor.download = name;
    _body.appendChild(anchor);
    anchor.click();
    anchor.remove();
    return name;
  } catch (_) {
    return null;
  }
}

Future<String?> platformReadTextFile(String path) async => null;

Future<String?> platformPickTextFile() async {
  try {
    final completer = Completer<String?>();
    final input = _createElement('input');
    input.type = 'file';
    input.accept = '.csv,text/csv';
    input.onchange = (() {
      () async {
        try {
          final files = input.files;
          if (files == null || files.length == 0) {
            if (!completer.isCompleted) completer.complete(null);
            return;
          }
          final file = files.item(0);
          if (file == null) {
            if (!completer.isCompleted) completer.complete(null);
            return;
          }
          final content = (await file.text().toDart).toDart;
          if (!completer.isCompleted) completer.complete(content);
        } catch (_) {
          if (!completer.isCompleted) completer.complete(null);
        } finally {
          input.remove();
        }
      }();
    }).toJS;
    _body.appendChild(input);
    input.click();
    return await completer.future.timeout(
      const Duration(minutes: 2),
      onTimeout: () {
        input.remove();
        return null;
      },
    );
  } catch (_) {
    return null;
  }
}
