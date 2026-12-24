import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../model/node.dart';
import 'tables.dart';

part 'database.g.dart';
part 'node_dao.dart';

/// SQLite database. Uses the sqlite3 3.x build hooks — no
/// sqlite3_flutter_libs needed on macOS, Android or iOS.
@DriftDatabase(tables: [Nodes], daos: [NodeDao])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// In-memory database for tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'planid.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
