import 'package:sembast/sembast.dart';

import 'database_io.dart' if (dart.library.js_interop) 'database_web.dart';

class RecentServicesStore {
  RecentServicesStore({Future<Database>? database})
    : _database = database ?? openLocalDatabase();

  final Future<Database> _database;
  final _records = stringMapStoreFactory.store('recent_services');

  Finder _latest(String userId) => Finder(
    filter: Filter.equals('owner', userId),
    sortOrders: [SortOrder('viewed_at', false)],
  );

  Future<List<String>> load(String userId) async {
    final database = await _database;
    final rows = await _records.find(database, finder: _latest(userId));
    return [for (final row in rows) row['service'] as String];
  }

  Future<void> record(String userId, String serviceId) async {
    final database = await _database;
    await database.transaction((transaction) async {
      await _records.record('$userId/$serviceId').put(transaction, {
        'owner': userId,
        'service': serviceId,
        'viewed_at': DateTime.now().microsecondsSinceEpoch,
      });
      final oldest = await _records.findKeys(
        transaction,
        finder: (_latest(userId)..offset = 12),
      );
      await _records.records(oldest).delete(transaction);
    });
  }
}
