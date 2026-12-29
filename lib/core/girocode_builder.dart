import 'dart:convert';

import '../core/app_strings.dart';
import '../data/models/company_profile.dart';
import '../data/models/invoice.dart';

/// Readiness state for displaying a GiroCode (SEPA QR) on invoice PDFs.
enum GiroCodeReadiness {
  ready,
  disabled,
  missingRecipient,
  invalidIban,
}

/// Builds official EPC069-12 v002 GiroCode (SEPA QR) payloads for European
/// banking apps (Sparkasse, VR/Volksbank, ING, DKB, N26, Commerzbank, etc.).
class GiroCodeBuilder {
  const GiroCodeBuilder._();

  static const int maxPayloadBytes = 331;
  static const int _maxRecipientChars = 70;
  static const int _maxRemittanceChars = 140;
  static const int _maxAmountCents = 99999999999; // 999,999,999.99 EUR

  static final RegExp _ibanRegex = RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$');
  static final RegExp _bicRegex = RegExp(r'^[A-Z0-9]{8}([A-Z0-9]{3})?$');
  static final RegExp _ibanNoiseRegex = RegExp(r'[\s\-\u00A0]+');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Normalizes an IBAN by stripping spaces, non-breaking spaces, and hyphens.
  static String normalizeIban(String rawIban) {
    return rawIban.replaceAll(_ibanNoiseRegex, '').toUpperCase();
  }

  /// Checks whether profile bank details are sufficient to generate a GiroCode.
  static GiroCodeReadiness checkReadiness({
    required bool enabled,
    required String recipientName,
    required String iban,
  }) {
    if (!enabled) return GiroCodeReadiness.disabled;
    if (_collapseSingleLine(recipientName).isEmpty) {
      return GiroCodeReadiness.missingRecipient;
    }
    if (!_ibanRegex.hasMatch(normalizeIban(iban))) {
      return GiroCodeReadiness.invalidIban;
    }
    return GiroCodeReadiness.ready;
  }

  /// Generates an EPC069-12 v002 payload or returns `null` if required inputs
  /// are missing or invalid.
  static String? buildEpcPayload({
    required String recipientName,
    required String iban,
    String bic = '',
    required int amountCents,
    required String remittanceText,
  }) {
    final cleanIban = normalizeIban(iban);
    if (!_ibanRegex.hasMatch(cleanIban)) return null;

    final cleanRecipient = _truncateChars(
      _collapseSingleLine(recipientName),
      _maxRecipientChars,
    );
    if (cleanRecipient.isEmpty) return null;

    if (amountCents <= 0 || amountCents > _maxAmountCents) return null;
    final euros = amountCents ~/ 100;
    final cents = amountCents % 100;
    final amountStr = 'EUR$euros.${cents.toString().padLeft(2, '0')}';

    final rawBic = bic.replaceAll(_ibanNoiseRegex, '').toUpperCase();
    final cleanBic = _bicRegex.hasMatch(rawBic) ? rawBic : '';

    var cleanRemittance = _truncateChars(
      _collapseSingleLine(remittanceText),
      _maxRemittanceChars,
    );

    String assemble(String remittance) => <String>[
          'BCD',
          '002',
          '1',
          'SCT',
          cleanBic,
          cleanRecipient,
          cleanIban,
          amountStr,
          '',
          '',
          remittance,
        ].join('\n');

    var payload = assemble(cleanRemittance);
    while (utf8.encode(payload).length > maxPayloadBytes &&
        cleanRemittance.isNotEmpty) {
      final runes = cleanRemittance.runes.toList();
      runes.removeLast();
      cleanRemittance = String.fromCharCodes(runes).trimRight();
      payload = assemble(cleanRemittance);
    }

    if (utf8.encode(payload).length > maxPayloadBytes) {
      return null;
    }
    return payload;
  }

  /// Generates the EPC069-12 payload for a regular payable invoice.
  /// Returns `null` when disabled, for credit notes, or with incomplete bank data.
  static String? buildForInvoice({
    required Invoice invoice,
    required CompanyProfile profile,
  }) {
    if (!profile.showGiroCode || invoice.isCreditNote) return null;

    final nr = (invoice.invoiceNumber ?? '').trim();
    final remittance = nr.isNotEmpty
        ? (invoice.language == AppLanguage.en ? 'Invoice $nr' : 'Rechnung $nr')
        : (invoice.language == AppLanguage.en
            ? 'Invoice Draft'
            : 'Rechnung Entwurf');

    return buildEpcPayload(
      recipientName: profile.effectiveAccountHolder,
      iban: profile.iban,
      bic: profile.bic,
      amountCents: invoice.totals.grossTotalCents,
      remittanceText: remittance,
    );
  }

  static String _collapseSingleLine(String input) {
    return input
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll(_whitespaceRegex, ' ')
        .trim();
  }

  static String _truncateChars(String input, int maxRunes) {
    final runes = input.runes;
    if (runes.length <= maxRunes) return input;
    return String.fromCharCodes(runes.take(maxRunes)).trimRight();
  }
}
