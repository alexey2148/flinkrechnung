# FlinkRechnung

Lokale Rechnungs-App für kleine Freiberufler und Selbstständige (Flutter – **iOS & Android**).

## Features
- **A4-PDF-Rechnungen im DIN-5008-Form-B-Layout** (Deutsch & Englisch) mit zentriertem Logo, anpassbarer Schriftart und Farben (abschaltbar) sowie automatischer Briefanrede.
- **Brutto- & Netto-Steuerlogik:** MwSt. (0 %, 7 %, 19 %) standardmäßig aus Bruttopreisen herausgerechnet (optional Netto) + Kleinunternehmer-Regelung (§ 19 UStG).
- **Automatische Gutschriften / Stornorechnungen (`GS-…`):** Bei Stornierung bleibt die Originalrechnung unverändert erhalten, eine verknüpfte Gutschrift wird atomar samt PDF erzeugt.
- **CSV-Serienimport:** Importiert bestehende Tabellen (z. B. Google Sheets / Excel) und erzeugt direkt fertige PDFs.
- **E-Mail-Versand (1-Klick):** Öffnet die Mail-App mit vorbefülltem Empfänger, Betreff, Text (DE/EN) und PDF-Anhang (mit Teilen-Fallback).
- **Backups & Datensicherheit:** 100 % lokale SQLite-Datenbank, optionale **AES-256-GCM-verschlüsselte ZIP-Backups** für iCloud Drive / Google Drive (plattformübergreifend iOS ↔ Android), SHA-256-Integritätsprüfung und optionale App-Sperre (Face ID / Touch ID / Fingerabdruck / Gerätecode).
- **Plattform-natives Design:** Modernes iOS-Liquid-Glass-Design auf iOS/macOS und natives Material 3 auf Android (Hell- & Dunkelmodus).

## Voraussetzungen
- **Flutter SDK** (`>= 3.x`, stabiler Kanal)
- Für iOS: **Xcode** & **CocoaPods**
- Für Android: **Android Studio** & **Android SDK**

## Projekt starten

```bash
git clone https://github.com/alexey2148/flinkrechnung.git
cd flinkrechnung
flutter pub get
flutter analyze
flutter test
```

Auf einem verbundenen Gerät oder Emulator starten:
```bash
# iOS (kabellos ohne Debugger nutzbar)
flutter run --release

# Android
flutter run -d android
```

## Projektstruktur
- `lib/core/` – Design-Themes (iOS & Android), Formatierung, Steuerrechner, Lokalisierung, PDF-Styling
- `lib/data/` – SQLite-Datenbank (Schema v8), Modelle, Repositories
- `lib/services/` – PDF-Generator, CSV-Import, E-Mail-Entwurf, Backup & AES-256-GCM-Verschlüsselung, App-Sperre
- `lib/features/` – Rechnungen, Editor, PDF-Vorschau, CSV-Import, Kunden & Vorlagen, Profil, Backups
- `test/` – Unit- und Widget-Tests
