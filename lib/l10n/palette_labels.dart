import '../models/color_palette.dart';
import '../services/palette_service.dart';
import 'app_localizations.dart';

/// The name [palette] shows: the palette made on first launch, while it keeps
/// the name it was made with, in the app's language; any other palette (and
/// that one once renamed) under its saved name.
String paletteDisplayName(AppLocalizations l10n, ColorPalette palette) =>
    PaletteService.isStarterPalette(palette)
    ? l10n.colorPickerDefaultPaletteName
    : palette.name;
