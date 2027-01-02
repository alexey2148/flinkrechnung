/// Supported languages for the app UI and invoice PDFs.
enum AppLanguage {
  de('de', 'Deutsch'),
  en('en', 'English');

  const AppLanguage(this.code, this.label);

  final String code;
  final String label;

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.de,
    );
  }
}

/// Central localization (German / English) for all app screens and PDF texts.
class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;

  bool get isEn => lang == AppLanguage.en;

  String tr(String de, String en) => isEn ? en : de;

  // Navigation & App
  String get appTitle => 'FlinkRechnung';
  String get navInvoices => tr('Rechnungen', 'Invoices');
  String get navClients => tr('Kunden', 'Clients');
  String get navProfile => tr('Profil', 'Profile');
  String get lockTitle =>
      tr('FlinkRechnung ist geschützt', 'FlinkRechnung is locked');
  String get lockSubtitle => tr(
        'Entsperre die App mit Face ID, Touch ID oder deinem Gerätecode.',
        'Unlock the app using Face ID, Touch ID, or your device passcode.',
      );
  String get lockReason => tr(
        'Bitte entsperre FlinkRechnung, um auf deine Daten zuzugreifen.',
        'Please unlock FlinkRechnung to access your data.',
      );
  String get unlockButton => tr('Entsperren', 'Unlock');
  String get doneButton => tr('Fertig', 'Done');

  // Invoice list
  String get openInvoicesLabel => tr('Offene Rechnungen', 'Open invoices');
  String get paidThisMonthLabel =>
      tr('Diesen Monat bezahlt', 'Paid this month');
  String get overdueLabel => tr('Überfällig', 'Overdue');
  String overdueCountValue(int count) =>
      count == 0 ? tr('Keine', 'None') : '$count';
  String overdueShortBadge(int days) => days <= 1
      ? tr('Überfällig', 'Overdue')
      : tr('Überfällig · ${days}T', 'Overdue · ${days}d');
  String totalCount(int count) => tr('$count gesamt', '$count total');
  String get searchInvoicesHint => tr(
        'Kunde oder Nr. suchen…',
        'Search client or no.…',
      );
  String get filterAll => tr('Alle', 'All');
  String get filterDrafts => tr('Entwürfe', 'Drafts');
  String get filterOpen => tr('Offen', 'Open');
  String get filterPaid => tr('Bezahlt', 'Paid');
  String get filterCreditNotes => tr('Gutschriften', 'Credit Notes');
  String get emptyWelcomeTitle => tr(
        'Bereit für deine erste Rechnung?',
        'Ready for your first invoice?',
      );
  String get emptyWelcomeSubtitle => tr(
        'Erstelle in unter 30 Sekunden eine fertige PDF-Rechnung.',
        'Create a ready-to-send PDF invoice in under 30 seconds.',
      );
  String get noInvoicesTitle => tr(
        'Keine Belege für diesen Filter gefunden.',
        'No documents match this filter.',
      );
  String get resetFiltersButton =>
      tr('Filter zurücksetzen', 'Reset filters');
  String get firstInvoiceButton => tr('Erste Rechnung', 'First invoice');
  String get importCsvButton => tr('CSV importieren', 'Import CSV');
  String get newInvoice => tr('Neue Rechnung', 'New invoice');
  String get csvBatchShort => tr('CSV-Serie', 'CSV Batch');
  String monthYearLabel(int year, int month) {
    const monthsDe = [
      'Januar',
      'Februar',
      'März',
      'April',
      'Mai',
      'Juni',
      'Juli',
      'August',
      'September',
      'Oktober',
      'November',
      'Dezember',
    ];
    const monthsEn = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final idx = (month - 1).clamp(0, 11);
    final name = isEn ? monthsEn[idx] : monthsDe[idx];
    return '$name $year';
  }
  String get backupRecommended => tr('Backup empfohlen', 'Backup recommended');
  String backupReminderSubtitle(int count) => tr(
        '$count neue finalisierte Rechnungen seit dem letzten Backup.',
        '$count new finalized invoices since the last backup.',
      );
  String get backupNowShort => tr('Sichern', 'Back up');
  String get draftLabel => tr('Entwurf', 'Draft');

  // Invoice editor
  String get editDraftTitle => tr('Entwurf bearbeiten', 'Edit draft');
  String get invoiceLanguageLabel => tr('Rechnungssprache', 'Invoice language');
  String get clientRecipientSection =>
      tr('Kunde / Empfänger', 'Client / Recipient');
  String get chooseFromList => tr('Aus Liste wählen', 'Choose from list');
  String get chooseClientTitle => tr('Kunde auswählen', 'Select client');
  String get noSavedClientsYet => tr(
        'Noch keine gespeicherten Kunden vorhanden.',
        'No saved clients yet.',
      );
  String get clientNameField => tr('Kundenname / Firma *', 'Client / Company *');
  String get pleaseEnterName => tr('Bitte Name angeben', 'Please enter a name');
  String get streetField => tr('Straße & Hausnummer', 'Street & No.');
  String get postalCityField => tr('PLZ & Ort', 'Postal code & City');
  String get emailOptionalField => tr('E-Mail (optional)', 'Email (optional)');
  String get saveNewClientSwitch => tr(
        'Kunde für künftige Rechnungen speichern',
        'Save client for future invoices',
      );
  String get saveNewClientSubtitle => tr(
        'Speichert Adresse & Anrede automatisch in deiner Kundenliste.',
        'Automatically saves address & salutation to your client list.',
      );
  String dateButtonLabel(String formatted) =>
      tr('Datum: $formatted', 'Date: $formatted');
  String dueButtonLabel(String formatted) =>
      tr('Fällig: $formatted', 'Due: $formatted');
  String get itemsSection => tr('Leistungen / Positionen', 'Services / Items');
  String get templateButton => tr('Vorlage', 'Template');
  String get positionButton => tr('Position', 'Item');
  String get noItemsHint => tr(
        'Noch keine Positionen. Tippe auf „+ Position“ oder wähle eine Vorlage.',
        'No items yet. Tap “+ Item” or choose a template.',
      );
  String get addAtLeastOneItem => tr(
        'Bitte mindestens eine Position hinzufügen.',
        'Please add at least one item.',
      );
  String get addFromTemplateTitle =>
      tr('Aus Leistungsvorlage hinzufügen', 'Add from service template');
  String get introTextField => tr('Einleitungstext', 'Introduction text');
  String get outroTextField => tr('Schlusssatz', 'Closing note');
  String get netAmountLabel => tr('Nettobetrag', 'Subtotal (Net)');
  String get vatSmallBusinessLabel => tr(
        'MwSt. (Kleinunternehmer § 19 UStG)',
        'VAT (Small Business § 19 UStG)',
      );
  String get vatTotalLabel => tr('MwSt. gesamt', 'Total VAT');
  String get vatIncludedTotalLabel =>
      tr('enth. MwSt. gesamt', 'incl. VAT total');
  String get grossTotalLabel => tr('Gesamtbetrag', 'Total amount');
  String get saveDraftButton => tr('Entwurf speichern', 'Save draft');
  String get finalizeAndPdfButton =>
      tr('Finalisieren & PDF', 'Finalize & PDF');
  String get saveFailed => tr(
        'Speichern fehlgeschlagen. Bitte erneut versuchen.',
        'Could not save. Please try again.',
      );

  // Line item dialog
  String get addItemTitle => tr('Position hinzufügen', 'Add item');
  String get editItemTitle => tr('Position bearbeiten', 'Edit item');
  String get itemTitleField => tr('Bezeichnung *', 'Description / Title *');
  String get itemTitleRequired =>
      tr('Bezeichnung angeben', 'Please enter a title');
  String get itemDescField =>
      tr('Termine / Details (optional)', 'Dates / Details (optional)');
  String get itemQtyField => tr('Menge *', 'Quantity *');
  String get itemUnitField => tr('Einheit', 'Unit');
  String get itemPriceField =>
      tr('Einzelpreis Netto (€) *', 'Unit price net (€) *');
  String itemPriceFieldFor({required bool pricesIncludeVat}) => pricesIncludeVat
      ? tr('Einzelpreis Brutto (€) *', 'Unit price gross (€) *')
      : itemPriceField;
  String get vatRateField => tr('MwSt.-Satz', 'VAT rate');
  String get invalidValue => tr('Ungültig', 'Invalid');
  String get cancel => tr('Abbrechen', 'Cancel');
  String get apply => tr('Übernehmen', 'Apply');
  String get save => tr('Speichern', 'Save');

  // Salutation
  String get salutationTitle => tr(
        'Anrede (erscheint automatisch im PDF)',
        'Salutation (appears automatically in PDF)',
      );
  String get salutationField => tr('Briefanrede *', 'Letter salutation *');
  String get salutationHint =>
      tr('z. B. Sehr geehrte Frau Mustermann', 'e.g. Dear Ms. Sample');
  String get salutationRequired =>
      tr('Bitte Anrede angeben', 'Please enter a salutation');

  // PDF preview
  String get draftPreviewTitle => tr('Rechnungsentwurf', 'Invoice draft');
  String get editDraftTooltip => tr('Entwurf bearbeiten', 'Edit draft');
  String get sharePdfTooltip =>
      tr('PDF teilen / per Mail senden', 'Share / Email PDF');
  String get sendEmailTooltip =>
      tr('Per E-Mail senden', 'Send by email');
  String get emailSentMarkedAsSent => tr(
        'E-Mail gesendet – Status auf „Versendet“ gesetzt.',
        'Email sent – status updated to “Sent”.',
      );
  String get emailSavedAsDraft => tr(
        'E-Mail als Entwurf gespeichert.',
        'Email saved as draft.',
      );
  String get emailFallbackToShare => tr(
        'Kein Mail-Konto für Anhänge eingerichtet – Teilen-Menü geöffnet.',
        'No mail account configured for attachments – opened share sheet.',
      );
  String get emailFailed => tr(
        'E-Mail konnte nicht geöffnet werden. Bitte erneut versuchen.',
        'Could not open email. Please try again.',
      );
  String get emailOpenedAskMarkSent => tr(
        'E-Mail-App geöffnet. Nach dem Versand als versendet markieren?',
        'Email app opened. Mark as sent after sending?',
      );
  String get emailWebDownloadAndMailHint => tr(
        'PDF heruntergeladen & Mail geöffnet – bitte PDF als Anhang hinzufügen (oder über Teilen direkt an Mail senden).',
        'PDF downloaded & Mail opened – please attach the downloaded PDF (or use Share to send directly to Mail).',
      );
  String get markSentShort => tr('Als versendet', 'Mark sent');
  String get finalizeButton => tr('Finalisieren', 'Finalize');
  String finalizedNotice(String nr) => tr(
        'Rechnung $nr finalisiert & als PDF gespeichert.',
        'Invoice $nr finalized & saved as PDF.',
      );
  String get finalizeFailed => tr(
        'Finalisierung fehlgeschlagen. Bitte erneut versuchen.',
        'Finalization failed. Please try again.',
      );
  String get cancelFailed => tr(
        'Stornierung fehlgeschlagen. Bitte erneut versuchen.',
        'Cancellation failed. Please try again.',
      );
  String shareSubject(String nr) => tr('Rechnung $nr', 'Invoice $nr');
  String shareCreditNoteSubject(String nr) =>
      tr('Gutschrift $nr', 'Credit Note $nr');
  String shareBody(String nr, String amount) => tr(
        'Anbei erhalten Sie Ihre Rechnung $nr über $amount.',
        'Please find attached invoice $nr for $amount.',
      );
  String shareCreditNoteBody(String nr, String refNr, String amount) => tr(
        'Anbei erhalten Sie die Gutschrift / Stornorechnung $nr zur Rechnung $refNr über $amount.',
        'Please find attached credit note $nr cancelling invoice $refNr for $amount.',
      );
  String get invoiceNotFound =>
      tr('Rechnung wurde nicht gefunden.', 'Invoice not found.');
  String get loadError => tr(
        'Rechnung konnte nicht geladen werden.',
        'Could not load invoice.',
      );
  String get statusFinalizedOpen => tr('Erstellt (Offen)', 'Finalized (Open)');
  String get statusMarkSent => tr('Als versendet markieren', 'Mark as sent');
  String get statusMarkPaid => tr('Als bezahlt markieren', 'Mark as paid');
  String get statusCancelled =>
      tr('Stornieren & Gutschrift erstellen', 'Cancel & create credit note');
  String get cancelDialogTitle =>
      tr('Rechnung stornieren?', 'Cancel invoice?');
  String cancelDialogBody(String nr, String amount) => tr(
        'Möchtest du die Rechnung $nr stornieren?\n\n'
            'Es wird automatisch eine Gutschrift / Stornorechnung (GS-…) '
            'mit dem Gegenbetrag -$amount erstellt und als PDF gespeichert. '
            'Die Originalrechnung bleibt unverändert erhalten.',
        'Do you want to cancel invoice $nr?\n\n'
            'A credit note (GS-…) for -$amount will be created automatically '
            'and saved as a PDF. The original invoice remains unchanged.',
      );
  String get cancelAndCreateCreditNoteButton =>
      tr('Stornieren & Gutschrift', 'Cancel & Credit Note');
  String creditNoteCreatedNotice(String creditNr) => tr(
        'Rechnung storniert & Gutschrift $creditNr erstellt.',
        'Invoice cancelled & credit note $creditNr created.',
      );
  String get openButton => tr('Öffnen', 'Open');
  String creditNoteForBanner(String refNr) =>
      tr('Gutschrift zu Rechnung: $refNr', 'Credit note for invoice: $refNr');
  String creditNoteCreatedBanner(String creditNr) =>
      tr('Zugehörige Gutschrift: $creditNr', 'Linked credit note: $creditNr');
  String get deleteInvoiceTooltip => tr('Löschen', 'Delete');
  String get deleteDraftDialogTitle =>
      tr('Entwurf löschen?', 'Delete draft?');
  String deleteDraftDialogBody(String clientName) => tr(
        'Möchtest du den Entwurf für „$clientName“ dauerhaft löschen?',
        'Do you want to permanently delete the draft for “$clientName”?',
      );
  String deleteFinalizedDialogTitle(bool isCreditNote) => isCreditNote
      ? tr('Gutschrift löschen?', 'Delete credit note?')
      : tr('Rechnung löschen?', 'Delete invoice?');
  String deleteFinalizedDialogBody({
    required bool isCreditNote,
    required String number,
    required String clientName,
  }) =>
      tr(
        'Möchtest du ${isCreditNote ? 'die Gutschrift' : 'die Rechnung'} $number ($clientName) '
            'inkl. lokaler PDF-Datei dauerhaft löschen?\n\n'
            'Hinweis (GoBD): Lösche finalisierte Belege nur, wenn es sich um '
            'Test- oder Musterbelege handelt. Echte Rechnungen sollten stattdessen storniert werden.',
        'Do you want to permanently delete ${isCreditNote ? 'credit note' : 'invoice'} $number ($clientName) '
            'including its local PDF file?\n\n'
            'Compliance notice: Only delete finalized documents if they are '
            'test or sample documents. Real invoices should be cancelled with a credit note instead.',
      );
  String get deleteConfirmButton =>
      tr('Dauerhaft löschen', 'Delete permanently');
  String get invoiceDeletedNotice => tr('Beleg gelöscht.', 'Document deleted.');
  String get deleteFailed => tr(
        'Löschen fehlgeschlagen. Bitte erneut versuchen.',
        'Could not delete. Please try again.',
      );

  // Clients & templates
  String get clientsTemplatesTitle =>
      tr('Kunden & Vorlagen', 'Clients & Templates');
  String get newClient => tr('Neuer Kunde', 'New client');
  String get newTemplate => tr('Neue Vorlage', 'New template');
  String get templatesTab => tr('Vorlagen', 'Templates');
  String get noClientsEmpty => tr(
        'Noch keine Kunden gespeichert. Tippe auf „+ Neuer Kunde“.',
        'No clients saved yet. Tap “+ New client”.',
      );
  String get noTemplatesEmpty => tr(
        'Noch keine Leistungsvorlagen (z. B. Beratungsstunde). Tippe auf „+ Neue Vorlage“.',
        'No service templates yet (e.g. Consulting hour). Tap “+ New template”.',
      );
  String get createClientTitle => tr('Kunde anlegen', 'Create client');
  String get editClientTitle => tr('Kunde bearbeiten', 'Edit client');
  String get createTemplateTitle => tr('Vorlage anlegen', 'Create template');
  String get editTemplateTitle => tr('Vorlage bearbeiten', 'Edit template');
  String get serviceTitleField =>
      tr('Leistungsbezeichnung *', 'Service title *');
  String get defaultDescField =>
      tr('Standard-Beschreibung (optional)', 'Default description (optional)');
  String get priceEuroField => tr('Preis (€) *', 'Price (€) *');
  String get streetShort => tr('Straße & Hausnr.', 'Street & No.');
  String get postalShort => tr('PLZ', 'Postal code');
  String get cityShort => tr('Ort', 'City');
  String get emailLabel => tr('E-Mail', 'Email');

  // Profile & design
  String get profileTitle => tr('Mein Profil & Layout', 'Profile & Layout');
  String get appLanguageSection =>
      tr('Sprache der App-Oberfläche', 'App Interface Language');
  String get backupSecurityCardTitle =>
      tr('Backups & Datensicherheit', 'Backups & Data Security');
  String get backupSecurityCardSubtitle => tr(
        '1-Klick-ZIP-Backup, Wiederherstellung & Face ID-Sperre',
        '1-click ZIP backup, restore & Face ID lock',
      );
  String get senderHeaderSection =>
      tr('Absender & Briefkopf', 'Sender & Letterhead');
  String get companyNameField => tr(
        'Firma / Geschäftsname (z. B. FlinkRechnung Musterstudio)',
        'Company / Business name (e.g. FlinkRechnung Studio)',
      );
  String get ownerNameField => tr(
        'Inhaber/in (für Fensterumschlag-Zeile)',
        'Owner name (for window envelope & footer)',
      );
  String get pickLogo => tr('Logo wählen (optional)', 'Choose logo (optional)');
  String get changeLogo => tr('Logo ändern', 'Change logo');
  String get removeLogo => tr('Logo entfernen', 'Remove logo');
  String get showCompanyNameInHeaderSwitch => tr(
        'Firmennamen statt Logo im Briefkopf',
        'Show company name instead of logo',
      );
  String get showCompanyNameInHeaderSubtitle => tr(
        'Zeigt deinen Firmennamen in derselben Schriftart und Farbe wie die Rechnung.',
        'Displays your company name in the same font and color as the invoice.',
      );
  String get footerContactSection =>
      tr('Kontaktdaten für PDF-Fußzeile', 'Contact Details for PDF Footer');
  String get websiteField => tr(
        'Website (z. B. www.flinkrechnung.de)',
        'Website (e.g. www.flinkrechnung.de)',
      );
  String get phoneLabel => tr('Telefon', 'Phone');
  String get pdfDesignSection =>
      tr('PDF-Design (Schriftart & Textfarben)', 'PDF Design (Font & Colors)');
  String get pdfDesignToggleTitle =>
      tr('Eigenes PDF-Design anpassen', 'Customize PDF design');
  String get pdfDesignToggleSubtitle => tr(
        'Ausgeschaltet: Standard-Schriftart und Standardfarben werden genutzt.',
        'When off: default font and standard colors are used.',
      );
  String get pdfFontField => tr('Schriftart im PDF', 'PDF Font Family');
  String get pdfTextColorLabel => tr('Textfarbe im PDF', 'PDF Text Color');
  String get pdfFooterColor1Label =>
      tr('Fußzeile Farbe 1 (Firmenzeile)', 'Footer Color 1 (Company Line)');
  String get pdfFooterColor2Label =>
      tr('Fußzeile Farbe 2 (Kontaktdaten)', 'Footer Color 2 (Contact Line)');
  String get footerPreviewTitle =>
      tr('Vorschau Fußzeile im PDF', 'PDF Footer Preview');
  String get taxesNumberingSection =>
      tr('Steuern & Nummernkreis', 'Taxes & Numbering');
  String get smallBusinessSwitch =>
      tr('Kleinunternehmer (§ 19 UStG)', 'Small Business (§ 19 UStG)');
  String get smallBusinessSubtitle => tr(
        'Berechnet automatisch 0 % MwSt. und zeigt den § 19 Hinweis im PDF.',
        'Automatically charges 0% VAT and includes the § 19 UStG notice.',
      );
  String get defaultVatField => tr('Standard-MwSt.-Satz', 'Default VAT rate');
  String get pricesIncludeVatSwitch =>
      tr('Preise inkl. MwSt. (Brutto)', 'Prices include VAT (Gross)');
  String get pricesIncludeVatSubtitle => tr(
        'Eingegebene Preise enthalten die MwSt.; Netto & MwSt. werden herausgerechnet.',
        'Entered prices include VAT; net & VAT are extracted automatically.',
      );
  String get taxNumberField => tr('Steuernummer', 'Tax number');
  String get vatIdField => tr('USt-IdNr. (optional)', 'VAT ID (optional)');
  String get prefixField => tr('Nummern-Präfix', 'Number prefix');
  String get nextNumberField => tr('Nächste Nummer', 'Next number');
  String get includeYearSwitch => tr(
        'Jahr in Rechnungsnummer aufnehmen',
        'Include year in invoice number',
      );
  String nextNumberPreview(String nr) =>
      tr('Vorschau nächste Nummer: $nr', 'Next number preview: $nr');
  String get bankPaymentSection =>
      tr('Bankverbindung & Zahlungsziel', 'Bank Details & Payment Terms');
  String get accountHolderField => tr('Kontoinhaber/in', 'Account holder');
  String get paymentDaysField => tr('Zahlungsziel (Tage)', 'Payment days');
  String paymentDaysPreset(int days) => tr('$days Tage', '$days days');
  String get showGiroCodeSwitch => tr(
        'GiroCode (SEPA-QR) im PDF anzeigen',
        'Show GiroCode (SEPA QR) on PDF',
      );
  String get showGiroCodeSubtitle => tr(
        'Ermöglicht Kunden das direkte Bezahlen per Banking-App (erfordert IBAN).',
        'Lets clients pay directly via their banking app (requires IBAN).',
      );
  String get giroCodeStatusReady => tr(
        'GiroCode aktiv – erscheint automatisch auf neuen & offenen Rechnungen.',
        'GiroCode active – shown automatically on invoices.',
      );
  String get giroCodeStatusInvalidIban => tr(
        'Für den GiroCode bitte eine vollständige IBAN eintragen (z. B. DE…).',
        'Please enter a complete IBAN (e.g. DE…) to enable GiroCode.',
      );
  String get giroCodeStatusMissingRecipient => tr(
        'Bitte Kontoinhaber, Inhaber oder Firmenname eintragen.',
        'Please enter account holder, owner, or company name.',
      );
  String get letterTextsSection =>
      tr('Standard-Brieftexte im PDF', 'Default PDF Letter Texts');
  String get closingBeforeGreetingField =>
      tr('Schlusssatz vor Grußformel', 'Closing sentence');
  String get greetingField => tr('Grußformel', 'Sign-off greeting');
  String get signatureField => tr(
        'Signatur (z. B. Ihr FlinkRechnung Musterstudio)',
        'Signature (e.g. Your FlinkRechnung Studio)',
      );
  String get machineNoticeField => tr(
        'Hinweis zur maschinellen Erstellung',
        'Machine-generated notice',
      );
  String get saveProfileButton => tr('Profil speichern', 'Save profile');
  String get profileSaved => tr('Profil gespeichert.', 'Profile saved.');

  // CSV import
  String get csvScreenTitle =>
      tr('CSV-Serienimport (PDF)', 'CSV Batch Import (PDF)');
  String get csvHeroTitle => tr(
        'Aus Tabelle direkt PDFs erzeugen',
        'Generate PDFs directly from a spreadsheet',
      );
  String get csvHeroDesc => tr(
        'Importiere deine bestehende CSV aus Google Sheets oder Excel '
            '(unterstützt u. a. kd_name, kd_street, kd_plz_city, first_line, '
            'hours, invoice_amount, date_line_1, date_line_2, date, payment_date).',
        'Import your existing CSV from Google Sheets or Excel '
            '(supports kd_name, kd_street, kd_plz_city, first_line, '
            'hours, invoice_amount, date_line_1, date_line_2, date, payment_date).',
      );
  String get pickCsvFile => tr('CSV-Datei wählen', 'Choose CSV file');
  String get loadSampleCsv => tr('Beispiel laden', 'Load sample');
  String get finalizeCsvSwitch => tr(
        'Direkt finalisieren & PDFs erzeugen',
        'Finalize & generate PDFs immediately',
      );
  String get finalizeCsvSubtitle => tr(
        'Vergibt fortlaufende Nummern und speichert fertige PDFs lokal.',
        'Assigns sequential invoice numbers and saves ready PDFs locally.',
      );
  String generatePdfsCount(int n) =>
      tr('$n PDFs jetzt erzeugen', 'Generate $n PDFs now');
  String importDraftsCount(int n) =>
      tr('$n Entwürfe importieren', 'Import $n drafts');
  String get processing => tr('Verarbeite...', 'Processing...');
  String get shareAllPdfs =>
      tr('Alle PDFs teilen / sichern', 'Share / Save all PDFs');
  String csvFinalizedNotice(int count) => tr(
        '$count Rechnungen finalisiert & als PDF erzeugt!',
        '$count invoices finalized & saved as PDFs!',
      );
  String csvDraftsImportedNotice(int count) => tr(
        '$count Entwürfe importiert.',
        '$count drafts imported.',
      );
  String get csvImportFailed => tr(
        'CSV-Import fehlgeschlagen. Bitte Datei prüfen.',
        'CSV import failed. Please check the file.',
      );
  String csvShareSubject(int count) => tr(
        'Serien-Rechnungen ($count PDFs)',
        'Batch Invoices ($count PDFs)',
      );

  // Backups & data security
  String get backupHeroTitle =>
      tr('100 % lokale Datenhaltung', '100% Local Data Storage');
  String get noBackupYet =>
      tr('Noch kein Backup erstellt', 'No backup created yet');
  String get saveBackupToCloudButton => tr(
        'In iCloud Drive / Google Drive speichern',
        'Save to iCloud Drive / Google Drive',
      );
  String get shareBackupButton => tr(
        'Backup teilen (Mail, AirDrop, App…)',
        'Share backup (Mail, AirDrop, App…)',
      );
  String get createZipBackup =>
      tr('1-Klick-ZIP-Backup erstellen', 'Create 1-Click ZIP Backup');
  String backupSavedToCloud(int invoices, int pdfs) => tr(
        'Backup gespeichert ($invoices Rechnungen, $pdfs PDFs).',
        'Backup saved ($invoices invoices, $pdfs PDFs).',
      );
  String backupCreated(int invoices, int pdfs) => tr(
        'Backup erstellt ($invoices Rechnungen, $pdfs PDFs).',
        'Backup created ($invoices invoices, $pdfs PDFs).',
      );
  String get backupSaveCancelled =>
      tr('Speichern abgebrochen.', 'Save cancelled.');
  String get backupFailed => tr(
        'Backup fehlgeschlagen. Bitte erneut versuchen.',
        'Backup failed. Please try again.',
      );
  String get noPdfsYet => tr(
        'Noch keine gespeicherten Rechnungs-PDFs vorhanden.',
        'No saved invoice PDFs yet.',
      );
  String get pdfsSavedToCloud => tr(
        'Rechnungs-PDFs als ZIP gespeichert.',
        'Invoice PDFs saved as ZIP.',
      );
  String get pdfExportFailed => tr(
        'PDF-Export fehlgeschlagen. Bitte erneut versuchen.',
        'PDF export failed. Please try again.',
      );
  String get shareActionLabel => tr(
        'Teilen (Mail, AirDrop, App…)',
        'Share (Mail, AirDrop, App…)',
      );
  String get cloudStorageHintTitle =>
      tr('So speicherst du in iCloud & Google Drive', 'How to save to iCloud & Google Drive');
  String get cloudStorageHintBody => tr(
        'Im Dateien-Dialog kannst du iCloud Drive oder Google Drive direkt als Ziel wählen. '
            'Falls Google Drive auf dem iPhone nicht angezeigt wird: Google Drive App installieren, '
            'dann Dateien-App → Durchsuchen → ⋯ → Bearbeiten → Google Drive einschalten.',
        'In the Files dialog, pick iCloud Drive or Google Drive directly as your destination. '
            'If Google Drive does not appear on iPhone: install the Google Drive app, then open '
            'Files → Browse → ⋯ → Edit → enable Google Drive.',
      );
  String get encryptDialogTitle =>
      tr('Backup verschlüsseln (AES-256)', 'Encrypt Backup (AES-256)');
  String get encryptBackupSwitchTitle => tr(
        'Mit Passwort verschlüsseln',
        'Encrypt with password',
      );
  String get encryptBackupSwitchSubtitle => tr(
        'Schützt Kundendaten & PDFs auch in der Cloud (AES-256-GCM).',
        'Protects client data & PDFs even in cloud storage (AES-256-GCM).',
      );
  String get backupPasswordField => tr('Backup-Passwort', 'Backup password');
  String get confirmPasswordField =>
      tr('Passwort bestätigen', 'Confirm password');
  String get passwordTooShort => tr(
        'Mindestens 8 Zeichen verwenden.',
        'Use at least 8 characters.',
      );
  String get passwordsDoNotMatch => tr(
        'Passwörter stimmen nicht überein.',
        'Passwords do not match.',
      );
  String get passwordForgetWarning => tr(
        'Wichtig: Wenn du dieses Passwort vergisst, kann das Backup nicht wiederhergestellt werden.',
        'Important: If you forget this password, the backup cannot be restored.',
      );
  String get unencryptedWarning => tr(
        'Ohne Passwort kann jeder mit Zugriff auf die Datei deine Rechnungen und Kundendaten lesen.',
        'Without a password, anyone with access to the file can read your invoices and client data.',
      );
  String get continueButton => tr('Weiter', 'Continue');
  String get unlockBackupDialogTitle =>
      tr('Verschlüsseltes Backup öffnen', 'Unlock Encrypted Backup');
  String get unlockBackupDialogBody => tr(
        'Dieses Backup ist mit AES-256 verschlüsselt. Bitte gib das Backup-Passwort ein:',
        'This backup is encrypted with AES-256. Please enter the backup password:',
      );
  String get unlockBackupButton => tr('Entschlüsseln', 'Decrypt');
  String get encryptionStatusBadge => tr(
        'Schutz: AES-256-GCM Passwort-Verschlüsselung verfügbar',
        'Security: AES-256-GCM password encryption available',
      );
  String get wrongPasswordError => tr(
        'Falsches Passwort oder beschädigtes Backup.',
        'Wrong password or corrupted backup.',
      );
  String get exportAllPdfsTitle =>
      tr('Alle PDFs als ZIP (Steuerberater)', 'All PDFs as ZIP (Accountant)');
  String get exportAllPdfsSubtitle => tr(
        'Exportiert alle gespeicherten PDF-Rechnungen gesammelt.',
        'Exports all saved PDF invoices in one archive.',
      );
  String get restoreBackupTitle =>
      tr('Aus ZIP-Backup wiederherstellen', 'Restore from ZIP Backup');
  String get restoreBackupSubtitle => tr(
        'Lädt ZIP aus iCloud Drive, Google Drive oder Dateien (SHA-256-Prüfung).',
        'Loads ZIP from iCloud Drive, Google Drive, or Files (SHA-256 check).',
      );
  String backupRestored(int invoices, int pdfs) => tr(
        'Backup wiederhergestellt ($invoices Rechnungen, $pdfs PDFs).',
        'Backup restored ($invoices invoices, $pdfs PDFs).',
      );
  String get restoreFailed => tr(
        'Wiederherstellung fehlgeschlagen. Bitte Datei prüfen.',
        'Restore failed. Please check the file.',
      );
  String get deviceAuthNotConfigured => tr(
        'Auf diesem Gerät ist keine Face ID / Touch ID / Gerätecode-Sperre eingerichtet.',
        'No Face ID / Touch ID / device passcode lock is configured on this device.',
      );
  String get enableAppLockReason => tr(
        'App-Sperre für FlinkRechnung aktivieren',
        'Enable app lock for FlinkRechnung',
      );
  String get accessAndReminderSection =>
      tr('Zugriffsschutz & Erinnerung', 'Access Protection & Reminder');
  String get appLockTitle =>
      tr('App-Sperre (Face ID / Gerätecode)', 'App Lock (Face ID / Passcode)');
  String get appLockAvailable => tr(
        'Schützt Kundendaten und Rechnungen beim App-Start.',
        'Protects client data and invoices at app startup.',
      );
  String get appLockUnavailable => tr(
        'Auf diesem Gerät nicht verfügbar.',
        'Not available on this device.',
      );
  String get backupReminderLabel => tr('Backup-Erinnerung', 'Backup reminder');
  String backupReminderAfter(int n) => tr(
        'Erinnert nach jeweils $n finalisierten Rechnungen.',
        'Reminds after every $n finalized invoices.',
      );
  String get restoreDialogTitle =>
      tr('Backup wiederherstellen?', 'Restore backup?');
  String restoreDialogContent({
    required String date,
    required String companyName,
    required int clients,
    required int templates,
    required int invoices,
    required int pdfs,
  }) =>
      tr(
        'Gefundenes Backup vom $date:\n\n'
            '• Firma: ${companyName.isEmpty ? '(ohne Namen)' : companyName}\n'
            '• Kunden: $clients\n'
            '• Vorlagen: $templates\n'
            '• Rechnungen: $invoices\n'
            '• PDFs: $pdfs\n\n'
            'Achtung: Alle aktuellen Daten auf diesem Gerät werden durch das Backup ersetzt.',
        'Found backup from $date:\n\n'
            '• Company: ${companyName.isEmpty ? '(unnamed)' : companyName}\n'
            '• Clients: $clients\n'
            '• Templates: $templates\n'
            '• Invoices: $invoices\n'
            '• PDFs: $pdfs\n\n'
            'Warning: All current data on this device will be replaced by this backup.',
      );
  String get restoreConfirmButton =>
      tr('Jetzt wiederherstellen', 'Restore now');

  // Help & features
  String get helpCardTitle => tr('Hilfe & Funktionen', 'Help & Features');
  String get helpCardSubtitle => tr(
        'Anleitung zu Rechnungen, GiroCode, CSV & Backups',
        'Guide to invoices, GiroCode, CSV & backups',
      );
  String get helpScreenTitle => tr('Hilfe & Funktionen', 'Help & Features');
  String get helpHeroTitle => tr(
        'So funktioniert FlinkRechnung',
        'How FlinkRechnung works',
      );
  String get helpHeroSubtitle => tr(
        'Alle Funktionen kurz erklärt – 100 % offline & lokal auf deinem Gerät.',
        'All features explained concisely – 100% offline & local on your device.',
      );
  String get helpTipPrefix => tr('Tipp:', 'Tip:');
  String get helpOnlineSectionTitle =>
      tr('Online-Hilfe & Datenschutz', 'Online Help & Privacy');
  String get helpOnlineSectionBody => tr(
        'Aktuelle Anleitung, Support & Datenschutzerklärung:',
        'Latest guide, support & privacy policy:',
      );
}
