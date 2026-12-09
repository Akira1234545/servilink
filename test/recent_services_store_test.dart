import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_io.dart';
import 'package:servilink/local/recent_services_store.dart';

void main() {
  test('Persiste las fichas recientes y las separa por usuario', () async {
    final folder = await Directory.systemTemp.createTemp('servilink_db_test');
    final path = '${folder.path}/recent.db';
    final first = await databaseFactoryIo.openDatabase(path);
    final store = RecentServicesStore(database: Future.value(first));
    for (var i = 0; i < 13; i++) {
      await store.record('cuenta-a', 'servicio-$i');
    }
    await store.record('cuenta-b', 'servicio-0');
    await first.close();
    final reopened = await databaseFactoryIo.openDatabase(path);
    try {
      final history = RecentServicesStore(database: Future.value(reopened));
      final recent = await history.load('cuenta-a');
      expect(recent, hasLength(12));
      expect(recent.first, 'servicio-12');
      expect(recent, isNot(contains('servicio-0')));
      expect(await history.load('cuenta-b'), ['servicio-0']);
    } finally {
      await reopened.close();
      await folder.delete(recursive: true);
    }
  });
}
