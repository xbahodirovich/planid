import 'package:drift/drift.dart';

import '../model/node.dart';

/// One item, shown three ways. Unlimited nesting via [parentId].
class Nodes extends Table {
  TextColumn get id => text()();
  TextColumn get parentId => text().nullable().references(Nodes, #id)();
  TextColumn get title => text().withLength(min: 1, max: 500)();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get type => intEnum<NodeType>()();
  IntColumn get status => intEnum<NodeStatus>()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
