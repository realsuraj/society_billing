import 'package:material_ui/material_ui.dart';

import 'application/workspace.dart';
import 'data/storage.dart';
import 'presentation/ui.dart' show Desk;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final repo = await openRepository();
    final model = Workspace(repo);
    await model.load();
    runApp(Desk(model));
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: main,
              child: Text(
                'Local storage unavailable (${e.runtimeType}). Retry',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
