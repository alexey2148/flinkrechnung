import 'dart:async';
import 'dart:developer' as developer;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/money.dart';
import '../../data/repositories/settings_repository.dart';
import '../../services/backup_crypto_service.dart';
import '../../services/backup_service.dart';

/// Verwaltung von 1-Klick-ZIP-Backups, Wiederherstellung und App-Sperre.
class BackupAndSecurityScreen extends StatefulWidget {
  const BackupAndSecurityScreen({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<BackupAndSecurityScreen> createState() =>
      _BackupAndSecurityScreenState();
}

class _BackupAndSecurityScreenState extends State<BackupAndSecurityScreen> {
  AppSecuritySettings _settings = const AppSecuritySettings();
  bool _deviceAuthAvailable = false;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.deps.backupService.cleanupLegacyBackupsDirectory());
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final settings = await widget.deps.settingsRepository.getSettings();
    final authAvailable =
        await widget.deps.appLockService.isDeviceAuthAvailable();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _deviceAuthAvailable = authAvailable;
      _loading = false;
    });
  }

  /// Fragt optional ein Verschlüsselungspasswort ab.
  /// Gibt `null` zurück bei Abbruch, `''` für unverschlüsselt, oder das Passwort.
  Future<String?> _promptEncryptionPassword() {
    return showDialog<String>(
      context: context,
      builder: (_) => _EncryptionPasswordDialog(strings: widget.deps.strings),
    );
  }

  /// Fragt das Passwort zum Entschlüsseln eines bestehenden Backups ab.
  Future<String?> _promptDecryptPassword() {
    return showDialog<String>(
      context: context,
      builder: (_) => _DecryptPasswordDialog(strings: widget.deps.strings),
    );
  }

  Future<void> _saveBackupToCloud() async {
    final s = widget.deps.strings;
    final password = await _promptEncryptionPassword();
    if (password == null || !mounted) return;
    final encrypted = password.isNotEmpty;

    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final created = await widget.deps.backupService.createBackupZipBytes(
        companyRepository: widget.deps.companyRepository,
        clientRepository: widget.deps.clientRepository,
        templateRepository: widget.deps.templateRepository,
        invoiceRepository: widget.deps.invoiceRepository,
        createdAt: now,
      );

      final outBytes = encrypted
          ? await widget.deps.backupService.cryptoService.encryptZip(
              plainZipBytes: created.bytes,
              password: password,
              createdAt: now,
            )
          : created.bytes;

      final savedUri = await FilePicker.saveFile(
        fileName: BackupService.buildBackupFileName(now, encrypted: encrypted),
        bytes: outBytes,
        mimeType: 'application/zip',
        dialogTitle: s.saveBackupToCloudButton,
      );

      if (!mounted) return;
      if (savedUri == null && !kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.backupSaveCancelled)),
        );
        return;
      }

      await widget.deps.settingsRepository.recordBackupCompleted(at: now);
      if (!mounted) return;
      await _loadStatus();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.backupSavedToCloud(
              created.preview.invoiceCount,
              created.preview.pdfCount,
            ),
          ),
        ),
      );
    } on Exception catch (e, st) {
      developer.log('Backup operation failed', name: 'BackupAndSecurity', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.backupFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAndShareBackup() async {
    final s = widget.deps.strings;
    final password = await _promptEncryptionPassword();
    if (password == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await widget.deps.backupService.exportBackupToFile(
        companyRepository: widget.deps.companyRepository,
        clientRepository: widget.deps.clientRepository,
        templateRepository: widget.deps.templateRepository,
        invoiceRepository: widget.deps.invoiceRepository,
        settingsRepository: widget.deps.settingsRepository,
        password: password.isEmpty ? null : password,
      );

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(result.file.path, mimeType: 'application/zip')],
          subject: 'FlinkRechnung Backup',
          text: s.backupCreated(
            result.preview.invoiceCount,
            result.preview.pdfCount,
          ),
        ),
      );

      if (!mounted) return;
      await _loadStatus();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.backupCreated(
              result.preview.invoiceCount,
              result.preview.pdfCount,
            ),
          ),
        ),
      );
    } on Exception catch (e, st) {
      developer.log('Backup operation failed', name: 'BackupAndSecurity', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.backupFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportAllPdfsZip() async {
    final s = widget.deps.strings;
    final choice = kIsWeb
        ? 'cloud'
        : await showModalBottomSheet<String>(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: Text(s.saveBackupToCloudButton),
                    onTap: () => Navigator.of(context).pop('cloud'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.share_outlined),
                    title: Text(s.shareActionLabel),
                    onTap: () => Navigator.of(context).pop('share'),
                  ),
                ],
              ),
            ),
          );
    if (choice == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final invoices = await widget.deps.invoiceRepository.listInvoices();
      if (choice == 'cloud') {
        final profile =
            kIsWeb ? await widget.deps.companyRepository.getProfile() : null;
        final bytes = await widget.deps.backupService.createAllPdfsZipBytes(
          invoices: invoices,
          pdfInvoiceService: kIsWeb ? widget.deps.pdfInvoiceService : null,
          profile: profile,
        );
        if (!mounted) return;
        if (bytes == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.noPdfsYet)),
          );
          return;
        }
        final savedUri = await FilePicker.saveFile(
          fileName: BackupService.buildPdfsZipFileName(DateTime.now()),
          bytes: bytes,
          mimeType: 'application/zip',
          dialogTitle: s.exportAllPdfsTitle,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedUri == null && !kIsWeb
                  ? s.backupSaveCancelled
                  : s.pdfsSavedToCloud,
            ),
          ),
        );
        return;
      }

      final zipFile = await widget.deps.backupService.exportAllPdfsZip(
        invoices: invoices,
      );
      if (!mounted) return;
      if (zipFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.noPdfsYet)),
        );
        return;
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(zipFile.path, mimeType: 'application/zip')],
          subject: s.exportAllPdfsTitle,
        ),
      );
    } on Exception catch (e, st) {
      developer.log('PDF ZIP export failed', name: 'BackupAndSecurity', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.pdfExportFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndRestoreBackup() async {
    final s = widget.deps.strings;
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      var bytes = await picked.readAsBytes();
      if (widget.deps.backupService.isEncryptedBackup(bytes)) {
        if (!mounted) return;
        setState(() => _busy = false);
        final password = await _promptDecryptPassword();
        if (password == null || !mounted) return;
        setState(() => _busy = true);
        bytes = await widget.deps.backupService.decryptBackupZip(
          zipBytes: bytes,
          password: password,
        );
      }

      final preview = widget.deps.backupService.inspectBackupZip(bytes);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.restoreDialogTitle),
          content: Text(
            s.restoreDialogContent(
              date: MoneyFormatter.formatDate(preview.createdAt, language: s.lang),
              companyName: preview.companyName,
              clients: preview.clientCount,
              templates: preview.templateCount,
              invoices: preview.invoiceCount,
              pdfs: preview.pdfCount,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s.restoreConfirmButton),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      await widget.deps.backupService.restoreFromZipBytes(
        zipBytes: bytes,
        appDatabase: widget.deps.database,
        settingsRepository: widget.deps.settingsRepository,
      );

      if (!mounted) return;
      await _loadStatus();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.backupRestored(preview.invoiceCount, preview.pdfCount),
          ),
        ),
      );
    } on BackupWrongPasswordException catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.wrongPasswordError)),
      );
    } on BackupValidationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } on Exception catch (e, st) {
      developer.log('Restore backup failed', name: 'BackupAndSecurity', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.restoreFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    final s = widget.deps.strings;
    if (enable) {
      if (!_deviceAuthAvailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.deviceAuthNotConfigured)),
        );
        return;
      }
      final ok = await widget.deps.appLockService.authenticate(
        reason: s.enableAppLockReason,
      );
      if (!ok) return;
    }

    await widget.deps.setBiometricLockEnabled(enable);
    await _loadStatus();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final lastBackup = _settings.lastBackupAt;
    final lastBackupText = lastBackup == null
        ? s.noBackupYet
        : '${MoneyFormatter.formatDate(lastBackup, language: s.lang)} '
            '${lastBackup.hour.toString().padLeft(2, '0')}:'
            '${lastBackup.minute.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: Text(s.backupSecurityCardTitle),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.verified_user_rounded,
                                size: 22,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                s.backupHeroTitle,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.tr(
                            'Letztes Backup: $lastBackupText',
                            'Last backup: $lastBackupText',
                          ),
                        ),
                        Text(
                          s.tr(
                            'Neue finalisierte Rechnungen seit letztem Backup: ${_settings.finalizedSinceBackup}',
                            'New finalized invoices since last backup: ${_settings.finalizedSinceBackup}',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                s.encryptionStatusBadge,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _saveBackupToCloud,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: Text(
                              s.saveBackupToCloudButton,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        if (!kIsWeb) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _createAndShareBackup,
                              icon: const Icon(Icons.share_outlined),
                              label: Text(
                                s.shareBackupButton,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.cloudStorageHintTitle,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.cloudStorageHintBody,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.picture_as_pdf_outlined),
                        title: Text(s.exportAllPdfsTitle),
                        subtitle: Text(s.exportAllPdfsSubtitle),
                        onTap: _busy ? null : _exportAllPdfsZip,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.restore_outlined),
                        title: Text(s.restoreBackupTitle),
                        subtitle: Text(s.restoreBackupSubtitle),
                        onTap: _busy ? null : _pickAndRestoreBackup,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s.accessAndReminderSection,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _settings.biometricLockEnabled,
                        onChanged: _busy ? null : _toggleBiometricLock,
                        title: Text(s.appLockTitle),
                        subtitle: Text(
                          _deviceAuthAvailable
                              ? s.appLockAvailable
                              : s.appLockUnavailable,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: Text(s.backupReminderLabel),
                        subtitle: Text(
                          s.backupReminderAfter(
                            _settings.backupReminderThreshold,
                          ),
                        ),
                        trailing: DropdownButton<int>(
                          value: _settings.backupReminderThreshold,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 3, child: Text('3')),
                            DropdownMenuItem(value: 5, child: Text('5')),
                            DropdownMenuItem(value: 10, child: Text('10')),
                          ],
                          onChanged: _busy
                              ? null
                              : (val) async {
                                  if (val == null) return;
                                  await widget.deps.settingsRepository
                                      .setBackupReminderThreshold(val);
                                  await _loadStatus();
                                },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _EncryptionPasswordDialog extends StatefulWidget {
  const _EncryptionPasswordDialog({required this.strings});

  final AppStrings strings;

  @override
  State<_EncryptionPasswordDialog> createState() =>
      _EncryptionPasswordDialogState();
}

class _EncryptionPasswordDialogState extends State<_EncryptionPasswordDialog> {
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _encryptEnabled = true;
  bool _obscure = true;
  String? _errorText;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.encryptDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _encryptEnabled,
              onChanged: (val) => setState(() {
                _encryptEnabled = val;
                _errorText = null;
              }),
              title: Text(s.encryptBackupSwitchTitle),
              subtitle: Text(s.encryptBackupSwitchSubtitle),
            ),
            if (_encryptEnabled) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _passwordCtrl,
                obscureText: _obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: s.backupPasswordField,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _confirmCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: s.confirmPasswordField,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.passwordForgetWarning,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                s.unencryptedWarning,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
              ),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_encryptEnabled) {
              Navigator.of(context).pop('');
              return;
            }
            final pw = _passwordCtrl.text;
            if (pw.length < 8) {
              setState(() => _errorText = s.passwordTooShort);
              return;
            }
            if (pw != _confirmCtrl.text) {
              setState(() => _errorText = s.passwordsDoNotMatch);
              return;
            }
            Navigator.of(context).pop(pw);
          },
          child: Text(s.continueButton),
        ),
      ],
    );
  }
}

class _DecryptPasswordDialog extends StatefulWidget {
  const _DecryptPasswordDialog({required this.strings});

  final AppStrings strings;

  @override
  State<_DecryptPasswordDialog> createState() => _DecryptPasswordDialogState();
}

class _DecryptPasswordDialogState extends State<_DecryptPasswordDialog> {
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.unlockBackupDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.unlockBackupDialogBody),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscure,
            autofocus: true,
            decoration: InputDecoration(
              labelText: s.backupPasswordField,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_passwordCtrl.text),
          child: Text(s.unlockBackupButton),
        ),
      ],
    );
  }
}
