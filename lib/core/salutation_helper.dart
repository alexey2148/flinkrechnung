import 'app_strings.dart';

/// Presets for automatic German and English letter salutations.
enum SalutationPreset {
  neutral('Neutral / Firma', 'Neutral / Company'),
  frau('Frau', 'Ms.'),
  herr('Herr', 'Mr.'),
  familie('Familie', 'Family'),
  custom('Eigene Anrede', 'Custom');

  const SalutationPreset(this.labelDe, this.labelEn);

  final String labelDe;
  final String labelEn;

  String get label => labelDe;

  String displayLabel(AppLanguage language) =>
      language == AppLanguage.en ? labelEn : labelDe;
}

/// Helpers for automatic salutations in client profiles, editor, and PDFs.
class SalutationHelper {
  const SalutationHelper._();

  /// Automatically builds a letter salutation from preset, client name, and language.
  static String buildAutomaticSalutation({
    required SalutationPreset preset,
    required String clientName,
    AppLanguage language = AppLanguage.de,
  }) {
    final isEn = language == AppLanguage.en;
    final trimmed = clientName.trim();
    if (preset == SalutationPreset.neutral) {
      return isEn ? 'Dear Sir or Madam' : 'Sehr geehrte Damen und Herren';
    }
    if (preset == SalutationPreset.custom) {
      return '';
    }

    final cleanName = _stripLeadingTitle(trimmed);
    if (cleanName.isEmpty) {
      return switch (preset) {
        SalutationPreset.frau => isEn ? 'Dear Ms.' : 'Sehr geehrte Frau',
        SalutationPreset.herr => isEn ? 'Dear Mr.' : 'Sehr geehrter Herr',
        SalutationPreset.familie =>
          isEn ? 'Dear Family' : 'Sehr geehrte Familie',
        SalutationPreset.neutral || SalutationPreset.custom =>
          isEn ? 'Dear Sir or Madam' : 'Sehr geehrte Damen und Herren',
      };
    }

    final parts = cleanName.split(RegExp(r'\s+'));
    final surnameOrName = parts.length > 1 ? parts.last : cleanName;

    return switch (preset) {
      SalutationPreset.frau =>
        isEn ? 'Dear Ms. $surnameOrName' : 'Sehr geehrte Frau $surnameOrName',
      SalutationPreset.herr =>
        isEn ? 'Dear Mr. $surnameOrName' : 'Sehr geehrter Herr $surnameOrName',
      SalutationPreset.familie => isEn
          ? 'Dear $surnameOrName Family'
          : 'Sehr geehrte Familie $surnameOrName',
      SalutationPreset.neutral || SalutationPreset.custom =>
        isEn ? 'Dear Sir or Madam' : 'Sehr geehrte Damen und Herren',
    };
  }

  /// Detects the matching preset from a saved salutation string.
  static SalutationPreset detectPreset(String salutation) {
    final lower = salutation.trim().toLowerCase();
    if (lower.isEmpty ||
        lower == 'sehr geehrte damen und herren' ||
        lower == 'dear sir or madam') {
      return SalutationPreset.neutral;
    }
    if (lower.startsWith('sehr geehrte frau') ||
        lower.startsWith('dear ms.') ||
        lower.startsWith('dear mrs.')) {
      return SalutationPreset.frau;
    }
    if (lower.startsWith('sehr geehrter herr') ||
        lower.startsWith('dear mr.')) {
      return SalutationPreset.herr;
    }
    if (lower.startsWith('sehr geehrte familie') ||
        (lower.startsWith('dear ') && lower.endsWith('family'))) {
      return SalutationPreset.familie;
    }
    return SalutationPreset.custom;
  }

  /// Normalizes the salutation for PDF output (prevents double trailing commas).
  static String formatForPdf(String salutation) {
    final trimmed = salutation.trim().replaceFirst(RegExp(r',+$'), '').trim();
    if (trimmed.isEmpty) return '';
    return '$trimmed,';
  }

  static String _stripLeadingTitle(String input) {
    return input
        .replaceFirst(
          RegExp(
            r'^(Frau|Herr|Familie|Ms\.?|Mrs\.?|Mr\.?|Family)\s+',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }
}
