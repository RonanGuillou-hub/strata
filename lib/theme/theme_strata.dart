import 'package:material_ui/material_ui.dart';

import 'couleurs_strata.dart';

/// Police des titres (remplace Century Gothic, police commerciale de la charte).
const policeTitres = 'Didact Gothic';

/// Police du texte, conçue pour la lisibilité.
const policeTexte = 'Atkinson Hyperlegible';

/// Thème clair de Strata. Les polices sont incluses dans l'application (ENF-01).
ThemeData themeStrata() {
  const schema = ColorScheme(
    brightness: Brightness.light,
    primary: CouleursStrata.marine,
    onPrimary: CouleursStrata.blanc,
    secondary: CouleursStrata.ambre,
    onSecondary: CouleursStrata.marine,
    tertiary: CouleursStrata.vertVif,
    onTertiary: CouleursStrata.marine,
    error: CouleursStrata.danger,
    onError: CouleursStrata.blanc,
    surface: CouleursStrata.blanc,
    onSurface: CouleursStrata.texte,
    onSurfaceVariant: CouleursStrata.texte,
    surfaceContainerHighest: CouleursStrata.grisClair,
    outline: CouleursStrata.filet,
  );

  final base = ThemeData(colorScheme: schema, fontFamily: policeTexte);
  final textes = base.textTheme;
  TextStyle? titre(TextStyle? style) => style?.copyWith(fontFamily: policeTitres, fontWeight: FontWeight.w400);

  return base.copyWith(
    scaffoldBackgroundColor: CouleursStrata.blanc,
    textTheme: textes.copyWith(
      displayLarge: titre(textes.displayLarge),
      displayMedium: titre(textes.displayMedium),
      displaySmall: titre(textes.displaySmall),
      headlineLarge: titre(textes.headlineLarge),
      headlineMedium: titre(textes.headlineMedium),
      headlineSmall: titre(textes.headlineSmall),
      titleLarge: titre(textes.titleLarge),
    ),
    appBarTheme: const AppBarTheme(backgroundColor: CouleursStrata.marine, foregroundColor: CouleursStrata.blanc),
    // Charte des boutons (25/11/2026) : chaque action est un bouton avec une icône et un libellé d'un mot ;
    // plein marine pour l'action principale, contour marine pour les autres (Annuler, Remplacer, Vérifier).
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (etats) => etats.contains(WidgetState.disabled) ? CouleursStrata.filet : CouleursStrata.marine,
        ),
        foregroundColor: const WidgetStatePropertyAll(CouleursStrata.blanc),
        padding: const WidgetStatePropertyAll(_margeBouton),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (etats) => etats.contains(WidgetState.disabled) ? CouleursStrata.gris : CouleursStrata.marine,
        ),
        side: WidgetStateProperty.resolveWith(
          (etats) => BorderSide(
            color: etats.contains(WidgetState.disabled) ? CouleursStrata.filet : CouleursStrata.marine,
            width: 1.5,
          ),
        ),
        padding: const WidgetStatePropertyAll(_margeBouton),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      ),
    ),
  );
}

/// Marges intérieures communes aux boutons pleins et à contour : même forme, même hauteur.
const _margeBouton = EdgeInsets.symmetric(horizontal: 18, vertical: 10);
