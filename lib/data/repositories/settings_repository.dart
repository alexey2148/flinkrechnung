import 'package:sqflite/sqflite.dart';

import '../../core/app_strings.dart';
import '../database/app_database.dart';

/// Local security, backup reminder, and language settings for the app.
class AppSecuritySettings {
  const AppSecuritySettings({
    this.lastBackupAt,
    this.finalizedSinceBackup = 0,
    this.backupReminderThreshold = 5,
    this.biometricLockEnabled = false,
    this.appLanguage = AppLanguage.de,
  });

  final DateTime? lastBackupAt;
  final int finalizedSinceBackup;
  final int backupReminderThreshold;
  final bool biometricLockEnabled;
  final AppLanguage appLanguage;

  bool get shouldRemindBackup =>
      backupReminderThreshold > 0 &&
      finalizedSinceBackup >= backupReminderThreshold;
}

/// Manages backup status and optional app lock settings in SQLite.
class SettingsRepository {
  SettingsRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  static const _keyLastBackupAt = 'last_backup_at';
  static const _keyFinalizedSinceBackup = 'finalized_since_backup';
  static const _keyBackupThreshold = 'backup_reminder_threshold';
  static const _keyBiometricLock = 'biometric_lock_enabled';
  static const _keyAppLanguage = 'app_language';

  Future<AppSecuritySettings> getSettings() async {
    final db = await _appDatabase.database;
    final rows = await db.query('app_settings');
    final map = <String, String>{
      for (final row in rows)
        row['key']! as String: row['value']! as String,
    };

    final rawLastBackup = map[_keyLastBackupAt];
    return AppSecuritySettings(
      lastBackupAt: rawLastBackup != null && rawLastBackup.isNotEmpty
          ? DateTime.tryParse(rawLastBackup)
          : null,
      finalizedSinceBackup:
          int.tryParse(map[_keyFinalizedSinceBackup] ?? '0') ?? 0,
      backupReminderThreshold:
          int.tryParse(map[_keyBackupThreshold] ?? '5') ?? 5,
      biometricLockEnabled: map[_keyBiometricLock] == '1',
      appLanguage: AppLanguage.fromCode(map[_keyAppLanguage]),
    );
  }

  Future<void> setAppLanguage(AppLanguage language) async {
    await _put(_keyAppLanguage, language.code);
  }

  Future<void> setBiometricLockEnabled(bool enabled) async {
    await _put(_keyBiometricLock, enabled ? '1' : '0');
  }

  Future<void> setBackupReminderThreshold(int threshold) async {
    final normalized = threshold < 1 ? 1 : threshold;
    await _put(_keyBackupThreshold, normalized.toString());
  }

  Future<void> recordBackupCompleted({DateTime? at}) async {
    final timestamp = (at ?? DateTime.now()).toIso8601String();
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.insert(
        'app_settings',
        {'key': _keyLastBackupAt, 'value': timestamp},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'app_settings',
        {'key': _keyFinalizedSinceBackup, 'value': '0'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> _put(String key, String value) async {
    final db = await _appDatabase.database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
