import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('sqlite3mc chargé', () {
    final db = sqlite3.openInMemory();
    final r = db.select('PRAGMA cipher');
    expect(r.first.values.first, isNotNull);
    db.dispose();
  });
}
