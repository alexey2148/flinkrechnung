import 'dart:collection';

import '../data/models/invoice_item.dart';
import 'money.dart';

/// Breakdown of calculated amounts for a single invoice line item.
class LineItemAmounts {
  const LineItemAmounts({
    required this.netCents,
    required this.vatCents,
    required this.grossCents,
  });

  final int netCents;
  final int vatCents;
  final int grossCents;
}

/// Invoice totals including VAT grouped by tax rate.
class InvoiceTotals {
  const InvoiceTotals({
    required this.netTotalCents,
    required this.vatByRateCents,
    required this.vatTotalCents,
    required this.grossTotalCents,
  });

  final int netTotalCents;
  final UnmodifiableMapView<int, int> vatByRateCents;
  final int vatTotalCents;
  final int grossTotalCents;
}

/// Core calculation logic for line items, VAT, and German small business rules (§ 19 UStG).
class InvoiceCalculator {
  const InvoiceCalculator._();

  /// Calculates net, VAT, and gross amounts for a single line item.
  ///
  /// When `pricesIncludeVat == true` (default), [InvoiceItem.unitPriceCents]
  /// is treated as a gross price and VAT is extracted using half-up rounding,
  /// guaranteeing `netCents + vatCents == grossCents`.
  static LineItemAmounts calculateItem(
    InvoiceItem item, {
    required bool isSmallBusiness,
    bool pricesIncludeVat = true,
  }) {
    final lineAmountCents =
        MoneyFormatter.roundHalfUp(item.quantity * item.unitPriceCents);
    final effectiveRate = isSmallBusiness ? 0 : item.vatRatePercent;
    if (effectiveRate <= 0) {
      return LineItemAmounts(
        netCents: lineAmountCents,
        vatCents: 0,
        grossCents: lineAmountCents,
      );
    }

    if (pricesIncludeVat) {
      final grossCents = lineAmountCents;
      final netCents = MoneyFormatter.roundHalfUp(
        grossCents * 100.0 / (100 + effectiveRate),
      );
      return LineItemAmounts(
        netCents: netCents,
        vatCents: grossCents - netCents,
        grossCents: grossCents,
      );
    }

    final netCents = lineAmountCents;
    final vatCents = MoneyFormatter.roundHalfUp(netCents * effectiveRate / 100.0);
    return LineItemAmounts(
      netCents: netCents,
      vatCents: vatCents,
      grossCents: netCents + vatCents,
    );
  }

  /// Calculates totals across all line items (VAT grouped by tax rate).
  ///
  /// When `pricesIncludeVat == true` (default), VAT is extracted from each
  /// tax rate's gross subtotal (`net + vat == gross`).
  static InvoiceTotals calculateInvoice(
    List<InvoiceItem> items, {
    required bool isSmallBusiness,
    bool pricesIncludeVat = true,
  }) {
    if (pricesIncludeVat) {
      var zeroRateTotal = 0;
      var grossTotal = 0;
      final grossByRate = SplayTreeMap<int, int>();

      for (final item in items) {
        final line = calculateItem(
          item,
          isSmallBusiness: isSmallBusiness,
          pricesIncludeVat: true,
        );
        grossTotal += line.grossCents;

        if (!isSmallBusiness && item.vatRatePercent > 0) {
          grossByRate[item.vatRatePercent] =
              (grossByRate[item.vatRatePercent] ?? 0) + line.grossCents;
        } else {
          zeroRateTotal += line.grossCents;
        }
      }

      var netTotal = zeroRateTotal;
      final vatByRate = SplayTreeMap<int, int>();
      var vatTotal = 0;
      for (final entry in grossByRate.entries) {
        final netForRate = MoneyFormatter.roundHalfUp(
          entry.value * 100.0 / (100 + entry.key),
        );
        final vatForRate = entry.value - netForRate;
        vatByRate[entry.key] = vatForRate;
        netTotal += netForRate;
        vatTotal += vatForRate;
      }

      return InvoiceTotals(
        netTotalCents: netTotal,
        vatByRateCents: UnmodifiableMapView(vatByRate),
        vatTotalCents: vatTotal,
        grossTotalCents: grossTotal,
      );
    }

    var netTotal = 0;
    final netByRate = SplayTreeMap<int, int>();

    for (final item in items) {
      final line = calculateItem(
        item,
        isSmallBusiness: isSmallBusiness,
        pricesIncludeVat: false,
      );
      netTotal += line.netCents;

      if (!isSmallBusiness && item.vatRatePercent > 0) {
        netByRate[item.vatRatePercent] =
            (netByRate[item.vatRatePercent] ?? 0) + line.netCents;
      }
    }

    // Calculate VAT per tax rate on its net subtotal (standard compliant).
    final vatByRate = SplayTreeMap<int, int>();
    var vatTotal = 0;
    for (final entry in netByRate.entries) {
      final vatForRate = MoneyFormatter.roundHalfUp(entry.value * entry.key / 100.0);
      vatByRate[entry.key] = vatForRate;
      vatTotal += vatForRate;
    }

    return InvoiceTotals(
      netTotalCents: netTotal,
      vatByRateCents: UnmodifiableMapView(vatByRate),
      vatTotalCents: vatTotal,
      grossTotalCents: netTotal + vatTotal,
    );
  }
}
