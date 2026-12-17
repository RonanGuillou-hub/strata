import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show couleursDeTest;

/// Couleurs de Strata, tirées du design system (version 8), lui-même aligné sur la charte
/// « Strata – Identité visuelle (logo et charte) ».
///
/// US-91 : chaque couleur a une valeur claire et une valeur sombre, de même sens ; [CouleursStrata.appliquer] choisit la
/// palette du thème, puis l'application redessine tous ses écrans (voir `ThemeStrataVivant`). Une couleur se nomme par
/// son rôle, pas par sa teinte, quand les deux thèmes la font changer de rôle : [fond] pour le fond des écrans, [blanc]
/// pour l'encre posée sur une couleur pleine qui reste foncée, [surMarine] pour l'encre posée sur [marine].
abstract final class CouleursStrata {
  static PaletteStrata _palette = PaletteStrata.claire;

  /// La palette en cours.
  static PaletteStrata get palette => _palette;

  /// Vrai quand le thème sombre est appliqué.
  static bool get sombre => identical(_palette, PaletteStrata.sombre);

  /// Choisit la palette du thème : à appeler avant de redessiner l'application.
  static void appliquer(Brightness luminosite) =>
      _palette = luminosite == Brightness.dark ? PaletteStrata.sombre : PaletteStrata.claire;

  // Couleurs fixes : les mêmes dans les deux thèmes.

  /// Blanc pur : encre posée sur une couleur pleine qui reste foncée dans les deux thèmes ([barre], dégradés des
  /// cartes, [dangerPlein]). Pour le fond d'un écran : [fond].
  static const blanc = Color(0xFFFFFFFF);

  /// Ambre, accent : « à faire maintenant », toque, étoiles, chiffre clé. Jamais en texte sur le fond.
  static const ambre = Color(0xFFFFB000);

  /// Le marine de la charte, le même dans les deux thèmes : dégradés des cartes, image du rappel.
  static const marineCharte = couleursDeTest ? Color(0xFF4A0E5C) : Color(0xFF001749);

  /// Encre posée sur l'[ambre] et le [vertVif] : le marine de la charte, dans les deux thèmes (9,4:1 sur l'ambre).
  static const surAmbre = marineCharte;

  /// Vert vif : réussite, validation, états « validé » et « maîtrisé ». Jamais en texte sur le fond.
  static const vertVif = Color(0xFF2BB34A);

  /// Rouge plein, sous une encre [blanc] (notification d'erreur, clé refusée) : le même dans les deux thèmes (5,1:1).
  static const dangerPlein = Color(0xFFC2412B);

  // Couleurs qui suivent le thème.

  /// Fond des écrans, des volets et des dialogues.
  static Color get fond => _palette.fond;

  /// Gris clair : fonds de bloc, cartes, lignes alternées.
  static Color get grisClair => _palette.grisClair;

  /// Texte courant.
  static Color get texte => _palette.texte;

  /// Gris des légendes : contraste faible, réservé au texte de 18 px et plus.
  static Color get gris => _palette.gris;

  /// Filets et bordures.
  static Color get filet => _palette.filet;

  /// Trait entre deux lignes d'un même bloc : à peine visible, plus léger que le contour du bloc.
  static Color get filetLeger => _palette.filetLeger;

  /// Gris moyen : bande d'un module en préparation (au moins 3:1 sur le fond, ENF-05).
  static Color get grisMoyen => _palette.grisMoyen;

  /// Marine, couleur de Strata : titres, liens, icônes, contour des boutons, fond du bouton principal, état
  /// « débloqué ». En sombre, un bleu clair : le marine de la charte disparaîtrait sur le fond.
  static Color get marine => _palette.marine;

  /// Encre posée sur [marine] (bouton principal, pastille active) : blanc en clair, marine de la charte en sombre.
  static Color get surMarine => _palette.surMarine;

  /// Fond des barres de titre et des bandeaux marine : le marine de la charte, un peu éclairci en sombre pour se
  /// détacher du fond. Encre : [blanc].
  static Color get barre => _palette.barre;

  /// Orange (hors charte) : trophée de l'état « à consolider ».
  static Color get orange => _palette.orange;

  /// Rouge d'erreur (hors charte) : texte et icônes d'un rejet, d'une clé d'accès refusée.
  static Color get danger => _palette.danger;

  /// Fond rouge clair d'une ligne refusée dans une liste (fichier refusé, erreur de génération).
  static Color get dangerClair => _palette.dangerClair;

  /// Rouge du texte posé sur [dangerClair].
  static Color get dangerFonce => _palette.dangerFonce;

  // Fonds pâles des étiquettes d'état (design system version 13) : une étiquette d'état ne ressemble jamais à un
  // bouton ; texte et icône [marine] posés dessus. En sombre, des fonds foncés teintés.

