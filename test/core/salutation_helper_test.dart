import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/core/salutation_helper.dart';

void main() {
  group('SalutationHelper', () {
    test('generiert automatische Briefanrede für Frau, Herr, Familie und Neutral', () {
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.frau,
          clientName: 'Maria Weber',
        ),
        'Sehr geehrte Frau Weber',
      );
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.herr,
          clientName: 'Herr Thomas Becker',
        ),
        'Sehr geehrter Herr Becker',
      );
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.familie,
          clientName: 'Familie Schmidt',
        ),
        'Sehr geehrte Familie Schmidt',
      );
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.neutral,
          clientName: 'Acme GmbH',
        ),
        'Sehr geehrte Damen und Herren',
      );
    });

    test('generiert und erkennt englische Anreden korrekt', () {
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.frau,
          clientName: 'Maria Weber',
          language: AppLanguage.en,
        ),
        'Dear Ms. Weber',
      );
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.herr,
          clientName: 'Mr. Thomas Becker',
          language: AppLanguage.en,
        ),
        'Dear Mr. Becker',
      );
      expect(
        SalutationHelper.buildAutomaticSalutation(
          preset: SalutationPreset.familie,
          clientName: 'Schmidt',
          language: AppLanguage.en,
        ),
        'Dear Schmidt Family',
      );
      expect(
        SalutationHelper.detectPreset('Dear Ms. Weber'),
        SalutationPreset.frau,
      );
      expect(
        SalutationHelper.detectPreset('Dear Sir or Madam'),
        SalutationPreset.neutral,
      );
    });

    test('normalisiert Anrede für das PDF ohne doppeltes Komma', () {
      expect(
        SalutationHelper.formatForPdf('Sehr geehrte Frau Weber,'),
        'Sehr geehrte Frau Weber,',
      );
      expect(
        SalutationHelper.formatForPdf('Sehr geehrter Herr Becker'),
        'Sehr geehrter Herr Becker,',
      );
      expect(SalutationHelper.formatForPdf('   '), '');
    });
  });
}
