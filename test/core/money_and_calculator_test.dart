import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/core/invoice_calculator.dart';
import 'package:flinkrechnung/core/money.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';

void main() {
  group('MoneyFormatter', () {
    test('formatiert Cent-Beträge im deutschen Euro-Format', () {
      expect(MoneyFormatter.formatEuroCents(0), '0,00 €');
      expect(MoneyFormatter.formatEuroCents(5), '0,05 €');
      expect(MoneyFormatter.formatEuroCents(123456), '1.234,56 €');
      expect(MoneyFormatter.formatEuroCents(100000099), '1.000.000,99 €');
      expect(MoneyFormatter.formatEuroCents(-4950), '-49,50 €');
    });

    test('formatiert Datum und Mengen korrekt auf Deutsch', () {
      expect(MoneyFormatter.formatDateDe(DateTime(2026, 1, 5)), '05.01.2026');
      expect(
        MoneyFormatter.formatDate(
          DateTime(2026, 12, 27),
          language: AppLanguage.en,
        ),
        '27 Dec 2026',
      );
      expect(
        MoneyFormatter.formatEuroCents(123456, language: AppLanguage.en),
        '1,234.56 €',
      );
      expect(MoneyFormatter.formatQuantity(2.0), '2');
      expect(MoneyFormatter.formatQuantity(1.5), '1,5');
      expect(
        MoneyFormatter.formatQuantity(1.5, language: AppLanguage.en),
        '1.5',
      );
      expect(MoneyFormatter.formatQuantity(0.75), '0,75');
    });

    test('rundet Cent-Beträge kaufmännisch (Half-Up)', () {
      expect(MoneyFormatter.roundHalfUp(100.5), 101);
      expect(MoneyFormatter.roundHalfUp(100.49), 100);
      expect(MoneyFormatter.roundHalfUp(-100.5), -101);
    });
  });

  group('InvoiceCalculator', () {
    test('berechnet MwSt. standardmäßig aus Brutto-Angaben exakt in Cent', () {
      final items = [
        const InvoiceItem(
          title: 'Beratung',
          quantity: 1,
          unitPriceCents: 11900, // 119,00 € Brutto -> 100,00 € Netto + 19,00 € MwSt.
          vatRatePercent: 19,
        ),
        const InvoiceItem(
          title: 'Fachbuch',
          quantity: 1,
          unitPriceCents: 10700, // 107,00 € Brutto -> 100,00 € Netto + 7,00 € MwSt.
          vatRatePercent: 7,
        ),
        const InvoiceItem(
          title: 'Nachhilfe',
          quantity: 1,
          unitPriceCents: 3500, // 35,00 € Brutto (19 %) -> 29,41 € Netto + 5,59 € MwSt.
          vatRatePercent: 19,
        ),
        const InvoiceItem(
          title: 'Auslagen',
          quantity: 1,
          unitPriceCents: 1500, // 15,00 € (0 %)
          vatRatePercent: 0,
        ),
      ];

      final totals = InvoiceCalculator.calculateInvoice(
        items,
        isSmallBusiness: false,
      );

      // 19 % Gruppe: 119,00 + 35,00 = 154,00 € Brutto -> 129,41 € Netto + 24,59 € MwSt.
      // 7 % Gruppe: 107,00 € Brutto -> 100,00 € Netto + 7,00 € MwSt.
      // 0 % Gruppe: 15,00 €
      expect(totals.grossTotalCents, 27600);
      expect(totals.vatByRateCents[19], 2459);
      expect(totals.vatByRateCents[7], 700);
      expect(totals.vatByRateCents.containsKey(0), isFalse);
      expect(totals.vatTotalCents, 3159);
      expect(totals.netTotalCents, 24441);
      expect(totals.netTotalCents + totals.vatTotalCents, totals.grossTotalCents);
    });

    test('berechnet negative Brutto-Gutschrift symmetrisch ohne Rundungsfehler', () {
      const creditItem = InvoiceItem(
        title: 'Stornierte Beratung',
        quantity: 1,
        unitPriceCents: -11900,
        vatRatePercent: 19,
      );

      final line = InvoiceCalculator.calculateItem(
        creditItem,
        isSmallBusiness: false,
        pricesIncludeVat: true,
      );
      expect(line.grossCents, -11900);
      expect(line.netCents, -10000);
      expect(line.vatCents, -1900);
    });

    test('berechnet Netto-Modus (pricesIncludeVat: false) und gemischte Steuersätze exakt', () {
      final items = [
        const InvoiceItem(
          title: 'Beratung',
          quantity: 1.5,
          unitPriceCents: 3333, // 1,5 * 33,33 € = 49,995 € -> 5000 Cent
          vatRatePercent: 19,
        ),
        const InvoiceItem(
          title: 'Fachbuch',
          quantity: 2,
          unitPriceCents: 1000, // 20,00 €
          vatRatePercent: 7,
        ),
        const InvoiceItem(
          title: 'Auslagen',
          quantity: 1,
          unitPriceCents: 1500, // 15,00 €
          vatRatePercent: 0,
        ),
      ];

      final totals = InvoiceCalculator.calculateInvoice(
        items,
        isSmallBusiness: false,
        pricesIncludeVat: false,
      );

      expect(totals.netTotalCents, 8500); // 50,00 + 20,00 + 15,00
      expect(totals.vatByRateCents[19], 950); // 19% von 50,00 € = 9,50 €
      expect(totals.vatByRateCents[7], 140); // 7% von 20,00 € = 1,40 €
      expect(totals.vatByRateCents.containsKey(0), isFalse);
      expect(totals.vatTotalCents, 1090);
      expect(totals.grossTotalCents, 9590);
    });

    test('berechnet bei Kleinunternehmer (§ 19 UStG) immer 0 € MwSt.', () {
      final items = [
        const InvoiceItem(
          title: 'Webentwicklung',
          quantity: 10,
          unitPriceCents: 9500,
          vatRatePercent: 19,
        ),
      ];

      final totals = InvoiceCalculator.calculateInvoice(
        items,
        isSmallBusiness: true,
      );

      expect(totals.netTotalCents, 95000);
      expect(totals.vatByRateCents, isEmpty);
      expect(totals.vatTotalCents, 0);
      expect(totals.grossTotalCents, 95000);
    });
  });
}
