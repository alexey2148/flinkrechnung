import '../database/app_database.dart';
import '../models/service_template.dart';

/// Repository for reusable service templates.
class TemplateRepository {
  TemplateRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<ServiceTemplate>> listTemplates() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'service_templates',
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(ServiceTemplate.fromMap).toList();
  }

  Future<ServiceTemplate> insert(ServiceTemplate template) async {
    final db = await _appDatabase.database;
    final id = await db.insert('service_templates', template.toMap());
    return template.copyWith(id: id);
  }

  Future<ServiceTemplate> update(ServiceTemplate template) async {
    if (template.id == null) {
      throw ArgumentError('Vorlage ohne ID kann nicht aktualisiert werden.');
    }
    final db = await _appDatabase.database;
    await db.update(
      'service_templates',
      template.toMap(),
      where: 'id = ?',
      whereArgs: [template.id],
    );
    return template;
  }

  Future<void> delete(int id) async {
    final db = await _appDatabase.database;
    await db.delete('service_templates', where: 'id = ?', whereArgs: [id]);
  }
}
