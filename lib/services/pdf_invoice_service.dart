import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/app_strings.dart';
import '../core/girocode_builder.dart';
import '../core/invoice_calculator.dart';
import '../core/money.dart';
import '../core/pdf_style.dart';
import '../core/salutation_helper.dart';
import '../data/models/company_profile.dart';
import '../data/models/invoice.dart';

/// Bundled offline font pair supporting umlauts and the `€` glyph.
class PdfFontSet {
  const PdfFontSet({
    required this.regular,
    required this.bold,
  });

  final pw.Font regular;
  final pw.Font bold;

  static final Map<PdfFontChoice, PdfFontSet> _cache = {};

  /// Loads the selected font family from bundled app assets (100% offline).
  static Future<PdfFontSet> loadFromAssets({
    PdfFontChoice family = PdfFontChoice.rubik,
  }) async {
    final existing = _cache[family];
    if (existing != null) return existing;

    final regularData = await rootBundle.load(family.regularAssetPath);
    final boldData = await rootBundle.load(family.boldAssetPath);
    final loaded = PdfFontSet(
      regular: pw.Font.ttf(regularData),
      bold: pw.Font.ttf(boldData),
    );
    _cache[family] = loaded;
    return loaded;
  }

  /// Loads font files directly from disk (e.g. for pure unit tests).
  static Future<PdfFontSet> loadFromDirectory(
    String fontsDir, {
    PdfFontChoice family = PdfFontChoice.rubik,
  }) async {
    final regularBytes =
        await File(p.join(fontsDir, family.regularFileName)).readAsBytes();
    final boldBytes =
        await File(p.join(fontsDir, family.boldFileName)).readAsBytes();
    return PdfFontSet(
      regular: pw.Font.ttf(ByteData.sublistView(regularBytes)),
      bold: pw.Font.ttf(ByteData.sublistView(boldBytes)),
    );
  }
}

/// Binding millimeter constants for DIN 5008 Form B business letter layout
/// (standard German letter for DIN-lang and C6/5 window envelopes).
class Din5008FormBLayout {
  const Din5008FormBLayout._();

  static const double pageMarginLeftMm = 25.0;
  static const double pageMarginRightMm = 20.0;
  static const double pageMarginTopMm = 12.0;
  static const double pageMarginBottomMm = 15.0;
  static const double continuationPageTopPaddingMm = 10.0;

  static const double headerZoneHeightMm = 33.0;
  static const double addressFieldTopMm = pageMarginTopMm + headerZoneHeightMm;
  static const double addressFieldWidthMm = 80.0;
  static const double returnZoneHeightMm = 17.7;
  static const double recipientZoneTopMm =
      addressFieldTopMm + returnZoneHeightMm;
  static const double recipientZoneHeightMm = 27.3;
  static const double addressFieldHeightMm =
      returnZoneHeightMm + recipientZoneHeightMm;
  static const double infoBlockGapMm = 20.0;
  static const double postAddressGapMm = 8.5;

  static const double foldMarkLeftMm = 4.0;
  static const double foldMarkLengthMm = 5.0;
  static const double punchMarkLengthMm = 7.0;
  static const double foldMark1TopMm = 105.0;
  static const double punchMarkTopMm = 148.5;
  static const double foldMark2TopMm = 210.0;
}

/// Generates A4 invoice PDFs using DIN 5008 Form B layout on-device.
class PdfInvoiceService {
  const PdfInvoiceService();

