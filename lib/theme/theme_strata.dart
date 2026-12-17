import 'package:material_ui/material_ui.dart';

import 'couleurs_strata.dart';

/// Police des titres (remplace Century Gothic, police commerciale de la charte).
const policeTitres = 'Didact Gothic';

/// Police du texte, conçue pour la lisibilité.
const policeTexte = 'Atkinson Hyperlegible';

/// Ce qui est saisi dans un champ, et le nom d'un module qu'on ne renomme plus : en gras, plus grand que son libellé,
/// le même dans tous les formulaires (remarque de l'utilisateur, 10/12/2026).
TextStyle get styleChamp => TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: CouleursStrata.texte);

/// Thème de Strata, clair ou sombre (US-91) : il applique d'abord la palette du thème ([CouleursStrata.appliquer]).
/// Les polices sont incluses dans l'application (ENF-01).
ThemeData themeStrata({Brightness luminosite = Brightness.light}) {
  CouleursStrata.appliquer(luminosite);
  final schema = ColorScheme(
    brightness: luminosite,
    primary: CouleursStrata.marine,
    onPrimary: CouleursStrata.surMarine,
    secondary: CouleursStrata.ambre,
    onSecondary: CouleursStrata.surAmbre,
    tertiary: CouleursStrata.vertVif,
    onTertiary: CouleursStrata.surAmbre,
    error: CouleursStrata.danger,
    onError: CouleursStrata.fond,
    surface: CouleursStrata.fond,
    onSurface: CouleursStrata.texte,
    onSurfaceVariant: CouleursStrata.texte,
    surfaceContainerHighest: CouleursStrata.grisClair,
    // Volets, dialogues, menus : le fond de l'écran, sans la teinte que Material 3 ajoute en sombre.
    surfaceContainerLow: CouleursStrata.fond,
    surfaceContainer: CouleursStrata.fond,
    surfaceContainerHigh: CouleursStrata.grisClair,
    surfaceTint: Colors.transparent,
    outline: CouleursStrata.filet,
    outlineVariant: CouleursStrata.filetLeger,
    inverseSurface: CouleursStrata.texte,
    onInverseSurface: CouleursStrata.fond,
  );

  final base = ThemeData(colorScheme: schema, fontFamily: policeTexte);
  final textes = base.textTheme;
  TextStyle? titre(TextStyle? style) => style?.copyWith(fontFamily: policeTitres, fontWeight: FontWeight.w400);

  return base.copyWith(
    scaffoldBackgroundColor: CouleursStrata.fond,
    // L'exemple d'un champ vide reste léger : seul ce qui est saisi est en gras.
    inputDecorationTheme: const InputDecorationThemeData(hintStyle: TextStyle(fontWeight: FontWeight.w400)),
    textTheme: textes.copyWith(
      displayLarge: titre(textes.displayLarge),
      displayMedium: titre(textes.displayMedium),
      displaySmall: titre(textes.displaySmall),
      headlineLarge: titre(textes.headlineLarge),
      headlineMedium: titre(textes.headlineMedium),
      headlineSmall: titre(textes.headlineSmall),
      titleLarge: titre(textes.titleLarge),
    ),
    appBarTheme: AppBarTheme(backgroundColor: CouleursStrata.barre, foregroundColor: CouleursStrata.blanc),
    // Charte des boutons (25/11/2026) : chaque action est un bouton avec une icône et un libellé d'un mot ;
    // plein marine pour l'action principale, contour marine pour les autres (Annuler, Remplacer, Vérifier).
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (etats) => etats.contains(WidgetState.disabled) ? CouleursStrata.filet : CouleursStrata.marine,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (etats) => etats.contains(WidgetState.disabled)
              ? (CouleursStrata.sombre ? CouleursStrata.gris : CouleursStrata.blanc)
              : CouleursStrata.surMarine,
        ),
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

/// Le thème choisi dans les Paramètres (US-91 CA-1).
enum ChoixTheme {
  telephone('Comme le téléphone', 'Clair ou sombre, selon le réglage d’Android.'),
  clair('Clair', 'Fond blanc.'),
  sombre('Sombre', 'Fond bleu nuit, pour réviser le soir.');

  const ChoixTheme(this.libelle, this.explication);
  final String libelle;
  final String explication;

  /// La luminosité à appliquer, selon celle du téléphone pour [telephone].
  Brightness luminosite(Brightness duTelephone) => switch (this) {
    telephone => duTelephone,
    clair => Brightness.light,
    sombre => Brightness.dark,
  };
}

/// Le thème en cours, suivi par l'application : le changer redessine tous les écrans, sans relancer (US-91 CA-5).
final choixTheme = ValueNotifier(ChoixTheme.telephone);
