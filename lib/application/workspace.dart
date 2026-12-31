import 'package:flutter/foundation.dart';

import '../domain/society.dart';

class Workspace extends ChangeNotifier {
  final SocietyRepository repository;
  Workspace(this.repository);
  List<Society> societies = [];
  Society? selected;
  Society get current => selected!;
  int year = 0;
  int _selection = 0;
  Future<void> load() async {
    societies = await repository.all();
    notifyListeners();
  }

  void select(Society? society, [int? fy]) {
    if (society != null && fy != null && !society.years.contains(fy)) {
      throw StateError('Invalid society year');
    }
    _selection++;
    selected = society;
    year = fy ?? society?.years.last ?? 0;
    notifyListeners();
  }

  Future<void> create(Fields profile, int fy) async {
    final selection = _selection;
    final s = await repository.create(profile, fy);
    societies = [...societies, s];
    if (selection == _selection) {
      select(s);
    } else {
      notifyListeners();
    }
  }

  Future<void> submit(Command command) async {
    final selection = _selection;
    final s = await repository.execute(
      current.id,
      current.revision,
      year,
      command,
    );
    if (societies.any((old) => old.id == s.id && old.revision > s.revision)) {
      return;
    }
    societies = [
      for (final old in societies)
        if (old.id == s.id) s else old,
    ];
    if (selection != _selection) {
      notifyListeners();
      return;
    }
    select(s, command is AddYear ? command.year : year);
  }
}