  /// Generates PDF bytes for preview, sharing, or export.
  Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    required CompanyProfile profile,
    PdfFontSet? fonts,
  }) async {
    final fontChoice = profile.pdfDesignEnabled
        ? PdfFontChoice.fromId(profile.pdfFontFamily)
        : PdfFontChoice.rubik;
    final fontSet = fonts ?? await PdfFontSet.loadFromAssets(family: fontChoice);
    final doc = pw.Document(
      title: invoice.invoiceNumber ?? 'Rechnungsentwurf',
      author: profile.effectiveSignatureName,
    );

    pw.MemoryImage? logoImage;
    final logoPath = profile.logoPath;
    if (!profile.showCompanyNameInHeader &&
        logoPath != null &&
        logoPath.trim().isNotEmpty) {
      if (logoPath.startsWith('data:')) {
        try {
          final uriData = UriData.parse(logoPath);
          logoImage = pw.MemoryImage(uriData.contentAsBytes());
        } catch (_) {
          // Ignore malformed data URI so PDF generation still succeeds.
        }
      } else if (!kIsWeb) {
        final logoFile = File(logoPath);
        if (await logoFile.exists()) {
          logoImage = pw.MemoryImage(await logoFile.readAsBytes());
        }
      }
    }

    final textColorHex = profile.pdfDesignEnabled
        ? profile.pdfTextColorHex
        : PdfStyleOptions.defaultTextColorHex;
    final footerPrimaryHex = profile.pdfDesignEnabled
        ? profile.pdfFooterPrimaryColorHex
        : PdfStyleOptions.defaultFooterPrimaryHex;
    final footerSecondaryHex = profile.pdfDesignEnabled
        ? profile.pdfFooterSecondaryColorHex
        : PdfStyleOptions.defaultFooterSecondaryHex;

    final textColor = PdfColor.fromInt(
      PdfStyleOptions.parseHexArgb(textColorHex),
    );
    final mutedColor = PdfColor(
      textColor.red * 0.78 + 0.22,
      textColor.green * 0.78 + 0.22,
      textColor.blue * 0.78 + 0.22,
    );
    final footerPrimaryColor = PdfColor.fromInt(
      PdfStyleOptions.parseHexArgb(
        footerPrimaryHex,
        fallback: 0xFF646464,
      ),
    );
    final footerSecondaryColor = PdfColor.fromInt(
      PdfStyleOptions.parseHexArgb(
        footerSecondaryHex,
        fallback: 0xFF646464,
      ),
    );

    final lang = invoice.language;
    final isEn = lang == AppLanguage.en;
    final totals = invoice.totals;
    final baseStyle = pw.TextStyle(
      font: fontSet.regular,
      fontSize: 10,
      lineSpacing: 2.5,
      color: textColor,
    );
    final addressStyle = baseStyle.copyWith(lineSpacing: 1.8);
    final boldStyle = pw.TextStyle(
      font: fontSet.bold,
      fontSize: 10,
      lineSpacing: 2.5,
      color: textColor,
    );
    final smallMutedStyle = pw.TextStyle(
      font: fontSet.regular,
      fontSize: 8.5,
      color: mutedColor,
    );

    final rawIntro = invoice.introText.trim().isNotEmpty
        ? invoice.introText.trim()
        : profile.defaultIntroText.trim();
    final effectiveIntro = _localizeDefault(
      rawIntro,
      isEn: isEn,
      deDefault:
          'für unsere Leistungen im vergangenen Monat erlauben wir uns folgende Leistungen in Rechnung zu stellen:',
      enDefault:
          'please find below our invoice for the services provided in the past month:',
    );

    final rawOutro = invoice.outroText.trim().isNotEmpty
        ? invoice.outroText.trim()
        : profile.footerNote.trim();
    final effectiveOutro = _localizeDefault(
      rawOutro,
      isEn: isEn,
      deDefault:
          'Bei Rückfragen stehen wir Ihnen wie gewohnt jederzeit gerne zur Verfügung.',
      enDefault:
          'Should you have any questions, please feel free to contact us at any time.',
    );

    final rawSmallBusinessNotice =
        invoice.smallBusinessNoticeSnapshot.trim().isNotEmpty
            ? invoice.smallBusinessNoticeSnapshot.trim()
            : profile.smallBusinessNotice.trim();
    final smallBusinessNotice = _localizeDefault(
      rawSmallBusinessNotice,
      isEn: isEn,
      deDefault: CompanyProfile.defaultSmallBusinessNotice,
      enDefault:
          'Pursuant to § 19 UStG (German Small Business Regulation), no VAT is charged.',
    );

    final effectiveGreeting = _localizeDefault(
      profile.closingGreeting.trim(),
      isEn: isEn,
      deDefault:
          'Wir bedanken uns für Ihr Vertrauen und verbleiben\nMit freundlichen Grüßen',
      enDefault: 'Thank you for your trust.\nKind regards,',
    );

    final effectiveMachineNotice = _localizeDefault(
      profile.machineGeneratedNotice.trim(),
      isEn: isEn,
      deDefault:
          'Dieses Schreiben wurde maschinell erstellt und ist ohne Unterschrift gültig.',
      enDefault:
          'This document was generated electronically and is valid without a signature.',
    );

    final formattedIssueDate =
        MoneyFormatter.formatDate(invoice.issueDate, language: lang);
    final cityDateLine = profile.city.trim().isNotEmpty
        ? (isEn
            ? '${profile.city.trim()}, $formattedIssueDate'
            : '${profile.city.trim()}, den $formattedIssueDate')
        : (isEn ? 'Date: $formattedIssueDate' : 'Datum: $formattedIssueDate');

    final isCreditNote = invoice.isCreditNote;
    final headingText = isCreditNote
        ? (invoice.invoiceNumber != null
            ? (isEn
                ? 'Credit Note No.: ${invoice.invoiceNumber}'
                : 'Gutschrift / Stornorechnung Nr.: ${invoice.invoiceNumber}')
            : (isEn
                ? 'DRAFT – Credit Note'
                : 'ENTWURF – Gutschrift'))
        : (invoice.invoiceNumber != null
            ? (isEn
                ? 'Invoice No.: ${invoice.invoiceNumber}'
                : 'Rechnung Nr.: ${invoice.invoiceNumber}')
            : (isEn
                ? 'DRAFT – Invoice (no number yet)'
                : 'ENTWURF – Rechnung (noch ohne Nummer)'));
    final referenceLine = isCreditNote &&
            (invoice.referenceInvoiceNumber ?? '').trim().isNotEmpty
        ? (isEn
            ? 'Cancellation of Invoice No.: ${invoice.referenceInvoiceNumber!.trim()}'
            : 'Stornierung zu Rechnung Nr.: ${invoice.referenceInvoiceNumber!.trim()}')
        : null;
    final formattedSalutation =
        SalutationHelper.formatForPdf(invoice.clientSalutationSnapshot);

    const mm = PdfPageFormat.mm;
    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(
        Din5008FormBLayout.pageMarginLeftMm * mm,
        Din5008FormBLayout.pageMarginTopMm * mm,
        Din5008FormBLayout.pageMarginRightMm * mm,
        Din5008FormBLayout.pageMarginBottomMm * mm,
      ),
      theme: pw.ThemeData.withFont(
        base: fontSet.regular,
        bold: fontSet.bold,
      ),
      buildBackground: (context) => _buildDinMarksBackground(
        context: context,
        markColor: mutedColor,
      ),
    );

    final headerCompanyName = profile.companyName.trim().isNotEmpty
        ? profile.companyName.trim()
        : profile.ownerName.trim();
    final headerZone = pw.SizedBox(
      height: Din5008FormBLayout.headerZoneHeightMm * mm,
      width: double.infinity,
      child: (profile.showCompanyNameInHeader && headerCompanyName.isNotEmpty)
          ? pw.Center(
              child: pw.Text(
                headerCompanyName,
                textAlign: pw.TextAlign.center,
                maxLines: 2,
                style: pw.TextStyle(
                  font: fontSet.bold,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
            )
          : (logoImage != null
              ? pw.Center(
                  child: pw.Container(
                    constraints: const pw.BoxConstraints(
                      maxHeight: 27 * mm,
                      maxWidth: 80 * mm,
                    ),
                    child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                  ),
                )
              : null),
    );

    final addressRow = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: Din5008FormBLayout.addressFieldWidthMm * mm,
          height: Din5008FormBLayout.addressFieldHeightMm * mm,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Return address / note zone (45.0 mm to 62.7 mm)
              pw.Container(
                width: Din5008FormBLayout.addressFieldWidthMm * mm,
                height: Din5008FormBLayout.returnZoneHeightMm * mm,
                alignment: pw.Alignment.bottomLeft,
                padding: const pw.EdgeInsets.only(bottom: 1.5 * mm),
                child: profile.senderOneLine.isNotEmpty
                    ? pw.Text(
                        profile.senderOneLine,
                        style: smallMutedStyle.copyWith(
                          fontSize: 7.5,
                          decoration: pw.TextDecoration.underline,
                        ),
                      )
                    : null,
              ),
              // Recipient address zone (62.7 mm to 90.0 mm)
              pw.Container(
                width: Din5008FormBLayout.addressFieldWidthMm * mm,
                height: Din5008FormBLayout.recipientZoneHeightMm * mm,
                alignment: pw.Alignment.topLeft,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      invoice.clientNameSnapshot,
                      style: addressStyle,
                    ),
                    if (invoice.clientAddressSnapshot.trim().isNotEmpty)
                      pw.Text(
                        invoice.clientAddressSnapshot.trim(),
                        style: addressStyle,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(width: Din5008FormBLayout.infoBlockGapMm * mm),
        pw.Expanded(
          child: pw.Container(
            height: Din5008FormBLayout.addressFieldHeightMm * mm,
            alignment: pw.Alignment.bottomRight,
            child: pw.Text(
              cityDateLine,
              textAlign: pw.TextAlign.right,
              style: baseStyle,
            ),
          ),
        ),
      ],
    );

    final bodyWidgets = <pw.Widget>[
      // Invoice / credit note heading
      pw.Text(
        headingText,
        style: boldStyle.copyWith(fontSize: 12.5),
      ),
      if (referenceLine != null) ...[
        pw.SizedBox(height: 3),
        pw.Text(referenceLine, style: smallMutedStyle),
      ],
      if (invoice.serviceDateFrom != null) ...[
        pw.SizedBox(height: 4),
        pw.Text(
          _formatServicePeriod(
            invoice.serviceDateFrom!,
            invoice.serviceDateTo,
            language: lang,
          ),
          style: smallMutedStyle,
        ),
      ],
      pw.SizedBox(height: 14),

      // Salutation & introduction
      if (formattedSalutation.isNotEmpty)
        pw.Text(formattedSalutation, style: baseStyle),
      if (effectiveIntro.isNotEmpty) ...[
        pw.SizedBox(height: 4),
        pw.Text(effectiveIntro, style: baseStyle),
      ],
      pw.SizedBox(height: 14),

      // Line items table
      _buildPositionsBlock(
        invoice: invoice,
        totals: totals,
        smallBusinessNotice: smallBusinessNotice,
        language: lang,
        baseStyle: baseStyle,
        boldStyle: boldStyle,
        smallMutedStyle: smallMutedStyle,
        dividerColor: mutedColor,
      ),
      pw.SizedBox(height: 16),

      // Payment notice & bank details (omitted on credit notes)
      if (isCreditNote)
        pw.Text(
          isEn
              ? 'This credit note cancels the invoice referenced above. '
                  'The amount of ${MoneyFormatter.formatEuroCents(totals.grossTotalCents, language: lang)} '
                  'will be credited or offset. No transfer is required.'
              : 'Hiermit stornieren wir die oben genannte Rechnung. '
                  'Der ausgewiesene Betrag von ${MoneyFormatter.formatEuroCents(totals.grossTotalCents, language: lang)} '
                  'wird gutgeschrieben bzw. verrechnet. Eine Überweisung Ihrerseits ist nicht erforderlich.',
          style: baseStyle,
        )
      else ...[
        pw.Text(
          isEn
              ? 'Please transfer the total amount of '
                  '${MoneyFormatter.formatEuroCents(totals.grossTotalCents, language: lang)} '
                  'by ${MoneyFormatter.formatDate(invoice.dueDate, language: lang)} '
                  'to the following bank account:'
              : 'Bitte überweisen Sie den Gesamtbetrag von '
                  '${MoneyFormatter.formatEuroCents(totals.grossTotalCents, language: lang)} '
                  'bis zum ${MoneyFormatter.formatDate(invoice.dueDate, language: lang)} '
                  'auf folgendes Konto:',
          style: baseStyle,
        ),
        pw.SizedBox(height: 10),
        _buildBankDetails(
          profile: profile,
          language: lang,
          baseStyle: baseStyle,
          smallMutedStyle: smallMutedStyle,
          giroCodePayload: GiroCodeBuilder.buildForInvoice(
            invoice: invoice,
            profile: profile,
          ),
        ),
      ],
      pw.SizedBox(height: 14),

      // Closing sentence & sign-off greeting
      if (effectiveOutro.isNotEmpty) ...[
        pw.Text(effectiveOutro, style: baseStyle),
        pw.SizedBox(height: 10),
      ],
      if (effectiveGreeting.isNotEmpty)
        pw.Text(effectiveGreeting, style: baseStyle),
      if (profile.effectiveSignatureName.isNotEmpty) ...[
        pw.SizedBox(height: 3),
        pw.Text(profile.effectiveSignatureName, style: boldStyle),
      ],
    ];

    pw.Widget buildSinglePageFooter() => _buildFooterContent(
          profile: profile,
          language: lang,
          fontSet: fontSet,
          primaryColor: footerPrimaryColor,
          secondaryColor: footerSecondaryColor,
          smallMutedStyle: smallMutedStyle,
          machineGeneratedNotice: effectiveMachineNotice,
          pageNumber: 1,
          pagesCount: 1,
        );

    final bodyColumn = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisSize: pw.MainAxisSize.min,
      children: bodyWidgets,
    );

    final contentWidth = PdfPageFormat.a4.width -
        (Din5008FormBLayout.pageMarginLeftMm +
                Din5008FormBLayout.pageMarginRightMm) *
            mm;
    final contentHeight = PdfPageFormat.a4.height -
        (Din5008FormBLayout.pageMarginTopMm +
                Din5008FormBLayout.pageMarginBottomMm) *
            mm;
    final headerAndAddressHeight =
        (Din5008FormBLayout.headerZoneHeightMm +
                Din5008FormBLayout.addressFieldHeightMm) *
            mm;
    const minVerticalGap = Din5008FormBLayout.postAddressGapMm * mm;

    final footerHeight = _measureWidgetHeight(
      buildSinglePageFooter(),
      maxWidth: contentWidth,
      theme: pageTheme.theme!,
    );
    final bodyHeight = _measureWidgetHeight(
      bodyColumn,
      maxWidth: contentWidth,
      theme: pageTheme.theme!,
    );
    final fitsSinglePage =
        bodyHeight + 2 * minVerticalGap <=
            contentHeight - headerAndAddressHeight - footerHeight;

    if (fitsSinglePage) {
      doc.addPage(
        pw.Page(
          pageTheme: pageTheme,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              headerZone,
              addressRow,
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    vertical: minVerticalGap,
                  ),
                  child: pw.Align(
                    alignment: pw.Alignment.centerLeft,
                    child: pw.SizedBox(
                      width: double.infinity,
                      child: bodyColumn,
                    ),
                  ),
                ),
              ),
              buildSinglePageFooter(),
            ],
          ),
        ),
      );
    } else {
      doc.addPage(
        pw.MultiPage(
          pageTheme: pageTheme,
          header: (context) => context.pageNumber > 1
              ? pw.SizedBox(
                  height: Din5008FormBLayout.continuationPageTopPaddingMm * mm,
                )
              : pw.SizedBox.shrink(),
          footer: (context) => pw.Padding(
            padding: const pw.EdgeInsets.only(top: minVerticalGap),
            child: _buildFooterContent(
              profile: profile,
              language: lang,
              fontSet: fontSet,
              primaryColor: footerPrimaryColor,
              secondaryColor: footerSecondaryColor,
              smallMutedStyle: smallMutedStyle,
              machineGeneratedNotice: effectiveMachineNotice,
              pageNumber: context.pageNumber,
              pagesCount: context.pagesCount,
            ),
          ),
          build: (context) => [
            headerZone,
            addressRow,
            pw.SizedBox(height: minVerticalGap),
            ...bodyWidgets,
          ],
        ),
      );
    }

    return doc.save();
  }

  /// Saves the generated PDF locally with a clean, filesystem-safe filename.
  Future<File> saveInvoicePdf({
    required Invoice invoice,
    required CompanyProfile profile,
    Directory? targetDirectory,
    PdfFontSet? fonts,
  }) async {
    final bytes = await generateInvoicePdf(
      invoice: invoice,
      profile: profile,
      fonts: fonts,
    );

    final baseDir = targetDirectory ?? await _defaultInvoicesDirectory();
    if (!await baseDir.exists()) {
      await baseDir.create(recursive: true);
    }

    final fileName = buildPdfFileName(invoice);
    final file = File(p.join(baseDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Builds a unique, filesystem-safe PDF filename.
  String buildPdfFileName(Invoice invoice) {
    final ym =
        '${invoice.issueDate.year}-${invoice.issueDate.month.toString().padLeft(2, '0')}';
    final draftTag = invoice.language == AppLanguage.en ? 'DRAFT' : 'ENTWURF';
    final nr = invoice.invoiceNumber ?? '$draftTag-${invoice.id ?? 0}';
    final safeClient = _sanitizeFilePart(invoice.clientNameSnapshot);
    final safeNr = _sanitizeFilePart(nr);
    return '${ym}_${safeNr}_$safeClient.pdf';
  }

  Future<Directory> _defaultInvoicesDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'rechnungen_pdf'));
  }

  String _localizeDefault(
    String value, {
    required bool isEn,
    required String deDefault,
    required String enDefault,
  }) {
    if (!isEn) return value;
    if (value.isEmpty || value == deDefault) {
      return enDefault;
    }
    return value;
  }

  String _formatServicePeriod(
    DateTime from,
    DateTime? to, {
    required AppLanguage language,
  }) {
    final isEn = language == AppLanguage.en;
    final fromStr = MoneyFormatter.formatDate(from, language: language);
    if (to == null ||
        (from.year == to.year &&
            from.month == to.month &&
            from.day == to.day)) {
      return isEn ? 'Service date: $fromStr' : 'Leistungsdatum: $fromStr';
    }
    final toStr = MoneyFormatter.formatDate(to, language: language);
    return isEn
        ? 'Service period: $fromStr – $toStr'
        : 'Leistungszeitraum: $fromStr – $toStr';
  }

  pw.Widget _buildDinMarksBackground({
    required pw.Context context,
    required PdfColor markColor,
  }) {
    if (context.pageNumber > 1) {
      return pw.SizedBox.shrink();
    }
    const mm = PdfPageFormat.mm;
    return pw.FullPage(
      ignoreMargins: true,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: Din5008FormBLayout.foldMarkLeftMm * mm,
            top: Din5008FormBLayout.foldMark1TopMm * mm,
            child: pw.Container(
              width: Din5008FormBLayout.foldMarkLengthMm * mm,
              height: 0.4,
              color: markColor,
            ),
          ),
          pw.Positioned(
            left: Din5008FormBLayout.foldMarkLeftMm * mm,
            top: Din5008FormBLayout.punchMarkTopMm * mm,
            child: pw.Container(
              width: Din5008FormBLayout.punchMarkLengthMm * mm,
              height: 0.4,
              color: markColor,
            ),
          ),
          pw.Positioned(
            left: Din5008FormBLayout.foldMarkLeftMm * mm,
            top: Din5008FormBLayout.foldMark2TopMm * mm,
            child: pw.Container(
              width: Din5008FormBLayout.foldMarkLengthMm * mm,
              height: 0.4,
              color: markColor,
            ),
          ),
        ],
      ),
    );
  }

  double _measureWidgetHeight(
    pw.Widget widget, {
    required double maxWidth,
    required pw.ThemeData theme,
  }) {
    final scratchDoc = PdfDocument();
    final scratchPage = PdfPage(scratchDoc, pageFormat: PdfPageFormat.a4);
    final ctx = pw.Context(
      document: scratchDoc,
      page: scratchPage,
      canvas: scratchPage.getGraphics(),
    ).inheritFromAll([theme]);
    final size = pw.Widget.measure(
      widget,
      context: ctx,
      constraints: pw.BoxConstraints(maxWidth: maxWidth),
    );
    return size.y;
  }

  pw.Widget _buildFooterContent({
    required CompanyProfile profile,
    required AppLanguage language,
    required PdfFontSet fontSet,
    required PdfColor primaryColor,
    required PdfColor secondaryColor,
    required pw.TextStyle smallMutedStyle,
    required String machineGeneratedNotice,
    required int pageNumber,
    required int pagesCount,
  }) {
    final isEn = language == AppLanguage.en;
    final company = profile.companyName.trim();
    final owner = profile.ownerName.trim();
    final companyLine = isEn
        ? (company.isNotEmpty && owner.isNotEmpty
            ? '$company, Owner: $owner'
            : profile.footerCompanyLine)
        : profile.footerCompanyLine;
    final contactLine = profile.footerContactLine;
    final taxLine = [
      if (profile.taxNumber.trim().isNotEmpty)
        '${isEn ? 'Tax No.:' : 'St.-Nr.:'} ${profile.taxNumber.trim()}',
      if (profile.vatId.trim().isNotEmpty)
        '${isEn ? 'VAT ID:' : 'USt-IdNr.:'} ${profile.vatId.trim()}',
    ].join('  •  ');
    final showMachineNotice =
        machineGeneratedNotice.isNotEmpty && pageNumber == pagesCount;

    return pw.SizedBox(
      width: double.infinity,
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (showMachineNotice) ...[
            pw.Text(
              machineGeneratedNotice,
              textAlign: pw.TextAlign.center,
              style: smallMutedStyle,
            ),
            pw.SizedBox(height: 8),
          ],
          if (companyLine.isNotEmpty)
            pw.Text(
              companyLine,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fontSet.bold,
                fontSize: 9.5,
                color: primaryColor,
              ),
            ),
          if (contactLine.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              contactLine,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fontSet.bold,
                fontSize: 9.5,
                color: secondaryColor,
              ),
            ),
          ],
          if (taxLine.isNotEmpty || pagesCount > 1) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              [
                if (taxLine.isNotEmpty) taxLine,
                if (pagesCount > 1)
                  '${isEn ? 'Page' : 'Seite'} $pageNumber / $pagesCount',
              ].join('  •  '),
              textAlign: pw.TextAlign.center,
              style: smallMutedStyle.copyWith(fontSize: 8),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildPositionsBlock({
    required Invoice invoice,
    required InvoiceTotals totals,
    required String smallBusinessNotice,
    required AppLanguage language,
    required pw.TextStyle baseStyle,
    required pw.TextStyle boldStyle,
    required pw.TextStyle smallMutedStyle,
    required PdfColor dividerColor,
  }) {
    final isEn = language == AppLanguage.en;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        for (final item in invoice.items) ...[
          () {
            final line = InvoiceCalculator.calculateItem(
              item,
              isSmallBusiness: invoice.isSmallBusinessSnapshot,
              pricesIncludeVat: invoice.pricesIncludeVatSnapshot,
            );
            final displayAmountCents = (!invoice.isSmallBusinessSnapshot &&
                    invoice.pricesIncludeVatSnapshot)
                ? line.grossCents
                : line.netCents;
            final qtyText =
                '${MoneyFormatter.formatQuantity(item.quantity, language: language)} ${item.unit}';
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    flex: 6,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(item.title, style: baseStyle),
                        if (item.description.trim().isNotEmpty) ...[
                          pw.SizedBox(height: 2),
                          pw.Text(
                            item.description.trim(),
                            style: smallMutedStyle.copyWith(fontSize: 8.5),
                          ),
                        ],
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Text(
                      qtyText,
                      style: baseStyle,
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Text(
                      MoneyFormatter.formatEuroCents(
                        displayAmountCents,
                        language: language,
                      ),
                      style: baseStyle,
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            );
          }(),
        ],
        pw.SizedBox(height: 4),
        if (invoice.isSmallBusinessSnapshot)
          _summaryRow(
            label: isEn
                ? 'plus 0% VAT ($smallBusinessNotice)'
                : 'zzgl. 0 % MwSt. ($smallBusinessNotice)',
            amount: MoneyFormatter.formatEuroCents(0, language: language),
            style: baseStyle,
          )
        else ...[
          _summaryRow(
            label: isEn ? 'Subtotal (Net)' : 'Nettobetrag',
            amount: MoneyFormatter.formatEuroCents(
              totals.netTotalCents,
              language: language,
            ),
            style: baseStyle,
          ),
          for (final vatEntry in totals.vatByRateCents.entries)
            _summaryRow(
              label: invoice.pricesIncludeVatSnapshot
                  ? (isEn
                      ? 'incl. ${vatEntry.key}% VAT'
                      : 'enth. ${vatEntry.key} % MwSt.')
                  : (isEn
                      ? 'plus ${vatEntry.key}% VAT'
                      : 'zzgl. ${vatEntry.key} % MwSt.'),
              amount: MoneyFormatter.formatEuroCents(
                vatEntry.value,
                language: language,
              ),
              style: baseStyle,
            ),
        ],
        pw.Divider(color: dividerColor, thickness: 0.7),
        _summaryRow(
          label: isEn ? 'Total Amount' : 'Gesamtbetrag',
          amount: MoneyFormatter.formatEuroCents(
            totals.grossTotalCents,
            language: language,
          ),
          style: boldStyle,
        ),
      ],
    );
  }

  pw.Widget _summaryRow({
    required String label,
    required String amount,
    required pw.TextStyle style,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 8,
            child: pw.Text(label, style: style),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              amount,
              style: style,
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildBankDetails({
    required CompanyProfile profile,
    required AppLanguage language,
    required pw.TextStyle baseStyle,
    required pw.TextStyle smallMutedStyle,
    String? giroCodePayload,
  }) {
    final isEn = language == AppLanguage.en;
    final detailsColumn = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (profile.effectiveAccountHolder.isNotEmpty)
          pw.Text(
            '${isEn ? 'Account Holder:' : 'Kontoinhaber/in:'} ${profile.effectiveAccountHolder}',
            style: baseStyle,
          ),
        if (profile.iban.trim().isNotEmpty)
          pw.Text('IBAN: ${profile.iban.trim()}', style: baseStyle),
        if (profile.bic.trim().isNotEmpty)
          pw.Text('BIC: ${profile.bic.trim()}', style: baseStyle),
        if (profile.bankName.trim().isNotEmpty)
          pw.Text('Bank: ${profile.bankName.trim()}', style: baseStyle),
      ],
    );

    if (giroCodePayload == null) {
      return detailsColumn;
    }

    const mm = PdfPageFormat.mm;
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(child: detailsColumn),
        pw.SizedBox(width: 12),
        pw.Text(
          isEn ? 'SEPA QR' : 'GiroCode',
          style: smallMutedStyle.copyWith(fontSize: 6.5),
        ),
        pw.SizedBox(width: 6),
        pw.Container(
          padding: const pw.EdgeInsets.all(1 * mm),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
            borderRadius: pw.BorderRadius.circular(2),
          ),
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
            ),
            data: giroCodePayload,
            width: 12.5 * mm,
            height: 12.5 * mm,
            drawText: false,
            color: PdfColors.black,
          ),
        ),
      ],
    );
  }

  String _sanitizeFilePart(String input) {
    final replaced = input
        .trim()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('Ä', 'Ae')
        .replaceAll('Ö', 'Oe')
        .replaceAll('Ü', 'Ue')
        .replaceAll('ß', 'ss')
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return replaced.isEmpty ? 'Rechnung' : replaced;
  }
}