  /// En préparation, bloqué.
  static Color get etatGris => _palette.etatGris;

  /// Généré.
  static Color get etatAmbre => _palette.etatAmbre;

  /// Validé, maîtrisé.
  static Color get etatVert => _palette.etatVert;

  /// Débloqué.
  static Color get etatBleu => _palette.etatBleu;

  /// À consolider.
  static Color get etatOrange => _palette.etatOrange;

  /// Carte rejetée (liste des cartes, US-09) : seule couleur rouge hors des erreurs.
  static Color get etatRouge => _palette.etatRouge;

  /// Vert de la coche de la bonne proposition d'un QCM, de la rétention.
  static Color get vertFonce => _palette.vertFonce;

  /// Vert pâle des cartes déjà vues, derrière le [vertFonce] de la rétention (au moins 3:1 entre les deux).
  static Color get vertVues => _palette.vertVues;

  /// Vert du texte « Bonne réponse », posé sur [vertClair].
  static Color get vertTexte => _palette.vertTexte;

  /// Fond vert très pâle de la bonne proposition.
  static Color get vertClair => _palette.vertClair;

  /// Bloc de code : fond, filet et texte.
  static Color get codeFond => _palette.codeFond;
  static Color get codeFilet => _palette.codeFilet;
  static Color get codeTexte => _palette.codeTexte;

  /// Pastille des cartes restant à vérifier, sur la ligne d'un module généré : fond orange pâle, chiffre brun.
  static Color get orangePale => _palette.orangePale;
  static Color get orangeFonce => _palette.orangeFonce;

  /// Jauge de la vérification sur la ligne d'un module généré : l'ambre de la bande, qui se détache du gris clair.
  static Color get ambreFonce => _palette.ambreFonce;

  /// Étiquette des cartes du jour sur la ligne d'un module : fond rose pâle, chiffre rouge foncé.
  static Color get alerteFond => _palette.alerteFond;
  static Color get alerteTexte => _palette.dangerFonce;

  /// Texte secondaire d'une ligne (« À jour », « Sans carte »).
  static Color get texteSecondaire => _palette.texteSecondaire;

  /// Teinte des ombres : marine en clair ; noir en sombre, où une ombre marine éclaircie ferait un halo.
  static Color get ombre => sombre ? const Color(0xFF000000) : marineCharte;

  /// Gris foncé du texte d'une séance passée, de la légende d'une carte revue.
  static Color get grisFonce => _palette.grisFonce;

  /// Rail et contour discret d'un bloc (fil des séances, cadre de la clé d'accès).
  static Color get rail => _palette.rail;
}

/// Les valeurs d'un thème. Contrastes donnés sur [fond] (texte : au moins 4,5:1 ; graphisme : 3:1).
@immutable
final class PaletteStrata {
  const PaletteStrata({
    required this.fond,
    required this.grisClair,
    required this.texte,
    required this.gris,
    required this.filet,
    required this.filetLeger,
    required this.grisMoyen,
    required this.marine,
    required this.surMarine,
    required this.barre,
    required this.orange,
    required this.danger,
    required this.dangerClair,
    required this.dangerFonce,
    required this.etatGris,
    required this.etatAmbre,
    required this.etatVert,
    required this.etatBleu,
    required this.etatOrange,
    required this.etatRouge,
    required this.vertFonce,
    required this.vertVues,
    required this.vertTexte,
    required this.vertClair,
    required this.codeFond,
    required this.codeFilet,
    required this.codeTexte,
    required this.orangePale,
    required this.orangeFonce,
    required this.ambreFonce,
    required this.alerteFond,
    required this.texteSecondaire,
    required this.rail,
    required this.grisFonce,
  });

  final Color fond;
  final Color grisClair;
  final Color texte;
  final Color gris;
  final Color filet;
  final Color filetLeger;
  final Color grisMoyen;
  final Color marine;
  final Color surMarine;
  final Color barre;
  final Color orange;
  final Color danger;
  final Color dangerClair;
  final Color dangerFonce;
  final Color etatGris;
  final Color etatAmbre;
  final Color etatVert;
  final Color etatBleu;
  final Color etatOrange;
  final Color etatRouge;
  final Color vertFonce;
  final Color vertVues;
  final Color vertTexte;
  final Color vertClair;
  final Color codeFond;
  final Color codeFilet;
  final Color codeTexte;
  final Color orangePale;
  final Color orangeFonce;
  final Color ambreFonce;
  final Color alerteFond;
  final Color texteSecondaire;
  final Color rail;
  final Color grisFonce;

