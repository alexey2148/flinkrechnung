import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/company_profile.dart';

/// Manages the local SQLite database including schema and migrations.
class AppDatabase {
  AppDatabase({
    DatabaseFactory? factory,
    this.customPath,
  }) : _factory = factory ?? databaseFactory;

  static const int schemaVersion = 10;
  static const String databaseFileName = 'flinkrechnung.db';

  final DatabaseFactory _factory;
  final String? customPath;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final dbPath = customPath ??
        (kIsWeb
            ? databaseFileName
            : p.join(await getDatabasesPath(), databaseFileName));
    _database = await _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _database!;
  }

  Future<void> close() async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      await existing.close();
    }
    _database = null;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE company_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        company_name TEXT NOT NULL,
        owner_name TEXT NOT NULL DEFAULT '',
        street TEXT NOT NULL DEFAULT '',
        postal_code TEXT NOT NULL DEFAULT '',
        city TEXT NOT NULL DEFAULT '',
        country TEXT NOT NULL DEFAULT 'Deutschland',
        email TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        website TEXT NOT NULL DEFAULT '',
        tax_number TEXT NOT NULL DEFAULT '',
        vat_id TEXT NOT NULL DEFAULT '',
        iban TEXT NOT NULL DEFAULT '',
        bic TEXT NOT NULL DEFAULT '',
        bank_name TEXT NOT NULL DEFAULT '',
        bank_account_holder TEXT NOT NULL DEFAULT '',
        logo_path TEXT,
        show_company_name_in_header INTEGER NOT NULL DEFAULT 0,
        is_small_business INTEGER NOT NULL DEFAULT 0,
        small_business_notice TEXT NOT NULL,
        default_vat_rate_percent INTEGER NOT NULL DEFAULT 19,
        prices_include_vat INTEGER NOT NULL DEFAULT 1,
        invoice_number_prefix TEXT NOT NULL DEFAULT 'RE-',
        include_year_in_number INTEGER NOT NULL DEFAULT 1,
        next_invoice_number INTEGER NOT NULL DEFAULT 1,
        invoice_number_padding INTEGER NOT NULL DEFAULT 4,
        default_payment_days INTEGER NOT NULL DEFAULT 14,
        default_intro_text TEXT NOT NULL DEFAULT '',
        footer_note TEXT NOT NULL DEFAULT '',
        closing_greeting TEXT NOT NULL DEFAULT '',
        signature_name TEXT NOT NULL DEFAULT '',
        machine_generated_notice TEXT NOT NULL DEFAULT '',
        pdf_design_enabled INTEGER NOT NULL DEFAULT 1,
        pdf_font_family TEXT NOT NULL DEFAULT 'rubik',
        pdf_text_color_hex TEXT NOT NULL DEFAULT '#646464',
        pdf_footer_primary_color_hex TEXT NOT NULL DEFAULT '#646464',
        pdf_footer_secondary_color_hex TEXT NOT NULL DEFAULT '#646464',
        show_giro_code INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE clients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        salutation TEXT NOT NULL DEFAULT 'Sehr geehrte Damen und Herren',
        contact_person TEXT NOT NULL DEFAULT '',
        street TEXT NOT NULL DEFAULT '',
        postal_code TEXT NOT NULL DEFAULT '',
        city TEXT NOT NULL DEFAULT '',
        country TEXT NOT NULL DEFAULT 'Deutschland',
        email TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        customer_number TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE service_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        unit TEXT NOT NULL DEFAULT 'Std.',
        unit_price_cents INTEGER NOT NULL,
        vat_rate_percent INTEGER NOT NULL DEFAULT 19
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT UNIQUE,
        document_type TEXT NOT NULL DEFAULT 'invoice',
        reference_invoice_id INTEGER REFERENCES invoices(id) ON DELETE SET NULL,
        reference_invoice_number TEXT,
        client_id INTEGER REFERENCES clients(id) ON DELETE SET NULL,
        client_name_snapshot TEXT NOT NULL,
        client_salutation_snapshot TEXT NOT NULL DEFAULT 'Sehr geehrte Damen und Herren',
        client_address_snapshot TEXT NOT NULL DEFAULT '',
        client_email_snapshot TEXT NOT NULL DEFAULT '',
        is_small_business_snapshot INTEGER NOT NULL DEFAULT 0,
        small_business_notice_snapshot TEXT NOT NULL DEFAULT '',
        prices_include_vat_snapshot INTEGER NOT NULL DEFAULT 1,
        issue_date TEXT NOT NULL,
        service_date_from TEXT,
        service_date_to TEXT,
        due_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'draft',
        language TEXT NOT NULL DEFAULT 'de',
        intro_text TEXT NOT NULL DEFAULT '',
        outro_text TEXT NOT NULL DEFAULT '',
        pdf_path TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        finalized_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        quantity REAL NOT NULL,
        unit TEXT NOT NULL DEFAULT 'Std.',
        unit_price_cents INTEGER NOT NULL,
        vat_rate_percent INTEGER NOT NULL DEFAULT 19
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_invoices_status ON invoices(status)',
    );
    await db.execute(
      'CREATE INDEX idx_invoices_client_id ON invoices(client_id)',
    );
    await db.execute(
      'CREATE INDEX idx_invoice_items_invoice_id ON invoice_items(invoice_id)',
    );

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Seed a default profile so a valid invoice numbering series exists from the start.
    await db.insert(
      'company_profile',
      const CompanyProfile(companyName: '').toMap(),
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN bank_account_holder TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN default_intro_text TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN closing_greeting TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN signature_name TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN machine_generated_notice TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE clients ADD COLUMN salutation TEXT NOT NULL DEFAULT 'Sehr geehrte Damen und Herren'",
      );
      await db.execute(
        "ALTER TABLE invoices ADD COLUMN client_salutation_snapshot TEXT NOT NULL DEFAULT 'Sehr geehrte Damen und Herren'",
      );
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN pdf_font_family TEXT NOT NULL DEFAULT 'rubik'",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN pdf_text_color_hex TEXT NOT NULL DEFAULT '#646464'",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN pdf_footer_primary_color_hex TEXT NOT NULL DEFAULT '#FF7814'",
      );
      await db.execute(
        "ALTER TABLE company_profile ADD COLUMN pdf_footer_secondary_color_hex TEXT NOT NULL DEFAULT '#5E60FF'",
      );
    }
    if (oldVersion < 5) {
      await db.execute(
        "ALTER TABLE invoices ADD COLUMN language TEXT NOT NULL DEFAULT 'de'",
      );
    }
    if (oldVersion < 6) {
      await db.execute(
        'ALTER TABLE company_profile ADD COLUMN pdf_design_enabled INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (oldVersion < 7) {
      await db.execute(
        "ALTER TABLE invoices ADD COLUMN document_type TEXT NOT NULL DEFAULT 'invoice'",
      );
      await db.execute(
        'ALTER TABLE invoices ADD COLUMN reference_invoice_id INTEGER REFERENCES invoices(id) ON DELETE SET NULL',
      );
      await db.execute(
        'ALTER TABLE invoices ADD COLUMN reference_invoice_number TEXT',
      );
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE company_profile ADD COLUMN prices_include_vat INTEGER NOT NULL DEFAULT 1',
      );
      await db.execute(
        'ALTER TABLE invoices ADD COLUMN prices_include_vat_snapshot INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 9) {
      await db.execute(
        'ALTER TABLE company_profile ADD COLUMN show_giro_code INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (oldVersion < 10) {
      await db.execute(
        'ALTER TABLE company_profile ADD COLUMN show_company_name_in_header INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "UPDATE company_profile SET pdf_footer_primary_color_hex = pdf_text_color_hex, pdf_footer_secondary_color_hex = pdf_text_color_hex WHERE pdf_footer_primary_color_hex = '#FF7814' AND pdf_footer_secondary_color_hex = '#5E60FF'",
      );
    }
  }
}
