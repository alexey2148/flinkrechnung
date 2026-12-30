import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printing/printing.dart';
import 'package:flinkrechnung/app/app_dependencies.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/core/ios_theme.dart';
import 'package:flinkrechnung/data/database/app_database.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';
import 'package:flinkrechnung/data/models/service_template.dart';
import 'package:flinkrechnung/features/backup/backup_and_security_screen.dart';
import 'package:flinkrechnung/features/invoices/csv_import_screen.dart';
import 'package:flinkrechnung/features/invoices/invoice_editor_screen.dart';
import 'package:flinkrechnung/features/invoices/invoice_pdf_screen.dart';
import 'package:flinkrechnung/features/profile/company_profile_screen.dart';
import 'package:flinkrechnung/main.dart';
import 'package:flinkrechnung/services/app_lock_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAppLockService implements AppLockService {
  _FakeAppLockService({required this.resultOnAuthenticate});

  bool resultOnAuthenticate;

  @override
  Future<bool> isDeviceAuthAvailable() async => true;

  @override
  Future<bool> authenticate({required String reason}) async =>
      resultOnAuthenticate;
}

void main() {
  sqfliteFfiInit();

  testWidgets('Hauptnavigation zwischen Rechnungen, Kunden, Profil und Backups funktioniert',
      (WidgetTester tester) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
    });
    final deps = AppDependencies.createDefault(
      database: db,
      appLockService: _FakeAppLockService(resultOnAuthenticate: true),
    );

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('FlinkRechnung'), findsOneWidget);
    expect(find.text('Offene Rechnungen'), findsOneWidget);

    await tester.tap(find.text('Kunden'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Kunden & Vorlagen'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Mein Profil & Layout'), findsOneWidget);

    await tester.tap(find.text('Backups & Datensicherheit'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('100 % lokale Datenhaltung'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Live-Sprachwechsel auf Englisch testen.
    await tester.tap(find.text('English'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Profile & Layout'), findsOneWidget);
    expect(find.text('Invoices'), findsOneWidget);
    expect(deps.languageNotifier.value, AppLanguage.en);

    await tester.tap(find.text('Invoices'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Open invoices'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('App-Sperre blockiert Zugriff bis Authentifizierung erfolgreich ist',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    final fakeAuth = _FakeAppLockService(resultOnAuthenticate: false);

    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: fakeAuth,
      );
      await deps.settingsRepository.setBiometricLockEnabled(true);
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('FlinkRechnung ist geschützt'), findsOneWidget);
    expect(find.text('Offene Rechnungen'), findsNothing);

    fakeAuth.resultOnAuthenticate = true;
    await tester.tap(find.text('Entsperren'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Offene Rechnungen'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('InvoiceEditorScreen verursacht keinen Overflow auf kleinem iPhone-Display',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(database: db);
      await deps.templateRepository.insert(
        const ServiceTemplate(
          title: 'Unterricht im Fach Mathematik',
          unit: 'Stunden',
          unitPriceCents: 3500,
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: InvoiceEditorScreen(deps: deps),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Automatische Anrede im Rechnungseditor testen.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kundenname / Firma *'),
      'Maria Weber',
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Frau'));
    await tester.pumpAndSettle();
    expect(find.text('Sehr geehrte Frau Weber'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Leistungen / Positionen'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Leistungen / Positionen'), findsOneWidget);
    expect(find.text('Vorlage'), findsOneWidget);
    expect(find.text('Position'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('PDF-Design-Einstellungen lassen sich ein- und ausblenden',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(database: db);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: CompanyProfileScreen(deps: deps),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Eigenes PDF-Design anpassen'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Schriftart im PDF'), findsOneWidget);

    await tester.tap(find.text('Eigenes PDF-Design anpassen'));
    await tester.pumpAndSettle();
    expect(find.text('Schriftart im PDF'), findsNothing);
    expect(find.text('Textfarbe im PDF'), findsNothing);

    await tester.tap(find.text('Eigenes PDF-Design anpassen'));
    await tester.pumpAndSettle();
    expect(find.text('Schriftart im PDF'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('BackupAndSecurityScreen zeigt iCloud/Google Drive auf kleinem Display (DE & EN)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: BackupAndSecurityScreen(deps: deps)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('In iCloud Drive / Google Drive speichern'), findsOneWidget);
    expect(find.text('Backup teilen (Mail, AirDrop, App…)'), findsOneWidget);
    expect(find.text('So speicherst du in iCloud & Google Drive'), findsOneWidget);
    expect(
      find.text('Schutz: AES-256-GCM Passwort-Verschlüsselung verfügbar'),
      findsOneWidget,
    );

    // Verschlüsselungs-Dialog prüfen (kein Overflow, Validierung aktiv).
    await tester.tap(find.text('In iCloud Drive / Google Drive speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Backup verschlüsseln (AES-256)'), findsOneWidget);
    expect(find.text('Mit Passwort verschlüsseln'), findsOneWidget);
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Mindestens 8 Zeichen verwenden.'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    await tester.runAsync(() => deps.settingsRepository.setAppLanguage(AppLanguage.en));
    deps.languageNotifier.value = AppLanguage.en;
    await tester.pumpWidget(
      MaterialApp(home: BackupAndSecurityScreen(deps: deps)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Save to iCloud Drive / Google Drive'), findsOneWidget);
    expect(find.text('Share backup (Mail, AirDrop, App…)'), findsOneWidget);
    expect(find.text('How to save to iCloud & Google Drive'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Android nutzt natives Material 3 (NavigationBar & M3-Hero-Karte)',
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(LiquidGlassTabBar), findsNothing);
    expect(find.byType(IosHeroGradientCard), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iOS nutzt Liquid Glass Design (LiquidGlassTabBar & Gradient-Hero-Karte)',
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlassTabBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(IosHeroGradientCard), findsOneWidget);

    final tabSemantics = tester.getSemantics(
      find.descendant(
        of: find.byType(LiquidGlassTabBar),
        matching: find.text('Rechnungen'),
      ),
    );
    expect(tabSemantics.label, contains('Rechnungen'));
    expect(tabSemantics.flagsCollection.isButton, isTrue);
    expect(tabSemantics.flagsCollection.isSelected, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Hintergrund-Re-Lock und Privacy-Overlay schützen geöffnete App',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    final fakeAuth = _FakeAppLockService(resultOnAuthenticate: true);

    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: fakeAuth,
      );
      await deps.settingsRepository.setBiometricLockEnabled(true);
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Offene Rechnungen'), findsOneWidget);

    // App-Switcher (inactive) zeigt Privacy-Overlay und versteckt Inhalte.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Offene Rechnungen'), findsNothing);
    expect(find.text('FlinkRechnung'), findsOneWidget);

    // Hintergrund (inactive -> hidden -> paused) -> Rückkehr (hidden -> inactive -> resumed).
    fakeAuth.resultOnAuthenticate = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('FlinkRechnung ist geschützt'), findsOneWidget);
    expect(find.text('Offene Rechnungen'), findsNothing);

    // Erfolgreiches Entsperren stellt die Ansicht wieder her.
    fakeAuth.resultOnAuthenticate = true;
    await tester.tap(find.text('Entsperren'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Offene Rechnungen'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Ohne App-Sperre bleibt Inhalt nach Hintergrundwechsel sichtbar',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: false),
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Offene Rechnungen'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Offene Rechnungen'), findsOneWidget);
    expect(find.text('FlinkRechnung ist geschützt'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Aktivieren der App-Sperre zur Laufzeit greift beim nächsten Hintergrundwechsel',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    final fakeAuth = _FakeAppLockService(resultOnAuthenticate: false);

    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: fakeAuth,
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Offene Rechnungen'), findsOneWidget);

    await tester.runAsync(() => deps.setBiometricLockEnabled(true));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('FlinkRechnung ist geschützt'), findsOneWidget);
    expect(find.text('Offene Rechnungen'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('CsvImportScreen zeigt lokalisierte englische Oberfläche',
      (WidgetTester tester) async {
    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        initialLanguage: AppLanguage.en,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: CsvImportScreen(deps: deps)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('CSV Batch Import (PDF)'), findsOneWidget);
    expect(find.text('Choose CSV file'), findsOneWidget);
    expect(find.text('Load sample'), findsOneWidget);

    await tester.tap(find.text('Load sample'));
    await tester.pumpAndSettle();
    expect(find.text('Finalize & generate PDFs immediately'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Generate 2 PDFs now'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Generate 2 PDFs now'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Rechnungen und Gutschriften lassen sich in PDF-Ansicht und Liste löschen',
      (WidgetTester tester) async {
    const printingChannel = MethodChannel('net.nfet.printing');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(printingChannel, (MethodCall call) async {
      if (call.method == 'printingInfo') {
        return <String, Object?>{
          'directPrint': false,
          'dynamicLayout': false,
          'canPrint': false,
          'canConvertHtml': false,
          'canShare': false,
          'canRaster': false,
        };
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(printingChannel, null);
    });

    late AppDatabase db;
    late AppDependencies deps;
    late Invoice finalized;
    late Invoice creditNote;

    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
      final now = DateTime(2026, 12, 29);
      final draft = await deps.invoiceRepository.createDraft(
        Invoice(
          clientNameSnapshot: 'Muster Testkunde',
          issueDate: now,
          dueDate: now,
          items: const [
            InvoiceItem(title: 'Testleistung', quantity: 1, unitPriceCents: 3500),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      finalized = await deps.invoiceRepository.finalizeInvoice(draft.id!);
      final cancelled =
          await deps.invoiceRepository.cancelInvoiceWithCreditNote(finalized.id!);
      creditNote = cancelled.creditNote;
    });

    // 1. Gutschrift in InvoicePdfScreen löschen (inkl. Warnung).
    await tester.pumpWidget(
      MaterialApp(
        home: InvoicePdfScreen(deps: deps, invoiceId: creditNote.id!),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Gutschrift löschen?'), findsOneWidget);
    expect(find.textContaining('GoBD'), findsOneWidget);
    await tester.tap(find.text('Dauerhaft löschen'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(await tester.runAsync(() => deps.invoiceRepository.getById(creditNote.id!)), isNull);

    // 2. Finalisierte Rechnung in InvoicesScreen per Wischen erst abbrechen, dann löschen.
    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Muster Testkunde'), findsOneWidget);

    await tester.drag(find.text('Muster Testkunde'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Rechnung löschen?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.text('Muster Testkunde'), findsOneWidget);
    expect(
      await tester.runAsync(() => deps.invoiceRepository.getById(finalized.id!)),
      isNotNull,
    );

    await tester.drag(find.text('Muster Testkunde'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dauerhaft löschen'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Muster Testkunde'), findsNothing);
    expect(
      await tester.runAsync(() => deps.invoiceRepository.getById(finalized.id!)),
      isNull,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('iOS FAB überlappt auf Face-ID-iPhone nicht mit LiquidGlassTabBar',
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewPadding();
      tester.view.resetPadding();
      debugDefaultTargetPlatformOverride = null;
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
      final now = DateTime.now();
      await deps.invoiceRepository.createDraft(
        Invoice(
          clientNameSnapshot: 'Musterkunde',
          issueDate: now,
          dueDate: now.add(const Duration(days: 14)),
          items: const [
            InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 3500),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final tabBarRect = tester.getRect(find.byType(LiquidGlassTabBar));
    final invoiceFabRect = tester.getRect(find.byType(FloatingActionButton));
    expect(invoiceFabRect.bottom, lessThanOrEqualTo(tabBarRect.top - 12));

    await tester.tap(find.text('Kunden'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final clientsFabRect = tester.getRect(find.byType(FloatingActionButton));
    expect(clientsFabRect.bottom, lessThanOrEqualTo(tabBarRect.top - 12));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Minimalistische Startseite zeigt ruhiges Onboarding ohne Such-Ballast und danach Liste mit Überfällig-Badge',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
    });

    // 1. Leerer Zustand: maximal ruhig — kein doppelter FAB, keine Suche/Filter, keine Extra-KPIs.
    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Bereit für deine erste Rechnung?'), findsOneWidget);
    expect(find.text('Offene Rechnungen'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Diesen Monat bezahlt'), findsNothing);

    // 2. Eine bezahlte Rechnung + eine überfällige Rechnung anlegen.
    final now = DateTime.now();
    await tester.runAsync(() async {
      final paidDraft = await deps.invoiceRepository.createDraft(
        Invoice(
          clientNameSnapshot: 'Bezahlt GmbH',
          issueDate: now,
          dueDate: now.add(const Duration(days: 7)),
          items: const [
            InvoiceItem(title: 'Design', quantity: 1, unitPriceCents: 10000),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final paidFinal = await deps.invoiceRepository.finalizeInvoice(paidDraft.id!);
      await deps.invoiceRepository.updateStatus(paidFinal.id!, InvoiceStatus.paid);

      final overdueDate = now.subtract(const Duration(days: 5));
      final overdueDraft = await deps.invoiceRepository.createDraft(
        Invoice(
          clientNameSnapshot: 'Spät dran AG',
          issueDate: overdueDate,
          dueDate: overdueDate,
          items: const [
            InvoiceItem(title: 'Beratung', quantity: 1, unitPriceCents: 5000),
          ],
          createdAt: overdueDate,
          updatedAt: overdueDate,
        ),
      );
      await deps.invoiceRepository.finalizeInvoice(overdueDraft.id!);
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Bezahlt GmbH'), findsOneWidget);
    expect(find.text('Spät dran AG'), findsOneWidget);
    expect(find.textContaining('Überfällig · 5T'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Zahlungsziel akzeptiert nur Ziffern, hat Schnellauswahl und iOS Fertig-Leiste schließt Tastatur',
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
      debugDefaultTargetPlatformOverride = null;
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(database: db);
    });

    await tester.pumpWidget(
      MaterialApp(home: CompanyProfileScreen(deps: deps)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Zahlungsziel (Tage)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final paymentField = find.widgetWithText(TextFormField, 'Zahlungsziel (Tage)');
    await tester.tap(paymentField);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    await tester.enterText(paymentField, 'абв21xyz');
    await tester.pump();
    final editedField = tester.widget<TextFormField>(paymentField);
    expect(editedField.controller?.text, '21');

    // iOS Fertig-Leiste schließt die Tastatur (unfocus).
    final editableText = tester.widget<EditableText>(
      find.descendant(of: paymentField, matching: find.byType(EditableText)),
    );
    expect(editableText.focusNode.hasFocus, isTrue);
    expect(find.text('Fertig'), findsOneWidget);
    await tester.tap(find.text('Fertig'));
    await tester.pump();
    expect(editableText.focusNode.hasFocus, isFalse);

    // Schnellauswahl-Chip setzt den Wert direkt und lässt Tastatur geschlossen.
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('30 Tage'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('30 Tage'));
    await tester.pump();
    expect(editedField.controller?.text, '30');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('ZoomablePdfPages unterstützt direktes Pinch-to-Zoom und Doppeltipp-Zoom',
      (WidgetTester tester) async {
    final transparentPng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final pages = [
      PdfPreviewPageData(
        image: MemoryImage(transparentPng),
        width: 595,
        height: 842,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZoomablePdfPages(pages: pages),
        ),
      ),
    );
    await tester.pump();

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.minScale, 1.0);
    expect(viewer.maxScale, 5.0);
    final controller = viewer.transformationController!;
    expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.001));

    // Doppeltipp zoomt auf 2.5x.
    final center = tester.getCenter(find.byType(InteractiveViewer));
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), closeTo(2.5, 0.01));

    // Zweiter Doppeltipp setzt zurück auf 1.0x.
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));
  });

  testWidgets('iOS-End-to-End: Profil-Status und InvoicePdfScreen sendet PDF mit GiroCode-Vektoren an iOS-Renderer',
      (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const printingChannel = MethodChannel('net.nfet.printing');
    final capturedPdfs = <Uint8List>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(printingChannel, (MethodCall call) async {
      if (call.method == 'printingInfo') {
        return <String, Object?>{
          'directPrint': false,
          'dynamicLayout': false,
          'canPrint': false,
          'canConvertHtml': false,
          'canShare': false,
          'canRaster': true,
        };
      }
      if (call.method == 'rasterPdf') {
        final args = Map<Object?, Object?>.from(call.arguments as Map);
        final doc = args['doc'];
        if (doc is Uint8List) {
          capturedPdfs.add(doc);
        }
        return null;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(printingChannel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    int countPdfRects(Uint8List pdfBytes) {
      var rectCount = 0;
      final streamMarker = ascii.encode('stream');
      final endStreamMarker = ascii.encode('endstream');
      var offset = 0;

      while (offset < pdfBytes.length) {
        final start = _findBytes(pdfBytes, streamMarker, offset);
        if (start == -1) break;
        var dataStart = start + streamMarker.length;
        if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0D) {
          dataStart++;
        }
        if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0A) {
          dataStart++;
        }
        final end = _findBytes(pdfBytes, endStreamMarker, dataStart);
        if (end == -1) break;
        var dataEnd = end;
        while (dataEnd > dataStart &&
            (pdfBytes[dataEnd - 1] == 0x0A || pdfBytes[dataEnd - 1] == 0x0D)) {
          dataEnd--;
        }
        try {
          final decoded = zlib.decode(pdfBytes.sublist(dataStart, dataEnd));
          rectCount += RegExp(r'\bre\b').allMatches(latin1.decode(decoded)).length;
        } on FormatException {
          // Non-FlateDecode stream.
        }
        offset = end + endStreamMarker.length;
      }
      return rectCount;
    }

    late AppDatabase db;
    late AppDependencies deps;
    late int invoiceId;

    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(database: db);
      await deps.companyRepository.saveProfile(
        const CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          ownerName: 'Max Mustermann',
          city: 'Musterstadt',
          iban: '',
          showGiroCode: true,
        ),
      );
    });

    // 1. Live-Hinweis im Profil: ohne IBAN erscheint Warnung, mit IBAN grüner Aktiv-Status.
    await tester.pumpWidget(
      MaterialApp(home: CompanyProfileScreen(deps: deps)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('GiroCode (SEPA-QR) im PDF anzeigen'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Für den GiroCode bitte eine vollständige IBAN eintragen (z. B. DE…).'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('IBAN'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final ibanField = find.widgetWithText(TextFormField, 'IBAN');
    await tester.enterText(ibanField, 'DE89-3704-0044-0532-0130-00');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('GiroCode aktiv – erscheint automatisch auf neuen & offenen Rechnungen.'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('GiroCode aktiv – erscheint automatisch auf neuen & offenen Rechnungen.'),
      findsOneWidget,
    );

    // 2. End-to-End: Rechnung mit IBAN & showGiroCode=true in InvoicePdfScreen öffnen.
    await tester.runAsync(() async {
      await deps.companyRepository.saveProfile(
        const CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          ownerName: 'Max Mustermann',
          city: 'Musterstadt',
          iban: 'DE89-3704-0044-0532-0130-00',
          bic: 'COBADEFFXXX',
          showGiroCode: true,
        ),
      );
      final now = DateTime(2026, 12, 29);
      final draft = await deps.invoiceRepository.createDraft(
        Invoice(
          clientNameSnapshot: 'Musterkunde GmbH',
          issueDate: now,
          dueDate: now.add(const Duration(days: 14)),
          items: const [
            InvoiceItem(title: 'Beratung', quantity: 2, unitPriceCents: 7500),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final finalized = await deps.invoiceRepository.finalizeInvoice(draft.id!);
      invoiceId = finalized.id!;
    });

    await tester.pumpWidget(
      MaterialApp(home: InvoicePdfScreen(deps: deps, invoiceId: invoiceId)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(capturedPdfs, isNotEmpty);
    final withQrPdf = capturedPdfs.last;
    expect(String.fromCharCodes(withQrPdf.take(5)), '%PDF-');

    // Vergleichs-PDF ohne GiroCode über denselben Service erzeugen.
    late Uint8List withoutQrPdf;
    await tester.runAsync(() async {
      final inv = (await deps.invoiceRepository.getById(invoiceId))!;
      final prof = (await deps.companyRepository.getProfile()).copyWith(
        showGiroCode: false,
      );
      withoutQrPdf = await deps.pdfInvoiceService.generateInvoicePdf(
        invoice: inv,
        profile: prof,
      );
    });

    expect(
      countPdfRects(withQrPdf) - countPdfRects(withoutQrPdf),
      greaterThan(250),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });

  testWidgets('Hilfe & Funktionen Screen öffnet offline auf Deutsch und Englisch',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late AppDatabase db;
    late AppDependencies deps;
    await tester.runAsync(() async {
      db = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        customPath: inMemoryDatabasePath,
      );
      await db.database;
      deps = AppDependencies.createDefault(
        database: db,
        appLockService: _FakeAppLockService(resultOnAuthenticate: true),
      );
    });

    await tester.pumpWidget(FlinkRechnungApp(deps: deps));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Tab Profil öffnen -> Hilfe & Funktionen
    await tester.tap(find.text('Profil'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Hilfe & Funktionen'), findsOneWidget);
    await tester.tap(find.text('Hilfe & Funktionen'));
    await tester.pumpAndSettle();

    expect(find.text('So funktioniert FlinkRechnung'), findsOneWidget);
    expect(find.text('Erste Schritte & Profil'), findsOneWidget);

    // Abschnitt GiroCode in den sichtbaren Bereich scrollen und aufklappen
    await tester.scrollUntilVisible(
      find.text('GiroCode (SEPA-QR)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('GiroCode (SEPA-QR)'));
    await tester.pumpAndSettle();
    expect(find.text('GiroCode (SEPA-QR)'), findsOneWidget);
    await tester.tap(find.text('GiroCode (SEPA-QR)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('EPC069-12 v002'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('EPC069-12 v002'),
      findsOneWidget,
    );

    // Zurück zum Profil, Sprache auf Englisch wechseln, erneut öffnen
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Help & Features'));
    await tester.pumpAndSettle();

    expect(find.text('How FlinkRechnung works'), findsOneWidget);
    expect(find.text('Getting Started & Profile'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('GiroCode (SEPA QR)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('GiroCode (SEPA QR)'));
    await tester.pumpAndSettle();
    expect(find.text('GiroCode (SEPA QR)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => db.close());
  });
}

int _findBytes(List<int> haystack, List<int> needle, int start) {
  final limit = haystack.length - needle.length;
  for (var i = start; i <= limit; i++) {
    var matched = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}
