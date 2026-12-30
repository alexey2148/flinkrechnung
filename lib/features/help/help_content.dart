import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';

/// Immutable help section describing one core feature of FlinkRechnung.
class HelpTopic {
  const HelpTopic({
    required this.id,
    required this.icon,
    required this.title,
    required this.summary,
    required this.bullets,
    this.tip,
  });

  final String id;
  final IconData icon;
  final String title;
  final String summary;
  final List<String> bullets;
  final String? tip;
}

/// Returns all offline help topics in German or English.
List<HelpTopic> buildHelpTopics(AppLanguage lang) {
  final isEn = lang == AppLanguage.en;
  if (isEn) {
    return const [
      HelpTopic(
        id: 'getting-started',
        icon: Icons.business_outlined,
        title: 'Getting Started & Profile',
        summary: 'Company letterhead, tax settings, and numbering',
        bullets: [
          'Open the Profile tab to enter your company name, owner name, address, contact details, and optional logo.',
          'Enable Small Business (§ 19 UStG) for 0% VAT invoices, or configure your default VAT rate (19%, 7%, 0%) and gross/net pricing.',
          'Customize your invoice number prefix, optional year, starting number, and default payment term (e.g. 7, 14, or 30 days).',
        ],
        tip:
            'Tap Save in the top-right corner so new invoices immediately use your updated defaults.',
      ),
      HelpTopic(
        id: 'invoices',
        icon: Icons.receipt_long_outlined,
        title: 'Creating & Managing Invoices',
        summary: 'Drafts, finalization, statuses, overdue badges & deletion',
        bullets: [
          'Tap New invoice to enter a client, dates, and line items. Save as Draft if you want to edit it later.',
          'Finalize & PDF assigns the next sequential invoice number and saves a local PDF file.',
          'Track status directly from the PDF view: Finalized (Open), Sent, or Paid. Unpaid invoices past their due date automatically show an overdue badge.',
          'Delete drafts or test documents via swipe or the trash icon. Finalized documents show a compliance warning before permanent removal.',
        ],
        tip:
            'For real business invoices that should no longer be billed, always cancel them with a credit note instead of deleting.',
      ),
      HelpTopic(
        id: 'credit-notes',
        icon: Icons.assignment_return_outlined,
        title: 'Cancellation & Credit Notes',
        summary: 'Automatic reversal documents linked to the original invoice',
        bullets: [
          'Choose Cancel & create credit note on a finalized invoice to reverse it safely.',
          'FlinkRechnung automatically generates a linked credit note (GS-…) with the exact negative amount and saves its PDF.',
          'The original invoice remains unchanged, and both documents link directly to each other in the preview banner.',
        ],
      ),
      HelpTopic(
        id: 'clients-templates',
        icon: Icons.people_outline_rounded,
        title: 'Clients & Service Templates',
        summary: 'Reuse client addresses, salutations, and recurring services',
        bullets: [
          'Save clients in the Clients tab with full address, email, and personal letter salutation.',
          'When creating a new invoice, pick any saved client with one tap—or enable Save client to store a new one automatically.',
          'Create service templates (e.g. consulting hour, flat fee) under Templates and insert them into invoices in seconds.',
        ],
      ),
      HelpTopic(
        id: 'pdf-design-email',
        icon: Icons.picture_as_pdf_outlined,
        title: 'PDF Preview, Design & Email',
        summary: 'Pinch-to-zoom, custom fonts/colors, and direct sending',
        bullets: [
          'Pinch with two fingers to zoom smoothly into the invoice preview (1×–5×), or double-tap to toggle zoom.',
          'Toggle Customize PDF design in Profile to pick your PDF font, text color, and two-tone footer colors—or turn it off for the clean standard style.',
          'Send invoices directly with the Email button (attaches the PDF and offers to mark it as Sent) or use the Share sheet.',
        ],
      ),
      HelpTopic(
        id: 'girocode',
        icon: Icons.qr_code_2_rounded,
        title: 'GiroCode (SEPA QR)',
        summary: 'Let clients pay immediately by scanning with a banking app',
        bullets: [
          'GiroCode embeds an offline EPC069-12 v002 SEPA transfer QR code next to your bank details on open invoices.',
          'Requirements: GiroCode switch enabled in Profile, a valid IBAN (spaces and hyphens are cleaned automatically), and an account holder, owner, or company name.',
          'Check the live status line right below the switch: green means ready, orange tells you what is still missing.',
        ],
        tip:
            'After updating your IBAN or bank details, save your profile—open invoice previews rebuild automatically.',
      ),
      HelpTopic(
        id: 'csv-import',
        icon: Icons.upload_file_outlined,
        title: 'CSV Batch Import',
        summary: 'Generate multiple invoices from Excel or Google Sheets',
        bullets: [
          'Tap CSV Batch in the top bar of the Invoices screen to import a spreadsheet.',
          'Supports common columns such as kd_name, kd_street, kd_plz_city, first_line, hours, invoice_amount, date_line_1, date_line_2, date, and payment_date.',
          'Choose whether to import rows as editable drafts or finalize and generate all PDFs right away, then share them together.',
        ],
        tip:
            'Tap Load sample to test the exact CSV format before preparing your own spreadsheet.',
      ),
      HelpTopic(
        id: 'backup-security',
        icon: Icons.security_outlined,
        title: 'Encrypted Backups & App Lock',
        summary: '100% local storage, cross-platform ZIP backups & biometrics',
        bullets: [
          'All clients, templates, invoices, and PDFs stay strictly on your device—no cloud server or tracking.',
          'Open Profile → Backups & Data Security to create 1-click ZIP backups and save them to iCloud Drive, Google Drive, or Files.',
          'Protect backups with an optional AES-256-GCM password. Backups are compatible between iOS and Android.',
          'Enable App Lock (Face ID / Touch ID / device passcode) to lock the app automatically whenever you switch away.',
        ],
        tip:
            'Keep your backup password safe—if it is lost, an encrypted backup cannot be decrypted.',
      ),
    ];
  }

  return const [
    HelpTopic(
      id: 'getting-started',
      icon: Icons.business_outlined,
      title: 'Erste Schritte & Profil',
      summary: 'Briefkopf, Steuern, Nummernkreis & Zahlungsziel einrichten',
      bullets: [
        'Trage im Tab Profil deinen Firmennamen, Inhaber, Adresse, Kontaktdaten und optional ein Logo ein.',
        'Aktiviere Kleinunternehmer (§ 19 UStG) für Rechnungen mit 0 % MwSt. oder wähle deinen Standard-MwSt.-Satz (19 %, 7 %, 0 %) sowie Brutto-/Nettopreise.',
        'Lege Präfix, optionales Jahr, nächste Rechnungsnummer und Standard-Zahlungsziel (z. B. 7, 14 oder 30 Tage) fest.',
      ],
      tip:
          'Tippe oben rechts auf Speichern, damit neue Rechnungen sofort deine geänderten Standardwerte übernehmen.',
    ),
    HelpTopic(
      id: 'invoices',
      icon: Icons.receipt_long_outlined,
      title: 'Rechnungen erstellen & verwalten',
      summary: 'Entwürfe, Finalisieren, Status, Überfällig-Badge & Löschen',
      bullets: [
        'Tippe auf Neue Rechnung, wähle Kunde, Datum sowie Positionen und speichere bei Bedarf zunächst als Entwurf.',
        'Mit Finalisieren & PDF wird die nächste fortlaufende Rechnungsnummer vergeben und das PDF lokal gespeichert.',
        'Ändere den Status direkt in der PDF-Ansicht: Erstellt (Offen), Versendet oder Bezahlt. Überfällige Rechnungen werden automatisch mit einem Badge markiert.',
        'Entwürfe und Testbelege kannst du per Wischgeste oder Papierkorb-Symbol löschen. Bei finalisierten Belegen erscheint vorab ein GoBD-Hinweis.',
      ],
      tip:
          'Echte Rechnungen solltest du nicht löschen, sondern über „Stornieren & Gutschrift“ sauber ausbuchen.',
    ),
    HelpTopic(
      id: 'credit-notes',
      icon: Icons.assignment_return_outlined,
      title: 'Storno & automatische Gutschrift',
      summary: 'Verknüpfte Stornorechnung (GS-…) mit Gegenbetrag',
      bullets: [
        'Wähle bei einer finalisierten Rechnung „Stornieren & Gutschrift erstellen“.',
        'FlinkRechnung erstellt automatisch eine Gutschrift (GS-…) mit dem exakten negativen Gegenbetrag und speichert das zugehörige PDF.',
        'Die Originalrechnung bleibt unverändert erhalten; beide Belege verweisen in einem Hinweisbanner direkt aufeinander.',
      ],
    ),
    HelpTopic(
      id: 'clients-templates',
      icon: Icons.people_outline_rounded,
      title: 'Kunden & Leistungsvorlagen',
      summary: 'Stammdaten, Briefanrede & wiederkehrende Leistungen',
      bullets: [
        'Speichere Kunden im Tab Kunden inklusive Adresse, E-Mail und persönlicher Briefanrede.',
        'Beim Erstellen einer Rechnung kannst du gespeicherte Kunden mit einem Tipp übernehmen – oder neue Kunden automatisch mitspeichern.',
        'Lege unter Vorlagen häufige Leistungen an (z. B. Beratungsstunde, Pauschale) und füge sie blitzschnell als Position ein.',
      ],
    ),
    HelpTopic(
      id: 'pdf-design-email',
      icon: Icons.picture_as_pdf_outlined,
      title: 'PDF-Vorschau, Design & E-Mail-Versand',
      summary: 'Pinch-to-Zoom, eigenes Design & direkter Versand',
      bullets: [
        'Zoome in der PDF-Vorschau mit zwei Fingern (1×–5×) oder wechsle per Doppeltipp zwischen Übersicht und Detailansicht.',
        'Im Profil kannst du das eigene PDF-Design (Schriftart, Textfarbe & zweifarbige Fußzeile) jederzeit ein- oder ausschalten.',
        'Versende Rechnungen direkt über das E-Mail-Symbol (hängt das PDF an und fragt nach „Als versendet markieren“) oder nutze das Teilen-Menü.',
      ],
    ),
    HelpTopic(
      id: 'girocode',
      icon: Icons.qr_code_2_rounded,
      title: 'GiroCode (SEPA-QR)',
      summary: 'Direkte Überweisung per Banking-App vom Rechnungs-PDF',
      bullets: [
        'Der GiroCode erzeugt offline einen EPC069-12 v002 SEPA-QR-Code direkt neben deiner Bankverbindung.',
        'Voraussetzungen: Schalter im Profil aktiv, gültige IBAN (Leerzeichen & Bindestriche werden automatisch bereinigt) sowie Kontoinhaber, Inhaber oder Firmenname.',
        'Die Live-Statuszeile unter dem Schalter zeigt sofort an, ob alles bereit ist (grün) oder noch Angaben fehlen (orange).',
      ],
      tip:
          'Nach Änderungen an IBAN oder Kontoinhaber einfach das Profil speichern – offene PDF-Vorschauen werden automatisch neu erzeugt.',
    ),
    HelpTopic(
      id: 'csv-import',
      icon: Icons.upload_file_outlined,
      title: 'CSV-Serienimport',
      summary: 'Viele Rechnungen aus Excel oder Google Sheets erzeugen',
      bullets: [
        'Öffne auf der Startseite oben rechts „CSV-Serie“, um eine CSV-Tabelle zu importieren.',
        'Unterstützt gängige Spalten wie kd_name, kd_street, kd_plz_city, first_line, hours, invoice_amount, date_line_1, date_line_2, date und payment_date.',
        'Wähle zwischen Import als Entwürfe oder direkter Finalisierung mit PDF-Erzeugung und teile alle PDFs gesammelt.',
      ],
      tip:
          'Mit „Beispiel laden“ kannst du das genaue Tabellenformat direkt in der App ausprobieren.',
    ),
    HelpTopic(
      id: 'backup-security',
      icon: Icons.security_outlined,
      title: 'Verschlüsseltes Backup & App-Sperre',
      summary: '100 % lokal, iOS-/Android-kompatibel & Biometrie-Schutz',
      bullets: [
        'Alle Kunden, Vorlagen, Rechnungen und PDFs liegen ausschließlich lokal auf deinem Gerät – ohne eigenen Server und ohne Tracking.',
        'Unter Profil → Backups & Datensicherheit erstellst du 1-Klick-ZIP-Backups für iCloud Drive, Google Drive oder Dateien.',
        'Optional schützt du dein Backup mit einem AES-256-GCM-Passwort. Backups sind zwischen iOS und Android austauschbar.',
        'Die App-Sperre (Face ID / Touch ID / Fingerabdruck / Gerätecode) sperrt FlinkRechnung beim App-Wechsel automatisch wieder.',
      ],
      tip:
          'Bewahre dein Backup-Passwort sicher auf – ohne Passwort lässt sich ein verschlüsseltes Backup nicht wiederherstellen.',
    ),
  ];
}
