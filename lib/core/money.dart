import 'app_strings.dart';

/// Helper utilities for exact cent math and German/English number and date formatting.
class MoneyFormatter {
  const MoneyFormatter._();

  static const List<String> _englishMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Commercial half-up rounding by magnitude for positive and negative values.
  static int roundHalfUp(double value) {
    if (value >= 0) {
      return (value + 0.5 + 1e-9).floor();
    }
    return -((-value + 0.5 + 1e-9).floor());
  }

  /// Formats cent amounts by language (`1.234,56 €` or `1,234.56 €`).
  static String formatEuroCents(
    int cents, {
    AppLanguage language = AppLanguage.de,
  }) {
    final isNegative = cents < 0;
    final absCents = cents.abs();
    final euros = absCents ~/ 100;
    final remainderCents = absCents % 100;

    final thousandsSep = language == AppLanguage.en ? ',' : '.';
    final decimalSep = language == AppLanguage.en ? '.' : ',';

    final euroStr = euros.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < euroStr.length; i++) {
      final remainingDigits = euroStr.length - i;
      if (i > 0 && remainingDigits % 3 == 0) {
        buffer.write(thousandsSep);
      }
      buffer.write(euroStr[i]);
    }

    final centStr = remainderCents.toString().padLeft(2, '0');
    final prefix = isNegative ? '-' : '';
    return '$prefix$buffer$decimalSep$centStr €';
  }

  /// Formats a date as `DD.MM.YYYY` (DE) or `27 Dec 2026` (EN).
  static String formatDate(
    DateTime date, {
    AppLanguage language = AppLanguage.de,
  }) {
    if (language == AppLanguage.en) {
      final monthName = _englishMonths[date.month - 1];
      return '${date.day} $monthName ${date.year}';
    }
    return formatDateDe(date);
  }

  /// Formats a date as `DD.MM.YYYY`.
  static String formatDateDe(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString().padLeft(4, '0');
    return '$day.$month.$year';
  }

  /// Formats quantities without trailing zeros, e.g. `2` or `1,5` / `1.5`.
  static String formatQuantity(
    double quantity, {
    AppLanguage language = AppLanguage.de,
  }) {
    if (quantity == quantity.roundToDouble()) {
      return quantity.toInt().toString();
    }
    final fixed = quantity.toStringAsFixed(2);
    final trimmed =
        fixed.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    if (language == AppLanguage.en) {
      return trimmed;
    }
    return trimmed.replaceAll('.', ',');
  }
}
