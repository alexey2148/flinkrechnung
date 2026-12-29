import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/company_profile.dart';

/// Repository for the user's company / freelancer profile.
class CompanyRepository {
  CompanyRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<CompanyProfile> getProfile() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'company_profile',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) {
      const fallback = CompanyProfile(companyName: '');
      await db.insert(
        'company_profile',
        fallback.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return fallback;
    }
    return CompanyProfile.fromMap(rows.first);
  }

  Future<CompanyProfile> saveProfile(CompanyProfile profile) async {
    final db = await _appDatabase.database;
    final normalized = profile.copyWith(
      id: 1,
      nextInvoiceNumber:
          profile.nextInvoiceNumber < 1 ? 1 : profile.nextInvoiceNumber,
      invoiceNumberPadding:
          profile.invoiceNumberPadding < 1 ? 1 : profile.invoiceNumberPadding,
    );
    await db.insert(
      'company_profile',
      normalized.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return normalized;
  }
}