  /// Thème clair : la charte, inchangée depuis le sprint 13.
  static const claire = PaletteStrata(
    fond: Color(0xFFFFFFFF),
    grisClair: Color(0xFFF2F2F2),
    texte: Color(0xFF333333), // 12,6:1 sur blanc
    gris: Color(0xFF808080), // 3,95:1, texte de 18 px et plus
    filet: Color(0xFFD0D0D0),
    filetLeger: Color(0xFFECECEC),
    grisMoyen: Color(0xFF8C8C8C), // 3,4:1
    marine: couleursDeTest ? Color(0xFF4A0E5C) : Color(0xFF001749),
    surMarine: Color(0xFFFFFFFF),
    barre: couleursDeTest ? Color(0xFF4A0E5C) : Color(0xFF001749),
    orange: Color(0xFFCC7400), // 3,5:1
    danger: Color(0xFFC2412B),
    dangerClair: Color(0xFFFDF3F1),
    dangerFonce: Color(0xFF8F2A18), // 7,7:1 sur dangerClair
    etatGris: Color(0xFFF2F2F2),
    etatAmbre: Color(0xFFFFF1CC),
    etatVert: Color(0xFFDFF4E4),
    etatBleu: couleursDeTest ? Color(0xFFF3E6F7) : Color(0xFFE6EBF5),
    etatOrange: Color(0xFFFCEBD5),
    etatRouge: Color(0xFFFBD5CF),
    vertFonce: Color(0xFF1F8A38), // 4,4:1
    vertVues: Color(0xFFB5E3C0),
    vertTexte: Color(0xFF17692B), // 6,4:1 sur vertClair
    vertClair: Color(0xFFF1FAF3),
    codeFond: Color(0xFFF2F4F8),
    codeFilet: Color(0xFFDDE2EC),
    codeTexte: Color(0xFF1F2A44), // 13,9:1
    orangePale: Color(0xFFFCE6CC),
    orangeFonce: Color(0xFF8A4B00), // 5,6:1
    ambreFonce: Color(0xFFA86E00), // 3,9:1
    alerteFond: Color(0xFFFDE2DD),
    texteSecondaire: Color(0xFF5C5C5C), // 6,7:1
    rail: Color(0xFFC5CBDA),
    grisFonce: Color(0xFF484848), // 9,7:1
  );

  /// Thème sombre (US-91) : fond bleu nuit plutôt que noir, pour rester dans la famille du marine ; mêmes sens.
  static const sombre = PaletteStrata(
    fond: Color(0xFF1A2130), // les blocs et les cartes, plus clairs que la page
    grisClair: Color(0xFF10151E), // la page, sous les blocs
    texte: Color(0xFFE4E7ED), // 14,6:1 sur fond, 12,9:1 sur grisClair
    gris: Color(0xFF8C94A3), // 5,9:1
    filet: Color(0xFF3E485A),
    filetLeger: Color(0xFF2A3242),
    grisMoyen: Color(0xFF6E7686), // 4,0:1
    marine: couleursDeTest ? Color(0xFFDDB8EA) : Color(0xFFA8BEF5), // 9,8:1 sur fond
    surMarine: couleursDeTest ? Color(0xFF4A0E5C) : Color(0xFF001749), // 9,3:1 sur marine
    barre: couleursDeTest ? Color(0xFF3A1446) : Color(0xFF18264A),
    orange: Color(0xFFF2A24A), // 8,7:1
    danger: Color(0xFFFF8C78), // 8,0:1
    dangerClair: Color(0xFF3A1D1B),
    dangerFonce: Color(0xFFFFB4A6), // 9,0:1 sur dangerClair
    etatGris: Color(0xFF2A3242),
    etatAmbre: Color(0xFF3B3015), // marine 7,0:1
    etatVert: Color(0xFF183524), // marine 7,2:1
    etatBleu: couleursDeTest ? Color(0xFF3A2045) : Color(0xFF1E2A47), // marine 7,7:1
    etatOrange: Color(0xFF3B2914),
    etatRouge: Color(0xFF4A201B), // texte 11,2:1
    vertFonce: Color(0xFF5BD27A), // 9,5:1
    vertVues: Color(0xFF2B5639), // 4,4:1 avec vertFonce
    vertTexte: Color(0xFF7FDC98), // 9,1:1 sur vertClair
    vertClair: Color(0xFF132B1C),
    codeFond: Color(0xFF10151E),
    codeFilet: Color(0xFF2E3747),
    codeTexte: Color(0xFFD6DDEB), // 11,8:1
    orangePale: Color(0xFF3B2914),
    orangeFonce: Color(0xFFFFBC70), // 8,4:1
    ambreFonce: Color(0xFFE0A21E), // 7,1:1 sur grisClair
    alerteFond: Color(0xFF3F1F1B),
    texteSecondaire: Color(0xFFAEB5C2), // 8,8:1
    rail: Color(0xFF3B4455),
    grisFonce: Color(0xFFC4CAD4), // 11:1
  );
}
