/// Available bundled offline fonts for invoice PDFs.
enum PdfFontChoice {
  rubik(
    id: 'rubik',
    label: 'Rubik (Standard)',
    description: 'Modern & freundlich (ähnlich Catamaran)',
    regularFileName: 'Rubik-Regular.ttf',
    boldFileName: 'Rubik-Bold.ttf',
  ),
  workSans(
    id: 'work_sans',
    label: 'Work Sans',
    description: 'Klar & professionell',
    regularFileName: 'WorkSans-Regular.ttf',
    boldFileName: 'WorkSans-Bold.ttf',
  ),
  libreFranklin(
    id: 'libre_franklin',
    label: 'Libre Franklin',
    description: 'Klassisch & sachlich',
    regularFileName: 'LibreFranklin-Regular.ttf',
    boldFileName: 'LibreFranklin-Bold.ttf',
  ),
  montserrat(
    id: 'montserrat',
    label: 'Montserrat',
    description: 'Markant & geometrisch',
    regularFileName: 'Montserrat-Regular.ttf',
    boldFileName: 'Montserrat-Bold.ttf',
  ),
  raleway(
    id: 'raleway',
    label: 'Raleway',
    description: 'Leicht & elegant',
    regularFileName: 'Raleway-Regular.ttf',
    boldFileName: 'Raleway-SemiBold.ttf',
  );

  const PdfFontChoice({
    required this.id,
    required this.label,
    required this.description,
    required this.regularFileName,
    required this.boldFileName,
  });

  final String id;
  final String label;
  final String description;
  final String regularFileName;
  final String boldFileName;

  String get regularAssetPath => 'assets/fonts/$regularFileName';
  String get boldAssetPath => 'assets/fonts/$boldFileName';

  static PdfFontChoice fromId(String? id) {
    return PdfFontChoice.values.firstWhere(
      (f) => f.id == id,
      orElse: () => PdfFontChoice.rubik,
    );
  }
}

/// Color preset for PDF body text and footer.
class PdfColorPreset {
  const PdfColorPreset(this.name, this.hex);

  final String name;
  final String hex;
}

/// Predefined color presets and hex color parsing helpers.
class PdfStyleOptions {
  const PdfStyleOptions._();

  static const String defaultTextColorHex = '#646464';
  static const String defaultFooterPrimaryHex = defaultTextColorHex;
  static const String defaultFooterSecondaryHex = defaultTextColorHex;

  static const List<PdfColorPreset> textColorPresets = [
    PdfColorPreset('Anthrazit (Muster)', '#646464'),
    PdfColorPreset('Tiefschwarz', '#1A1A1A'),
    PdfColorPreset('Schiefergrau', '#334155'),
    PdfColorPreset('Marineblau', '#1E3A5F'),
    PdfColorPreset('Tannengrün', '#1B4332'),
    PdfColorPreset('Warmbraun', '#4A2C2A'),
  ];

  static const List<PdfColorPreset> footerColorPresets = [
    PdfColorPreset('Anthrazit (Standard)', '#646464'),
    PdfColorPreset('Tiefschwarz', '#1A1A1A'),
    PdfColorPreset('Marineblau', '#1E3A5F'),
    PdfColorPreset('Klassik-Blau', '#1E5AA8'),
    PdfColorPreset('Petrol', '#0F766E'),
    PdfColorPreset('Orange', '#FF7814'),
    PdfColorPreset('Indigo-Blau', '#5E60FF'),
  ];

  /// Converts a hex string like `#646464` into a 32-bit ARGB integer.
  static int parseHexArgb(String rawHex, {int fallback = 0xFF646464}) {
    final cleaned = rawHex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final rgb = int.tryParse(cleaned, radix: 16);
      if (rgb != null) return 0xFF000000 | rgb;
    } else if (cleaned.length == 8) {
      final argb = int.tryParse(cleaned, radix: 16);
      if (argb != null) return argb;
    }
    return fallback;
  }
}
