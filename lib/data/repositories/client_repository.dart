import '../database/app_database.dart';
import '../models/client.dart';

/// Repository for local client management.
class ClientRepository {
  ClientRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<Client>> listClients({String? query}) async {
    final db = await _appDatabase.database;
    final trimmed = query?.trim() ?? '';
    final rows = trimmed.isEmpty
        ? await db.query('clients', orderBy: 'name COLLATE NOCASE ASC')
        : await db.query(
            'clients',
            where:
                'name LIKE ? OR contact_person LIKE ? OR email LIKE ? OR customer_number LIKE ?',
            whereArgs: List.filled(4, '%$trimmed%'),
            orderBy: 'name COLLATE NOCASE ASC',
          );
    return rows.map(Client.fromMap).toList();
  }

  Future<Client?> getById(int id) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'clients',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Client.fromMap(rows.first);
  }

  Future<Client> insert(Client client) async {
    final db = await _appDatabase.database;
    final now = DateTime.now();
    final toInsert = client.copyWith(createdAt: now, updatedAt: now);
    final id = await db.insert('clients', toInsert.toMap());
    return toInsert.copyWith(id: id);
  }

  Future<Client> update(Client client) async {
    if (client.id == null) {
      throw ArgumentError('Kunde ohne ID kann nicht aktualisiert werden.');
    }
    final db = await _appDatabase.database;
    final updated = client.copyWith(updatedAt: DateTime.now());
    await db.update(
      'clients',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [client.id],
    );
    return updated;
  }

  Future<void> delete(int id) async {
    final db = await _appDatabase.database;
    await db.delete('clients', where: 'id = ?', whereArgs: [id]);
  }
}
