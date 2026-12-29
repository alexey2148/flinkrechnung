# Projektregeln: FlinkRechnung

## Produktfokus
- Lokale Mobile-App (iOS zuerst, Android-fähig) für kleine Freiberufler im DACH-Raum.
- Alle Kundendaten, Rechnungen und erzeugten PDFs bleiben lokal auf dem Gerät.
- Kein `.doc`-Umweg: Leistungsdaten/CSV-Import erzeugen direkt saubere A4-PDF-Rechnungen.
- Sicheres 1-Klick-ZIP-Backup (SQLite-Datenbank + CSV + PDFs) und Wiederherstellung.

## Tech-Stack & Architektur
- **Framework:** Flutter (Dart), Null-Safety strikt einhalten.
- **UI-Sprache:** Deutsch (klare, knappe Formulierungen für Freiberufler).
- **Währung / Format:** Standardmäßig EUR (`€`), deutsches Datums- (`DD.MM.YYYY`) und Zahlenformat (`1.234,56 €`).
- **Struktur unter `lib/`:**
  - `core/` (Formatierung, Konstanten, Fehlerbehandlung)
  - `data/` (SQLite-Datenbank, Modelle, Repositories)
  - `services/` (PDF-Generator, CSV-Import, ZIP-Backup/Restore)
  - `features/` (Rechnungen, Kunden, Vorlagen, Profil, Einstellungen)

## Qualitätsregeln für Code & KI
- **Kleine, fokussierte Änderungen:** Immer nur ein Feature/Modul pro Schritt umsetzen.
- **Rechenlogik testen:** Netto, MwSt. (0 %, 7 %, 19 %), Kleinunternehmer-Regelung (§ 19 UStG), Rundung und fortlaufende Rechnungsnummern müssen durch Unit-Tests unter `test/` abgedeckt sein.
- **Unveränderlichkeit:** Finalisierte Rechnungen dürfen weder Beträge noch Rechnungsnummern nachträglich ändern.
- **Verifikation:** Vor Abschluss eines Meilensteins `flutter analyze` und `flutter test` ausführen.
