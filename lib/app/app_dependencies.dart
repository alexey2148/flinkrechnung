import 'package:material_ui/material_ui.dart';

import '../core/app_strings.dart';
import '../data/database/app_database.dart';
import '../data/repositories/client_repository.dart';
import '../data/repositories/company_repository.dart';
import '../data/repositories/invoice_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/template_repository.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/csv_import_service.dart';
import '../services/pdf_invoice_service.dart';

/// Bundles all local repositories and services for the app and widget tests.
class AppDependencies {
  AppDependencies({
    required this.database,
    required this.companyRepository,
    required this.clientRepository,
    required this.templateRepository,
    required this.invoiceRepository,
    required this.settingsRepository,
    this.pdfInvoiceService = const PdfInvoiceService(),
    this.csvImportService = const CsvImportService(),
    this.backupService = const BackupService(),
    AppLockService? appLockService,
    AppLanguage initialLanguage = AppLanguage.de,
  })  : appLockService = appLockService ?? LocalAppLockService(),
        languageNotifier = ValueNotifier<AppLanguage>(initialLanguage);

  factory AppDependencies.createDefault({
    AppDatabase? database,
    AppLockService? appLockService,
    AppLanguage initialLanguage = AppLanguage.de,
  }) {
    final db = database ?? AppDatabase();
    return AppDependencies(
      database: db,
      companyRepository: CompanyRepository(db),
      clientRepository: ClientRepository(db),
      templateRepository: TemplateRepository(db),
      invoiceRepository: InvoiceRepository(db),
      settingsRepository: SettingsRepository(db),
      appLockService: appLockService,
      initialLanguage: initialLanguage,
    );
  }

  final AppDatabase database;
  final CompanyRepository companyRepository;
  final ClientRepository clientRepository;
  final TemplateRepository templateRepository;
  final InvoiceRepository invoiceRepository;
  final SettingsRepository settingsRepository;
  final PdfInvoiceService pdfInvoiceService;
  final CsvImportService csvImportService;
  final BackupService backupService;
  final AppLockService appLockService;
  final ValueNotifier<AppLanguage> languageNotifier;

  AppStrings get strings => AppStrings(languageNotifier.value);

  Future<void> setAppLanguage(AppLanguage language) async {
    await settingsRepository.setAppLanguage(language);
    languageNotifier.value = language;
  }
}
